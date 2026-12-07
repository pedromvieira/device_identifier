defmodule DeviceIdentifier.RegressionTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.Result

  describe "database metadata and readiness" do
    test "reports loaded Matomo database version and sync info" do
      assert DeviceIdentifier.ready?()
      assert is_binary(DeviceIdentifier.database_version())

      info = DeviceIdentifier.database_info()
      assert info.version == DeviceIdentifier.database_version()
      assert is_binary(info.source_url)
    end
  end

  describe "representative User-Agent regressions" do
    test "Windows desktop with Tablet PC 2.0 stays desktop" do
      ua =
        "Mozilla/4.0 (compatible; MSIE 7.0; Windows NT 6.2; Win64; x64; Trident/7.0; .NET4.0C; .NET4.0E; .NET CLR 2.0.50727; .NET CLR 3.0.30729; .NET CLR 3.5.30729; SLCC2; Media Center PC 6.0; Tablet PC 2.0; InfoPath.3; Microsoft Outlook 15.0.4569; ms-office; MSOffice 15)"

      result = DeviceIdentifier.parse(ua)

      assert %Result{} = result
      assert result.os == %Result.OS{name: "Windows", version: "8", platform: "x64"}
      assert result.os_family == "Windows"
      assert result.device == %Result.Device{type: "desktop", brand: :unknown, model: :unknown}

      assert result.client == %Result.Client{
               type: "pim",
               name: "Microsoft Outlook",
               version: "15.0.4569",
               engine: :unknown,
               engine_version: :unknown
             }

      assert DeviceIdentifier.desktop?(ua)
      refute DeviceIdentifier.mobile?(ua)
    end

    test "macOS browser resolves Apple brand and desktop type" do
      ua =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_8_3) AppleWebKit/537.31 (KHTML, like Gecko) Chrome/26.0.1410.65 Safari/537.31"

      result = DeviceIdentifier.parse(ua)

      assert result.device == %Result.Device{type: "desktop", brand: "Apple", model: :unknown}
      assert result.os.name == "Mac"
      assert result.os.version == "10.8.3"
      assert result.os_family == "Mac"
      assert result.client.name == "Chrome"
      assert result.client.version == "26.0.1410.65"
      assert result.browser_family == "Chrome"
    end

    test "Android Chrome WebView smartphone resolves Motorola Moto G" do
      ua =
        "Mozilla/5.0 (Linux; Android 10; moto g 5G Build/QZKS30.Q4-40-81-3-4; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/94.0.4606.61 Mobile Safari/537.36"

      result = DeviceIdentifier.parse(ua)

      assert result.client.name == "Chrome Webview"
      assert result.client.version == "94.0.4606.61"
      assert result.client.engine == "Blink"
      assert result.browser_family == "Chrome"
      assert result.device.brand == "Motorola"
      assert result.device.type == "smartphone"
      assert result.os.name == "Android"
      assert result.os.version == "10"
      assert DeviceIdentifier.mobile?(ua)
    end

    test "Samsung Galaxy smartphone resolves Samsung brand and model" do
      ua =
        "Mozilla/5.0 (Linux; Android 11; SAMSUNG SM-G991B) AppleWebKit/537.36 (KHTML, like Gecko) SamsungBrowser/15.0 Chrome/90.0.4430.210 Mobile Safari/537.36"

      result = DeviceIdentifier.parse(ua)

      assert result.device.brand == "Samsung"
      assert result.device.type == "smartphone"
      assert result.device.model != :unknown
      assert result.client.name == "Samsung Browser"
      assert result.client.version == "15.0"
      assert result.os.name == "Android"
      assert result.os.version == "11"
    end

    test "Microsoft Outlook Windows 7 UA resolves PIM client" do
      ua =
        "Mozilla/4.0 (compatible; MSIE 7.0; Windows NT 6.1; Trident/5.0; SLCC2; .NET CLR 2.0.50727; .NET CLR 3.5.30729; .NET CLR 3.0.30729; .NET4.0C; .NET4.0E; wbx 1.0.0; Microsoft Outlook 15.0.4420; ms-office; MSOffice 15)"

      result = DeviceIdentifier.parse(ua)

      assert result.client == %Result.Client{
               type: "pim",
               name: "Microsoft Outlook",
               version: "15.0.4420",
               engine: :unknown,
               engine_version: :unknown
             }

      assert result.os == %Result.OS{name: "Windows", version: "7", platform: :unknown}
      assert result.device.type == "desktop"
    end

    test "WhatsApp client resolves app and Mac desktop metadata cleanly" do
      result = DeviceIdentifier.parse("WhatsApp/2.2126.14 N")

      assert result.client == %Result.Client{
               type: "mobile app",
               name: "WhatsApp",
               version: "2.2126.14",
               engine: :unknown,
               engine_version: :unknown
             }

      assert result.os == %Result.OS{name: "Mac", version: :unknown, platform: :unknown}
      assert result.os_family == "Mac"
      assert result.device == %Result.Device{type: "desktop", brand: "Apple", model: :unknown}
      assert result.browser_family == :unknown
    end

    test "Googlebot returns Bot struct and bot?/1 returns true" do
      ua = "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)"

      assert DeviceIdentifier.bot?(ua)
      assert %Result.Bot{name: "Googlebot"} = DeviceIdentifier.parse(ua)
    end
  end
end
