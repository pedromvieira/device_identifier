defmodule DeviceIdentifier.Parsers.Device do
  @moduledoc """
  Pure, stateless device parser identifying hardware type, brand, and model from
  Matomo's compiled `device/*.yml` databases, `vendorfragments.yml`, Client Hints,
  and OS/Client heuristics.
  """

  alias DeviceIdentifier.{ClientHints, Compiler, Regex, Result}
  alias DeviceIdentifier.Parsers.{Client, OS}

  @mobile_types MapSet.new([
                  "smartphone",
                  "tablet",
                  "phablet",
                  "feature phone",
                  "camera",
                  "portable media player"
                ])

  @non_mobile_types MapSet.new(["tv", "console", "car browser", "desktop", "smart display"])

  @apple_os_names MapSet.new(["Mac", "iOS", "iPadOS", "tvOS", "watchOS"])

  @tv_os_names MapSet.new([
                 "Android TV",
                 "Coolita OS",
                 "Google TV",
                 "KreaTV",
                 "Opera TV",
                 "Orsay",
                 "Roku OS",
                 "TiVo OS",
                 "Titan OS",
                 "VIDAA",
                 "ViziOS",
                 "WebTV",
                 "Whale OS"
               ])

  @tv_browser_names MapSet.new([
                      "BrowseHere",
                      "Clear TV Browser",
                      "Espial TV Browser",
                      "Kylo",
                      "LUJO TV Browser",
                      "LogicUI TV Browser",
                      "Open TV Browser",
                      "QJY TV Browser",
                      "Quick Search TV",
                      "Seraphic Sraf",
                      "TV Bro",
                      "TV-Browser Internet",
                      "Whale TV Browser"
                    ])

  @hbbtv_pattern ~r/(?:^|[^A-Z0-9\-_]|[^A-Z0-9\-]_|sprd-|MZ-)(?:(?:HbbTV|SmartTvA)\/([1-9]{1}(?:\.[0-9]{1}){1,2}))/iu
  @shell_tv_pattern ~r/(?:^|[^A-Z0-9\-_]|[^A-Z0-9\-]_|sprd-|MZ-)(?:[a-z]+[ _]Shell[ _]\w{6})/iu
  @android_mobile_pattern ~r/(?:^|[^A-Z0-9\-_.])(?:Android[^\r\n]*Mobile|diordnA[^\r\n]*eliboM|Mobile(?:[;\/ ]|\s+)Android)/iu
  @android_tablet_pattern ~r/(?:^|[^A-Z0-9\-_])(?:Tablet|Pad(?:\/|\s|\)|;|$))/iu
  @touch_windows_pattern ~r/(?:Windows NT (?:6\.[23]|10\.0)|Windows RT).*(?:^|[^A-Z0-9\-_])Touch(?:[^A-Z0-9]|$)/iu
  @tv_ua_pattern ~r/(?:^|[^A-Z0-9\-_])(?:SmartTV|Smart-TV|GoogleTV|AppleTV|NetCast|BRAVIA|AFT[A-Z0-9]+|CrKey|\(TV;|TvBrowser\/|Safari\/[\d.]+\s+TV$|YaBrowser\/[\d.]+\s+\(lite\)\s+TV|TV Safari\/)/iu
  @desktop_token_pattern ~r/(?:^|[(;]\s*)Desktop(?:\s+(?:x64|WOW64|x86)|;)/i
  @puffin_mobile_pattern ~r/Puffin\/[\d.]+[AI]P(?:[^A-Z]|$)/i
  @puffin_tablet_pattern ~r/Puffin\/[\d.]+[AI]T(?:[^A-Z]|$)/i

  @doc """
  Parses the hardware device (`type`, `brand`, `model`) from `ua`, `client_hints`,
  parsed `os`, parsed `client`, and compiled `db`.

  Returns `%DeviceIdentifier.Result.Device{}` or `:unknown` if nothing was detected.

  ## Examples

      iex> db = %{
      ...>   devices: %{
      ...>     televisions: [],
      ...>     shell_tv: [],
      ...>     notebooks: [],
      ...>     consoles: [],
      ...>     car_browsers: [],
      ...>     cameras: [],
      ...>     portable_media_player: [],
      ...>     mobiles: [
      ...>       %{
      ...>         brand: "Apple",
      ...>         regex: DeviceIdentifier.Regex.compile!("iPhone"),
      ...>         device: "smartphone",
      ...>         model: "iPhone",
      ...>         models: []
      ...>       }
      ...>     ]
      ...>   },
      ...>   vendor_fragments: []
      ...> }
      iex> dev = DeviceIdentifier.Parsers.Device.parse("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0)", %DeviceIdentifier.ClientHints{}, :unknown, :unknown, db)
      iex> {dev.type, dev.brand, dev.model}
      {"smartphone", "Apple", "iPhone"}

  """
  @spec parse(
          String.t() | nil,
          ClientHints.t(),
          Result.OS.t() | :unknown,
          Result.Client.t() | :unknown,
          Compiler.database() | map()
        ) :: Result.Device.t() | :unknown
  def parse(ua, %ClientHints{} = hints, os, client, db) when is_binary(ua) or is_nil(ua) do
    ua_str = ua || ""

    ua_str
    |> match_device_rules(hints, os, client, db)
    |> reject_fake_android_apple(ua_str, os, client, db)
    |> maybe_match_vendor_fragment(ua_str, db.vendor_fragments)
    |> maybe_infer_apple_brand(os)
    |> maybe_infer_coolita_brand(os)
    |> apply_type_heuristics(ua_str, hints, os, client)
    |> finalize_device()
  end

  defp reject_fake_android_apple(
         %Result.Device{brand: "Apple"},
         ua,
         %Result.OS{name: "Android"},
         client,
         db
       ) do
    if tv_browser?(client) do
      cond do
        String.contains?(ua, "/RCA-") -> %Result.Device{type: "tv", brand: "RCA Tablets"}
        String.contains?(ua, "/THOM-") -> %Result.Device{type: "tv", brand: "Thomson"}
        true -> match_rule_list(ua, db.devices.televisions) || %Result.Device{}
      end
    else
      %Result.Device{}
    end
  end

  defp reject_fake_android_apple(
         %Result.Device{brand: "Apple"} = dev,
         _ua,
         %Result.OS{name: os_name},
         _client,
         _db
       )
       when is_binary(os_name) and os_name != "Mac" do
    if OS.desktop_os?(os_name), do: %Result.Device{}, else: dev
  end

  defp reject_fake_android_apple(dev, _ua, _os, _client, _db), do: dev

  defp maybe_infer_coolita_brand(%Result.Device{brand: :unknown} = dev, %Result.OS{
         name: "Coolita OS"
       }) do
    %{dev | brand: "coocaa"}
  end

  defp maybe_infer_coolita_brand(dev, _os), do: dev

  @doc """
  Extracts the HbbTV or SmartTvA version string from `ua`, or returns `false`.

  ## Examples

      iex> DeviceIdentifier.Parsers.Device.hbbtv_version("Opera/9.80 (Linux; HbbTV/1.2.1 (; Philips;))")
      "1.2.1"

      iex> DeviceIdentifier.Parsers.Device.hbbtv_version("Mozilla/5.0")
      false

  """
  @spec hbbtv_version(String.t() | nil) :: String.t() | false
  def hbbtv_version(nil), do: false
  def hbbtv_version(""), do: false

  def hbbtv_version(ua) when is_binary(ua) do
    case Elixir.Regex.run(@hbbtv_pattern, Regex.sanitize_utf8(ua)) do
      [_full, version | _] when version != "" -> version
      _ -> false
    end
  end

  @doc """
  Returns `true` if the parsed `%DeviceIdentifier.Result{}` represents a mobile device.

  ## Examples

      iex> DeviceIdentifier.Parsers.Device.mobile?(%DeviceIdentifier.Result{device: %DeviceIdentifier.Result.Device{type: "smartphone"}})
      true

      iex> DeviceIdentifier.Parsers.Device.mobile?(%DeviceIdentifier.Result{device: %DeviceIdentifier.Result.Device{type: "desktop"}})
      false

  """
  @spec mobile?(Result.t()) :: boolean()
  def mobile?(%Result{device: %Result.Device{type: type}}) when is_binary(type) do
    cond do
      MapSet.member?(@mobile_types, type) -> true
      MapSet.member?(@non_mobile_types, type) -> false
      true -> false
    end
  end

  def mobile?(%Result{client: %Result.Client{type: "browser", name: name}, os: os}) do
    Client.mobile_only_browser?(name) and not tv_os?(os)
  end

  def mobile?(%Result{}), do: false

  @doc """
  Returns `true` if the parsed `%DeviceIdentifier.Result{}` represents a desktop device.

  ## Examples

      iex> DeviceIdentifier.Parsers.Device.desktop?(%DeviceIdentifier.Result{device: %DeviceIdentifier.Result.Device{type: "desktop"}})
      true

      iex> DeviceIdentifier.Parsers.Device.desktop?(%DeviceIdentifier.Result{device: %DeviceIdentifier.Result.Device{type: "tablet"}})
      false

  """
  @spec desktop?(Result.t()) :: boolean()
  def desktop?(%Result{device: %Result.Device{type: "desktop"}}), do: true
  def desktop?(%Result{device: %Result.Device{type: type}}) when type != :unknown, do: false

  def desktop?(%Result{
        client: %Result.Client{type: "browser", name: name},
        os: %Result.OS{name: os_name}
      }) do
    not Client.mobile_only_browser?(name) and OS.desktop_os?(os_name)
  end

  def desktop?(%Result{os: %Result.OS{name: os_name}}) do
    OS.desktop_os?(os_name)
  end

  def desktop?(%Result{}), do: false

  defp tv_os?(%Result.OS{name: name}), do: MapSet.member?(@tv_os_names, name)
  defp tv_os?(:unknown), do: false

  defp match_device_rules("", hints, os, _client, db) do
    match_hint_model_only(%Result.Device{}, hints, os, db.devices)
  end

  defp match_device_rules(ua, hints, os, _client, db) do
    devices = db.devices

    candidates = [
      fn -> match_hbbtv(ua, devices.televisions) end,
      fn -> match_shell_tv(ua, devices.shell_tv) end,
      fn -> match_notebooks(ua, devices.notebooks) end,
      fn -> match_rule_list(ua, devices.consoles) end,
      fn -> match_rule_list(ua, devices.car_browsers) end,
      fn -> match_rule_list(ua, devices.cameras) end,
      fn -> match_rule_list(ua, devices.portable_media_player) end,
      fn -> match_mobiles(ua, devices) end
    ]

    initial = Enum.find_value(candidates, %Result.Device{}, fn fun -> fun.() end)
    match_hint_model_only(initial, hints, os, devices)
  end

  defp match_mobiles(ua, %{mobiles_chunks: chunks}) when is_list(chunks) do
    Enum.find_value(chunks, fn {prefilter_mp, rules} ->
      if Regex.match?(prefilter_mp, ua), do: match_rule_list(ua, rules), else: nil
    end)
  end

  defp match_mobiles(ua, %{mobiles: mobiles}), do: match_rule_list(ua, mobiles)

  defp match_hbbtv(ua, rules) do
    if hbbtv_version(ua) do
      case match_rule_list(ua, rules) do
        %Result.Device{} = dev -> %{dev | type: force_tv_type(dev.type)}
        nil -> %Result.Device{type: "tv"}
      end
    end
  end

  defp match_shell_tv(ua, rules) do
    if Elixir.Regex.match?(@shell_tv_pattern, ua) do
      case match_rule_list(ua, rules) do
        %Result.Device{} = dev -> %{dev | type: force_tv_type(dev.type)}
        nil -> %Result.Device{type: "tv"}
      end
    end
  end

  defp force_tv_type(:unknown), do: "tv"
  defp force_tv_type(type), do: type

  defp match_notebooks(ua, rules) do
    if String.contains?(ua, "FBMD/") do
      match_rule_list(ua, rules)
    end
  end

  defp match_hint_model_only(
         %Result.Device{model: :unknown} = dev,
         %ClientHints{model: model} = hints,
         os,
         devices
       )
       when is_binary(model) and model != "" do
    synthetic = build_synthetic_model_ua(model, hints, os)

    case match_mobiles(synthetic, devices) do
      %Result.Device{} = matched ->
        %Result.Device{
          type: prefer_value(dev.type, matched.type),
          brand: prefer_value(dev.brand, matched.brand),
          model: prefer_value(matched.model, clean_model(model))
        }

      nil ->
        %{dev | model: clean_model(model)}
    end
  end

  defp match_hint_model_only(dev, _hints, _os, _devices), do: dev

  defp build_synthetic_model_ua(model, %ClientHints{platform: plat, platform_version: pv}, os) do
    android_ver =
      cond do
        is_binary(pv) and pv != "" and is_binary(plat) and String.downcase(plat) == "android" ->
          pv

        match?(%Result.OS{name: "Android", version: v} when is_binary(v), os) ->
          os.version

        true ->
          nil
      end

    if android_ver do
      "Linux; Android #{android_ver}; #{model} Build/"
    else
      "Linux; Android; #{model} Build/"
    end
  end

  defp prefer_value(:unknown, fallback), do: fallback
  defp prefer_value(val, _fallback), do: val

  defp match_rule_list(ua, rules) do
    Enum.find_value(rules, fn rule ->
      case Regex.match(rule.regex, ua) do
        {:match, captures} -> resolve_matched_brand(ua, rule, captures)
        :nomatch -> nil
      end
    end)
  end

  defp resolve_matched_brand(ua, rule, captures) do
    base_brand = normalize_brand(rule.brand)
    base_type = normalize_field(rule.device)

    case match_models_list(ua, rule.models) do
      {model_name, model_type, model_brand} ->
        %Result.Device{
          type: model_type || base_type,
          brand: model_brand || base_brand,
          model: model_name
        }

      nil ->
        model_name = rule.model |> Regex.interpolate(captures) |> clean_model()
        %Result.Device{type: base_type, brand: base_brand, model: model_name}
    end
  end

  defp match_models_list(_ua, []), do: nil

  defp match_models_list(ua, models) do
    Enum.find_value(models, fn model_rule ->
      case Regex.match(model_rule.regex, ua) do
        {:match, captures} ->
          {
            model_rule.model |> Regex.interpolate(captures) |> clean_model(),
            normalize_optional_override(model_rule.device),
            normalize_optional_brand(model_rule.brand)
          }

        :nomatch ->
          nil
      end
    end)
  end

  defp normalize_brand("Unknown"), do: :unknown
  defp normalize_brand(""), do: :unknown
  defp normalize_brand(nil), do: :unknown
  defp normalize_brand(brand), do: brand

  defp normalize_optional_brand(nil), do: nil
  defp normalize_optional_brand("Unknown"), do: :unknown
  defp normalize_optional_brand(brand), do: brand

  defp normalize_optional_override(nil), do: nil
  defp normalize_optional_override(""), do: nil
  defp normalize_optional_override(val), do: val

  defp normalize_field(nil), do: :unknown
  defp normalize_field(""), do: :unknown
  defp normalize_field(val), do: val

  defp clean_model(""), do: :unknown

  defp clean_model(model) when is_binary(model) do
    cleaned =
      model
      |> String.replace("_", " ")
      |> String.trim()
      |> String.replace(~r/\s+TD$/u, "")
      |> String.trim()

    if cleaned in ["", "Build"], do: :unknown, else: cleaned
  end

  defp maybe_match_vendor_fragment(%Result.Device{brand: :unknown} = dev, ua, fragments)
       when ua != "" do
    matched_brand =
      Enum.find_value(fragments, fn {brand, patterns} ->
        if Enum.any?(patterns, &Regex.match?(&1, ua)), do: brand, else: nil
      end)

    if matched_brand, do: %{dev | brand: matched_brand}, else: dev
  end

  defp maybe_match_vendor_fragment(dev, _ua, _fragments), do: dev

  defp maybe_infer_apple_brand(%Result.Device{brand: :unknown} = dev, %Result.OS{name: os_name}) do
    if MapSet.member?(@apple_os_names, os_name) do
      %{dev | brand: "Apple"}
    else
      dev
    end
  end

  defp maybe_infer_apple_brand(dev, _os), do: dev

  defp apply_type_heuristics(dev, ua, hints, os, client) do
    dev
    |> apply_form_factor_hints(hints)
    |> apply_kaios_feature_phone_override(os)
    |> apply_android_feature_phone_upgrade(os)
    |> apply_tv_heuristics(ua, os, client)
    |> apply_vr_wearable_heuristic(ua, os)
    |> apply_chrome_android_heuristic(ua, os, client)
    |> apply_mobile_os_heuristics(ua, hints, os, client)
    |> apply_desktop_heuristics(ua, hints, os, client)
  end

  defp apply_vr_wearable_heuristic(%Result.Device{type: :unknown} = dev, ua, %Result.OS{
         name: "Android"
       })
       when ua != "" do
    if Elixir.Regex.match?(~r/Mobile VR/i, ua), do: %{dev | type: "wearable"}, else: dev
  end

  defp apply_vr_wearable_heuristic(dev, _ua, _os), do: dev

  defp apply_kaios_feature_phone_override(%Result.Device{} = dev, %Result.OS{name: "KaiOS"}) do
    %{dev | type: "feature phone"}
  end

  defp apply_kaios_feature_phone_override(dev, _os), do: dev

  defp apply_android_feature_phone_upgrade(
         %Result.Device{type: "feature phone"} = dev,
         %Result.OS{name: os_name}
       )
       when is_binary(os_name) do
    if OS.family(os_name) == "Android", do: %{dev | type: "smartphone"}, else: dev
  end

  defp apply_android_feature_phone_upgrade(dev, _os), do: dev

  @form_factor_priority [
    {"automotive", "car browser"},
    {"xr", "wearable"},
    {"watch", "wearable"},
    {"mobile", "smartphone"},
    {"tablet", "tablet"},
    {"eink", "tablet"},
    {"desktop", "desktop"}
  ]

  defp apply_form_factor_hints(%Result.Device{type: :unknown} = dev, %ClientHints{
         form_factors: factors
       })
       when factors != [] do
    downcased = MapSet.new(factors, &String.downcase/1)

    mapped =
      Enum.find_value(@form_factor_priority, :unknown, fn {key, type} ->
        if MapSet.member?(downcased, key), do: type, else: nil
      end)

    %{dev | type: mapped}
  end

  defp apply_form_factor_hints(dev, _hints), do: dev

  defp apply_tv_heuristics(%Result.Device{type: :unknown} = dev, ua, os, client) do
    if tv_indicator?(ua, os, client), do: %{dev | type: "tv"}, else: dev
  end

  defp apply_tv_heuristics(%Result.Device{type: type} = dev, ua, os, client)
       when type in ["smartphone", "tablet"] do
    if tv_indicator?(ua, os, client) and tv_override_candidate?(dev, ua, os),
      do: %{dev | type: "tv"},
      else: dev
  end

  defp apply_tv_heuristics(dev, _ua, _os, _client), do: dev

  defp tv_override_candidate?(dev, ua, os) do
    dev.model == :unknown or
      (dev.model == "Smart TV" and dev.brand != "FRESH") or
      (ua != "" and String.contains?(ua, "YaBrowser/") and String.contains?(ua, "TV")) or
      match?(%Result.OS{name: name} when name in ["Whale OS", "Opera TV", "VIDAA"], os) or
      (dev.brand == "EKO" and match?(%Result.OS{name: "Android TV"}, os))
  end

  defp tv_indicator?(ua, os, client) do
    tv_os?(os) or tv_browser?(client) or client_name(client) == "Redline" or
      (ua != "" and Elixir.Regex.match?(@tv_ua_pattern, ua))
  end

  defp tv_browser?(%Result.Client{name: name}), do: MapSet.member?(@tv_browser_names, name)
  defp tv_browser?(:unknown), do: false

  defp apply_chrome_android_heuristic(
         %Result.Device{type: :unknown} = dev,
         ua,
         %Result.OS{name: "Android", version: ver},
         %Result.Client{type: "browser", name: client_name}
       ) do
    major = android_major_version(ver)

    case infer_chrome_android_type(ua, client_name, major) do
      nil -> dev
      type -> %{dev | type: type}
    end
  end

  defp apply_chrome_android_heuristic(dev, _ua, _os, _client), do: dev

  defp infer_chrome_android_type(_ua, _client_name, major) when is_integer(major) and major < 2,
    do: "smartphone"

  defp infer_chrome_android_type(_ua, _client_name, 3), do: "tablet"
  defp infer_chrome_android_type(_ua, "Chrome Mobile", _major), do: "smartphone"
  defp infer_chrome_android_type(_ua, "Android Browser", 4), do: nil

  defp infer_chrome_android_type(ua, client_name, major) do
    if android_v4_or_unknown?(major) and Elixir.Regex.match?(@android_mobile_pattern, ua) do
      "smartphone"
    else
      infer_chrome_android_tablet_type(ua, client_name, major)
    end
  end

  defp infer_chrome_android_tablet_type(ua, client_name, major) do
    cond do
      android_v4_or_unknown?(major) and client_name in ["Chrome", "Chrome Webview", "Opera"] ->
        "tablet"

      desktop_browser_ua_on_android?(ua) ->
        "tablet"

      Elixir.Regex.match?(@android_tablet_pattern, ua) ->
        "tablet"

      true ->
        nil
    end
  end

  defp android_v4_or_unknown?(nil), do: true
  defp android_v4_or_unknown?(major) when is_integer(major), do: major >= 4

  defp desktop_browser_ua_on_android?(ua) do
    String.contains?(ua, "Windows NT") and not String.contains?(ua, "Mobile")
  end

  defp android_major_version(:unknown), do: nil

  defp android_major_version(ver) when is_binary(ver) do
    case Integer.parse(ver) do
      {major, _} -> major
      :error -> nil
    end
  end

  defp apply_mobile_os_heuristics(%Result.Device{type: :unknown} = dev, ua, hints, os, client) do
    os_name = os_name(os)
    os_major = if match?(%Result.OS{}, os), do: android_major_version(os.version), else: nil
    client_name = client_name(client)
    client_type = client_type(client)

    inferred =
      infer_mobile_type(os_name, os_major, client_name, client_type, ua, hints) ||
        infer_tablet_type(os_name, ua) ||
        infer_puffin_type(ua)

    if inferred, do: %{dev | type: inferred}, else: dev
  end

  defp apply_mobile_os_heuristics(dev, _ua, _hints, _os, _client), do: dev

  defp infer_mobile_type(os_name, _major, _client_name, _ct, _ua, _hints)
       when os_name in ["KaiOS", "Java ME"],
       do: "feature phone"

  defp infer_mobile_type("BlackBerry OS", _major, _client_name, client_type, ua, _hints)
       when client_type != "mobile app" or ua != "bPod",
       do: "smartphone"

  defp infer_mobile_type(_os_name, _major, "Spotify", _ct, ua, _hints) when ua != "" do
    cond do
      String.contains?(ua, "-mobile") -> "smartphone"
      String.contains?(ua, "-tablet") -> "tablet"
      true -> nil
    end
  end

  defp infer_mobile_type("Android", major, client_name, client_type, ua, hints)
       when ua != "" do
    cond do
      not (client_name in ["Android Browser", "Baidu Box App"] and major == 4) and
        android_v4_or_unknown?(major) and Elixir.Regex.match?(@android_mobile_pattern, ua) ->
        "smartphone"

      hints.mobile == true and client_type != "mobile app" ->
        "smartphone"

      true ->
        nil
    end
  end

  defp infer_mobile_type(_os_name, _major, _client_name, client_type, ua, %ClientHints{
         mobile: true
       })
       when ua != "" and client_type != "mobile app",
       do: "smartphone"

  defp infer_mobile_type(_os_name, _major, _client_name, _ct, _ua, _hints), do: nil

  defp infer_puffin_type(ua) when ua != "" do
    cond do
      Elixir.Regex.match?(@puffin_mobile_pattern, ua) -> "smartphone"
      Elixir.Regex.match?(@puffin_tablet_pattern, ua) -> "tablet"
      true -> nil
    end
  end

  defp infer_puffin_type(_ua), do: nil

  defp client_type(%Result.Client{type: type}), do: type
  defp client_type(:unknown), do: :unknown

  defp infer_tablet_type("Android", ua) do
    if Elixir.Regex.match?(@android_tablet_pattern, ua), do: "tablet", else: nil
  end

  defp infer_tablet_type(os_name, ua) when os_name in ["Windows", "Windows RT"] and ua != "" do
    if Elixir.Regex.match?(@touch_windows_pattern, ua), do: "tablet", else: nil
  end

  defp infer_tablet_type("GNU/Linux", ua) when ua != "" do
    if Elixir.Regex.match?(~r/Tablet browser/i, ua), do: "tablet", else: nil
  end

  defp infer_tablet_type(_os_name, _ua), do: nil

  defp os_name(%Result.OS{name: name}), do: name
  defp os_name(:unknown), do: :unknown

  defp client_name(%Result.Client{name: name}), do: name
  defp client_name(:unknown), do: :unknown

  defp apply_desktop_heuristics(%Result.Device{} = dev, ua, hints, os, client) do
    os_name = os_name(os)
    client_name = client_name(client)

    cond do
      explicit_desktop_ua?(dev, os_name, ua) ->
        %{dev | type: "desktop"}

      dev.type != :unknown ->
        dev

      hints.mobile != false and Client.mobile_only_browser?(client_name) ->
        dev

      desktop_os_or_mac?(dev.brand, os_name, hints.mobile) ->
        %{dev | type: "desktop"}

      true ->
        dev
    end
  end

  defp explicit_desktop_ua?(dev, os_name, ua) when ua != "" do
    (dev.type == :unknown or OS.desktop_os?(os_name)) and
      Elixir.Regex.match?(@desktop_token_pattern, ua)
  end

  defp explicit_desktop_ua?(_dev, _os_name, _ua), do: false

  defp desktop_os_or_mac?("Apple", "Mac", _mobile), do: true
  defp desktop_os_or_mac?(_brand, os_name, mobile), do: OS.desktop_os?(os_name) and mobile != true

  defp finalize_device(%Result.Device{type: :unknown, brand: :unknown, model: :unknown}),
    do: :unknown

  defp finalize_device(%Result.Device{} = dev), do: dev
end
