# Usage: mix run bench/fixtures_bench.exs [sample_size]
#
# Parses a deterministic sample of Matomo fixture user agents (every Nth entry
# across `test/fixtures/**/*.yml`, sorted by path) sequentially in one process
# and reports the mean, median and p99 time per `DeviceIdentifier.parse/2` call.
# Requires `mix device_identifier.sync` and `mix device_identifier.sync_fixtures`.

unless DeviceIdentifier.ready?() do
  raise "Database is not loaded. Run `mix device_identifier.sync` first."
end

sample_size =
  case System.argv() do
    [n] -> String.to_integer(n)
    _ -> 2_000
  end

entries =
  "test/fixtures/**/*.yml"
  |> Path.wildcard()
  |> Enum.sort()
  |> Enum.flat_map(fn path ->
    case YamlElixir.read_from_file(path) do
      {:ok, list} when is_list(list) ->
        for %{"user_agent" => ua} = entry <- list, is_binary(ua),
            do: {ua, Map.get(entry, "headers", %{})}

      _ ->
        []
    end
  end)

if entries == [], do: raise("No fixtures found. Run `mix device_identifier.sync_fixtures` first.")

step = max(div(length(entries), sample_size), 1)
sample = entries |> Enum.take_every(step) |> Enum.take(sample_size)

# Warm up
Enum.each(sample, fn {ua, headers} -> DeviceIdentifier.parse(ua, headers) end)

times =
  Enum.map(sample, fn {ua, headers} ->
    {us, _} = :timer.tc(fn -> DeviceIdentifier.parse(ua, headers) end)
    us
  end)

sorted = Enum.sort(times)
count = length(sorted)
mean = Enum.sum(sorted) / count
median = Enum.at(sorted, div(count, 2))
p99 = Enum.at(sorted, min(count - 1, round(count * 0.99)))

IO.puts("""
Fixture sample: #{count} user agents (every #{step}th of #{length(entries)})
mean:   #{Float.round(mean / 1000, 3)} ms
median: #{Float.round(median / 1000, 3)} ms
p99:    #{Float.round(p99 / 1000, 3)} ms
total:  #{Float.round(Enum.sum(sorted) / 1_000_000, 2)} s
""")
