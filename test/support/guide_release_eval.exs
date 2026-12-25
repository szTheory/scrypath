# Run as `mix run --no-start test/support/guide_release_eval.exs` (MIX_ENV=test) by
# test/scrypath/guide_path_live_test.exs. It stands in for `bin/my_app eval` in a release: the
# configuration is loaded, no application is started, and the golden path's own release command
# is evaluated. It does not build or run a real release.
#
# The harness is the live test's closed list: rename `MyApp`, set the environment variables the
# config fence reads, and add an index prefix. This script needs no repo.

Code.require_file("guides.ex", __DIR__)

alias Scrypath.TestSupport.Guides

guide = "guides/golden-path.md"
namespace = System.fetch_env!("SCRYPATH_GUIDE_NAMESPACE")
prefix = System.fetch_env!("SCRYPATH_GUIDE_INDEX_PREFIX")

# A release has its applications loaded before `eval` runs. Loading first also keeps the
# configuration below from being replaced by the defaults in the application file.
case Application.load(:scrypath) do
  :ok -> :ok
  {:error, {:already_loaded, :scrypath}} -> :ok
end

guide
|> Guides.fence!("config :scrypath")
|> Guides.rename(namespace)
|> then(&Config.Reader.eval!("golden-path-config.exs", &1, env: :prod))
|> put_in([:scrypath, :defaults, :index_prefix], prefix)
|> Application.put_all_env()

guide |> Guides.fence!("use Scrypath,") |> Guides.compile!(namespace)

command = Guides.fence!(guide, "bin/my_app eval", lang: "bash")

expression =
  case Regex.run(~r/bin\/my_app eval '([^\n]*)'[ \t]*$/m, command) do
    [_line, expression] -> expression
    nil -> raise "the release fence holds no single-quoted `bin/my_app eval` expression"
  end

started =
  for {app, _description, _version} <- Application.started_applications(),
      app in [:scrypath, :req, :finch],
      do: app

if started != [] do
  raise "expected `--no-start` to leave these stopped, but they run: #{inspect(started)}"
end

expression |> Guides.rename(namespace) |> Code.eval_string()
