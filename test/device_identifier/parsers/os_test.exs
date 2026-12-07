defmodule DeviceIdentifier.Parsers.OSTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.{ClientHints, Regex, Result}
  alias DeviceIdentifier.Parsers.OS

  doctest DeviceIdentifier.Parsers.OS

  test "resolves nested versions rules and CPU platforms" do
    db = %{
      oss: [
        %{
          regex: Regex.compile!("Smartisan[_ ]|(SM70[15])"),
          name: "Smartisan OS",
          version: "",
          versions: [
            %{regex: Regex.compile!("SM70[15]"), version: "1.5"}
          ]
        }
      ]
    }

    {os, fam} = OS.parse("Mozilla/5.0 (Linux; Android 4.4; SM705; aarch64)", %ClientHints{}, db)
    assert %Result.OS{name: "Smartisan OS", version: "1.5", platform: "ARM"} = os
    assert fam == "Android"
  end

  test "applies Windows Client Hints platform_version mapping to Windows 11" do
    hints =
      ClientHints.from_headers([
        {"Sec-CH-UA-Platform", ~s("Windows")},
        {"Sec-CH-UA-Platform-Version", ~s("14.0.0")},
        {"Sec-CH-UA-Arch", ~s("x86")},
        {"Sec-CH-UA-Bitness", ~s("64")}
      ])

    {os, fam} = OS.parse("", hints, %{oss: []})
    assert %Result.OS{name: "Windows", version: "11", platform: "x64"} = os
    assert fam == "Windows"
  end
end
