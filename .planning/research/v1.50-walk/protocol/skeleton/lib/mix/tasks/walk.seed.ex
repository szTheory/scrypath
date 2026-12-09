defmodule Mix.Tasks.Walk.Seed do
  @shortdoc "Inserts 20 sample posts"
  @moduledoc "Inserts 20 sample posts through `WalkApp.Content`."
  use Mix.Task

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("app.start")

    for n <- 1..20 do
      {:ok, _post} =
        WalkApp.Content.create_post(%{
          title: "Sample post #{n}",
          body: "Body text for sample post #{n}.",
          status: if(rem(n, 4) == 0, do: "draft", else: "published")
        })
    end

    Mix.shell().info("seeded 20 posts")
  end
end
