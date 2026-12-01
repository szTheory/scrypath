defmodule Scrypath.ApplySettingsTest do
  # Scrypath.apply_settings/2 without a server: a wire-level stub for the request order and
  # payloads, and a recording client for the config the task waiter receives. The live proof is
  # in test/scrypath/guide_path_live_test.exs.
  use ExUnit.Case, async: false

  alias Scrypath.Meilisearch.Settings

  defmodule Article do
    use Ecto.Schema

    use Scrypath,
      fields: [:title, :status],
      filterable: [:status],
      document_id: :slug,
      settings: %{searchable_attributes: ["title"]}

    embedded_schema do
      field(:slug, :string)
      field(:title, :string)
      field(:status, :string)
    end
  end

  defmodule RecordingClient do
    def get_index(index_name, config) do
      send(self(), {:get_index, index_name, config})
      {:error, {:http_error, 404, %{"code" => "index_not_found"}}}
    end

    def create_index(index_name, primary_key, config) do
      send(self(), {:create_index, index_name, primary_key, config})
      {:ok, %{"taskUid" => 1, "status" => "enqueued", "type" => "indexCreation"}}
    end

    def update_settings(index_name, settings, config) do
      send(self(), {:update_settings, index_name, settings, config})
      {:ok, %{"taskUid" => 2, "status" => "enqueued", "type" => "settingsUpdate"}}
    end

    def task(uid, config) do
      send(self(), {:task, uid, config})
      {:ok, %{"uid" => uid, "status" => "succeeded"}}
    end
  end

  setup do
    original_defaults = Application.fetch_env(:scrypath, :defaults)
    original_repo = Application.fetch_env(:scrypath, __MODULE__.Repo)
    Application.delete_env(:scrypath, :defaults)

    on_exit(fn ->
      restore(:defaults, original_defaults)
      restore(__MODULE__.Repo, original_repo)
    end)
  end

  describe "request order and payloads" do
    test "creates a missing live index keyed on document_id, applies the settings and waits" do
      opts = stubbed(index: :missing)

      assert {:ok, %{index: "docs_article", settings: settings, task: task}} =
               apply_settings([Article, opts])

      assert task == %{uid: 2, status: :succeeded}
      assert settings == expected_wire(opts)
      assert settings["filterableAttributes"] == ["status"]

      assert [
               {"GET", "/indexes/docs_article", _},
               {"POST", "/indexes", %{"uid" => "docs_article", "primaryKey" => "slug"}},
               {"GET", "/tasks/1", _},
               {"PATCH", "/indexes/docs_article/settings", body},
               {"GET", "/tasks/2", _}
             ] = requests()

      assert body == expected_wire(opts) |> Jason.encode!() |> Jason.decode!()
    end

    test "a rerun on an existing index sends no index create" do
      opts = stubbed(index: :present)

      assert {:ok, %{task: %{status: :succeeded}}} = apply_settings([Article, opts])

      assert [
               {"GET", "/indexes/docs_article", _},
               {"PATCH", "/indexes/docs_article/settings", _},
               {"GET", "/tasks/2", _}
             ] = requests()
    end

    test "an index create that lost a race is returned and no settings are sent" do
      opts = stubbed(index: :created_by_another_caller)

      assert {:error, {:task_failed, task}} = apply_settings([Article, opts])
      assert task.raw["error"]["code"] == "index_already_exists"

      refute Enum.any?(requests(), fn {method, _path, _body} -> method == "PATCH" end)
    end

    test "an HTTP error from the index read passes through unchanged" do
      opts = stubbed(index: :forbidden)

      assert {:error, {:http_error, 403, %{"code" => "invalid_api_key"}}} =
               apply_settings([Article, opts])

      assert [{"GET", "/indexes/docs_article", _}] = requests()
    end

    test "a backend other than Meilisearch is refused before any request" do
      backend = Scrypath.TestSupport.FakeBackend

      assert {:error, {:unsupported_operator_backend, ^backend}} =
               apply_settings([Article, [backend: backend, meilisearch_client: RecordingClient]])

      refute_received {:get_index, _, _}
    end
  end

  describe "task wait" do
    test "waits up to 60,000 ms when nobody sets inline_timeout" do
      assert {:ok, _result} = apply_settings([Article, recording_opts()])

      assert_received {:task, 1, create_wait}
      assert_received {:task, 2, settings_wait}
      assert create_wait[:inline_timeout] == 60_000
      assert settings_wait[:inline_timeout] == 60_000
    end

    test "an inline_timeout from the app defaults wins" do
      Application.put_env(:scrypath, :defaults, inline_timeout: 2_000)

      assert {:ok, _result} = apply_settings([Article, recording_opts()])

      assert_received {:task, 2, config}
      assert config[:inline_timeout] == 2_000
    end

    test "an inline_timeout from the repo config wins" do
      Application.put_env(:scrypath, __MODULE__.Repo, scrypath: [inline_timeout: 3_000])
      opts = recording_opts() ++ [repo: __MODULE__.Repo, otp_app: :scrypath]

      assert {:ok, _result} = apply_settings([Article, opts])

      assert_received {:task, 2, config}
      assert config[:inline_timeout] == 3_000
    end

    test "an inline_timeout passed to the call wins over the app defaults" do
      Application.put_env(:scrypath, :defaults, inline_timeout: 2_000)

      assert {:ok, _result} =
               apply_settings([Article, recording_opts() ++ [inline_timeout: 1_234]])

      assert_received {:task, 2, config}
      assert config[:inline_timeout] == 1_234
    end

    test "resolves the backend and URL from the app defaults" do
      Application.put_env(:scrypath, :defaults, recording_opts())

      assert {:ok, %{index: "docs_article"}} = apply_settings([Article])
    end
  end

  # Called by name so this file compiles without a warning on a tree that lacks the function.
  defp apply_settings(args), do: apply(Scrypath, :apply_settings, args)

  defp recording_opts do
    [
      backend: Scrypath.Meilisearch,
      meilisearch_url: "http://localhost:7700",
      meilisearch_client: RecordingClient,
      index_prefix: "docs",
      inline_poll_interval: 1
    ]
  end

  # A Req.Test stub that answers like Meilisearch and records every request it sees.
  defp stubbed(index: state) do
    stub = Module.concat(__MODULE__, "Stub#{System.unique_integer([:positive])}")
    test = self()

    Req.Test.stub(stub, fn conn ->
      send(test, {:request, {conn.method, conn.request_path, conn.body_params}})
      respond(conn, {conn.method, conn.request_path}, state)
    end)

    [
      backend: Scrypath.Meilisearch,
      meilisearch_url: "http://localhost:7700",
      req_options: [plug: {Req.Test, stub}],
      index_prefix: "docs",
      inline_poll_interval: 1
    ]
  end

  defp respond(conn, {"GET", "/indexes/docs_article"}, :present),
    do: Req.Test.json(conn, %{"uid" => "docs_article", "primaryKey" => "slug"})

  defp respond(conn, {"GET", "/indexes/docs_article"}, :forbidden),
    do: json(conn, 403, %{"code" => "invalid_api_key"})

  defp respond(conn, {"GET", "/indexes/docs_article"}, _missing),
    do: json(conn, 404, %{"code" => "index_not_found"})

  defp respond(conn, {"POST", "/indexes"}, _state),
    do: json(conn, 202, %{"taskUid" => 1, "status" => "enqueued", "type" => "indexCreation"})

  defp respond(conn, {"GET", "/tasks/1"}, :created_by_another_caller) do
    Req.Test.json(conn, %{
      "uid" => 1,
      "status" => "failed",
      "error" => %{"code" => "index_already_exists"}
    })
  end

  defp respond(conn, {"PATCH", "/indexes/docs_article/settings"}, _state),
    do: json(conn, 202, %{"taskUid" => 2, "status" => "enqueued", "type" => "settingsUpdate"})

  defp respond(conn, {"GET", "/tasks/" <> uid}, _state),
    do: Req.Test.json(conn, %{"uid" => String.to_integer(uid), "status" => "succeeded"})

  defp json(conn, status, body),
    do: conn |> Plug.Conn.put_status(status) |> Req.Test.json(body)

  defp requests(seen \\ []) do
    receive do
      {:request, request} -> requests([request | seen])
    after
      0 -> Enum.reverse(seen)
    end
  end

  defp expected_wire(opts) do
    Article
    |> Settings.resolve(Scrypath.Config.resolve!(opts))
    |> Settings.translate_settings()
  end

  defp restore(key, {:ok, value}), do: Application.put_env(:scrypath, key, value)
  defp restore(key, :error), do: Application.delete_env(:scrypath, key)
end
