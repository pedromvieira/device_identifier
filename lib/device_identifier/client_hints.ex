defmodule DeviceIdentifier.ClientHints do
  @moduledoc """
  Normalizes HTTP Client Hints (`Sec-CH-UA-*` and `X-Requested-With`) into a
  structured `%DeviceIdentifier.ClientHints{}` representation.
  """

  alias DeviceIdentifier.Regex

  @type header_pair :: {String.t() | atom(), term()}
  @type header_input :: [header_pair()] | map() | t() | nil

  @type t :: %__MODULE__{
          mobile: boolean() | nil,
          model: String.t() | nil,
          platform: String.t() | nil,
          platform_version: String.t() | nil,
          architecture: String.t() | nil,
          bitness: String.t() | nil,
          full_version: String.t() | nil,
          full_version_list: [{String.t(), String.t()}],
          brand_list: [{String.t(), String.t()}],
          app: String.t() | nil,
          form_factors: [String.t()]
        }

  defstruct mobile: nil,
            model: nil,
            platform: nil,
            platform_version: nil,
            architecture: nil,
            bitness: nil,
            full_version: nil,
            full_version_list: [],
            brand_list: [],
            app: nil,
            form_factors: []

  @doc """
  Builds a `%DeviceIdentifier.ClientHints{}` struct from Plug/Conn header lists,
  maps, or an existing `%DeviceIdentifier.ClientHints{}` struct.

  Header names are matched case-insensitively and tolerate underscores (`_`) and
  an optional `http-` prefix.

  ## Examples

      iex> hints = DeviceIdentifier.ClientHints.from_headers([
      ...>   {"Sec-CH-UA", ~s("Chromium";v="124", "Google Chrome";v="124")},
      ...>   {"Sec-CH-UA-Mobile", "?1"},
      ...>   {"Sec-CH-UA-Platform", ~s("Android")},
      ...>   {"Sec-CH-UA-Platform-Version", ~s("14.0.0")},
      ...>   {"Sec-CH-UA-Model", ~s("Pixel 8")}
      ...> ])
      iex> hints.mobile
      true
      iex> hints.platform
      "Android"
      iex> hints.model
      "Pixel 8"
      iex> hints.brand_list
      [{"Chromium", "124"}, {"Google Chrome", "124"}]

  """
  @spec from_headers(header_input()) :: t()
  def from_headers(%__MODULE__{} = hints), do: hints
  def from_headers(nil), do: %__MODULE__{}
  def from_headers([]), do: %__MODULE__{}

  def from_headers(headers) when is_map(headers) do
    headers
    |> Enum.into([])
    |> from_headers()
  end

  def from_headers(headers) when is_list(headers) do
    normalized = normalize_header_map(headers)

    %__MODULE__{
      mobile: parse_mobile(first_present(normalized, ["sec-ch-ua-mobile", "mobile"])),
      model: unquote_value(first_present(normalized, ["sec-ch-ua-model", "model"])),
      platform: unquote_value(first_present(normalized, ["sec-ch-ua-platform", "platform"])),
      platform_version:
        unquote_value(
          first_present(normalized, ["sec-ch-ua-platform-version", "platformversion"])
        ),
      architecture: unquote_value(first_present(normalized, ["sec-ch-ua-arch", "architecture"])),
      bitness: unquote_value(first_present(normalized, ["sec-ch-ua-bitness", "bitness"])),
      full_version:
        unquote_value(first_present(normalized, ["sec-ch-ua-full-version", "uafullversion"])),
      full_version_list:
        parse_brand_list_input(
          first_present(normalized, ["sec-ch-ua-full-version-list", "fullversionlist"])
        ),
      brand_list: parse_brand_list_input(first_present(normalized, ["sec-ch-ua", "brands"])),
      app: unquote_value(normalized["x-requested-with"]),
      form_factors:
        parse_form_factors_input(
          first_present(normalized, ["sec-ch-ua-form-factors", "formfactors"])
        )
    }
  end

  def from_headers(_other), do: %__MODULE__{}

  @doc """
  Parses a structured Client Hints brand list header (`Sec-CH-UA` or
  `Sec-CH-UA-Full-Version-List`) into `{brand, version}` tuples.

  ## Examples

      iex> DeviceIdentifier.ClientHints.parse_brand_list(~s("Not_A Brand";v="8", "Brave";v="120.0"))
      [{"Not_A Brand", "8"}, {"Brave", "120.0"}]

      iex> DeviceIdentifier.ClientHints.parse_brand_list(nil)
      []

  """
  @spec parse_brand_list(String.t() | nil) :: [{String.t(), String.t()}]
  def parse_brand_list(nil), do: []
  def parse_brand_list(""), do: []

  def parse_brand_list(value) when is_binary(value) do
    clean = Regex.sanitize_utf8(value)

    ~r/"([^"]+)";\s*v="([^"]*)"/
    |> Elixir.Regex.scan(clean)
    |> Enum.map(fn [_full, brand, version] -> {brand, version} end)
  end

  def parse_brand_list(_other), do: []

  defp parse_brand_list_input(value) when is_binary(value), do: parse_brand_list(value)

  defp parse_brand_list_input(list) when is_list(list) do
    Enum.flat_map(list, fn
      %{"brand" => brand, "version" => ver} when is_binary(brand) and is_binary(ver) ->
        [{Regex.sanitize_utf8(brand), Regex.sanitize_utf8(ver)}]

      {brand, ver} when is_binary(brand) and is_binary(ver) ->
        [{Regex.sanitize_utf8(brand), Regex.sanitize_utf8(ver)}]

      _ ->
        []
    end)
  end

  defp parse_brand_list_input(_other), do: []

  defp normalize_header_map(headers) do
    Enum.reduce(headers, %{}, fn
      {key, val}, acc when (is_binary(key) or is_atom(key)) and is_binary(val) ->
        Map.put(acc, normalize_key(key), val |> Regex.sanitize_utf8() |> String.trim())

      {key, val}, acc
      when (is_binary(key) or is_atom(key)) and (is_list(val) or is_boolean(val)) ->
        Map.put(acc, normalize_key(key), val)

      _other, acc ->
        acc
    end)
  end

  defp first_present(map, keys) do
    Enum.find_value(keys, &Map.get(map, &1))
  end

  defp normalize_key(key) do
    key
    |> to_string()
    |> Regex.sanitize_utf8()
    |> String.downcase()
    |> String.replace("_", "-")
    |> String.trim_leading("http-")
  end

  defp parse_mobile(val) when is_boolean(val), do: val
  defp parse_mobile(nil), do: nil

  defp parse_mobile(value) when is_binary(value) do
    case value |> unquote_value() |> to_string() |> String.downcase() do
      val when val in ["?1", "1", "true"] -> true
      val when val in ["?0", "0", "false"] -> false
      _ -> nil
    end
  end

  defp parse_mobile(_other), do: nil

  defp parse_form_factors_input(list) when is_list(list) do
    Enum.flat_map(list, fn
      item when is_binary(item) -> [Regex.sanitize_utf8(item)]
      _ -> []
    end)
  end

  defp parse_form_factors_input(val), do: parse_form_factors(val)

  defp parse_form_factors(nil), do: []
  defp parse_form_factors(""), do: []

  defp parse_form_factors(value) when is_binary(value) do
    clean = Regex.sanitize_utf8(value)

    ~r/"([^"]+)"/
    |> Elixir.Regex.scan(clean)
    |> Enum.map(fn [_full, factor] -> factor end)
  end

  defp parse_form_factors(_other), do: []

  defp unquote_value(nil), do: nil

  defp unquote_value(value) when is_binary(value) do
    trimmed =
      value
      |> Regex.sanitize_utf8()
      |> String.trim()
      |> trim_surrounding_quotes()
      |> String.trim()

    if trimmed == "", do: nil, else: trimmed
  end

  defp unquote_value(_other), do: nil

  defp trim_surrounding_quotes(<<"\"", rest::binary>>) do
    if String.ends_with?(rest, "\"") do
      binary_part(rest, 0, byte_size(rest) - 1)
    else
      "\"" <> rest
    end
  end

  defp trim_surrounding_quotes(value), do: value
end
