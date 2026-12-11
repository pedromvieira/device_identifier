defmodule DeviceIdentifier.Parsers.OS do
  @moduledoc """
  Pure, stateless operating system parser combining Matomo's `oss.yml` rules,
  CPU architecture detection, OS family mapping, and Client Hints overrides.
  """

  alias DeviceIdentifier.{ClientHints, Compiler, Regex, Result, RuleIndex}

  @os_families %{
    "Windows" => "Windows",
    "Wear OS" => "Android",
    "PureOS" => "GNU/Linux",
    "OSF1" => "Unix",
    "TmaxOS" => "GNU/Linux",
    "Raspberry Pi OS" => "GNU/Linux",
    "ArcaOS" => "IBM",
    "Rocky Linux" => "GNU/Linux",
    "tvOS" => "iOS",
    "Chrome OS" => "Chrome OS",
    "DVKBuntu" => "GNU/Linux",
    "ULTRIX" => "Unix",
    "PCLinuxOS" => "GNU/Linux",
    "GridOS" => "Android",
    "Resurrection Remix OS" => "Android",
    "SeewoOS" => "Chrome OS",
    "TencentOS" => "GNU/Linux",
    "Red Star" => "GNU/Linux",
    "FydeOS" => "Chrome OS",
    "Brew" => "Brew",
    "Sabayon" => "GNU/Linux",
    "Lumin OS" => "GNU/Linux",
    "AOSC OS" => "GNU/Linux",
    "Alpine Linux" => "GNU/Linux",
    "Symbian OS" => "Symbian",
    "WebTV" => "WebTV",
    "Google TV" => "Google TV",
    "Sirin OS" => "Android",
    "Mocor OS" => "Real-time OS",
    "Remix OS" => "Android",
    "Webian" => "GNU/Linux",
    "Roku OS" => "GNU/Linux",
    "Syllable" => "Unix",
    "FRITZ!OS" => "GNU/Linux",
    "Motorola EZX" => "GNU/Linux",
    "Haiku OS" => "BeOS",
    "Xubuntu" => "GNU/Linux",
    "Fuchsia" => "GNU/Linux",
    "Firefox OS" => "Firefox OS",
    "Joli OS" => "GNU/Linux",
    "Pardus" => "GNU/Linux",
    "OS/2" => "IBM",
    "Smartisan OS" => "Android",
    "Fenix" => "GNU/Linux",
    "HarmonyOS" => "Android",
    "BrightSignOS" => "GNU/Linux",
    "openSUSE" => "GNU/Linux",
    "ClearOS Mobile" => "Android",
    "PlayStation Portable" => "Mobile Gaming Console",
    "CentOS Stream" => "GNU/Linux",
    "EulerOS" => "GNU/Linux",
    "ViziOS" => "GNU/Linux",
    "WoPhone" => "GNU/Linux",
    "BlackBerry Tablet OS" => "BlackBerry",
    "AROS" => "AmigaOS",
    "CyanogenMod" => "Android",
    "LindowsOS" => "GNU/Linux",
    "OpenVMS" => "OpenVMS",
    "Linpus" => "GNU/Linux",
    "Debian" => "GNU/Linux",
    "AmigaOS" => "AmigaOS",
    "Sailfish OS" => "GNU/Linux",
    "Red Hat" => "GNU/Linux",
    "gNewSense" => "GNU/Linux",
    "Slackware" => "GNU/Linux",
    "Lineage OS" => "Android",
    "Android TV" => "Android",
    "Foresight Linux" => "GNU/Linux",
    "Mac" => "Mac",
    "NeXTSTEP" => "Unix",
    "GNU/Linux" => "GNU/Linux",
    "Oracle Linux" => "GNU/Linux",
    "RedOS" => "GNU/Linux",
    "watchOS" => "iOS",
    "REX" => "Real-time OS",
    "Windows CE" => "Windows Mobile",
    "Amazon Linux" => "GNU/Linux",
    "KolibriOS" => "Real-time OS",
    "MRE" => "Real-time OS",
    "Symbian OS Series 40" => "Symbian",
    "YunOS" => "Android",
    "RazoDroiD" => "Android",
    "webOS" => "Other Mobile",
    "Mageia" => "GNU/Linux",
    "RouterOS" => "GNU/Linux",
    "Lubuntu" => "GNU/Linux",
    "Nintendo Mobile" => "Mobile Gaming Console",
    "Armadillo OS" => "Android",
    "ASPLinux" => "GNU/Linux",
    "Kanotix" => "GNU/Linux",
    "Loongnix" => "GNU/Linux",
    "BlackBerry OS" => "BlackBerry",
    "Mandriva" => "GNU/Linux",
    "Qtopia" => "GNU/Linux",
    "Windows IoT" => "Windows Mobile",
    "KaiOS" => "Firefox OS",
    "Scientific Linux" => "GNU/Linux",
    "BSD" => "Unix",
    "Plasma Mobile" => "GNU/Linux",
    "Kubuntu" => "GNU/Linux",
    "Nova" => "GNU/Linux",
    "VectorLinux" => "GNU/Linux",
    "OpenWrt" => "GNU/Linux",
    "UOS" => "GNU/Linux",
    "LeafOS" => "Android",
    "Windows Phone" => "Windows Mobile",
    "ZorinOS" => "GNU/Linux",
    "Puffin OS" => "Android",
    "blackPanther OS" => "GNU/Linux",
    "Symbian^3" => "Symbian",
    "Arch Linux" => "GNU/Linux",
    "Ubuntu" => "GNU/Linux",
    "PICO OS" => "Android",
    "TiVo OS" => "GNU/Linux",
    "PlayStation" => "Gaming Console",
    "BackTrack" => "GNU/Linux",
    "Inferno" => "Unix",
    "MildWild" => "Android",
    "IRIX" => "Unix",
    "MocorDroid" => "Android",
    "Nintendo" => "Gaming Console",
    "VIDAA" => "GNU/Linux",
    "FreeBSD" => "Unix",
    "Caixa Mágica" => "GNU/Linux",
    "Zenwalk" => "GNU/Linux",
    "SerenityOS" => "GNU/Linux",
    "elementary OS" => "GNU/Linux",
    "Symbian" => "Symbian",
    "LuneOS" => "Other Mobile",
    "Knoppix" => "GNU/Linux",
    "Deepin" => "GNU/Linux",
    "palmOS" => "Other Mobile",
    "Baidu Yi" => "Android",
    "OpenHarmony" => "Android",
    "Windows RT" => "Windows Mobile",
    "Titan OS" => "Other Smart TV",
    "Whale OS" => "Other Smart TV",
    "HELIX OS" => "Android",
    "Meta Horizon" => "Android",
    "Fedora" => "GNU/Linux",
    "Liri OS" => "GNU/Linux",
    "Contiki" => "Other Mobile",
    "moonOS" => "GNU/Linux",
    "MorphOS" => "AmigaOS",
    "MTK / Nucleus" => "Real-time OS",
    "GhostBSD" => "Unix",
    "GENIX" => "Unix",
    "Opera TV" => "GNU/Linux",
    "GEOS" => "Other Mobile",
    "Raspbian" => "GNU/Linux",
    "HasCodingOS" => "GNU/Linux",
    "Azure Linux" => "GNU/Linux",
    "Mint" => "GNU/Linux",
    "NetBSD" => "Unix",
    "Coolita OS" => "GNU/Linux",
    "NEWS-OS" => "Unix",
    "Rosa" => "GNU/Linux",
    "Proxmox VE" => "GNU/Linux",
    "Tizen" => "Other Mobile",
    "Fire OS" => "Android",
    "OpenVZ" => "GNU/Linux",
    "Gentoo" => "GNU/Linux",
    "RISC OS" => "RISC OS",
    "MINIX" => "Unix",
    "Bliss OS" => "Android",
    "MeeGo" => "Other Mobile",
    "KIN OS" => "Windows Mobile",
    "SUSE" => "GNU/Linux",
    "Symbian OS Series 60" => "Symbian",
    "AIX" => "Unix",
    "Bada" => "Other Mobile",
    "RTOS & Next" => "Real-time OS",
    "HP-UX" => "Unix",
    "iPadOS" => "iOS",
    "KreaTV" => "GNU/Linux",
    "Clear Linux OS" => "GNU/Linux",
    "OpenBSD" => "Unix",
    "ThreadX" => "Real-time OS",
    "ElectroBSD" => "Unix",
    "Kali" => "GNU/Linux",
    "Orsay" => "Other Smart TV",
    "China OS" => "GNU/Linux",
    "iOS" => "iOS",
    "Xbox" => "Mobile Gaming Console",
    "Linspire" => "GNU/Linux",
    "DragonFly" => "Unix",
    "risingOS" => "Android",
    "Android" => "Android",
    "Solaris" => "Unix",
    "Chromium OS" => "Chrome OS",
    "Plan 9" => "Unix",
    "BeOS" => "BeOS",
    "Windows Mobile" => "Windows Mobile",
    "Revenge OS" => "Android",
    "Star-Blade OS" => "Unix",
    "Maemo" => "Other Mobile",
    "Turbolinux" => "GNU/Linux",
    "Java ME" => "Real-time OS",
    "Ordissimo" => "GNU/Linux",
    "CentOS" => "GNU/Linux",
    "Freebox" => "GNU/Linux"
  }

  @os_name_by_downcase Map.new(@os_families, fn {k, _v} -> {String.downcase(k), k} end)

  @desktop_families MapSet.new([
                      "AmigaOS",
                      "BeOS",
                      "Chrome OS",
                      "GNU/Linux",
                      "IBM",
                      "Mac",
                      "OpenVMS",
                      "Unix",
                      "Windows"
                    ])

  @non_desktop_os_names MapSet.new([
                          "Android TV",
                          "BrightSignOS",
                          "Coolita OS",
                          "FRITZ!OS",
                          "Freebox",
                          "KreaTV",
                          "Motorola EZX",
                          "OpenWrt",
                          "Opera TV",
                          "Plasma Mobile",
                          "Qtopia",
                          "Roku OS",
                          "RouterOS",
                          "Sailfish OS",
                          "TiVo OS",
                          "VIDAA",
                          "ViziOS",
                          "WoPhone"
                        ])

  @client_hint_platforms %{
    "android" => "Android",
    "chrome os" => "Chrome OS",
    "chromeos" => "Chrome OS",
    "chromium os" => "Chromium OS",
    "ios" => "iOS",
    "ipados" => "iPadOS",
    "linux" => "GNU/Linux",
    "mac" => "Mac",
    "macos" => "Mac",
    "windows" => "Windows",
    "windows phone" => "Windows Phone"
  }

  @lineage_android_versions %{
    "14" => "21.0",
    "13" => "20.0",
    "12.1" => "19.1",
    "12" => "19.0",
    "11" => "18.1",
    "10" => "17.0",
    "9" => "16.0",
    "8.1.0" => "15.1",
    "8.0.0" => "15.0",
    "7.1.2" => "14.1",
    "7.1.1" => "14.1"
  }

  @fire_os_android_versions %{
    "11" => "8",
    "10" => "8",
    "9" => "7",
    "7" => "6",
    "5.1" => "5",
    "5.1.1" => "5"
  }

  @arm_pattern ~r/(?:^|[^A-Z0-9])(?:arm(?:64|eabi|v[6789]|_[0-9]+)|(?<!_)arm(?:[^a-z]|$))|(?<!itunes-)apple ?tv|watch ?os|watch[0-9]+,[0-9]+|aarch64/iu
  @loongarch_pattern ~r/(?:^|[^A-Z0-9\-_])loongarch64/iu
  @mips_pattern ~r/(?:^|[^A-Z0-9\-_])mips/iu
  @superh_pattern ~r/(?:^|[^A-Z0-9\-_])(?:sh4|superh)/iu
  @sparc64_pattern ~r/(?:^|[^A-Z0-9\-_])sparc64/iu
  @x64_pattern ~r/(?:wow64|(?:^|[^A-Z0-9])(?:intel)?x64(?!\d)|win64|windows_64|amd64|x86_?64|x8664|ia64|ppc64|(?:^|[^A-Z0-9\-_])64-?bit|irix;?64)/iu
  @x86_pattern ~r/(?:^|[^A-Z0-9])(?:i[3456]86|x86|win32|windows_32|i86pc|32-?bit)/iu

  @doc """
  Parses the operating system from `ua` and `client_hints` using compiled `oss` rules.

  Returns `{os_struct, os_family}` or `{:unknown, :unknown}` when no OS is detected.

  ## Examples

      iex> db = %{
      ...>   oss: [
      ...>     %{
      ...>       regex: DeviceIdentifier.Regex.compile!("Windows NT 10"),
      ...>       name: "Windows",
      ...>       version: "10",
      ...>       versions: []
      ...>     }
      ...>   ]
      ...> }
      iex> {os, fam} = DeviceIdentifier.Parsers.OS.parse("Mozilla/5.0 (Windows NT 10.0; Win64; x64)", %DeviceIdentifier.ClientHints{}, db)
      iex> {os.name, os.version, os.platform, fam}
      {"Windows", "10", "x64", "Windows"}

  """
  @spec parse(String.t() | nil, ClientHints.t(), Compiler.database() | map()) ::
          {Result.OS.t() | :unknown, String.t() | :unknown}
  def parse(ua, %ClientHints{} = hints, %{oss: rules} = db)
      when is_binary(ua) or is_nil(ua) do
    ua_str = ua || ""
    platform = parse_platform(ua_str, hints)
    ua_os = match_ua_os(ua_str, rules, db, platform)

    ua_os
    |> apply_client_hints(hints, platform, db)
    |> finalize_os()
  end

  @doc """
  Returns the OS family for an operating system `name`, or `:unknown`.

  ## Examples

      iex> DeviceIdentifier.Parsers.OS.family("Ubuntu")
      "GNU/Linux"

      iex> DeviceIdentifier.Parsers.OS.family("NonexistentOS")
      :unknown

  """
  @spec family(String.t() | :unknown) :: String.t() | :unknown
  def family(:unknown), do: :unknown
  def family(name) when is_binary(name), do: Map.get(@os_families, name, :unknown)

  @doc """
  Returns `true` if `os_name` belongs to a desktop operating system family.

  ## Examples

      iex> DeviceIdentifier.Parsers.OS.desktop_os?("Windows")
      true

      iex> DeviceIdentifier.Parsers.OS.desktop_os?("Android")
      false

      iex> DeviceIdentifier.Parsers.OS.desktop_os?("Roku OS")
      false

  """
  @spec desktop_os?(String.t() | :unknown) :: boolean()
  def desktop_os?(:unknown), do: false

  def desktop_os?(os_name) when is_binary(os_name) do
    if MapSet.member?(@non_desktop_os_names, os_name) do
      false
    else
      fam = family(os_name)
      MapSet.member?(@desktop_families, fam)
    end
  end

  defp finalize_os(:unknown), do: {:unknown, :unknown}

  defp finalize_os(%Result.OS{name: name, platform: platform} = os) do
    final_platform =
      if platform == :unknown and name == "tvOS", do: "ARM", else: platform

    {%{os | platform: final_platform}, family(name)}
  end

  defp match_ua_os("", _rules, _db, _platform), do: :unknown

  defp match_ua_os(ua, rules, db, platform) do
    case find_matching_rule(ua, rules, db) do
      nil ->
        :unknown

      {rule, captures} ->
        %Result.OS{
          name: resolve_name(rule.name, captures),
          version: resolve_version(ua, rule, captures),
          platform: platform
        }
    end
  end

  defp find_matching_rule(ua, rules, db) do
    RuleIndex.find_rule(db, :oss, rules, ua, fn rule ->
      case Regex.match(rule.regex, ua) do
        {:match, captures} -> {rule, captures}
        :nomatch -> nil
      end
    end)
  end

  defp resolve_name(template, captures) do
    case Regex.interpolate(template, captures) do
      "" -> :unknown
      interpolated -> normalize_os_name(interpolated)
    end
  end

  defp normalize_os_name(name) do
    Map.get(@os_name_by_downcase, String.downcase(name), name)
  end

  defp resolve_version(ua, %{versions: versions} = rule, captures) when versions != [] do
    matched =
      Enum.find_value(versions, fn sub_rule ->
        case Regex.match(sub_rule.regex, ua) do
          {:match, sub_captures} -> Regex.interpolate(sub_rule.version, sub_captures)
          :nomatch -> nil
        end
      end)

    case matched do
      nil -> Regex.normalize_version(Regex.interpolate(rule.version, captures))
      ver -> Regex.normalize_version(ver)
    end
  end

  defp resolve_version(_ua, rule, captures) do
    rule.version
    |> Regex.interpolate(captures)
    |> Regex.normalize_version()
  end

  defp parse_platform(ua, %ClientHints{} = hints) do
    case hint_platform_arch(hints) do
      :unknown -> detect_ua_platform(ua, hints.model)
      arch -> arch
    end
  end

  @arch_hints [
    {"arm", "ARM"},
    {"loongarch64", "LoongArch64"},
    {"mips", "MIPS"},
    {"sh4", "SuperH"},
    {"x64", "x64"}
  ]

  defp hint_platform_arch(%ClientHints{architecture: nil}), do: :unknown

  defp hint_platform_arch(%ClientHints{architecture: arch, bitness: bitness}) do
    arch |> String.downcase() |> match_arch_hint(bitness)
  end

  defp match_arch_hint("x86", "64"), do: "x64"
  defp match_arch_hint("x86", _bitness), do: "x86"

  defp match_arch_hint(down, _bitness) do
    Enum.find_value(@arch_hints, :unknown, fn {substr, label} ->
      if String.contains?(down, substr), do: label, else: nil
    end)
  end

  defp detect_ua_platform(ua, hint_model) do
    subject = if is_binary(hint_model), do: ua <> " " <> hint_model, else: ua

    if subject == "" do
      :unknown
    else
      match_platform_patterns(subject)
    end
  end

  defp match_platform_patterns(subject) do
    patterns = [
      {@arm_pattern, "ARM"},
      {@loongarch_pattern, "LoongArch64"},
      {@mips_pattern, "MIPS"},
      {@superh_pattern, "SuperH"},
      {@sparc64_pattern, "SPARC64"},
      {@x64_pattern, "x64"},
      {@x86_pattern, "x86"}
    ]

    Enum.find_value(patterns, :unknown, fn {pattern, label} ->
      if Elixir.Regex.match?(pattern, subject), do: label, else: nil
    end)
  end

  defp apply_client_hints(ua_os, %ClientHints{} = hints, platform, db) do
    ua_os
    |> apply_platform_hints(hints, platform)
    |> apply_model_os_hints(hints)
    |> apply_app_os_hints(hints, db)
  end

  defp apply_platform_hints(ua_os, %ClientHints{platform: nil}, _platform), do: ua_os

  defp apply_platform_hints(ua_os, %ClientHints{platform: hint_plat} = hints, platform) do
    cond do
      String.downcase(hint_plat) in ["", "unknown"] ->
        ua_os

      chromebook_android_container?(ua_os, hints) ->
        %Result.OS{name: "Chrome OS", version: :unknown, platform: platform}

      true ->
        hint_name = map_hint_os_name(hint_plat, ua_os)
        hint_version = resolve_hint_version(hint_name, hints.platform_version, ua_os)
        merge_hint_os(ua_os, hint_name, hint_version, hints.platform_version, platform)
    end
  end

  defp chromebook_android_container?(
         %Result.OS{name: os_name},
         %ClientHints{platform: plat, model: model}
       )
       when os_name in ["GNU/Linux", "Android", "Chrome OS"] and is_binary(plat) and
              is_binary(model) do
    String.downcase(plat) == "android" and Elixir.Regex.match?(~r/^[a-z][a-z0-9_-]{2,}$/, model)
  end

  defp chromebook_android_container?(_ua_os, _hints), do: false

  defp apply_model_os_hints(ua_os, %ClientHints{model: model}) when is_binary(model) do
    if String.contains?(model, "LeafOS") do
      %Result.OS{
        name: "LeafOS",
        version: :unknown,
        platform: if(match?(%Result.OS{}, ua_os), do: ua_os.platform, else: :unknown)
      }
    else
      ua_os
    end
  end

  defp apply_model_os_hints(ua_os, _hints), do: ua_os

  defp apply_app_os_hints(
         %Result.OS{name: "Android"} = ua_os,
         %ClientHints{app: "org.lineageos.jelly"},
         _db
       ) do
    %Result.OS{
      name: "Lineage OS",
      version: Map.get(@lineage_android_versions, ua_os.version, :unknown),
      platform: ua_os.platform
    }
  end

  defp apply_app_os_hints(
         %Result.OS{name: "Android"} = ua_os,
         %ClientHints{app: "org.mozilla.tv.firefox"},
         _db
       ) do
    %Result.OS{
      name: "Fire OS",
      version: Map.get(@fire_os_android_versions, ua_os.version, :unknown),
      platform: ua_os.platform
    }
  end

  defp apply_app_os_hints(
         %Result.OS{name: "iPadOS"} = ua_os,
         %ClientHints{app: "every.browser.inc"},
         _db
       ) do
    %Result.OS{name: "Android", version: :unknown, platform: ua_os.platform}
  end

  defp apply_app_os_hints(ua_os, %ClientHints{app: app}, db)
       when is_binary(app) and app not in ["com.tv.browser.open", "com.qjy.browser"] do
    if android_hint_app?(app, db) and windows_os?(ua_os) do
      %Result.OS{name: "Android", version: :unknown, platform: ua_os.platform}
    else
      ua_os
    end
  end

  defp apply_app_os_hints(ua_os, _hints, _db), do: ua_os

  defp android_hint_app?(app, db) do
    hint_apps = Map.get(db, :hint_apps, %{})
    hint_browsers = Map.get(db, :hint_browsers, %{})

    (Map.has_key?(hint_apps, app) or Map.has_key?(hint_browsers, app)) and
      String.contains?(app, ".")
  end

  defp windows_os?(%Result.OS{name: "Windows"}), do: true
  defp windows_os?(_other), do: false

  defp map_hint_os_name(hint_plat, ua_os) do
    key = String.downcase(hint_plat)

    case {key, ua_os} do
      {"linux", %Result.OS{name: name}}
      when name in ["Android", "Fire OS", "HarmonyOS", "Meta Horizon"] ->
        name

      {"linux", %Result.OS{name: name}} when name in ["Chrome OS", "Chromium OS"] ->
        name

      {"linux", %Result.OS{name: name}} when is_binary(name) ->
        if family(name) == "GNU/Linux", do: name, else: "GNU/Linux"

      _ ->
        Map.get(@client_hint_platforms, key, hint_plat)
    end
  end

  defp resolve_hint_version("Windows", pv, _ua_os) when is_binary(pv) do
    map_windows_platform_version(pv)
  end

  defp resolve_hint_version("Android", pv, %Result.OS{name: "Android", version: ver})
       when is_binary(pv) do
    norm = clean_hint_version(pv)
    if norm == :unknown, do: ver, else: norm
  end

  defp resolve_hint_version("Android", pv, _ua_os) when is_binary(pv) do
    clean_hint_version(pv)
  end

  defp resolve_hint_version(name, pv, _ua_os)
       when name in ["GNU/Linux", "Chrome OS", "Chromium OS"] and is_binary(pv) do
    normalize_non_zero_version(pv)
  end

  defp resolve_hint_version(_name, pv, _ua_os) when is_binary(pv) do
    clean_hint_version(pv)
  end

  defp resolve_hint_version("Chromium OS", nil, %Result.OS{name: "Chrome OS", version: ver}),
    do: ver

  defp resolve_hint_version(name, nil, %Result.OS{name: name, version: ver}), do: ver
  defp resolve_hint_version(_name, nil, _ua_os), do: :unknown

  defp clean_hint_version(pv) do
    if Elixir.Regex.match?(~r/^\d+(?:[._]\d+)*$/u, String.trim(pv)) do
      Regex.normalize_version(pv)
    else
      :unknown
    end
  end

  defp map_windows_platform_version(pv) do
    parts = String.split(pv, ".")
    major = parts |> List.first() |> parse_int_or_zero()
    minor = parts |> Enum.at(1, "0") |> parse_int_or_zero()
    windows_version_from_major_minor(major, minor)
  end

  defp windows_version_from_major_minor(major, _minor) when major >= 13, do: "11"
  defp windows_version_from_major_minor(major, _minor) when major >= 1, do: "10"
  defp windows_version_from_major_minor(0, 3), do: "8.1"
  defp windows_version_from_major_minor(0, 2), do: "8"
  defp windows_version_from_major_minor(0, 1), do: "7"
  defp windows_version_from_major_minor(_major, _minor), do: :unknown

  defp normalize_non_zero_version(pv) do
    case clean_hint_version(pv) do
      "0.0.0" -> :unknown
      "0" -> :unknown
      other -> other
    end
  end

  defp parse_int_or_zero(str) do
    case Integer.parse(str) do
      {num, _} -> num
      :error -> 0
    end
  end

  defp merge_hint_os(%Result.OS{name: name} = ua_os, hint_name, hint_version, _pv, platform)
       when name in ["HarmonyOS", "Fire OS", "PICO OS", "Android TV", "Meta Horizon"] and
              hint_name == "Android" do
    final_version =
      if name in ["HarmonyOS", "Fire OS", "PICO OS"] or hint_version == :unknown,
        do: ua_os.version,
        else: hint_version

    %{ua_os | version: final_version, platform: platform}
  end

  defp merge_hint_os(
         %Result.OS{name: "Windows", version: ua_ver} = _ua_os,
         "Windows",
         :unknown,
         "0.0.0",
         platform
       )
       when ua_ver in ["7", "8", "8.1"] do
    %Result.OS{name: "Windows", version: ua_ver, platform: platform}
  end

  defp merge_hint_os(%Result.OS{} = ua_os, hint_name, hint_version, pv, platform) do
    final_version =
      if hint_version == :unknown and ua_os.name == hint_name and not is_binary(pv) do
        ua_os.version
      else
        hint_version
      end

    %Result.OS{name: hint_name, version: final_version, platform: platform}
  end

  defp merge_hint_os(:unknown, hint_name, hint_version, _pv, platform) do
    %Result.OS{name: hint_name, version: hint_version, platform: platform}
  end
end
