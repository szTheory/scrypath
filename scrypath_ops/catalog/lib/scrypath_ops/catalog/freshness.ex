defmodule ScrypathOps.Catalog.Freshness do
  @moduledoc false

  # Whether the running catalog still matches the checkout it serves. Stories, components and
  # fixtures follow the working tree (`ScrypathOps.Catalog.Reload`); what a running VM cannot pick
  # up is settings and libraries, which are read once at start. `mix scrypath_ops.catalog.serve`
  # stores a snapshot of those files (their MD5s) and of `HEAD` before the endpoint starts, and this
  # module compares the files with it on every page request, so a restart is asked for exactly when
  # one is needed. A file that was only touched (same content) is not a change.
  #
  # Without a snapshot (a test, or an endpoint started another way) nothing is known and nothing is
  # claimed: the state is `:unknown`.

  @key {ScrypathOps.Catalog, :freshness}

  @type snapshot :: %{files: %{Path.t() => binary() | nil}, head: String.t()}
  @type state :: :unknown | :current | :moved | :restart
  @type check :: %{state: state(), changed: [Path.t()]}

  @doc "The files a running catalog cannot reload: mix.exs, the lock file and every config file."
  @spec restart_files() :: [Path.t()]
  def restart_files do
    config = Mix.Project.config()
    build_path = Mix.Project.build_path(config)
    root = Path.dirname(Mix.Project.project_file())

    [Mix.Project.project_file(), Path.join(root, config[:lockfile] || "mix.lock")]
    |> Kernel.++(Mix.Project.config_files())
    |> Kernel.++([Path.join([root, "config", "runtime.exs"])])
    |> Enum.map(&Path.expand/1)
    |> Enum.reject(&String.starts_with?(&1, build_path))
    |> Enum.uniq()
  end

  @doc """
  What the server was started from: the MD5 of each file (`nil` when it is missing) and the full
  `HEAD` sha (`"unknown"` when git cannot tell).
  """
  @spec capture([Path.t()], String.t()) :: snapshot()
  def capture(files \\ restart_files(), head \\ head()) do
    %{files: Map.new(files, &{&1, md5(&1)}), head: head}
  end

  @spec put(snapshot()) :: :ok
  def put(snapshot), do: :persistent_term.put(@key, snapshot)

  @spec get() :: snapshot() | nil
  def get, do: :persistent_term.get(@key, nil)

  @doc "The files whose content differs from the snapshot. Cheap: a few small files."
  @spec changed_files(snapshot() | nil) :: [Path.t()]
  def changed_files(nil), do: []

  def changed_files(%{files: files}) do
    for {path, md5} <- files, md5(path) != md5, do: path
  end

  @doc "True when settings or libraries changed after the server started."
  @spec restart_needed?(snapshot() | nil) :: boolean()
  def restart_needed?(snapshot \\ get()), do: changed_files(snapshot) != []

  @doc """
  The freshness of the running catalog: `:restart` when settings or libraries changed, `:moved` when
  only `HEAD` moved (the pages already show the current files), `:current` otherwise, `:unknown`
  with no snapshot. `head` is a function so the git call is made only when it matters.
  """
  @spec check(snapshot() | nil, (-> String.t())) :: check()
  def check(snapshot \\ get(), head \\ &head/0)
  def check(nil, _head), do: %{state: :unknown, changed: []}

  def check(snapshot, head) do
    changed = changed_files(snapshot)

    state =
      cond do
        changed != [] -> :restart
        snapshot.head != "unknown" and head.() not in [snapshot.head, "unknown"] -> :moved
        true -> :current
      end

    %{state: state, changed: changed}
  end

  @doc "The full sha of `HEAD` in the current directory, or \"unknown\"."
  @spec head() :: String.t()
  def head do
    case System.cmd("git", ["rev-parse", "HEAD"], cd: File.cwd!(), stderr_to_stdout: true) do
      {output, 0} -> String.trim(output)
      _failed -> "unknown"
    end
  rescue
    _error -> "unknown"
  end

  defp md5(path) do
    case File.read(path) do
      {:ok, content} -> :erlang.md5(content)
      {:error, _reason} -> nil
    end
  end
end
