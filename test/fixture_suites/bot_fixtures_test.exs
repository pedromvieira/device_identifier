defmodule DeviceIdentifier.FixtureSuites.BotFixturesTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.Result

  @moduletag :fixtures

  @fixture_path "test/fixtures/fixtures/bots.yml"

  test "matches all Matomo bot fixtures" do
    {:ok, entries} = YamlElixir.read_from_file(@fixture_path)
    total = length(entries)

    failures =
      entries
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {entry, idx} ->
        ua = entry["user_agent"]
        expected = entry["bot"] || %{}
        result = DeviceIdentifier.parse(ua)
        verify_bot(idx, ua, expected, result)
      end)

    passed = total - length(failures)

    assert failures == [],
           "Bot fixtures: #{passed}/#{total} passed, #{length(failures)} failed.\nSample failures:\n" <>
             Enum.map_join(Enum.take(failures, 15), "\n", &inspect/1)
  end

  defp verify_bot(idx, ua, expected, %Result.Bot{} = bot) do
    exp_name = norm(expected["name"])
    exp_cat = norm(expected["category"])
    exp_url = norm(expected["url"])
    {exp_prod_name, exp_prod_url} = expected_producer(expected["producer"])

    {act_prod_name, act_prod_url} =
      case bot.producer do
        %Result.BotProducer{name: n, url: u} -> {n, u}
        :unknown -> {:unknown, :unknown}
      end

    actual = %{
      name: bot.name,
      category: bot.category,
      url: bot.url,
      producer_name: act_prod_name,
      producer_url: act_prod_url
    }

    expected_norm = %{
      name: exp_name,
      category: exp_cat,
      url: exp_url,
      producer_name: exp_prod_name,
      producer_url: exp_prod_url
    }

    if actual == expected_norm do
      []
    else
      [%{index: idx, ua: ua, expected: expected_norm, actual: actual}]
    end
  end

  defp verify_bot(idx, ua, expected, other) do
    [%{index: idx, ua: ua, expected: expected, actual: other}]
  end

  defp expected_producer(nil), do: {:unknown, :unknown}

  defp expected_producer(prod) when is_map(prod) do
    {norm(prod["name"]), norm(prod["url"])}
  end

  defp norm(nil), do: :unknown
  defp norm(""), do: :unknown
  defp norm(val), do: to_string(val)
end
