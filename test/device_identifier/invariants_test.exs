defmodule DeviceIdentifier.InvariantsTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.{CPE, Result}
  alias DeviceIdentifier.CPE.Entry

  @adversarial_uas [
    nil,
    "",
    "   \t\r\n  ",
    "a",
    "Mozilla/5.0",
    String.duplicate("Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 ", 60),
    String.duplicate("(((?:foo|bar)*)+)", 20),
    "Mozilla/5.0 \0 Chrome/124.0.0.0 \x01\x02\x1F Safari/537.36",
    "👾📱💻 Windows NT 10.0; Win64; x64 العربية 日本語 Chrome/120.0.0.0",
    <<0xFF, 0xFE, 0x80, 0xC0, 0xAF>>,
    <<"Mozilla/5.0 (Windows NT 10.0) ", 0xFF, 0xFE, " Chrome/124.0.0.0">>,
    "Dalvik/2.1.0 (Linux; U; Android )",
    "HbbTV/1.2.1 (; ; ; ; ; )",
    "Googlebot/2.1 (+http://www.google.com/bot.html)"
  ]

  @adversarial_headers [
    nil,
    [],
    %{},
    [{"Sec-CH-UA", "\"Unclosed;v=\"1"}],
    [{"Sec-CH-UA-Platform", "\"\""}, {"Sec-CH-UA-Platform-Version", "\"not.a.ver\""}],
    [{"Sec-CH-UA-Mobile", "?1"}, {"Sec-CH-UA-Model", String.duplicate("X", 500)}],
    [{"sec_ch_ua_arch", <<0xFF, "arm64">>}, {"sec-ch-ua-bitness", "128"}],
    [{"http-x-requested-with", "unknown.app.example"}],
    [{"Sec-CH-UA-Form-Factors", "\"Tablet\", \"Desktop\", \"Watch\""}],
    [
      {"brands", [%{"brand" => "Google Chrome", "version" => "124"}, %{"bad" => 123}]},
      {"platform", "Android"},
      {"platformVersion", "14.0.0"},
      {"mobile", true},
      {"formFactors", ["Mobile", 42]}
    ],
    %{
      :sec_ch_ua => ~s("Chromium";v="125", "Microsoft Edge";v="125"),
      "HTTP_SEC_CH_UA_PLATFORM" => "Windows",
      "Sec-CH-UA-Platform-Version" => "15.0.0",
      "invalid_numeric" => 12_345,
      123 => "ignored_key"
    }
  ]

  @tokens [
    "Mozilla/5.0",
    "(Windows NT 10.0; Win64; x64)",
    "(Linux; Android 14; Pixel 8)",
    "(iPhone; CPU iPhone OS 17_4 like Mac OS X)",
    "(X11; Linux x86_64)",
    "AppleWebKit/537.36",
    "(KHTML, like Gecko)",
    "Chrome/124.0.0.0",
    "Firefox/125.0",
    "Safari/605.1.15",
    "Mobile",
    "Edg/124.0.0.0",
    "OPR/109.0.0.0",
    "Googlebot/2.1",
    "HbbTV/1.5.1",
    "wv",
    "Touch",
    "ARM",
    "x64",
    ";",
    "/",
    "((invalid))",
    <<0xFF, 0x00>>
  ]

  test "adversarial and seeded fuzz inputs preserve crash-freedom, :unknown sentinels, and predicate consistency" do
    :rand.seed(:exsss, {1, 2, 3})

    fuzz_uas =
      for _ <- 1..40 do
        count = :rand.uniform(6)

        1..count
        |> Enum.map_join(Enum.random([" ", "; ", "/", ""]), fn _ -> Enum.random(@tokens) end)
      end

    all_uas = @adversarial_uas ++ fuzz_uas

    for {ua, idx} <- Enum.with_index(all_uas) do
      headers = Enum.at(@adversarial_headers, rem(idx, length(@adversarial_headers)))
      assert_invariants(ua, headers)
    end
  end

  defp assert_invariants(ua, headers) do
    parsed = DeviceIdentifier.parse(ua, headers)
    client_res = DeviceIdentifier.parse_client(ua, headers)

    assert match?(%Result{}, parsed) or match?(%Result.Bot{}, parsed)
    assert %Result{} = client_res

    assert_no_nil_or_empty_sentinels(parsed, ua)
    assert_no_nil_or_empty_sentinels(client_res, ua)

    is_bot = match?(%Result.Bot{}, parsed)
    assert DeviceIdentifier.bot?(parsed) == is_bot
    assert DeviceIdentifier.bot?(ua, headers) == is_bot

    is_desktop = DeviceIdentifier.desktop?(parsed)
    is_mobile = DeviceIdentifier.mobile?(parsed)

    assert is_boolean(is_desktop)
    assert is_boolean(is_mobile)
    assert DeviceIdentifier.desktop?(ua, headers) == is_desktop
    assert DeviceIdentifier.mobile?(ua, headers) == is_mobile

    if is_bot do
      refute is_desktop
      refute is_mobile
    end

    refute is_desktop and is_mobile

    hbbtv = DeviceIdentifier.hbbtv?(ua)
    assert hbbtv == false or (is_binary(hbbtv) and hbbtv != "")
    assert DeviceIdentifier.hbbtv?(parsed) == hbbtv

    assert_cpe_invariants(parsed)
    assert_cpe_invariants(client_res)
  end

  defp assert_cpe_invariants(result) do
    cpes = CPE.from_result(result)
    assert Enum.sort(Map.keys(cpes)) == [:client, :os]

    for key <- [:os, :client] do
      case Map.fetch!(cpes, key) do
        :unknown ->
          :ok

        %Entry{} = entry ->
          assert String.starts_with?(entry.cpe, "cpe:2.3:")
          assert length(String.split(entry.cpe, ~r/(?<!\\):/)) == 13
          assert entry.part in [:o, :a, :h]
          assert entry.vendor != ""
          assert entry.product != ""
          assert valid_sentinel?(entry.version)
          assert valid_sentinel?(entry.target_sw)
          assert valid_sentinel?(entry.target_hw)
      end
    end
  end

  defp assert_no_nil_or_empty_sentinels(%Result.Bot{} = bot, raw_ua) do
    assert bot.user_agent == raw_ua

    for field <- [:name, :category, :url] do
      val = Map.fetch!(bot, field)

      assert valid_sentinel?(val),
             "Expected :unknown or non-empty string for bot.#{field}, got: #{inspect(val)}"
    end

    case bot.producer do
      :unknown ->
        :ok

      %Result.BotProducer{} = prod ->
        for field <- [:name, :url] do
          val = Map.fetch!(prod, field)
          assert valid_sentinel?(val), "Expected valid producer.#{field}, got: #{inspect(val)}"
        end
    end
  end

  defp assert_no_nil_or_empty_sentinels(%Result{} = res, raw_ua) do
    assert res.user_agent == raw_ua
    assert valid_sentinel?(res.os_family)
    assert valid_sentinel?(res.browser_family)

    assert_section_sentinels(res.os, [:name, :version, :platform])
    assert_section_sentinels(res.client, [:type, :name, :version, :engine, :engine_version])
    assert_section_sentinels(res.device, [:type, :brand, :model])
  end

  defp assert_section_sentinels(:unknown, _fields), do: :ok

  defp assert_section_sentinels(section, fields) do
    for field <- fields do
      assert valid_sentinel?(Map.fetch!(section, field))
    end
  end

  defp valid_sentinel?(:unknown), do: true
  defp valid_sentinel?(val) when is_binary(val) and val != "", do: true
  defp valid_sentinel?(_other), do: false
end
