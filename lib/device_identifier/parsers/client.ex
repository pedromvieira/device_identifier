defmodule DeviceIdentifier.Parsers.Client do
  @moduledoc """
  Pure, stateless client parser detecting browsers, mobile apps, feed readers,
  libraries, media players, PIM clients, rendering engines, and browser families.
  """

  alias DeviceIdentifier.{ClientHints, Compiler, Regex, Result, RuleIndex}

  @browser_families %{
    "Seznam Browser" => "Chrome",
    "PolyBrowser" => "Firefox",
    "Roku Browser" => "Chrome",
    "DuckDuckGo Privacy Browser" => "Chrome",
    "Secure Private Browser" => "Chrome",
    "IE Mobile" => "Internet Explorer",
    "HasBrowser" => "Chrome",
    "HeyTapBrowser" => "Chrome",
    "HONOR Browser" => "Baidu",
    "Puffin Web Browser" => "Chrome",
    "2345 Browser" => "Chrome",
    "hola! Browser" => "Chrome",
    "Dot Browser" => "Chrome",
    "Delta Browser" => "Chrome",
    "Centaury" => "Firefox",
    "PrivacyWall" => "Firefox",
    "Konqueror" => "Konqueror",
    "Slimjet" => "Chrome",
    "Liri Browser" => "Chrome",
    "Puffin Cloud Browser" => "Chrome",
    "Glass Browser" => "Chrome",
    "Harman Browser" => "Chrome",
    "Internet Explorer" => "Internet Explorer",
    "Singlebox" => "Chrome",
    "Webian Shell" => "Firefox",
    "Browzar" => "Internet Explorer",
    "OceanHero" => "Chrome",
    "AOL Shield" => "Firefox",
    "Beaker Browser" => "Chrome",
    "Mypal" => "Firefox",
    "Android Browser" => "Android Browser",
    "Soul Browser" => "Chrome",
    "NetFront" => "NetFront",
    "SecureX" => "Chrome",
    "Sizzy" => "Chrome",
    "Stampy Browser" => "Chrome",
    "Brave" => "Chrome",
    "Waterfox" => "Firefox",
    "Acoo Browser" => "Internet Explorer",
    "SFive" => "Chrome",
    "Chedot" => "Chrome",
    "Iceweasel" => "Firefox",
    "Vertex Surf" => "Chrome",
    "Opera Touch" => "Opera",
    "Sushi Browser" => "Chrome",
    "Minimo" => "Firefox",
    "Sailfish Browser" => "Sailfish Browser",
    "Crazy Browser" => "Internet Explorer",
    "RockMelt" => "Chrome",
    "HotBrowser" => "Chrome",
    "Colibri" => "Chrome",
    "ChatGPT Atlas" => "Chrome",
    "Opera GX" => "Opera",
    "OpenFin" => "Chrome",
    "Fennec" => "Firefox",
    "Phoenix Browser" => "Chrome",
    "Chrome Webview" => "Chrome",
    "Ecosia" => "Chrome",
    "iBrowser" => "Chrome",
    "Pi Browser" => "Chrome",
    "Safe Exam Browser" => "Firefox",
    "Amiga Voyager" => "Amiga",
    "115 Browser" => "Chrome",
    "ChromePlus" => "Chrome",
    "Dezor" => "Chrome",
    "Perk" => "Chrome",
    "Arctic Fox" => "Firefox",
    "Nokia OSS Browser" => "Nokia Browser",
    "Seewo Browser" => "Chrome",
    "Odin" => "Chrome",
    "Tenta Browser" => "Chrome",
    "Qazweb" => "Firefox",
    "Zvu" => "Firefox",
    "Borealis Navigator" => "Firefox",
    "Doubao" => "Chrome",
    "Microsoft Edge" => "Internet Explorer",
    "TenFourFox" => "Firefox",
    "Tao Browser" => "Chrome",
    "LieBaoFast" => "Chrome",
    "Surf Browser" => "Chrome",
    "Meizu Browser" => "Chrome",
    "Swiftweasel" => "Firefox",
    "Cornowser" => "Chrome",
    "Quick Search TV" => "Chrome",
    "Iridium" => "Chrome",
    "Swiftfox" => "Firefox",
    "Arvin" => "Chrome",
    "Lulumi" => "Chrome",
    "Safari Technology Preview" => "Safari",
    "Mobile Safari" => "Safari",
    "CoolBrowser" => "Chrome",
    "Baidu Browser" => "Baidu",
    "Firefox Rocket" => "Firefox",
    "Japan Browser" => "Chrome",
    "VMware AirWatch" => "Chrome",
    "Wukong Browser" => "Chrome",
    "JioSphere" => "Chrome",
    "T-Browser" => "Chrome",
    "Light" => "Firefox",
    "Peeps dBrowser" => "Chrome",
    "Floorp" => "Firefox",
    "AOL Desktop" => "Chrome",
    "Opera Mini iOS" => "Opera",
    "Vonkeror" => "Firefox",
    "Venus Browser" => "Chrome",
    "Avast Secure Browser" => "Chrome",
    "deg-degan" => "Chrome",
    "QuarkPC" => "Chrome",
    "Web Explorer" => "Chrome",
    "SalamWeb" => "Chrome",
    "Tesla Browser" => "Chrome",
    "Huawei Browser" => "Chrome",
    "Decentr" => "Chrome",
    "Wolvic" => "Firefox",
    "GinxDroid Browser" => "Chrome",
    "Mobile Silk" => "Chrome",
    "Hi Browser" => "Chrome",
    "Proxy Browser" => "Chrome",
    "Phoenix" => "Firefox",
    "mCent" => "Chrome",
    "GreenBrowser" => "Internet Explorer",
    "Beamrise" => "Chrome",
    "QtWebEngine" => "Chrome",
    "NetSurf" => "NetSurf",
    "Skye" => "Chrome",
    "Opera Mini" => "Opera",
    "ChanjetCloud" => "Chrome",
    "AVG Secure Browser" => "Chrome",
    "Lolifox" => "Firefox",
    "Pocket Internet Explorer" => "Internet Explorer",
    "Mobicip" => "Firefox",
    "Naenara Browser" => "Firefox",
    "Monument Browser" => "Chrome",
    "Craving Explorer" => "Chrome",
    "IceCat" => "Firefox",
    "MxNitro" => "Chrome",
    "T+Browser" => "Chrome",
    "TV Bro" => "Chrome",
    "Odd Browser" => "Chrome",
    "AdBlock Browser" => "Chrome",
    "NFS Browser" => "Chrome",
    "BlackHawk" => "Firefox",
    "Firefox Mobile iOS" => "Firefox",
    "Tungsten" => "Chrome",
    "CoolNovo" => "Chrome",
    "Super Fast Browser" => "Chrome",
    "Iron Mobile" => "Chrome",
    "MicroB" => "Firefox",
    "Raspbian Chromium" => "Chrome",
    "UBrowser" => "Chrome",
    "APN Browser" => "Chrome",
    "Nox Browser" => "Chrome",
    "Safari" => "Safari",
    "Epic" => "Firefox",
    "Atom" => "Chrome",
    "PICO Browser" => "Chrome",
    "Elements Browser" => "Chrome",
    "Legan Browser" => "Chrome",
    "Samsung Browser" => "Chrome",
    "Basilisk" => "Firefox",
    "Bonsai" => "Chrome",
    "Seraphic Sraf" => "Chrome",
    "Steam In-Game Overlay" => "Chrome",
    "Orca" => "Firefox",
    "Firefox Mobile" => "Firefox",
    "Baidu Spark" => "Baidu",
    "EUI Browser" => "Chrome",
    "Amiga Aweb" => "Amiga",
    "Firefox" => "Firefox",
    "Chrome" => "Chrome",
    "Iron" => "Chrome",
    "AOL Shield Pro" => "Chrome",
    "Whale TV Browser" => "Chrome",
    "Stargon" => "Chrome",
    "Impervious Browser" => "Firefox",
    "Flast" => "Chrome",
    "Xvast" => "Chrome",
    "FireSend Browser" => "Chrome",
    "Sogou Mobile Browser" => "Safari",
    "SberBrowser" => "Chrome",
    "Flash Browser" => "Chrome",
    "Maelstrom" => "Chrome",
    "Opera" => "Opera",
    "Comodo Dragon" => "Chrome",
    "Hawk Turbo Browser" => "Chrome",
    "Mandarin" => "Chrome",
    "Headless Chrome" => "Chrome",
    "Whale Browser" => "Chrome",
    "Puffin Secure Browser" => "Chrome",
    "Opera Devices" => "Opera",
    "Amigo" => "Chrome",
    "18+ Privacy Browser" => "Chrome",
    "Dorado" => "Nokia Browser",
    "ToGate" => "Chrome",
    "Vivaldi" => "Chrome",
    "Huawei Browser Mobile" => "Chrome",
    "Kitt" => "Chrome",
    "Lagatos Browser" => "Chrome",
    "Wyzo" => "Firefox",
    "Nokia Browser" => "Nokia Browser",
    "SlimBoat" => "Chrome",
    "t-online.de Browser" => "Firefox",
    "Oculus Browser" => "Chrome",
    "Classilla" => "Firefox",
    "VD Browser" => "Chrome",
    "East Browser" => "Chrome",
    "Lovense Browser" => "Chrome",
    "Lilo" => "Chrome",
    "Chrome Mobile iOS" => "Chrome",
    "Nintendo Browser" => "NetFront",
    "PSI Secure Browser" => "Chrome",
    "Deledao" => "Chrome",
    "LT Browser" => "Chrome",
    "Coc Coc" => "Chrome",
    "U Browser" => "Chrome",
    "Bloket" => "Chrome",
    "Lexi Browser" => "Chrome",
    "Vast Browser" => "Chrome",
    "CCleaner" => "Chrome",
    "Qiyu" => "Chrome",
    "7Star" => "Chrome",
    "Chromium" => "Chrome",
    "Prism" => "Firefox",
    "Opera Next" => "Opera",
    "Nokia Ovi Browser" => "Nokia Browser",
    "Viasat Browser" => "Chrome",
    "Hawk Quick Browser" => "Chrome",
    "WebDiscover" => "Chrome",
    "Kiwi" => "Chrome",
    "Mi Browser" => "Chrome",
    "OhHai Browser" => "Chrome",
    "K-Ninja" => "Firefox",
    "Helio" => "Chrome",
    "Chim Lac" => "Chrome",
    "TweakStyle" => "Chrome",
    "Opera Neon" => "Opera",
    "YouCare" => "Chrome",
    "Yahoo! Japan Browser" => "Chrome",
    "Avira Secure Browser" => "Chrome",
    "UR Browser" => "Chrome",
    "Falkon" => "Chrome",
    "Aloha Browser" => "Chrome",
    "Opera Mobile" => "Opera",
    "BlackBerry Browser" => "BlackBerry Browser",
    "Origin In-Game Overlay" => "Chrome",
    "AOL Explorer" => "Internet Explorer",
    "Chromium GOST" => "Chrome",
    "Quark" => "Chrome",
    "Chrome Frame" => "Chrome",
    "Yaani Browser" => "Firefox",
    "Aloha Browser Lite" => "Chrome",
    "SP Browser" => "Safari",
    "Mint Browser" => "Chrome",
    "CM Browser" => "Chrome",
    "Secure Browser" => "Chrome",
    "Spectre Browser" => "Chrome",
    "PirateBrowser" => "Firefox",
    "Kinza" => "Chrome",
    "Chrome Mobile" => "Chrome",
    "Byffox" => "Firefox",
    "Firebird" => "Firefox",
    "Bangla Browser" => "Chrome",
    "Edge WebView" => "Chrome",
    "Opera Air" => "Opera",
    "Opera Crypto" => "Opera",
    "Vewd Browser" => "Chrome",
    "Polarity" => "Chrome",
    "Wexond" => "Chrome",
    "Cunaguaro" => "Firefox",
    "Ordissimo" => "Firefox",
    "Firefox Reality" => "Firefox"
  }

  @hint_extra_families %{
    "Basic Web Browser" => "Android Browser",
    "IVVI Browser" => "Android Browser",
    "Sony Small Browser" => "Android Browser",
    "Stealth Browser" => "Android Browser",
    "Thor" => "Android Browser",
    "Tint Browser" => "Android Browser"
  }

  @mobile_only_browsers MapSet.new([
                          "360 Phone Browser",
                          "Android Browser",
                          "BlackBerry Browser",
                          "Chrome Mobile",
                          "Chrome Mobile iOS",
                          "Chrome Webview",
                          "Dolphin",
                          "Firefox Focus",
                          "Firefox Klar",
                          "Firefox Mobile",
                          "Firefox Mobile iOS",
                          "Firefox Rocket",
                          "Huawei Browser Mobile",
                          "IE Mobile",
                          "Iron Mobile",
                          "Mobile Safari",
                          "Mobile Silk",
                          "Nokia Browser",
                          "Nokia OSS Browser",
                          "Nokia Ovi Browser",
                          "Opera Mini",
                          "Opera Mini iOS",
                          "Opera Mobile",
                          "Opera Touch",
                          "Puffin",
                          "Puffin Web Browser",
                          "Samsung Browser Lite",
                          "Skyfire",
                          "UC Browser",
                          "UC Browser Mini"
                        ])

  @hint_brand_aliases %{
    "android webview" => "Chrome Webview",
    "at" => "AVG Secure Browser",
    "avast secure browser" => "Avast Secure Browser",
    "avastsecurebrowser" => "Avast Secure Browser",
    "avg secure browser" => "AVG Secure Browser",
    "avira secure browser" => "Avira Secure Browser",
    "brave" => "Brave",
    "brave browser" => "Brave",
    "ccleaner browser" => "CCleaner",
    "chromium" => "Chromium",
    "coccoc" => "Coc Coc",
    "crowbrowser" => "Crow Browser",
    "duckduckgo" => "DuckDuckGo Privacy Browser",
    "edge" => "Microsoft Edge",
    "edge webview" => "Edge WebView",
    "gener8" => "Gener8",
    "google chrome" => "Chrome",
    "headlesschrome" => "Headless Chrome",
    "herond" => "Herond Browser",
    "hola" => "hola! Browser",
    "huaweibrowser" => "Huawei Browser",
    "lemur" => "Lemur Browser",
    "microsoft edge" => "Microsoft Edge",
    "microsoft edge webview2" => "Edge WebView",
    "miui browser" => "Mi Browser",
    "norton private browser" => "Norton Private Browser",
    "norton secure browser" => "Norton Private Browser",
    "oculus browser" => "Oculus Browser",
    "opera" => "Opera",
    "opera crypto" => "Opera Crypto",
    "opera gx" => "Opera GX",
    "opera gx android" => "Opera GX",
    "opera mini android" => "Opera Mini",
    "operamobile" => "Opera Mobile",
    "power" => "Power Browser",
    "samsung internet" => "Samsung Browser",
    "securex" => "SecureX",
    "sznprohlizec" => "Seznam Browser",
    "tenta" => "Tenta Browser",
    "vewd core" => "Vewd Browser",
    "vivaldi" => "Vivaldi",
    "wavebrowser" => "Wave Browser",
    "whale" => "Whale Browser",
    "xiaomibrowser" => "Mi Browser",
    "yabrowser" => "Yandex Browser",
    "yandex" => "Yandex Browser",
    "yasearchbrowser" => "Yandex Browser"
  }

  @grease_pattern ~r/not[^a-z0-9]*a[^a-z0-9]*brand/i

  @doc """
  Parses the client (browser, mobile app, feed reader, library, media player, or PIM)
  from `ua` and `client_hints` using compiled Matomo rules in `db`.

  Returns `{client_struct, browser_family}` or `{:unknown, :unknown}`.

  ## Examples

      iex> db = %{
      ...>   feed_readers: [],
      ...>   mobile_apps: [],
      ...>   mediaplayers: [],
      ...>   pim: [],
      ...>   browsers: [
      ...>     %{
      ...>       regex: DeviceIdentifier.Regex.compile!("Chrome/([0-9.]+)"),
      ...>       name: "Chrome",
      ...>       version: "$1",
      ...>       url: nil,
      ...>       engine: %{default: "Blink", versions: []}
      ...>     }
      ...>   ],
      ...>   libraries: [],
      ...>   browser_engines: [],
      ...>   hint_apps: %{},
      ...>   hint_browsers: %{}
      ...> }
      iex> {client, fam} = DeviceIdentifier.Parsers.Client.parse("Mozilla/5.0 Chrome/124.0.0.0 Safari/537.36", %DeviceIdentifier.ClientHints{}, db)
      iex> {client.type, client.name, client.version, client.engine, fam}
      {"browser", "Chrome", "124.0.0.0", "Blink", "Chrome"}

  """
  @spec parse(String.t() | nil, ClientHints.t(), Compiler.database() | map()) ::
          {Result.Client.t() | :unknown, String.t() | :unknown}
  def parse(ua, %ClientHints{} = hints, db) when is_binary(ua) or is_nil(ua) do
    ua_str = ua || ""
    ua_client = parse_ua_client(ua_str, db)

    case apply_client_hints(ua_str, ua_client, hints, db) do
      {:unknown, _hinted?} ->
        {:unknown, :unknown}

      {%Result.Client{type: "browser", name: name} = client, hinted?} ->
        {client, resolve_browser_family(name, client.engine, hinted?)}

      {%Result.Client{} = client, _hinted?} ->
        {client, :unknown}
    end
  end

  @doc """
  Returns the browser family for a browser `name`, or `:unknown`.

  ## Examples

      iex> DeviceIdentifier.Parsers.Client.family("Firefox Mobile")
      "Firefox"

      iex> DeviceIdentifier.Parsers.Client.family("UnknownBrowser")
      :unknown

  """
  @spec family(String.t() | :unknown) :: String.t() | :unknown
  def family(:unknown), do: :unknown
  def family(name) when is_binary(name), do: Map.get(@browser_families, name, :unknown)

  @doc """
  Returns `true` if `browser_name` is exclusively a mobile browser.

  ## Examples

      iex> DeviceIdentifier.Parsers.Client.mobile_only_browser?("Chrome Mobile")
      true

      iex> DeviceIdentifier.Parsers.Client.mobile_only_browser?("Chrome")
      false

  """
  @spec mobile_only_browser?(String.t() | :unknown) :: boolean()
  def mobile_only_browser?(:unknown), do: false

  def mobile_only_browser?(name) when is_binary(name),
    do: MapSet.member?(@mobile_only_browsers, name)

  defp resolve_browser_family(name, engine, _hinted?)
       when name in ["Stargon", "Yaani Browser", "Wolvic"] do
    case engine do
      "Gecko" -> "Firefox"
      "Blink" -> "Chrome"
      _ -> :unknown
    end
  end

  defp resolve_browser_family(name, engine, hinted?) do
    case family(name) do
      :unknown when hinted? ->
        hint_family_fallback(name, engine)

      fam ->
        fam
    end
  end

  defp hint_family_fallback(name, engine) do
    case Map.get(@hint_extra_families, name) do
      nil when engine in ["Blink", "WebKit"] -> "Chrome"
      nil -> :unknown
      fam -> fam
    end
  end

  defp parse_ua_client("", _db), do: :unknown

  defp parse_ua_client(ua, db) do
    categories = [
      {"feed reader", :feed_readers},
      {"mobile app", :mobile_apps},
      {"mediaplayer", :mediaplayers},
      {"pim", :pim},
      {"library", :libraries},
      {"browser", :browsers}
    ]

    Enum.find_value(categories, :unknown, fn {type, key} ->
      match_category(type, ua, key, db)
    end)
  end

  defp match_category(type, ua, key, db) do
    RuleIndex.find_rule(db, key, Map.fetch!(db, key), ua, fn rule ->
      case Regex.match(rule.regex, ua) do
        {:match, captures} -> build_client(type, ua, rule, captures, db)
        :nomatch -> nil
      end
    end)
  end

  defp build_client("browser", ua, rule, captures, db) do
    name = interpolate_or_unknown(rule.name, captures)
    version = rule.version |> Regex.interpolate(captures) |> Regex.normalize_version()
    engine = resolve_engine(ua, rule.engine, version, db)

    engine_version =
      if engine == "Arachne", do: version, else: resolve_engine_version(ua, engine)

    %Result.Client{
      type: "browser",
      name: name,
      version: version,
      engine: engine,
      engine_version: engine_version
    }
  end

  defp build_client(type, _ua, rule, captures, _db) do
    name = interpolate_or_unknown(rule.name, captures)
    version = rule.version |> Regex.interpolate(captures) |> Regex.normalize_version()

    %Result.Client{
      type: type,
      name: name,
      version: version,
      engine: :unknown,
      engine_version: :unknown
    }
  end

  defp interpolate_or_unknown(template, captures) do
    case Regex.interpolate(template, captures) do
      "" -> :unknown
      val -> val
    end
  end

  defp resolve_engine(ua, nil, _version, db) do
    fallback_engine(ua, db)
  end

  defp resolve_engine(ua, %{default: default, versions: versions}, version, db) do
    matched_version_engine = match_engine_version_override(versions, version)

    cond do
      is_binary(matched_version_engine) and matched_version_engine != "" ->
        matched_version_engine

      is_binary(default) and default != "" ->
        default

      true ->
        fallback_engine(ua, db)
    end
  end

  defp match_engine_version_override([], _version), do: nil
  defp match_engine_version_override(_versions, :unknown), do: nil

  defp match_engine_version_override(versions, version) when is_binary(version) do
    Enum.reduce(versions, nil, fn {min_ver, engine_name}, acc ->
      if Regex.compare_versions(version, min_ver) != :lt, do: engine_name, else: acc
    end)
  end

  defp fallback_engine(ua, db) do
    find_engine = fn rule -> if Regex.match?(rule.regex, ua), do: rule.name end

    case RuleIndex.find_rule(db, :browser_engines, db.browser_engines, ua, find_engine) do
      nil -> :unknown
      name -> name
    end
  end

  defp resolve_engine_version(_ua, :unknown), do: :unknown

  defp resolve_engine_version(ua, "Blink") do
    case extract_first_version(
           ua,
           [
             ~r/(?:Chr[o0]me|Chromium|HeadlessChrome|Cronet)[\/_](\d+[.\d]*)/i,
             ~r/CriOS\/(\d+[.\d]*)/i
           ],
           false
         ) do
      ver when is_binary(ver) -> filter_plausible_blink_version(ver)
      :unknown -> :unknown
    end
  end

  defp resolve_engine_version(ua, "WebKit") do
    extract_first_version(ua, [~r/(?:AppleWebKit|WebKit)\s*\/?\s*(\d+[.\d]*)/i])
  end

  defp resolve_engine_version(ua, "Gecko") do
    case Elixir.Regex.run(~r/Gecko\/(\d+[.\d]*)/i, ua) do
      [_full, gecko_ver] ->
        resolve_gecko_version(ua, gecko_ver)

      _ ->
        :unknown
    end
  end

  defp resolve_engine_version(ua, "Clecko") do
    extract_first_version(ua, [~r/rv:(\d+[.\d]*)/i, ~r/Clecko\/(\d+[.\d]*)/i])
  end

  defp resolve_engine_version(ua, "Trident") do
    extract_first_version(ua, [~r/Trident\/(\d+[.\d]*)/i])
  end

  defp resolve_engine_version(ua, "Presto") do
    extract_first_version(ua, [~r/Presto\/(\d+[.\d]*)/i])
  end

  defp resolve_engine_version(ua, "Edge") do
    extract_first_version(ua, [~r/Edge[\/ ](\d+[.\d]*)/i])
  end

  defp resolve_engine_version(ua, "iCab") do
    extract_first_version(ua, [~r/iCab[\/ ](\d+[.\d]*)/i])
  end

  defp resolve_engine_version(ua, "LibWeb") do
    extract_first_version(ua, [~r/LibWeb(?:\+LibJS)?\/(\d+[.\d]*)/i])
  end

  defp resolve_engine_version(ua, "NetFront") do
    extract_first_version(ua, [~r/NetFront\/?(\d+[.\d]*)/i])
  end

  defp resolve_engine_version(ua, "Maple") do
    extract_first_version(ua, [~r/Maple[\/ ]?(\d+[.\d]*)/i])
  end

  defp resolve_engine_version(ua, engine) do
    escaped = Elixir.Regex.escape(engine)
    extract_first_version(ua, [Elixir.Regex.compile!("#{escaped}/(\\d+[.\\d]*)", "i")])
  end

  defp resolve_gecko_version(ua, gecko_ver) do
    case gecko_ver |> String.split(".") |> List.first() |> Integer.parse() do
      {major, _} when major >= 110 and major <= 500 -> Regex.normalize_version(gecko_ver)
      _ -> extract_first_version(ua, [~r/rv[: ](\d+[.\d]*)/i])
    end
  end

  defp filter_plausible_blink_version(ver) do
    case ver |> String.split(".") |> List.first() |> Integer.parse() do
      {major, _} when major > 250 -> :unknown
      _ -> ver
    end
  end

  defp extract_first_version(ua, patterns, trim_trailing_dot? \\ true) do
    Enum.find_value(patterns, :unknown, fn pattern ->
      case Elixir.Regex.run(pattern, ua) do
        [_full, ver | _] when trim_trailing_dot? -> Regex.normalize_version(ver)
        [_full, ver | _] -> normalize_raw_version(ver)
        _ -> nil
      end
    end)
  end

  defp normalize_raw_version(ver) do
    trimmed = ver |> String.replace("_", ".") |> String.trim()
    if trimmed == "", do: :unknown, else: trimmed
  end

  defp apply_client_hints(ua, ua_client, %ClientHints{app: app} = hints, db)
       when is_binary(app) do
    cond do
      Map.has_key?(db.hint_apps, app) ->
        {resolve_hint_app(db.hint_apps[app], ua_client), true}

      Map.has_key?(db.hint_browsers, app) ->
        resolve_hint_browser(db.hint_browsers[app], ua_client, ua, hints, db)

      true ->
        apply_brand_hints(ua, ua_client, hints)
    end
  end

  defp apply_client_hints(ua, ua_client, hints, _db) do
    apply_brand_hints(ua, ua_client, hints)
  end

  defp resolve_hint_app(app_name, %Result.Client{type: "mobile app", name: name, version: ver})
       when name == app_name do
    %Result.Client{type: "mobile app", name: app_name, version: ver}
  end

  defp resolve_hint_app(app_name, _ua_client) do
    %Result.Client{type: "mobile app", name: app_name}
  end

  defp resolve_hint_browser(
         browser_name,
         %Result.Client{type: "browser"} = ua_client,
         ua,
         hints,
         _db
       ) do
    list = if hints.full_version_list != [], do: hints.full_version_list, else: hints.brand_list
    chromium_ver = find_chromium_version(Enum.reject(list, fn {b, _} -> grease_brand?(b) end))

    if ua_client.name == browser_name do
      hint_family? =
        browser_name not in [
          "UC Browser",
          "UC Browser Mini",
          "Maxthon",
          "Lenovo Browser",
          "Smart Lenovo Browser",
          "Yandex Browser Lite",
          "QQ Browser",
          "VibeMate",
          "Lotus",
          "Surfy Browser",
          "Firefox Focus",
          "Keepsafe Browser"
        ]

      updated_eng_ver =
        refine_hint_browser_engine_version(ua_client, chromium_ver, hints.full_version)

      version =
        if browser_name == "DuckDuckGo Privacy Browser" and list != [],
          do: :unknown,
          else: ua_client.version

      {%{ua_client | version: version, engine_version: updated_eng_ver}, hint_family?}
    else
      switch_to_blink? =
        ua_client.engine != "Blink" and
          browser_name in [
            "Opera Crypto",
            "Opera GX",
            "Opera Air",
            "Every Browser",
            "TV-Browser Internet"
          ]

      updated =
        if switch_to_blink? do
          %{
            ua_client
            | name: browser_name,
              version: :unknown,
              engine: "Blink",
              engine_version: resolve_engine_version(ua, "Blink")
          }
        else
          updated_eng_ver =
            refine_hint_browser_engine_version(ua_client, chromium_ver, hints.full_version)

          %{ua_client | name: browser_name, version: :unknown, engine_version: updated_eng_ver}
        end

      {updated, true}
    end
  end

  defp resolve_hint_browser(browser_name, _ua_client, ua, _hints, db) do
    engine =
      if browser_name in ["Opera Crypto", "Opera GX", "Opera Air"] do
        "Blink"
      else
        fallback_engine(ua, db)
      end

    client = %Result.Client{
      type: "browser",
      name: browser_name,
      engine: engine,
      engine_version: resolve_engine_version(ua, engine)
    }

    {client, true}
  end

  defp refine_hint_browser_engine_version(
         %Result.Client{engine: "Blink", engine_version: ev},
         chrom_ver,
         full_ver
       ) do
    pick_blink_engine_version(ev, chrom_ver, "", nil, full_ver)
  end

  defp refine_hint_browser_engine_version(
         %Result.Client{engine_version: ev},
         _chrom_ver,
         _full_ver
       ),
       do: ev

  defp apply_brand_hints(
         _ua,
         ua_client,
         %ClientHints{full_version_list: [], brand_list: []} = hints
       ) do
    {maybe_apply_full_version(ua_client, valid_full_version(hints.full_version)), false}
  end

  defp apply_brand_hints(ua, ua_client, %ClientHints{} = hints) do
    list = if hints.full_version_list != [], do: hints.full_version_list, else: hints.brand_list

    case pick_hint_brand(list, ua_client, hints) do
      nil ->
        {maybe_apply_full_version(ua_client, valid_full_version(hints.full_version)), false}

      {brand_name, hint_ver, chromium_ver} ->
        merge_hint_browser(ua, ua_client, brand_name, hint_ver, chromium_ver, hints)
    end
  end

  defp pick_hint_brand(list, ua_client, hints) do
    non_grease_raw = Enum.reject(list, fn {brand, _ver} -> grease_brand?(brand) end)

    last_versions =
      Enum.reduce(non_grease_raw, %{}, fn {brand, ver}, acc ->
        Map.put(acc, String.downcase(brand), {brand, ver})
      end)

    non_grease =
      non_grease_raw
      |> Enum.uniq_by(fn {brand, _ver} -> String.downcase(brand) end)
      |> Enum.map(fn {brand, _ver} -> Map.fetch!(last_versions, String.downcase(brand)) end)

    chromium_ver = find_chromium_version(non_grease)

    specific =
      Enum.find(non_grease, fn {brand, _ver} ->
        String.downcase(brand) not in [
          "chromium",
          "not a brand",
          "opera",
          "android webview",
          "microsoft edge simulate",
          "yowser",
          "bropp",
          "yasearchapp"
        ]
      end)

    webview =
      Enum.find(non_grease, fn {brand, _ver} ->
        String.downcase(brand) == "android webview"
      end)

    edge_wv =
      Enum.find(non_grease, fn {brand, _ver} ->
        String.downcase(brand) == "microsoft edge webview2"
      end)

    opera = Enum.find(non_grease, fn {brand, _ver} -> String.downcase(brand) == "opera" end)
    chosen = edge_wv || specific || opera || webview || List.first(non_grease)

    case chosen do
      nil -> nil
      {brand, ver} -> {normalize_hint_brand(brand, ua_client, hints, ver), ver, chromium_ver}
    end
  end

  defp find_chromium_version(non_grease) do
    Enum.find_value(non_grease, fn {brand, ver} ->
      if String.downcase(brand) == "chromium" and String.contains?(ver, ".") do
        Regex.normalize_version(ver)
      end
    end)
  end

  defp grease_brand?(brand) do
    Elixir.Regex.match?(@grease_pattern, brand)
  end

  defp normalize_hint_brand("Chromium", _ua_client, _hints, ver) do
    case ver |> String.split(".") |> List.first() |> Integer.parse() do
      {year, _} when year >= 2020 -> "Iridium"
      {major, _} when major in 10..20 -> "360 Secure Browser"
      _ -> "Chromium"
    end
  end

  defp normalize_hint_brand(brand, ua_client, hints, _ver) do
    mapped = Map.get(@hint_brand_aliases, String.downcase(brand), brand)
    maybe_mobile_variant(mapped, ua_client, hints)
  end

  defp maybe_mobile_variant("Chrome", %Result.Client{name: "Chrome Mobile"}, _hints),
    do: "Chrome Mobile"

  defp maybe_mobile_variant("Chrome", %Result.Client{name: "Chrome Webview"}, _hints),
    do: "Chrome Webview"

  defp maybe_mobile_variant("Chrome", _ua_client, %ClientHints{mobile: true}),
    do: "Chrome Mobile"

  defp maybe_mobile_variant("Opera", %Result.Client{name: "Opera Mobile"}, _hints),
    do: "Opera Mobile"

  defp maybe_mobile_variant("Opera", _ua_client, %ClientHints{mobile: true}),
    do: "Opera Mobile"

  defp maybe_mobile_variant("Huawei Browser", %Result.Client{name: "Huawei Browser Mobile"}, _),
    do: "Huawei Browser Mobile"

  defp maybe_mobile_variant(mapped, _ua_client, _hints), do: mapped

  defp merge_hint_browser(
         _ua,
         %Result.Client{type: "mobile app"} = ua_client,
         _brand,
         _ver,
         _chrom_ver,
         _hints
       ) do
    {ua_client, false}
  end

  defp merge_hint_browser(ua, ua_client, brand_name, hint_ver, chromium_ver, hints) do
    final_name = keep_more_specific_name(ua_client, brand_name)

    norm_ver =
      resolve_hint_browser_version(
        final_name,
        brand_name,
        hint_ver,
        hints.full_version,
        ua_client
      )

    existing_engine = resolve_hint_engine(ua_client, final_name)

    existing_eng_ver =
      resolve_hint_engine_version(
        ua,
        ua_client,
        existing_engine,
        chromium_ver,
        final_name,
        norm_ver,
        hints.full_version
      )

    hint_family? =
      final_name not in ["360 Secure Browser", "Smart Lenovo Browser", "Firefox"] and
        not (ua_client != :unknown and ua_client.name == final_name and
               final_name == "Yandex Browser")

    client = %Result.Client{
      type: "browser",
      name: final_name,
      version: norm_ver,
      engine: existing_engine,
      engine_version: existing_eng_ver
    }

    {client, hint_family?}
  end

  defp keep_more_specific_name(%Result.Client{type: "browser", name: ua_name}, "Chromium")
       when ua_name != :unknown and ua_name != "Chromium" do
    ua_name
  end

  defp keep_more_specific_name(%Result.Client{type: "browser", name: ua_name}, "Android WebView")
       when ua_name not in [
              :unknown,
              "Chrome",
              "Chrome Mobile",
              "Chrome Webview",
              "Chromium",
              "Android Browser"
            ] do
    ua_name
  end

  defp keep_more_specific_name(%Result.Client{type: "browser", name: ua_name}, "Chrome Webview")
       when ua_name not in [
              :unknown,
              "Chrome",
              "Chrome Mobile",
              "Chrome Webview",
              "Chromium",
              "Android Browser"
            ] do
    ua_name
  end

  defp keep_more_specific_name(%Result.Client{type: "browser", name: ua_name}, "Opera")
       when ua_name in ["Opera Crypto", "Opera GX", "Opera Air"] do
    ua_name
  end

  defp keep_more_specific_name(_ua_client, brand_name), do: brand_name

  defp resolve_hint_engine(%Result.Client{name: ua_name, engine: engine}, final_name)
       when engine != :unknown do
    if compatible_hint_engine?(ua_name, final_name), do: engine, else: :unknown
  end

  defp resolve_hint_engine(_ua_client, _name), do: :unknown

  defp compatible_hint_engine?(ua_name, ua_name), do: true
  defp compatible_hint_engine?("Microsoft Edge", "Edge WebView"), do: false
  defp compatible_hint_engine?("Opera Devices", "Vewd Browser"), do: true

  defp compatible_hint_engine?(ua_name, final_name) do
    ua_family = family(ua_name)
    final_family = family(final_name)

    same_known_family? = final_family != :unknown and ua_family == final_family

    chrome_base? =
      ua_name in ["Chrome", "Chrome Mobile", "Chromium", "Chrome Webview"] and
        final_family in ["Chrome", :unknown]

    same_known_family? or chrome_base?
  end

  defp resolve_hint_engine_version(
         ua,
         ua_client,
         "Blink",
         chromium_ver,
         final_name,
         norm_ver,
         full_ver
       ) do
    ua_eng_ver =
      case ua_client do
        %Result.Client{engine: "Blink", engine_version: ev} -> ev
        _ -> resolve_engine_version(ua, "Blink")
      end

    pick_blink_engine_version(
      ua_eng_ver,
      chromium_ver,
      final_name,
      norm_ver,
      full_ver,
      String.contains?(ua, "YaSearchBrowser"),
      ua_client
    )
  end

  defp resolve_hint_engine_version(
         _ua,
         _ua_client,
         :unknown,
         _cv,
         _fn,
         _nv,
         _fv
       ),
       do: :unknown

  defp resolve_hint_engine_version(
         _ua,
         %Result.Client{engine_version: ver},
         _eng,
         _cv,
         _fn,
         _nv,
         _fv
       ),
       do: ver

  defp resolve_hint_engine_version(_ua, _ua_client, _engine, _cv, _fn, _nv, _fv), do: :unknown

  defp pick_blink_engine_version(
         ua_eng_ver,
         chromium_ver,
         final_name,
         norm_ver,
         full_ver,
         yasearch? \\ false,
         ua_client \\ :unknown
       ) do
    valid_full = valid_full_version(full_ver)

    cond do
      keep_ua_blink_version?(final_name, valid_full, yasearch?, ua_client) ->
        ua_eng_ver

      prefer_chromium_blink_version?(ua_eng_ver, chromium_ver) ->
        chromium_ver

      prefer_full_blink_version?(ua_eng_ver, valid_full) ->
        valid_full

      prefer_norm_chrome_version?(final_name, norm_ver, ua_eng_ver) ->
        norm_ver

      true ->
        ua_eng_ver
    end
  end

  defp keep_ua_blink_version?("Vivaldi", _valid_full, _yasearch?, _ua_client), do: true
  defp keep_ua_blink_version?("Yandex Browser", nil, true, _ua_client), do: true

  defp keep_ua_blink_version?(
         "Samsung Browser",
         _valid_full,
         _yasearch?,
         %Result.Client{name: "Samsung Browser"}
       ),
       do: true

  defp keep_ua_blink_version?(_name, _valid_full, _yasearch?, _ua_client), do: false

  defp prefer_chromium_blink_version?(ua_eng_ver, chromium_ver) when is_binary(chromium_ver) do
    ua_eng_ver == :unknown or String.ends_with?(ua_eng_ver, ".0.0.0") or
      (same_major_version?(ua_eng_ver, chromium_ver) and
         Regex.compare_versions(chromium_ver, ua_eng_ver) == :gt)
  end

  defp prefer_chromium_blink_version?(_ua_eng_ver, _chromium_ver), do: false

  defp prefer_full_blink_version?(ua_eng_ver, valid_full) when is_binary(valid_full) do
    ua_ver = to_string(ua_eng_ver)
    String.ends_with?(ua_ver, ".0.0.0") and same_major_version?(ua_ver, valid_full)
  end

  defp prefer_full_blink_version?(_ua_eng_ver, _valid_full), do: false

  defp prefer_norm_chrome_version?(final_name, norm_ver, ua_eng_ver) when is_binary(norm_ver) do
    final_name in ["Chrome", "Chrome Mobile", "Chrome Webview", "Chromium"] and
      String.ends_with?(to_string(ua_eng_ver), ".0.0.0")
  end

  defp prefer_norm_chrome_version?(_final_name, _norm_ver, _ua_eng_ver), do: false

  defp resolve_hint_browser_version("DuckDuckGo Privacy Browser", _bn, _lv, _fv, _ua_client),
    do: :unknown

  defp resolve_hint_browser_version(final_name, brand_name, list_ver, full_ver, ua_client) do
    valid_full = valid_full_version(full_ver)

    with nil <- preserved_ua_version(final_name, brand_name, ua_client),
         nil <- resolve_full_or_dotted_version(list_ver, valid_full, ua_client) do
      resolve_major_fallback_version(final_name, list_ver, valid_full, ua_client)
    end
  end

  defp preserved_ua_version(final_name, "Chromium", %Result.Client{name: final_name, version: ver}) do
    if ua_preservation_allowed?(final_name, ver), do: ver, else: nil
  end

  defp preserved_ua_version(final_name, _brand_name, ua_client) do
    if ua_only_chromium_preserved?(final_name, ua_client), do: ua_client.version, else: nil
  end

  defp resolve_full_or_dotted_version(list_ver, valid_full, ua_client) do
    cond do
      is_binary(valid_full) and same_major_version?(list_ver, valid_full) ->
        valid_full

      ua_refines_list_version?(ua_client, list_ver) ->
        ua_client.version

      String.contains?(list_ver, ".") ->
        Regex.normalize_version(list_ver)

      true ->
        nil
    end
  end

  defp ua_refines_list_version?(%Result.Client{version: ver}, list_ver) when is_binary(ver) do
    String.contains?(list_ver, ".") and
      String.starts_with?(ver, Regex.normalize_version(list_ver) <> ".")
  end

  defp ua_refines_list_version?(_ua_client, _list_ver), do: false

  defp resolve_major_fallback_version(final_name, list_ver, valid_full, ua_client) do
    cond do
      match?(%Result.Client{version: v} when is_binary(v), ua_client) and
          same_major_version?(list_ver, ua_client.version) ->
        ua_client.version

      match?(%Result.Client{name: ^final_name, version: v} when is_binary(v), ua_client) ->
        ua_client.version

      is_binary(valid_full) and
          final_name in ["Chrome", "Chrome Mobile", "Chromium", "Chrome Webview"] ->
        valid_full

      true ->
        Regex.normalize_version(list_ver)
    end
  end

  defp ua_preservation_allowed?(final_name, ver) do
    cond do
      final_name == "Norton Private Browser" ->
        is_binary(ver) and not String.ends_with?(ver, ".0.0.0")

      final_name in [
        "Chrome",
        "Chrome Mobile",
        "Chromium",
        "Chrome Webview",
        "Avira Secure Browser",
        "Yandex Browser"
      ] ->
        false

      true ->
        true
    end
  end

  defp ua_only_chromium_preserved?(final_name, %Result.Client{name: final_name, version: ver})
       when is_binary(ver) and
              final_name not in [
                "Chrome",
                "Chrome Mobile",
                "Chromium",
                "Chrome Webview",
                "Avira Secure Browser",
                "Norton Private Browser",
                "Yandex Browser"
              ] do
    true
  end

  defp ua_only_chromium_preserved?(final_name, %Result.Client{name: final_name, version: ver})
       when is_binary(ver) and final_name == "Norton Private Browser" do
    not String.ends_with?(ver, ".0.0.0")
  end

  defp ua_only_chromium_preserved?(_final_name, _ua_client), do: false

  defp same_major_version?(v1, v2) when is_binary(v1) and is_binary(v2) do
    hd(String.split(v1, ".")) == hd(String.split(v2, "."))
  end

  defp valid_full_version(nil), do: nil

  defp valid_full_version(ver) when is_binary(ver) do
    if Elixir.Regex.match?(~r/^\d+(?:[._]\d+)*$/u, String.trim(ver)) do
      case Regex.normalize_version(ver) do
        :unknown -> nil
        norm -> norm
      end
    end
  end

  defp maybe_apply_full_version(%Result.Client{type: "browser"} = client, full_ver)
       when is_binary(full_ver) do
    %{client | version: full_ver}
  end

  defp maybe_apply_full_version(client, _full_ver), do: client
end
