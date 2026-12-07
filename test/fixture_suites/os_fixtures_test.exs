defmodule DeviceIdentifier.FixtureSuites.OSFixturesTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.{ClientHints, Result, Store}
  alias DeviceIdentifier.Parsers.OS

  @moduletag :fixtures

  @fixture_path "test/fixtures/Parser/fixtures/oss.yml"

  test "matches all Matomo OS parser fixtures" do
    {:ok, entries} = YamlElixir.read_from_file(@fixture_path)
    db = Store.get()
    total = length(entries)

    failures =
      entries
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {entry, idx} ->
        ua = entry["user_agent"]
        exp = entry["os"] || %{}
        hints = ClientHints.from_headers(entry["headers"])
        {os, family} = OS.parse(ua, hints, db)
        verify_os(idx, ua, exp, os, family)
      end)

    passed = total - length(failures)

    assert failures == [],
           "OS fixtures: #{passed}/#{total} passed, #{length(failures)} failed.\nSample failures:\n" <>
             Enum.map_join(Enum.take(failures, 15), "\n", &inspect/1)
  end

  defp verify_os(idx, ua, exp, os, family) do
    exp_norm = %{
      name: norm(exp["name"]),
      version: norm(exp["version"]),
      platform: norm(exp["platform"]),
      family: norm(exp["family"])
    }

    actual_norm =
      case os do
        %Result.OS{} ->
          %{name: os.name, version: os.version, platform: os.platform, family: family}

        :unknown ->
          %{name: :unknown, version: :unknown, platform: :unknown, family: :unknown}
      end

    if actual_norm == exp_norm do
      []
    else
      [%{index: idx, ua: ua, expected: exp_norm, actual: actual_norm}]
    end
  end

  defp norm(nil), do: :unknown
  defp norm(""), do: :unknown
  defp norm("Unknown"), do: :unknown
  defp norm(val), do: to_string(val)
end
