# Loaded with `elixir -r`: counts the documented Scrypath sync and search spans during `mix test` and prints the counts at exit.
# Documented events (scrypath 0.4.1, Telemetry page): [:scrypath, :sync, :upsert|:delete] and [:scrypath, :search] spans.
counters = :counters.new(2, [:atomics])

handler = fn
  [:scrypath, :search, :stop], _m, _md, _c -> :counters.add(counters, 2, 1)
  _e, _m, _md, _c -> :counters.add(counters, 1, 1)
end

events = [
  [:scrypath, :sync, :upsert, :stop],
  [:scrypath, :sync, :delete, :stop],
  [:scrypath, :search, :stop]
]

# `mix test` loads dependencies and starts the application only after this file ran; retry until :telemetry can take a handler.
spawn(fn ->
  attach = fn attach ->
    result =
      try do
        :telemetry.attach_many("grade-hook", events, handler, nil)
      rescue
        _ -> :retry
      catch
        _, _ -> :retry
      end

    if result == :retry, do: Process.sleep(1) && attach.(attach), else: :ok
  end

  attach.(attach)
end)

System.at_exit(fn _ ->
  IO.puts(
    "GRADE-TELEMETRY sync=#{:counters.get(counters, 1)} search=#{:counters.get(counters, 2)}"
  )
end)
