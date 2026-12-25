defmodule ScrypathOps.Catalog.DiagnosisFixture do
  @moduledoc false

  alias ScrypathOps.Catalog.DiagnosisFixture.FailedTaskClient

  # Translate the fictional legacy error sentinel into a real failed read while keeping
  # the collector's options valid. The fixture project and its legacy API remain unchanged.
  def options(opts) do
    case Keyword.get(opts, :meilisearch_tasks) do
      {:error, _} ->
        opts
        |> Keyword.put(:meilisearch_tasks, [])
        |> Keyword.put(:meilisearch_client, FailedTaskClient)

      _ ->
        opts
    end
  end
end

defmodule ScrypathOps.Catalog.DiagnosisFixture.FailedTaskClient do
  @moduledoc false

  def tasks(_filters, _config), do: {:error, :fictional_unavailable}
end
