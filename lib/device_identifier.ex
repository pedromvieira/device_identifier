defmodule DeviceIdentifier do
  @moduledoc """
  High-performance, Apache 2.0–licensed Elixir User-Agent and Client Hints parser
  with drop-in `UAInspector` API parity.

  Compiled Matomo YAML regex databases are held in `:persistent_term` via
  `DeviceIdentifier.Store` for zero-copy concurrent reads across all processes.
  """

  alias DeviceIdentifier.{ClientHints, Regex, Result, RuleIndex, Store}
  alias DeviceIdentifier.Parsers.{Bot, Client, Device, OS}

  @type headers :: [{String.t(), String.t()}] | map() | ClientHints.t()

  @doc """
  Parses a User-Agent string (and optional HTTP headers / Client Hints).

  Returns `%DeviceIdentifier.Result.Bot{}` if a bot is detected, or
  `%DeviceIdentifier.Result{}` otherwise.

  ## Examples

      iex> bot = DeviceIdentifier.parse("Googlebot/2.1 (+http://www.google.com/bot.html)")
      iex> bot.name
      "Googlebot"

      iex> res = DeviceIdentifier.parse("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36")
      iex> {res.os.name, res.client.name, res.device.type}
      {"Windows", "Chrome", "desktop"}

  """
  @spec parse(String.t() | nil, headers()) :: Result.t() | Result.Bot.t()
  def parse(ua, headers \\ [])

  def parse(nil, headers) when headers in [[], %{}], do: %Result{user_agent: nil}
  def parse("", headers) when headers in [[], %{}], do: %Result{user_agent: ""}

  def parse(ua, headers) when is_binary(ua) or is_nil(ua) do
    case Store.get() do
      nil ->
        %Result{user_agent: ua}

      db ->
        ua_str = sanitize_ua(ua)
        db = RuleIndex.prepare(db, ua_str)

        case Bot.parse(ua_str, db) do
          %Result.Bot{} = bot -> %{bot | user_agent: ua}
          :nomatch -> parse_with_db(ua, ua_str, headers, db)
        end
    end
  end

  @doc """
  Parses a User-Agent string (and optional HTTP headers / Client Hints) as a
  non-bot client, device, and operating system (skipping bot detection).

  ## Examples

      iex> res = DeviceIdentifier.parse_client("Googlebot/2.1 (+http://www.google.com/bot.html)")
      iex> match?(%DeviceIdentifier.Result{}, res)
      true

  """
  @spec parse_client(String.t() | nil, headers()) :: Result.t()
  def parse_client(ua, headers \\ [])

  def parse_client(nil, headers) when headers in [[], %{}], do: %Result{user_agent: nil}
  def parse_client("", headers) when headers in [[], %{}], do: %Result{user_agent: ""}

  def parse_client(ua, headers) when is_binary(ua) or is_nil(ua) do
    case Store.get() do
      nil ->
        %Result{user_agent: ua}

      db ->
        ua_str = sanitize_ua(ua)
        parse_with_db(ua, ua_str, headers, RuleIndex.prepare(db, ua_str))
    end
  end

  @doc """
  Checks whether a User-Agent string or parsed result represents a known bot.

  ## Examples

      iex> DeviceIdentifier.bot?("Googlebot/2.1 (+http://www.google.com/bot.html)")
      true

      iex> DeviceIdentifier.bot?("Mozilla/5.0 (Windows NT 10.0; Win64; x64)")
      false

      iex> DeviceIdentifier.bot?(nil)
      false

  """
  @spec bot?(String.t() | nil | Result.t() | Result.Bot.t()) :: boolean()
  def bot?(%Result.Bot{}), do: true
  def bot?(%Result{}), do: false
  def bot?(nil), do: false
  def bot?(""), do: false
  def bot?(ua) when is_binary(ua), do: bot?(ua, [])

  @doc """
  Checks whether a User-Agent string and HTTP headers represent a known bot.

  ## Examples

      iex> DeviceIdentifier.bot?("Googlebot/2.1", [])
      true

  """
  @spec bot?(String.t() | nil, headers()) :: boolean()
  def bot?(nil, _headers), do: false
  def bot?("", _headers), do: false

  def bot?(ua, _headers) when is_binary(ua) do
    case Store.get() do
      nil -> false
      db -> match?(%Result.Bot{}, Bot.parse(sanitize_ua(ua), db))
    end
  end

  @doc """
  Checks whether a User-Agent string or parsed result represents a desktop device.

  ## Examples

      iex> DeviceIdentifier.desktop?("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36")
      true

      iex> DeviceIdentifier.desktop?("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)")
      false

  """
  @spec desktop?(String.t() | nil | Result.t() | Result.Bot.t()) :: boolean()
  def desktop?(%Result.Bot{}), do: false
  def desktop?(%Result{} = result), do: Device.desktop?(result)
  def desktop?(nil), do: false
  def desktop?(""), do: false
  def desktop?(ua) when is_binary(ua), do: desktop?(parse(ua, []))

  @doc """
  Checks whether a User-Agent string and HTTP headers represent a desktop device.

  ## Examples

      iex> DeviceIdentifier.desktop?("Mozilla/5.0 (X11; Linux x86_64) Chrome/124.0.0.0", [])
      true

  """
  @spec desktop?(String.t() | nil, headers()) :: boolean()
  def desktop?(ua, headers) when ua in [nil, ""] and headers in [[], %{}], do: false
  def desktop?(ua, headers) when is_binary(ua) or is_nil(ua), do: desktop?(parse(ua, headers))

  @doc """
  Checks whether a User-Agent string or parsed result represents a mobile device.

  ## Examples

      iex> DeviceIdentifier.mobile?("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15")
      true

      iex> DeviceIdentifier.mobile?("Mozilla/5.0 (Windows NT 10.0; Win64; x64)")
      false

  """
  @spec mobile?(String.t() | nil | Result.t() | Result.Bot.t()) :: boolean()
  def mobile?(%Result.Bot{}), do: false
  def mobile?(%Result{} = result), do: Device.mobile?(result)
  def mobile?(nil), do: false
  def mobile?(""), do: false
  def mobile?(ua) when is_binary(ua), do: mobile?(parse(ua, []))

  @doc """
  Checks whether a User-Agent string and HTTP headers represent a mobile device.

  ## Examples

      iex> DeviceIdentifier.mobile?("Mozilla/5.0 (Linux; Android 14; Pixel 8) Mobile Safari/537.36", [])
      true

  """
  @spec mobile?(String.t() | nil, headers()) :: boolean()
  def mobile?(ua, headers) when ua in [nil, ""] and headers in [[], %{}], do: false
  def mobile?(ua, headers) when is_binary(ua) or is_nil(ua), do: mobile?(parse(ua, headers))

  @doc """
  Checks whether a User-Agent string or parsed result is an HbbTV device.

  Returns the detected HbbTV version string, or `false` if not detected.

  ## Examples

      iex> DeviceIdentifier.hbbtv?("Opera/9.80 (Linux mips; HbbTV/1.2.1 (; Philips; ; ; ; ); CE-HTML/1.0)")
      "1.2.1"

      iex> DeviceIdentifier.hbbtv?("Mozilla/5.0")
      false

  """
  @spec hbbtv?(String.t() | nil | Result.t() | Result.Bot.t()) :: false | String.t()
  def hbbtv?(%Result{user_agent: ua}), do: Device.hbbtv_version(ua)
  def hbbtv?(%Result.Bot{user_agent: ua}), do: Device.hbbtv_version(ua)
  def hbbtv?(ua), do: Device.hbbtv_version(ua)

  @doc """
  Returns `true` when the compiled regex database is loaded and ready for queries.

  ## Examples

      iex> is_boolean(DeviceIdentifier.ready?())
      true

  """
  @spec ready?() :: boolean()
  defdelegate ready?, to: Store

  @doc """
  Reloads and recompiles the Matomo YAML regex database atomically.
  """
  @spec reload() :: :ok | {:error, term()}
  defdelegate reload, to: Store

  @doc """
  Returns the currently loaded Matomo database version string (e.g. `"6.5.0"`),
  or `:unknown` if no database is loaded.

  ## Examples

      iex> version = DeviceIdentifier.database_version()
      iex> is_binary(version) or version == :unknown
      true

  """
  @spec database_version() :: String.t() | :unknown
  defdelegate database_version, to: Store

  @doc """
  Returns metadata (`:version`, `:source_url`, `:synced_at`) for the loaded database,
  or `:unknown` if no database is loaded.
  """
  @spec database_info() :: map() | :unknown
  defdelegate database_info, to: Store

  defp parse_with_db(raw_ua, ua_str, headers, db) do
    hints = ClientHints.from_headers(headers)
    {os, os_family} = OS.parse(ua_str, hints, db)
    {client, browser_family} = Client.parse(ua_str, hints, db)
    device = Device.parse(ua_str, hints, os, client, db)

    %Result{
      user_agent: raw_ua,
      browser_family: browser_family,
      client: client,
      device: device,
      os: os,
      os_family: os_family
    }
  end

  defp sanitize_ua(nil), do: ""
  defp sanitize_ua(ua) when is_binary(ua), do: Regex.sanitize_utf8(ua)
end
