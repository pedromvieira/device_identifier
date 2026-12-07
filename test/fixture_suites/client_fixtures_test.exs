defmodule DeviceIdentifier.FixtureSuites.ClientFixturesTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.{ClientHints, Result, Store}
  alias DeviceIdentifier.Parsers.Client

  @moduletag :fixtures

  @fixture_files [
    "test/fixtures/Parser/Client/fixtures/browser.yml",
    "test/fixtures/Parser/Client/fixtures/feed_reader.yml",
    "test/fixtures/Parser/Client/fixtures/library.yml",
    "test/fixtures/Parser/Client/fixtures/mediaplayer.yml",
    "test/fixtures/Parser/Client/fixtures/mobile_app.yml",
    "test/fixtures/Parser/Client/fixtures/pim.yml"
  ]

  for path <- @fixture_files do
    @path path
    test "matches Matomo client fixtures in #{Path.basename(path)}" do
      {:ok, entries} = YamlElixir.read_from_file(@path)
      db = Store.get()
      total = length(entries)

      failures =
        entries
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {entry, idx} ->
          ua = entry["user_agent"]
          exp = entry["client"] || %{}
          hints = ClientHints.from_headers(entry["headers"])
          {client, family} = Client.parse(ua, hints, db)
          verify_client(idx, ua, exp, client, family)
        end)

      passed = total - length(failures)

      assert failures == [],
             "#{@path}: #{passed}/#{total} passed, #{length(failures)} failed.\nSample failures:\n" <>
               Enum.map_join(Enum.take(failures, 15), "\n", &inspect/1)
    end
  end

  defp verify_client(idx, ua, exp, client, family) do
    exp_norm =
      %{
        type: norm(exp["type"]),
        name: norm(exp["name"]),
        version: norm(exp["version"])
      }
      |> maybe_put_engine(exp)
      |> maybe_put_family(exp)

    actual_norm =
      case client do
        %Result.Client{} ->
          %{type: client.type, name: client.name, version: client.version}
          |> maybe_put_actual_engine(exp, client)
          |> maybe_put_actual_family(exp, family)

        :unknown ->
          %{type: :unknown, name: :unknown, version: :unknown}
          |> maybe_put_actual_engine(exp, :unknown)
          |> maybe_put_actual_family(exp, :unknown)
      end

    if actual_norm == exp_norm do
      []
    else
      [%{index: idx, ua: ua, expected: exp_norm, actual: actual_norm}]
    end
  end

  defp maybe_put_engine(acc, exp) do
    if Map.has_key?(exp, "engine") do
      acc
      |> Map.put(:engine, norm(exp["engine"]))
      |> Map.put(:engine_version, norm(exp["engine_version"]))
    else
      acc
    end
  end

  defp maybe_put_actual_engine(acc, exp, %Result.Client{} = client) do
    if Map.has_key?(exp, "engine") do
      acc
      |> Map.put(:engine, client.engine)
      |> Map.put(:engine_version, client.engine_version)
    else
      acc
    end
  end

  defp maybe_put_actual_engine(acc, exp, :unknown) do
    if Map.has_key?(exp, "engine") do
      acc
      |> Map.put(:engine, :unknown)
      |> Map.put(:engine_version, :unknown)
    else
      acc
    end
  end

  defp maybe_put_family(acc, exp) do
    if Map.has_key?(exp, "family") do
      Map.put(acc, :family, norm(exp["family"]))
    else
      acc
    end
  end

  defp maybe_put_actual_family(acc, exp, family) do
    if Map.has_key?(exp, "family") do
      Map.put(acc, :family, family)
    else
      acc
    end
  end

  defp norm(nil), do: :unknown
  defp norm(""), do: :unknown
  defp norm("Unknown"), do: :unknown
  defp norm(val), do: to_string(val)
end
