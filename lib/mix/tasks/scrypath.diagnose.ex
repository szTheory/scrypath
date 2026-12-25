defmodule Mix.Tasks.Scrypath.Diagnose do
  use Mix.Task

  @shortdoc "Prints a read-only JSON diagnosis for one schema"
  @moduledoc """
  Diagnoses one schema using host configuration without starting host workers.

      MIX_QUIET=1 mix scrypath.diagnose MyApp.Post --json

  Set `MIX_QUIET=1` for scripts so Mix suppresses build messages before
  loading the task, including for path dependencies on Elixir 1.17.

  Writes one JSON document to stdout. Exit status is 0 for clear, 2 for a
  problem, 3 for incomplete evidence and 1 for an invocation or tool error.
  This terminal command owns the process exit; `Scrypath.diagnose/2` returns.
  """

  @impl true
  def run(args) do
    result = with_suppressed_io(fn -> invoke(args) end)
    {outcome, json} = result
    IO.puts(json)
    if outcome == :error, do: IO.puts(:stderr, "scrypath.diagnose: report unavailable")

    case outcome do
      :clear -> :ok
      :problem -> System.halt(2)
      :incomplete -> System.halt(3)
      :error -> System.halt(1)
    end
  end

  defp invoke([name, "--json"]) when is_binary(name) and byte_size(name) <= 255 do
    if Regex.match?(~r/\A[A-Z][A-Za-z0-9_]*(\.[A-Z][A-Za-z0-9_]*)*\z/, name) do
      Mix.Task.run("app.start", ["--no-start"])
      {:ok, _} = Application.ensure_all_started(:req)
      schema = String.to_existing_atom("Elixir." <> name)

      if Code.ensure_loaded?(schema) and function_exported?(schema, :__scrypath__, 1),
        do: Scrypath.diagnose(schema),
        else: error()
    else
      error()
    end
  end

  defp invoke(_), do: error()

  defp with_suppressed_io(fun) do
    previous_shell = Mix.shell()
    previous_leader = Process.group_leader()
    previous_stderr = Process.whereis(:standard_error)
    {:ok, buffer} = StringIO.open("")

    try do
      Mix.shell(Mix.Shell.Quiet)
      Process.group_leader(self(), buffer)
      Process.unregister(:standard_error)
      Process.register(buffer, :standard_error)
      fun.()
    rescue
      _ -> error()
    catch
      _, _ -> error()
    after
      try do
        if Process.whereis(:standard_error) == buffer, do: Process.unregister(:standard_error)

        if is_pid(previous_stderr) and is_nil(Process.whereis(:standard_error)),
          do: Process.register(previous_stderr, :standard_error)
      after
        Process.group_leader(self(), previous_leader)
        Mix.shell(previous_shell)
        StringIO.close(buffer)
      end
    end
  end

  defp error, do: Scrypath.Operator.Diagnosis.Report.encode({:error, :invalid_invocation})
end
