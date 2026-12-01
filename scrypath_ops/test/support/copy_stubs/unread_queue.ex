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
end
