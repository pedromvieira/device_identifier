defmodule DeviceIdentifier.CPETest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.{CPE, Result}
  alias DeviceIdentifier.CPE.Entry

  doctest DeviceIdentifier.CPE

  describe "from_result/2 for bots and unknown inputs" do
    test "returns %{os: :unknown, client: :unknown} for bots, :unknown, and nil" do
      bot = %Result.Bot{name: "Googlebot", category: "Search bot", url: "https://example.com"}

      assert CPE.from_result(bot) == %{os: :unknown, client: :unknown}
      assert CPE.from_result(:unknown) == %{os: :unknown, client: :unknown}
      assert CPE.from_result(nil) == %{os: :unknown, client: :unknown}
    end

    test "returns :unknown for unmapped obscure OSes and clients without fabricating CPEs" do
      res = %Result{
        os: %Result.OS{name: "SomeObscureHomeBrewOS", version: "1.2", platform: :unknown},
        client: %Result.Client{type: "browser", name: "UnknownCustomUA", version: "9.9"}
      }

      assert CPE.from_result(res) == %{os: :unknown, client: :unknown}
    end
  end

  describe "Mac and Apple OS rules" do
    test "maps Mac < 11 to apple:mac_os_x and >= 11 or :unknown to apple:macos" do
      mac_10 = %Result{
        os: %Result.OS{name: "Mac", version: "10.15.7", platform: "x64"},
        os_family: "Mac"
      }

      assert %{os: %Entry{} = entry_10} = CPE.from_result(mac_10)
      assert entry_10.vendor == "apple"
      assert entry_10.product == "mac_os_x"
      assert entry_10.version == "10.15.7"
      assert entry_10.target_hw == "x64"
      assert entry_10.cpe == "cpe:2.3:o:apple:mac_os_x:10.15.7:*:*:*:*:*:x64:*"

      mac_14 = %Result{
        os: %Result.OS{name: "Mac", version: "14.4.1", platform: "ARM"},
        os_family: "Mac"
      }

      assert %{os: %Entry{product: "macos", target_hw: "arm"} = entry_14} =
               CPE.from_result(mac_14)

      assert entry_14.cpe == "cpe:2.3:o:apple:macos:14.4.1:*:*:*:*:*:arm:*"

      mac_unknown = %Result{
        os: %Result.OS{name: "Mac", version: :unknown, platform: :unknown},
        os_family: "Mac"
      }

      assert %{os: %Entry{product: "macos", version: :unknown} = entry_unk} =
               CPE.from_result(mac_unknown)

      assert entry_unk.cpe == "cpe:2.3:o:apple:macos:*:*:*:*:*:*:*:*"
    end

    test "maps iOS, iPadOS, tvOS, and watchOS accurately" do
      for {os_name, expected_product} <- [
            {"iOS", "iphone_os"},
            {"iPadOS", "ipados"},
            {"tvOS", "tvos"},
            {"watchOS", "watchos"}
          ] do
        res = %Result{os: %Result.OS{name: os_name, version: "17.4", platform: "ARM"}}
        %{os: entry} = CPE.from_result(res)
        assert entry.vendor == "apple"
        assert entry.product == expected_product
        assert entry.cpe == "cpe:2.3:o:apple:#{expected_product}:17.4:*:*:*:*:*:arm:*"
      end
    end
  end

  describe "Windows rules" do
    test "maps known Windows versions cleanly with version: :unknown and never emits trailing underscore" do
      for {ver, expected_product} <- [
            {"11", "windows_11"},
            {"10", "windows_10"},
            {"10.0", "windows_10"},
            {"8.1", "windows_8.1"},
            {"8", "windows_8"},
            {"7", "windows_7"},
            {"Vista", "windows_vista"},
            {"XP", "windows_xp"},
            {"Server 2003", "windows_server_2003"}
          ] do
        res = %Result{os: %Result.OS{name: "Windows", version: ver, platform: "x64"}}
        %{os: entry} = CPE.from_result(res)
        assert entry.vendor == "microsoft"
        assert entry.product == expected_product
        assert entry.version == :unknown
        assert entry.cpe == "cpe:2.3:o:microsoft:#{expected_product}:*:*:*:*:*:*:x64:*"
      end

      res_unk = %Result{os: %Result.OS{name: "Windows", version: :unknown, platform: :unknown}}
      %{os: unk_entry} = CPE.from_result(res_unk)
      assert unk_entry.product == "windows"
      refute String.ends_with?(unk_entry.product, "_")
      assert unk_entry.cpe == "cpe:2.3:o:microsoft:windows:*:*:*:*:*:*:*:*"
    end

    test "maps Windows Phone and Windows RT accurately" do
      wp = %Result{os: %Result.OS{name: "Windows Phone", version: "8.1", platform: "ARM"}}

      assert %{os: %{vendor: "microsoft", product: "windows_phone", version: "8.1"}} =
               CPE.from_result(wp)

      wrt = %Result{os: %Result.OS{name: "Windows RT", version: "8.1", platform: "ARM"}}

      assert %{os: %{vendor: "microsoft", product: "windows_rt", version: "8.1"}} =
               CPE.from_result(wrt)
    end
  end

  describe "client rules, target_sw, target_hw, and WFN escaping" do
    test "distinguishes Microsoft Edge EdgeHTML vs Edge Chromium" do
      edge_legacy = %Result{
        os: %Result.OS{name: "Windows", version: "10", platform: "x64"},
        client: %Result.Client{
          type: "browser",
          name: "Microsoft Edge",
          version: "18.18363",
          engine: "Edge"
        }
      }

      assert %{client: %Entry{vendor: "microsoft", product: "edge"} = c1} =
               CPE.from_result(edge_legacy)

      assert c1.cpe == "cpe:2.3:a:microsoft:edge:18.18363:*:*:*:*:windows:x64:*"

      edge_blink = %Result{
        os: %Result.OS{name: "Windows", version: "11", platform: "x64"},
        client: %Result.Client{
          type: "browser",
          name: "Microsoft Edge",
          version: "124.0.2478.80",
          engine: "Blink"
        }
      }

      assert %{client: %Entry{vendor: "microsoft", product: "edge_chromium"} = c2} =
               CPE.from_result(edge_blink)

      assert c2.cpe == "cpe:2.3:a:microsoft:edge_chromium:124.0.2478.80:*:*:*:*:windows:x64:*"

      edge_v79_no_engine = %Result{
        client: %Result.Client{type: "browser", name: "Microsoft Edge", version: "79.0.309"}
      }

      assert %{client: %Entry{product: "edge_chromium"}} = CPE.from_result(edge_v79_no_engine)
    end

    test "maps Firebird browser to mozilla:firebird (never firebirdsql)" do
      res = %Result{
        os: %Result.OS{name: "GNU/Linux", platform: "x86"},
        os_family: "GNU/Linux",
        client: %Result.Client{type: "browser", name: "Firebird", version: "0.7"}
      }

      assert %{
               client: %Entry{
                 vendor: "mozilla",
                 product: "firebird",
                 target_sw: "linux",
                 target_hw: "x86"
               }
             } =
               CPE.from_result(res)
    end

    test "normalizes Chrome variants to google:chrome with right target_sw" do
      chrome_mobile = %Result{
        os: %Result.OS{name: "Android", version: "14"},
        os_family: "Android",
        client: %Result.Client{type: "browser", name: "Chrome Mobile", version: "124.0.0.0"}
      }

      assert %{client: %Entry{vendor: "google", product: "chrome", target_sw: "android"}} =
               CPE.from_result(chrome_mobile)

      chrome_ios = %Result{
        os: :unknown,
        client: %Result.Client{type: "browser", name: "Chrome Mobile iOS", version: "124.0.0.0"}
      }

      assert %{client: %Entry{vendor: "google", product: "chrome", target_sw: "iphone_os"}} =
               CPE.from_result(chrome_ios)

      chrome_wv = %Result{
        os: :unknown,
        client: %Result.Client{type: "browser", name: "Chrome Webview", version: "120.0.6099.43"}
      }

      assert %{client: %Entry{vendor: "google", product: "chrome", target_sw: "android"}} =
               CPE.from_result(chrome_wv)
    end

    test "escapes WFN special characters and supports compact format" do
      res = %Result{
        os: %Result.OS{name: "Ubuntu", version: "22.04 LTS", platform: "x64"},
        os_family: "GNU/Linux",
        client: %Result.Client{type: "library", name: "curl", version: "8.5.0+dev"}
      }

      %{os: os_wfn, client: cl_wfn} = CPE.from_result(res)
      assert os_wfn.cpe == "cpe:2.3:o:canonical:ubuntu_linux:22.04_LTS:*:*:*:*:*:x64:*"
      assert cl_wfn.cpe == "cpe:2.3:a:haxx:curl:8.5.0\\+dev:*:*:*:*:linux:x64:*"

      %{os: os_compact, client: cl_compact} = CPE.from_result(res, format: :compact)
      assert os_compact.cpe == "cpe:2.3:o:canonical:ubuntu_linux:22.04_LTS"
      assert cl_compact.cpe == "cpe:2.3:a:haxx:curl:8.5.0\\+dev"
    end
  end
end
