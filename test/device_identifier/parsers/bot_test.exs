defmodule DeviceIdentifier.Parsers.BotTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.Parsers.Bot
  alias DeviceIdentifier.{Regex, Result}

  doctest DeviceIdentifier.Parsers.Bot

  test "maps empty optional fields and missing producer to :unknown" do
    db = %{
      bots: [
        %{
          regex: Regex.compile!("MinimalBot"),
          name: "MinimalBot",
          category: "",
          url: nil,
          producer: %{name: "", url: nil}
        }
      ]
    }

    assert %Result.Bot{
             name: "MinimalBot",
             category: :unknown,
             url: :unknown,
             producer: :unknown
           } = Bot.parse("MinimalBot/1.0", db)
  end

  test "returns :nomatch for nil or empty user agent" do
    assert Bot.parse(nil, %{bots: []}) == :nomatch
    assert Bot.parse("", %{bots: []}) == :nomatch
  end
end
