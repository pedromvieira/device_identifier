defmodule DeviceIdentifier.Parsers.Bot do
  @moduledoc """
  Pure, stateless parser for detecting crawlers, search bots, monitors, and
  automated agents against Matomo's compiled `bots.yml` ruleset.
  """

  alias DeviceIdentifier.{Compiler, Regex, Result, RuleIndex}

  @doc """
  Matches `ua` against the compiled `bots` rules in `db`.

  Returns `%DeviceIdentifier.Result.Bot{}` on match, or `:nomatch` otherwise.

  ## Examples

      iex> db = %{
      ...>   bots: [
      ...>     %{
      ...>       regex: DeviceIdentifier.Regex.compile!("Googlebot"),
      ...>       name: "Googlebot",
      ...>       category: "Search bot",
      ...>       url: "https://developers.google.com/search/docs/crawling-indexing/googlebot",
      ...>       producer: %{name: "Google LLC", url: "https://www.google.com"}
      ...>     }
      ...>   ]
      ...> }
      iex> bot = DeviceIdentifier.Parsers.Bot.parse("Mozilla/5.0 (compatible; Googlebot/2.1)", db)
      iex> {bot.name, bot.category, bot.producer.name}
      {"Googlebot", "Search bot", "Google LLC"}
      iex> DeviceIdentifier.Parsers.Bot.parse("Mozilla/5.0 (X11; Linux x86_64)", db)
      :nomatch

  """
  @spec parse(String.t() | nil, Compiler.database() | map()) :: Result.Bot.t() | :nomatch
  def parse(nil, _db), do: :nomatch
  def parse("", _db), do: :nomatch

  def parse(ua, %{bots: bots} = db) when is_binary(ua) and is_list(bots) do
    matched =
      RuleIndex.find_rule(db, :bots, bots, ua, fn rule ->
        case Regex.match(rule.regex, ua) do
          {:match, captures} -> {rule, captures}
          :nomatch -> nil
        end
      end)

    case matched do
      nil -> :nomatch
      {rule, captures} -> build_bot_result(ua, rule, captures)
    end
  end

  defp build_bot_result(ua, rule, captures) do
    name = rule.name |> Regex.interpolate(captures) |> normalize_field()

    %Result.Bot{
      user_agent: ua,
      name: name,
      category: normalize_field(rule.category),
      url: normalize_field(rule.url),
      producer: build_producer(rule.producer)
    }
  end

  defp build_producer(nil), do: :unknown

  defp build_producer(%{name: name, url: url}) do
    norm_name = normalize_field(name)
    norm_url = normalize_field(url)

    if norm_name == :unknown and norm_url == :unknown do
      :unknown
    else
      %Result.BotProducer{name: norm_name, url: norm_url}
    end
  end

  defp normalize_field(nil), do: :unknown
  defp normalize_field(""), do: :unknown
  defp normalize_field(val) when is_binary(val), do: val
end
