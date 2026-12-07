defmodule DeviceIdentifier.ClientHintsTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.ClientHints

  doctest DeviceIdentifier.ClientHints

  test "from_headers/1 normalizes mixed-case, underscore, and http-prefixed headers" do
    headers = [
      {"HTTP_SEC_CH_UA", ~s(" Not A;Brand";v="99", "Chromium";v="124")},
      {"HTTP-SEC-CH-UA-MOBILE", "?0"},
      {"Sec_CH_UA_Platform", ~s("Windows")},
      {"sec-ch-ua-platform-version", ~s("15.0.0")},
      {"sec-ch-ua-arch", ~s("x86")},
      {"sec-ch-ua-bitness", ~s("64")},
      {"sec-ch-ua-full-version", ~s("124.0.6367.91")},
      {"sec-ch-ua-form-factors", ~s("Desktop", "Tablet")},
      {"X-Requested-With", "org.telegram.messenger"}
    ]

    hints = ClientHints.from_headers(headers)
    assert hints.mobile == false
    assert hints.platform == "Windows"
    assert hints.platform_version == "15.0.0"
    assert hints.architecture == "x86"
    assert hints.bitness == "64"
    assert hints.full_version == "124.0.6367.91"
    assert hints.form_factors == ["Desktop", "Tablet"]
    assert hints.app == "org.telegram.messenger"
    assert hints.brand_list == [{" Not A;Brand", "99"}, {"Chromium", "124"}]
  end

  test "from_headers/1 accepts maps, nil, and existing ClientHints structs" do
    struct = %ClientHints{mobile: true, model: "Pixel 8"}
    assert ClientHints.from_headers(struct) == struct
    assert ClientHints.from_headers(nil) == %ClientHints{}
    assert ClientHints.from_headers(%{"sec-ch-ua-model" => ~s("SM-S928B")}).model == "SM-S928B"
  end
end
