defmodule DeviceIdentifier.CPE do
  @moduledoc """
  Opt-in, pure NVD CPE 2.3 (Common Platform Enumeration) generator for
  `%DeviceIdentifier.Result{}` structs.

  Keeps `%DeviceIdentifier.Result{}` untouched for strict `UAInspector` parity,
  while allowing callers to derive canonical 13-field CPE 2.3 Well-Formed Name
  (WFN) strings and structured CPE entries on demand via `from_result/2`.

  Only curated, NVD-verified vendor/product mappings are emitted. Unmapped
  obscure operating systems, browsers, or apps intentionally return `:unknown`
  rather than fabricating unverified CPE identifiers.
  """

  alias DeviceIdentifier.Result

  defmodule Entry do
    @moduledoc """
    Represents a resolved NVD CPE 2.3 entry for an OS or client component.

    Unresolved attributes (`:version`, `:target_sw`, `:target_hw`) default to
    `:unknown` (never `nil`) and serialize as `*` in canonical WFN strings.
    """

    @type part :: :o | :a | :h

    @type t :: %__MODULE__{
            cpe: String.t(),
            part: part(),
            vendor: String.t(),
            product: String.t(),
            version: String.t() | :unknown,
            target_sw: String.t() | :unknown,
            target_hw: String.t() | :unknown
          }

    defstruct cpe: "",
              part: :a,
              vendor: "",
              product: "",
              version: :unknown,
              target_sw: :unknown,
              target_hw: :unknown
  end

  @type cpe_pair :: %{os: Entry.t() | :unknown, client: Entry.t() | :unknown}
  @type format_option :: {:format, :wfn | :compact}

  @windows_version_products %{
    "11" => "windows_11",
    "10" => "windows_10",
    "10.0" => "windows_10",
    "8.1" => "windows_8.1",
    "8" => "windows_8",
    "7" => "windows_7",
    "vista" => "windows_vista",
    "xp" => "windows_xp",
    "2000" => "windows_2000",
    "nt" => "windows_nt",
    "server 2003" => "windows_server_2003",
    "me" => "windows_me",
    "98" => "windows_98",
    "95" => "windows_95",
    "3.1" => "windows_3.1",
    "ce" => "windows_ce"
  }

  @os_static_mappings %{
    "iOS" => {"apple", "iphone_os"},
    "iPadOS" => {"apple", "ipados"},
    "tvOS" => {"apple", "tvos"},
    "watchOS" => {"apple", "watchos"},
    "Windows Phone" => {"microsoft", "windows_phone"},
    "Windows Mobile" => {"microsoft", "windows_mobile"},
    "Windows RT" => {"microsoft", "windows_rt"},
    "Windows CE" => {"microsoft", "windows_ce"},
    "Android" => {"google", "android"},
    "Android TV" => {"google", "android"},
    "Chrome OS" => {"google", "chrome_os"},
    "Chromium OS" => {"google", "chrome_os"},
    "GNU/Linux" => {"linux", "linux_kernel"},
    "Ubuntu" => {"canonical", "ubuntu_linux"},
    "Debian" => {"debian", "debian_linux"},
    "Fedora" => {"fedoraproject", "fedora"},
    "CentOS" => {"centos", "centos"},
    "CentOS Stream" => {"centos", "centos"},
    "Red Hat" => {"redhat", "enterprise_linux"},
    "openSUSE" => {"opensuse", "opensuse"},
    "Arch Linux" => {"archlinux", "arch_linux"},
    "Alpine Linux" => {"alpinelinux", "alpine_linux"},
    "Mint" => {"linuxmint", "linux_mint"},
    "Gentoo" => {"gentoo", "linux"},
    "Slackware" => {"slackware", "slackware_linux"},
    "Raspbian" => {"raspbian", "raspbian"},
    "FreeBSD" => {"freebsd", "freebsd"},
    "OpenBSD" => {"openbsd", "openbsd"},
    "NetBSD" => {"netbsd", "netbsd"},
    "Solaris" => {"oracle", "solaris"},
    "AIX" => {"ibm", "aix"},
    "BlackBerry OS" => {"blackberry", "blackberry_os"},
    "BlackBerry Tablet OS" => {"blackberry", "blackberry_tablet_os"},
    "Tizen" => {"tizen", "tizen"},
    "Fire OS" => {"amazon", "fire_os"},
    "HarmonyOS" => {"huawei", "harmonyos"},
    "KaiOS" => {"kaiostech", "kaios"},
    "Symbian" => {"nokia", "symbian_os"},
    "Symbian OS" => {"nokia", "symbian_os"},
    "Symbian OS Series 60" => {"nokia", "symbian_os"},
    "Symbian^3" => {"nokia", "symbian_os"}
  }

  @client_static_mappings %{
    # Chrome variants -> google:chrome with target_sw
    "Chrome" => {"google", "chrome"},
    "Chrome Mobile" => {"google", "chrome"},
    "Chrome Mobile iOS" => {"google", "chrome"},
    "Chrome Webview" => {"google", "chrome"},
    "Headless Chrome" => {"google", "chrome"},
    "Chrome Frame" => {"google", "chrome_frame"},
    "Chromium" => {"chromium", "chromium"},
    # Edge
    "Edge WebView" => {"microsoft", "edge_chromium"},
    # Safari
    "Safari" => {"apple", "safari"},
    "Mobile Safari" => {"apple", "safari"},
    "Safari Technology Preview" => {"apple", "safari"},
    # Firefox family
    "Firefox" => {"mozilla", "firefox"},
    "Firefox Mobile" => {"mozilla", "firefox"},
    "Firefox Mobile iOS" => {"mozilla", "firefox"},
    "Fennec" => {"mozilla", "firefox"},
    "Iceweasel" => {"mozilla", "firefox"},
    "Firefox Focus" => {"mozilla", "firefox_focus"},
    "Firebird" => {"mozilla", "firebird"},
    "IceCat" => {"gnu", "icecat"},
    "Waterfox" => {"waterfox", "waterfox"},
    "Pale Moon" => {"palemoon", "pale_moon"},
    "Tor Browser" => {"torproject", "tor_browser"},
    # Internet Explorer
    "Internet Explorer" => {"microsoft", "internet_explorer"},
    "IE Mobile" => {"microsoft", "internet_explorer"},
    # Opera
    "Opera" => {"opera", "opera_browser"},
    "Opera Mobile" => {"opera", "opera_browser"},
    "Opera Touch" => {"opera", "opera_browser"},
    "Opera GX" => {"opera", "opera_browser"},
    "Opera Neon" => {"opera", "opera_browser"},
    "Opera Mini" => {"opera", "opera_mini"},
    "Opera Mini iOS" => {"opera", "opera_mini"},
    # Other Browsers
    "Samsung Browser" => {"samsung", "samsung_internet"},
    "Android Browser" => {"google", "android_browser"},
    "Brave" => {"brave", "brave"},
    "Vivaldi" => {"vivaldi", "vivaldi"},
    "Yandex Browser" => {"yandex", "yandex_browser"},
    "MIUI Browser" => {"xiaomi", "mi_browser"},
    "Mi Browser" => {"xiaomi", "mi_browser"},
    "UC Browser" => {"ucweb", "uc_browser"},
    "Avast Secure Browser" => {"avast", "secure_browser"},
    "AVG Secure Browser" => {"avg", "secure_browser"},
    "Norton Private Browser" => {"norton", "private_browser"},
    "Norton Secure Browser" => {"norton", "private_browser"},
    "Maxthon" => {"maxthon", "maxthon_browser"},
    "Konqueror" => {"kde", "konqueror"},
    "GNOME Web" => {"gnome", "epiphany"},
    "QupZilla" => {"qupzilla", "qupzilla"},
    "Falkon" => {"kde", "falkon"},
    "Lynx" => {"lynx", "lynx"},
    "Elinks" => {"elinks", "elinks"},
    "BlackBerry Browser" => {"rim", "blackberry_browser"},
    "Nokia Browser" => {"nokia", "symbian_s60_browser"},
    "Nokia OSS Browser" => {"nokia", "symbian_s60_browser"},
    "Mobile Silk" => {"amazon", "silk"},
    "QtWebEngine" => {"qt", "qtwebengine"},
    "Huawei Browser" => {"huawei", "browser"},
    "Huawei Browser Mobile" => {"huawei", "browser"},
    "QQ Browser" => {"tencent", "qqbrowser"},
    "360 Secure Browser" => {"360", "360_secure_browser"},
    "Sogou Explorer" => {"sogou", "sogou_explorer"},
    "Baidu Browser" => {"baidu", "baidu_browser"},
    "Baidu Spark" => {"baidu", "spark"},
    # PIM / Mail
    "Microsoft Outlook" => {"microsoft", "outlook"},
    "Outlook Express" => {"microsoft", "outlook_express"},
    "Thunderbird" => {"mozilla", "thunderbird"},
    "SeaMonkey" => {"mozilla", "seamonkey"},
    "Lotus Notes" => {"ibm", "lotus_notes"},
    "Foxmail" => {"tencent", "foxmail"},
    "eM Client" => {"emclient", "em_client"},
    "Mailspring" => {"mailspring", "mailspring"},
    "Apple Mail" => {"apple", "mail"},
    # Mobile & Desktop Apps
    "WhatsApp" => {"whatsapp", "whatsapp"},
    "Teams" => {"microsoft", "teams"},
    "Facebook" => {"facebook", "facebook"},
    "Instagram" => {"instagram", "instagram"},
    "Instagram App" => {"instagram", "instagram"},
    "Spotify" => {"spotify", "spotify"},
    "WeChat" => {"tencent", "wechat"},
    "TikTok" => {"tiktok", "tiktok"},
    "Signal" => {"signal", "signal"},
    "LinkedIn" => {"linkedin", "linkedin"},
    "Line" => {"linecorp", "line"},
    "Microsoft Office" => {"microsoft", "office"},
    "PowerShell" => {"microsoft", "powershell"},
    "Slack" => {"slack", "slack"},
    "Discord" => {"discord", "discord"},
    "Telegram" => {"telegram", "telegram"},
    "Zoom" => {"zoom", "zoom"},
    "WPS Office" => {"kingsoft", "wps_office"},
    "Postman Desktop" => {"postman", "postman"},
    "CCleaner" => {"piriform", "ccleaner"},
    "Keeper Password Manager" => {"keepersecurity", "keeper"},
    # Libraries & CLI HTTP Clients
    "curl" => {"haxx", "curl"},
    "Wget" => {"gnu", "wget"},
    "Python Requests" => {"python", "requests"},
    "Python urllib" => {"python", "python"},
    "aiohttp" => {"aiohttp", "aiohttp"},
    "Axios" => {"axios", "axios"},
    "OkHttp" => {"squareup", "okhttp"},
    "Java" => {"oracle", "jdk"},
    "Apache HTTP Client" => {"apache", "httpclient"},
    "Jakarta Commons HttpClient" => {"apache", "httpclient"},
    "Guzzle (PHP HTTP Client)" => {"guzzlephp", "guzzle"},
    "Go-http-client" => {"golang", "go"},
    "Aria2" => {"aria2_project", "aria2"},
    "HTTPX" => {"encode", "httpx"},
    "Faraday" => {"lostisland", "faraday"},
    "Node.js" => {"nodejs", "node.js"},
    "Ruby" => {"ruby-lang", "ruby"},
    "PHP" => {"php", "php"},
    "OpenSSL" => {"openssl", "openssl"},
    # Media Players & Feed Readers
    "VLC" => {"videolan", "vlc_media_player"},
    "iTunes" => {"apple", "itunes"},
    "Windows Media Player" => {"microsoft", "windows_media_player"},
    "Kodi" => {"kodi", "kodi"},
    "Liferea" => {"liferea_project", "liferea"}
  }

  @os_target_sw %{
    "Android" => "android",
    "Android TV" => "android",
    "Fire OS" => "android",
    "HarmonyOS" => "android",
    "iOS" => "iphone_os",
    "iPadOS" => "ipados",
    "tvOS" => "tvos",
    "watchOS" => "watchos",
    "Windows" => "windows",
    "Windows RT" => "windows",
    "Windows Phone" => "windows_phone",
    "Windows Mobile" => "windows_phone",
    "Windows CE" => "windows_phone",
    "Mac" => "macos",
    "Chrome OS" => "chrome_os",
    "Chromium OS" => "chrome_os",
    "FreeBSD" => "freebsd",
    "OpenBSD" => "openbsd",
    "NetBSD" => "netbsd"
  }

  @client_sw_fallbacks %{
    "Chrome Mobile iOS" => "iphone_os",
    "Firefox Mobile iOS" => "iphone_os",
    "Opera Mini iOS" => "iphone_os",
    "Mobile Safari" => "iphone_os",
    "Chrome Webview" => "android",
    "Chrome Mobile" => "android",
    "Android Browser" => "android",
    "Firefox Mobile" => "android",
    "Opera Mobile" => "android",
    "Opera Mini" => "android",
    "Samsung Browser" => "android",
    "IE Mobile" => "windows_phone"
  }

  @target_hw_map %{
    "x64" => "x64",
    "x86" => "x86",
    "ARM" => "arm",
    "MIPS" => "mips",
    "SPARC64" => "sparc64",
    "LoongArch64" => "loongarch64",
    "SuperH" => "sh4"
  }

  @linux_target_sw_families MapSet.new(["GNU/Linux"])

  @doc """
  Generates opt-in NVD CPE 2.3 entries for the `:os` and `:client` fields of a
  parsed `%DeviceIdentifier.Result{}`.

  Returns `%{os: :unknown, client: :unknown}` for `%DeviceIdentifier.Result.Bot{}`,
  `:unknown`, or `nil`, as well as `:unknown` individually for unmapped products.

  ## Options

    * `:format` - `:wfn` (default) for canonical 13-field CPE 2.3 WFN strings
      (`cpe:2.3:<part>:<vendor>:<product>:<version>:*:*:*:*:<target_sw>:<target_hw>:*`),
      or `:compact` for short form (`cpe:2.3:<part>:<vendor>:<product>[:<version>]`).

  ## Examples

      iex> res = %DeviceIdentifier.Result{
      ...>   os: %DeviceIdentifier.Result.OS{name: "Mac", version: "14.4.1", platform: "ARM"},
      ...>   os_family: "Mac",
      ...>   client: %DeviceIdentifier.Result.Client{type: "browser", name: "Chrome", version: "124.0.0.0", engine: "Blink"}
      ...> }
      iex> cpes = DeviceIdentifier.CPE.from_result(res)
      iex> cpes.os.cpe
      "cpe:2.3:o:apple:macos:14.4.1:*:*:*:*:*:arm:*"
      iex> cpes.client.cpe
      "cpe:2.3:a:google:chrome:124.0.0.0:*:*:*:*:macos:arm:*"

      iex> bot = %DeviceIdentifier.Result.Bot{name: "Googlebot"}
      iex> DeviceIdentifier.CPE.from_result(bot)
      %{os: :unknown, client: :unknown}

  """
  @spec from_result(Result.t() | Result.Bot.t() | :unknown | nil, [format_option()]) ::
          cpe_pair()
  def from_result(result, opts \\ [])

  def from_result(%Result{} = result, opts) do
    %{
      os: build_os_entry(result.os, opts),
      client: build_client_entry(result.client, result.os, result.os_family, opts)
    }
  end

  def from_result(%Result.Bot{}, _opts), do: %{os: :unknown, client: :unknown}
  def from_result(:unknown, _opts), do: %{os: :unknown, client: :unknown}
  def from_result(nil, _opts), do: %{os: :unknown, client: :unknown}

  @doc """
  Formats a `%DeviceIdentifier.CPE.Entry{}` (without modifying it) into a
  CPE 2.3 string in `:wfn` (canonical 13-field) or `:compact` format.

  ## Examples

      iex> entry = %DeviceIdentifier.CPE.Entry{
      ...>   part: :a,
      ...>   vendor: "microsoft",
      ...>   product: "edge_chromium",
      ...>   version: "124.0.0.0",
      ...>   target_sw: "windows",
      ...>   target_hw: "x64"
      ...> }
      iex> DeviceIdentifier.CPE.format_cpe(entry)
      "cpe:2.3:a:microsoft:edge_chromium:124.0.0.0:*:*:*:*:windows:x64:*"
      iex> DeviceIdentifier.CPE.format_cpe(entry, format: :compact)
      "cpe:2.3:a:microsoft:edge_chromium:124.0.0.0"

  """
  @spec format_cpe(Entry.t(), [format_option()]) :: String.t()
  def format_cpe(%Entry{} = entry, opts \\ []) do
    format = Keyword.get(opts, :format, :wfn)
    part = Atom.to_string(entry.part)
    vendor = escape_wfn(entry.vendor)
    product = escape_wfn(entry.product)
    version = escape_wfn(entry.version)

    case format do
      :compact ->
        if entry.version == :unknown do
          "cpe:2.3:#{part}:#{vendor}:#{product}"
        else
          "cpe:2.3:#{part}:#{vendor}:#{product}:#{version}"
        end

      _wfn ->
        target_sw = escape_wfn(entry.target_sw)
        target_hw = escape_wfn(entry.target_hw)

        "cpe:2.3:#{part}:#{vendor}:#{product}:#{version}:*:*:*:*:#{target_sw}:#{target_hw}:*"
    end
  end

  @doc """
  Escapes a CPE 2.3 attribute value for WFN binding. `:unknown` and empty
  values become `"*"`, spaces become `"_"`, and special WFN characters outside
  `[A-Za-z0-9._-]` are backslash-escaped.

  ## Examples

      iex> DeviceIdentifier.CPE.escape_wfn(:unknown)
      "*"

      iex> DeviceIdentifier.CPE.escape_wfn("1.0+beta (x)")
      "1.0\\\\+beta_\\\\(x\\\\)"

  """
  @spec escape_wfn(String.t() | :unknown | nil) :: String.t()
  def escape_wfn(:unknown), do: "*"
  def escape_wfn(nil), do: "*"
  def escape_wfn(""), do: "*"

  def escape_wfn(value) when is_binary(value) do
    trimmed = String.trim(value)

    if trimmed == "" do
      "*"
    else
      trimmed
      |> String.replace(~r/\s+/u, "_")
      |> String.replace(~r/([^A-Za-z0-9._-])/u, "\\\\\\1")
    end
  end

  defp build_os_entry(:unknown, _opts), do: :unknown

  defp build_os_entry(%Result.OS{name: :unknown}, _opts), do: :unknown

  defp build_os_entry(%Result.OS{name: name, version: version, platform: platform}, opts) do
    case resolve_os_identity(name, version) do
      {:ok, vendor, product, cpe_version} ->
        entry = %Entry{
          part: :o,
          vendor: vendor,
          product: product,
          version: normalize_cpe_version(cpe_version),
          target_sw: :unknown,
          target_hw: resolve_target_hw(platform)
        }

        %{entry | cpe: format_cpe(entry, opts)}

      :unmapped ->
        :unknown
    end
  end

  defp resolve_os_identity("Mac", version) do
    product =
      case parse_major_version(version) do
        {:ok, major} when major < 11 -> "mac_os_x"
        _ -> "macos"
      end

    {:ok, "apple", product, version}
  end

  defp resolve_os_identity("Windows", version) do
    product =
      case version do
        ver when is_binary(ver) ->
          case Map.get(@windows_version_products, String.downcase(String.trim(ver))) do
            nil -> "windows"
            slug -> slug
          end

        :unknown ->
          "windows"
      end

    {:ok, "microsoft", product, :unknown}
  end

  defp resolve_os_identity(name, version) when is_binary(name) do
    case Map.get(@os_static_mappings, name) do
      {vendor, product} -> {:ok, vendor, product, version}
      nil -> :unmapped
    end
  end

  defp build_client_entry(:unknown, _os, _os_family, _opts), do: :unknown
  defp build_client_entry(%Result.Client{name: :unknown}, _os, _os_family, _opts), do: :unknown

  defp build_client_entry(%Result.Client{} = client, os, os_family, opts) do
    case resolve_client_identity(client) do
      {:ok, vendor, product} ->
        entry = %Entry{
          part: :a,
          vendor: vendor,
          product: product,
          version: normalize_cpe_version(client.version),
          target_sw: resolve_target_sw(client.name, os, os_family),
          target_hw: client_target_hw(os)
        }

        %{entry | cpe: format_cpe(entry, opts)}

      :unmapped ->
        :unknown
    end
  end

  defp resolve_client_identity(%Result.Client{name: "Microsoft Edge"} = client) do
    product =
      case {client.engine, parse_major_version(client.version)} do
        {"Blink", _} -> "edge_chromium"
        {_, {:ok, major}} when major >= 79 -> "edge_chromium"
        _ -> "edge"
      end

    {:ok, "microsoft", product}
  end

  defp resolve_client_identity(%Result.Client{name: name}) when is_binary(name) do
    case Map.get(@client_static_mappings, name) do
      {vendor, product} -> {:ok, vendor, product}
      nil -> :unmapped
    end
  end

  defp resolve_target_sw(client_name, %Result.OS{name: os_name}, os_family) do
    cond do
      os_name == :unknown ->
        Map.get(@client_sw_fallbacks, client_name, :unknown)

      Map.has_key?(@os_target_sw, os_name) ->
        Map.fetch!(@os_target_sw, os_name)

      MapSet.member?(@linux_target_sw_families, os_family) ->
        "linux"

      true ->
        Map.get(@client_sw_fallbacks, client_name, :unknown)
    end
  end

  defp resolve_target_sw(client_name, :unknown, _os_family) do
    Map.get(@client_sw_fallbacks, client_name, :unknown)
  end

  defp client_target_hw(%Result.OS{platform: platform}), do: resolve_target_hw(platform)
  defp client_target_hw(:unknown), do: :unknown

  defp resolve_target_hw(:unknown), do: :unknown

  defp resolve_target_hw(platform) when is_binary(platform),
    do: Map.get(@target_hw_map, platform, :unknown)

  defp normalize_cpe_version(:unknown), do: :unknown
  defp normalize_cpe_version(nil), do: :unknown

  defp normalize_cpe_version(ver) when is_binary(ver) do
    case String.trim(ver) do
      "" -> :unknown
      "unknown" -> :unknown
      trimmed -> trimmed
    end
  end

  defp parse_major_version(:unknown), do: :error

  defp parse_major_version(ver) when is_binary(ver) do
    case ver |> String.trim() |> Integer.parse() do
      {major, _rest} -> {:ok, major}
      :error -> :error
    end
  end
end
