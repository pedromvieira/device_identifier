defmodule DeviceIdentifierTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.Result

  doctest DeviceIdentifier

  test "ready?/0, database_version/0, and database_info/0 report loaded database metadata" do
    assert DeviceIdentifier.ready?()
    assert is_binary(DeviceIdentifier.database_version())
    assert %{version: version} = DeviceIdentifier.database_info()
    assert is_binary(version)
  end

  test "parse/1,2 and parse_client/1,2 parse bots, browsers, OS, and devices" do
    bot_ua = "Googlebot/2.1 (+http://www.google.com/bot.html)"
    assert %Result.Bot{name: "Googlebot"} = DeviceIdentifier.parse(bot_ua)
    assert %Result{user_agent: ^bot_ua} = DeviceIdentifier.parse_client(bot_ua)

    chrome_ua =
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"

    assert %Result{
             user_agent: ^chrome_ua,
             os: %Result.OS{name: "Windows", version: "10", platform: "x64"},
             os_family: "Windows",
             client: %Result.Client{type: "browser", name: "Chrome", engine: "Blink"},
             browser_family: "Chrome",
             device: %Result.Device{type: "desktop"}
           } = DeviceIdentifier.parse(chrome_ua)

    assert %Result{user_agent: nil, os: :unknown, client: :unknown, device: :unknown} =
             DeviceIdentifier.parse(nil)
  end

  test "parse/2 applies Client Hints case-insensitively" do
    ua =
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"

    headers = [
      {"SEC-CH-UA", ~s("Chromium";v="124", "Brave";v="124")},
      {"sec-ch-ua-platform", ~s("Windows")},
      {"sec-ch-ua-platform-version", ~s("15.0.0")},
      {"sec-ch-ua-full-version", ~s("124.0.6367.91")}
    ]

    res = DeviceIdentifier.parse(ua, headers)
    assert res.os.name == "Windows"
    assert res.os.version == "11"
    assert res.client.name == "Brave"
    assert res.client.version == "124.0.6367.91"
  end

  test "bot?/1,2 handles structs, nil, empty, and strings" do
    assert DeviceIdentifier.bot?(%Result.Bot{name: "Googlebot"})
    assert DeviceIdentifier.bot?("Googlebot/2.1 (+http://www.google.com/bot.html)")
    assert DeviceIdentifier.bot?("Googlebot/2.1 (+http://www.google.com/bot.html)", [])
    refute DeviceIdentifier.bot?(%Result{})
    refute DeviceIdentifier.bot?(nil)
    refute DeviceIdentifier.bot?("")
    refute DeviceIdentifier.bot?("Mozilla/5.0")
    refute DeviceIdentifier.bot?("Mozilla/5.0", [])
    refute DeviceIdentifier.bot?(nil, [])
    refute DeviceIdentifier.bot?("", [])
  end

  test "desktop?/1,2 handles structs, nil, empty, and strings" do
    assert DeviceIdentifier.desktop?(%Result{device: %Result.Device{type: "desktop"}})
    assert DeviceIdentifier.desktop?("Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/124.0.0.0")
    assert DeviceIdentifier.desktop?("Mozilla/5.0 (X11; Linux x86_64) Chrome/124.0.0.0", [])
    refute DeviceIdentifier.desktop?(%Result{device: %Result.Device{type: "smartphone"}})
    refute DeviceIdentifier.desktop?(%Result.Bot{})
    refute DeviceIdentifier.desktop?(nil)
    refute DeviceIdentifier.desktop?("")
    refute DeviceIdentifier.desktop?(nil, [])
    refute DeviceIdentifier.desktop?("", [])
  end

  test "mobile?/1,2 handles structs, nil, empty, and strings" do
    for type <- [
          "smartphone",
          "tablet",
          "phablet",
          "feature phone",
          "camera",
          "portable media player"
        ] do
      assert DeviceIdentifier.mobile?(%Result{device: %Result.Device{type: type}})
    end

    assert DeviceIdentifier.mobile?("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)")

    assert DeviceIdentifier.mobile?(
             "Mozilla/5.0 (Linux; Android 14; Pixel 8) Mobile Safari/537.36",
             []
           )

    refute DeviceIdentifier.mobile?(%Result{device: %Result.Device{type: "desktop"}})
    refute DeviceIdentifier.mobile?(%Result.Bot{})
    refute DeviceIdentifier.mobile?(nil)
    refute DeviceIdentifier.mobile?("")
    refute DeviceIdentifier.mobile?(nil, [])
    refute DeviceIdentifier.mobile?("", [])
  end

  test "hbbtv?/1 detects HbbTV and SmartTvA versions" do
    ua = "Opera/9.80 (Linux mips; HbbTV/1.2.1 (; Philips; ; ; ; ); CE-HTML/1.0)"
    assert DeviceIdentifier.hbbtv?(ua) == "1.2.1"
    assert DeviceIdentifier.hbbtv?(%Result{user_agent: ua}) == "1.2.1"
    assert DeviceIdentifier.hbbtv?(%Result.Bot{user_agent: ua}) == "1.2.1"

    smart_tv_ua = "Mozilla/5.0 (SmartTvA/3.0.0; Linux)"
    assert DeviceIdentifier.hbbtv?(smart_tv_ua) == "3.0.0"

    refute DeviceIdentifier.hbbtv?(nil)
    refute DeviceIdentifier.hbbtv?("")
    refute DeviceIdentifier.hbbtv?("Mozilla/5.0")
  end
end
