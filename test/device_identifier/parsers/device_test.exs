defmodule DeviceIdentifier.Parsers.DeviceTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.{ClientHints, Regex, Result}
  alias DeviceIdentifier.Parsers.Device

  doctest DeviceIdentifier.Parsers.Device

  test "supports model-level brand and device overrides and cleans model names" do
    db = %{
      devices: %{
        televisions: [],
        shell_tv: [],
        notebooks: [],
        consoles: [],
        car_browsers: [],
        cameras: [],
        portable_media_player: [],
        mobiles: [
          %{
            brand: "Sony",
            regex: Regex.compile!("Sony|LT15i"),
            device: "smartphone",
            model: nil,
            models: [
              %{
                regex: Regex.compile!("LT15i"),
                model: "Xperia_arc TD",
                device: "smartphone",
                brand: "Sony Ericsson"
              }
            ]
          }
        ]
      },
      vendor_fragments: []
    }

    dev =
      Device.parse(
        "Mozilla/5.0 (Linux; Android 2.3; LT15i Build/4.0)",
        %ClientHints{},
        :unknown,
        :unknown,
        db
      )

    assert %Result.Device{type: "smartphone", brand: "Sony Ericsson", model: "Xperia arc"} = dev
  end

  test "falls back to vendor_fragments and desktop heuristics" do
    db = %{
      devices: %{
        televisions: [],
        shell_tv: [],
        notebooks: [],
        consoles: [],
        car_browsers: [],
        cameras: [],
        portable_media_player: [],
        mobiles: []
      },
      vendor_fragments: [
        {"Dell", [Regex.compile!("MDDR(JS)?[^a-z0-9]+")]}
      ]
    }

    os = %Result.OS{name: "Windows", version: "7", platform: "x64"}

    dev =
      Device.parse(
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 6.1; MDDRJS)",
        %ClientHints{},
        os,
        :unknown,
        db
      )

    assert %Result.Device{type: "desktop", brand: "Dell", model: :unknown} = dev
  end
end
