defmodule DeviceIdentifier.CompareTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.Compare

  doctest DeviceIdentifier.Compare

  @moduletag :tmp_dir

  test "decode_example/1 decodes uainspector_examples.json format and ignores cpe" do
    raw = %{
      "user_agent" =>
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/92.0.4515.115 Safari/537.36",
      "data" =>
        JSON.encode!(%{
          "os" => %{"name" => "Windows", "version" => "10", "platform" => "x64"},
          "cpe" => %{"os" => %{"cpe" => "cpe:2.3:o:microsoft:windows_10"}},
          "client" => %{
            "name" => "Chrome",
            "type" => "browser",
            "engine" => "Blink",
            "version" => "92.0.4515.115",
            "engine_version" => "unknown"
          },
          "device" => %{"type" => "desktop", "brand" => "unknown", "model" => "unknown"},
          "os_family" => "Windows",
          "browser_family" => "Chrome"
        })
    }

    assert {:ok, decoded} = Compare.decode_example(raw)
    refute Map.has_key?(decoded.expected, "cpe")
    assert decoded.expected["os"]["name"] == "Windows"
    assert decoded.expected["os_family"] == "Windows"
  end

  test "compare_entry/2 classifies exact_match, resolution_upgrade, resolution_drop, and value_mismatch" do
    chrome_ua =
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/92.0.4515.115 Safari/537.36"

    exact_raw = %{
      "ua" => chrome_ua,
      "expected" => %{
        "os" => %{"name" => "Windows", "version" => "10", "platform" => "x64"},
        "client" => %{
          "type" => "browser",
          "name" => "Chrome",
          "version" => "92.0.4515.115",
          "engine" => "Blink",
          "engine_version" => "92.0.4515.115"
        },
        "device" => %{"type" => "desktop", "brand" => "unknown", "model" => "unknown"},
        "os_family" => "Windows",
        "browser_family" => "Chrome"
      }
    }

    assert %{bucket: :exact_match, diffs: []} = Compare.compare_entry(exact_raw)

    upgrade_raw = put_in(exact_raw, ["expected", "client", "engine_version"], "unknown")
    assert %{bucket: :resolution_upgrade} = Compare.compare_entry(upgrade_raw)

    mismatch_raw = put_in(exact_raw, ["expected", "os", "version"], "7")
    assert %{bucket: :value_mismatch} = Compare.compare_entry(mismatch_raw)

    drop_raw = put_in(exact_raw, ["expected", "device", "brand"], "LegacyBrand")
    assert %{bucket: :resolution_drop} = Compare.compare_entry(drop_raw)
  end

  test "compare_file/2, write_report/2, and format_summary/1 work on JSON arrays and JSONL", %{
    tmp_dir: tmp_dir
  } do
    json_path = Path.join(tmp_dir, "sample.json")
    report_path = Path.join(tmp_dir, "report.json")

    entries = [
      %{
        "user_agent" => "",
        "data" =>
          JSON.encode!(%{
            "os" => "unknown",
            "client" => "unknown",
            "device" => "unknown",
            "os_family" => "unknown",
            "browser_family" => "unknown"
          })
      }
    ]

    File.write!(json_path, JSON.encode!(entries))

    assert {:ok, report} = Compare.compare_file(json_path)
    assert report.total == 1
    assert report.buckets.exact_match == 1
    assert :ok = Compare.write_report(report, report_path)
    assert File.regular?(report_path)
    assert Compare.format_summary(report) =~ "exact_match:"
  end

  test "include_cpe: true compares DeviceIdentifier.CPE output against legacy cpe fields", %{
    tmp_dir: tmp_dir
  } do
    json_path = Path.join(tmp_dir, "cpe_sample.json")

    entries = [
      %{
        "user_agent" =>
          "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 Chrome/124.0.0.0 Safari/537.36",
        "data" =>
          JSON.encode!(%{
            "os" => %{"name" => "Mac", "version" => "10.15.7", "platform" => "unknown"},
            "client" => %{
              "type" => "browser",
              "name" => "Chrome",
              "version" => "124.0.0.0",
              "engine" => "Blink",
              "engine_version" => "124.0.0.0"
            },
            "device" => %{"type" => "desktop", "brand" => "Apple", "model" => "unknown"},
            "cpe" => %{
              "os" => %{"vendor" => "apple", "product" => "mac_os_x"},
              "client" => %{"vendor" => "google", "product" => "chrome"}
            }
          })
      },
      %{
        "user_agent" =>
          "Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/124.0.0.0 Safari/537.36",
        "data" =>
          JSON.encode!(%{
            "os" => %{"name" => "Windows", "version" => "unknown", "platform" => "x64"},
            "client" => %{
              "type" => "browser",
              "name" => "Chrome",
              "version" => "124.0.0.0",
              "engine" => "Blink",
              "engine_version" => "124.0.0.0"
            },
            "device" => %{"type" => "desktop", "brand" => "unknown", "model" => "unknown"},
            "cpe" => %{
              "os" => %{"vendor" => "microsoft", "product" => "windows_"},
              "client" => %{"vendor" => "google", "product" => "chrome"}
            }
          })
      }
    ]

    File.write!(json_path, JSON.encode!(entries))

    assert {:ok, report} = Compare.compare_file(json_path, include_cpe: true)
    assert report.cpe.buckets.exact_match == 1
    assert report.cpe.buckets.value_mismatch == 1

    summary = Compare.format_summary(report)
    assert summary =~ "CPE 2.3 Comparison Summary:"
    assert summary =~ "microsoft:windows_"
  end
end
