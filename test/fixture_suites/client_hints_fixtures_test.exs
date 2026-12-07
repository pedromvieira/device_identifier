defmodule DeviceIdentifier.FixtureSuites.ClientHintsFixturesTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.Result

  @moduletag :fixtures

  @files [
    "test/fixtures/fixtures/clienthints.yml",
    "test/fixtures/fixtures/clienthints-app.yml"
  ]

  for path <- @files do
    @path path
    test "matches Matomo client hints fixtures in #{Path.basename(path)}" do
      {:ok, entries} = YamlElixir.read_from_file(@path)
      total = length(entries)

      failures =
        entries
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {entry, idx} ->
          ua = entry["user_agent"]
          headers = Map.get(entry, "headers", %{})
          result = DeviceIdentifier.parse(ua, headers)
          verify_entry(idx, ua, entry, result)
        end)

      passed = total - length(failures)

      assert failures == [],
             "#{@path}: #{passed}/#{total} passed, #{length(failures)} failed.\nSample failures:\n" <>
               Enum.map_join(Enum.take(failures, 15), "\n", &inspect/1)
    end
  end

  defp verify_entry(idx, ua, %{"bot" => exp_bot}, %Result.Bot{} = bot) do
    exp_name = norm(exp_bot["name"])
    exp_cat = norm(exp_bot["category"])
    exp_url = norm(exp_bot["url"])

    if {bot.name, bot.category, bot.url} == {exp_name, exp_cat, exp_url} do
      []
    else
      [%{index: idx, ua: ua, expected: exp_bot, actual: bot}]
    end
  end

  defp verify_entry(idx, ua, entry, %Result{} = res) do
    exp = %{
      os: norm_section(entry["os"], ["name", "version", "platform"]),
      client: norm_client(entry["client"]),
      device: norm_device(entry["device"]),
      os_family: norm(entry["os_family"]),
      browser_family: norm(entry["browser_family"])
    }

    actual = %{
      os: actual_os(res.os),
      client: actual_client(res.client, entry["client"]),
      device: actual_device(res.device),
      os_family: res.os_family,
      browser_family: res.browser_family
    }

    if actual == exp do
      []
    else
      [%{index: idx, ua: ua, expected: exp, actual: actual}]
    end
  end

  defp verify_entry(idx, ua, entry, other) do
    [%{index: idx, ua: ua, expected: entry, actual: other}]
  end

  defp norm_section(val, _keys) when val in [nil, [], ""], do: :unknown

  defp norm_section(map, keys) when is_map(map) do
    Map.new(keys, fn k -> {String.to_atom(k), norm(map[k])} end)
  end

  defp norm_device(val) when val in [nil, [], ""], do: :unknown

  defp norm_device(map) when is_map(map) do
    normalized = norm_section(map, ["type", "brand", "model"])

    if normalized == %{type: :unknown, brand: :unknown, model: :unknown} do
      :unknown
    else
      normalized
    end
  end

  defp norm_client(val) when val in [nil, [], ""], do: :unknown

  defp norm_client(map) when is_map(map) do
    base = %{type: norm(map["type"]), name: norm(map["name"]), version: norm(map["version"])}

    if Map.has_key?(map, "engine") do
      base
      |> Map.put(:engine, norm(map["engine"]))
      |> Map.put(:engine_version, norm(map["engine_version"]))
    else
      base
    end
  end

  defp actual_os(:unknown), do: :unknown

  defp actual_os(%Result.OS{} = os) do
    %{name: os.name, version: os.version, platform: os.platform}
  end

  defp actual_client(:unknown, _exp), do: :unknown

  defp actual_client(%Result.Client{} = client, exp) do
    base = %{type: client.type, name: client.name, version: client.version}

    if is_map(exp) and Map.has_key?(exp, "engine") do
      base
      |> Map.put(:engine, client.engine)
      |> Map.put(:engine_version, client.engine_version)
    else
      base
    end
  end

  defp actual_device(:unknown), do: :unknown

  defp actual_device(%Result.Device{} = dev) do
    %{type: dev.type, brand: dev.brand, model: dev.model}
  end

  defp norm(nil), do: :unknown
  defp norm(""), do: :unknown
  defp norm("Unknown"), do: :unknown
  defp norm(val), do: to_string(val)
end
