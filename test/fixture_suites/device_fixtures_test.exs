defmodule DeviceIdentifier.FixtureSuites.DeviceFixturesTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.{ClientHints, Regex, Result, Store}
  alias DeviceIdentifier.Parsers.Device

  @moduletag :fixtures

  @device_fixture_files [
    "test/fixtures/Parser/Device/fixtures/camera.yml",
    "test/fixtures/Parser/Device/fixtures/car_browser.yml",
    "test/fixtures/Parser/Device/fixtures/console.yml",
    "test/fixtures/Parser/Device/fixtures/notebook.yml"
  ]

  for path <- @device_fixture_files do
    @path path
    test "matches Matomo device fixtures in #{Path.basename(path)}" do
      {:ok, entries} = YamlElixir.read_from_file(@path)
      db = Store.get()
      total = length(entries)

      failures =
        entries
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {entry, idx} ->
          ua = entry["user_agent"]
          exp = entry["device"] || %{}
          dev = Device.parse(ua, %ClientHints{}, :unknown, :unknown, db)
          verify_device(idx, ua, exp, dev)
        end)

      passed = total - length(failures)

      assert failures == [],
             "#{@path}: #{passed}/#{total} passed, #{length(failures)} failed.\nSample failures:\n" <>
               Enum.map_join(Enum.take(failures, 15), "\n", &inspect/1)
    end
  end

  test "matches Matomo vendorfragments fixtures" do
    {:ok, entries} =
      YamlElixir.read_from_file("test/fixtures/Parser/fixtures/vendorfragments.yml")

    db = Store.get()
    total = length(entries)

    failures =
      entries
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {entry, idx} ->
        ua = entry["useragent"]
        exp_brand = entry["vendor"]

        matched =
          Enum.find_value(db.vendor_fragments, :unknown, fn {brand, patterns} ->
            if Enum.any?(patterns, &Regex.match?(&1, ua)), do: brand, else: nil
          end)

        if matched == exp_brand do
          []
        else
          [%{index: idx, ua: ua, expected: exp_brand, actual: matched}]
        end
      end)

    passed = total - length(failures)

    assert failures == [],
           "vendorfragments.yml: #{passed}/#{total} passed, #{length(failures)} failed.\nSample failures:\n" <>
             Enum.map_join(Enum.take(failures, 15), "\n", &inspect/1)
  end

  test "matches Matomo type-methods fixtures (bot?, mobile?, desktop?)" do
    {:ok, entries} = YamlElixir.read_from_file("test/fixtures/Parser/fixtures/type-methods.yml")
    total = length(entries)

    failures =
      entries
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {entry, idx} ->
        ua = entry["user_agent"]
        [exp_bot, exp_mobile, exp_desktop | _] = entry["check"]
        parsed = DeviceIdentifier.parse(ua)

        actual = {
          DeviceIdentifier.bot?(parsed),
          DeviceIdentifier.mobile?(parsed),
          DeviceIdentifier.desktop?(parsed)
        }

        expected = {exp_bot, exp_mobile, exp_desktop}

        if actual == expected do
          []
        else
          [%{index: idx, ua: ua, expected: expected, actual: actual}]
        end
      end)

    passed = total - length(failures)

    assert failures == [],
           "type-methods.yml: #{passed}/#{total} passed, #{length(failures)} failed.\nSample failures:\n" <>
             Enum.map_join(Enum.take(failures, 15), "\n", &inspect/1)
  end

  defp verify_device(idx, ua, exp, dev) do
    exp_norm = %{
      type: norm(exp["type"]),
      brand: norm(exp["brand"]),
      model: norm(exp["model"])
    }

    actual_norm =
      case dev do
        %Result.Device{} -> %{type: dev.type, brand: dev.brand, model: dev.model}
        :unknown -> %{type: :unknown, brand: :unknown, model: :unknown}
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
