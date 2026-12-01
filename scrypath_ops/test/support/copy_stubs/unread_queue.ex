defmodule ScrypathOps.Test.CopyStubs.UnreadQueue do
  @moduledoc false
  # One definition of "the Oban queue was not read": Oban sync mode with no inspector, no job
  # list and no running Oban instance, so Scrypath itself reports the queue as not observed. It
  # is applied on top of a screen's own stubs, which restore these keys.

  @doc "Switches the current screen stubs to an Oban queue Scrypath cannot read."
  def put_env! do
    Application.put_env(:scrypath_ops, :sync_mode, :oban)
    Application.put_env(:scrypath_ops, :oban_queue, :scrypath_sync)
    Application.put_env(:scrypath_ops, :oban, ScrypathOps.Test.NoRunningOban)
    Enum.each([:oban_inspector, :oban_jobs], &Application.delete_env(:scrypath_ops, &1))
  end

  @doc """
  Like `put_env!/0`, with a running Oban instance on an engine Scrypath does not read, so
  Scrypath itself reports `:unsupported_engine`. The ops app does not depend on Oban, so this
  defines a stand-in `Oban` module; no Oban Pro or MySQL engine is involved. Call
  `remove_unsupported_engine/0` afterwards. Not for tests that run concurrently.
  """
  def put_unsupported_engine! do
    put_env!()
    Application.put_env(:scrypath_ops, :oban, ScrypathOps.Test.UnsupportedEngineOban)

    if Code.ensure_loaded?(Oban) do
      raise "an Oban module is already loaded; this stand-in would replace it"
    end

    stand_in =
      quote do
        @moduledoc false
        def config(ScrypathOps.Test.UnsupportedEngineOban),
          do: %{engine: Oban.Engines.Dolphin}
      end

    {:module, Oban, _binary, _result} =
      Module.create(Oban, stand_in, Macro.Env.location(__ENV__))

    :ok
  end

  @doc "Removes the stand-in `Oban` module of `put_unsupported_engine!/0`."
  def remove_unsupported_engine do
    :code.delete(Oban)
    :code.purge(Oban)
    :ok
  end
end
