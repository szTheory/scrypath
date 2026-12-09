{:ok, _} = WalkApp.FakeBackend.start_link()
ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(WalkApp.Repo, :manual)
