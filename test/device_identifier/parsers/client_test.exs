defmodule DeviceIdentifier.Parsers.ClientTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.{ClientHints, Regex, Result}
  alias DeviceIdentifier.Parsers.Client

  doctest DeviceIdentifier.Parsers.Client

  test "resolves engine version thresholds and engine_version" do
    db = %{
      feed_readers: [],
      mobile_apps: [],
      mediaplayers: [],
      pim: [],
      browsers: [
        %{
          regex: Regex.compile!("Chrome/(\\d+\\.[.\\d]+).+Sparrow"),
          name: "Viasat Browser",
          version: "$1",
          url: nil,
          engine: %{default: "WebKit", versions: [{"28", "Blink"}]}
        }
      ],
      libraries: [],
      browser_engines: [],
      hint_apps: %{},
      hint_browsers: %{}
    }

    {client, fam} =
      Client.parse(
        "Mozilla/5.0 Chrome/90.0.4430.212 Sparrow/1.0 Safari/537.36",
        %ClientHints{},
        db
      )

    assert %Result.Client{
             type: "browser",
             name: "Viasat Browser",
             version: "90.0.4430.212",
             engine: "Blink",
             engine_version: "90.0.4430.212"
           } = client

    assert fam == "Chrome"
  end

  test "applies X-Requested-With hint_apps override" do
    db = %{
      feed_readers: [],
      mobile_apps: [],
      mediaplayers: [],
      pim: [],
      browsers: [],
      libraries: [],
      browser_engines: [],
      hint_apps: %{"org.telegram.messenger" => "Telegram"},
      hint_browsers: %{}
    }

    hints = ClientHints.from_headers([{"X-Requested-With", "org.telegram.messenger"}])
    {client, fam} = Client.parse("Mozilla/5.0", hints, db)
    assert %Result.Client{type: "mobile app", name: "Telegram", version: :unknown} = client
    assert fam == :unknown
  end
end
