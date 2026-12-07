defmodule DeviceIdentifier.Regex do
  @moduledoc """
  PCRE regex compilation, boundary wrapping, capture interpolation, and version
  normalization helpers for Matomo YAML rules.
  """

  @boundary_prefix "(?:^|[^A-Z0-9\\-_]|[^A-Z0-9\\-]_|sprd-|MZ-)(?:"
  @boundary_suffix ")"

  @doc """
  Wraps a Matomo pattern fragment with Matomo's standard boundary prefix.

  ## Examples

      iex> DeviceIdentifier.Regex.wrap("Chrome/(\\\\d+)")
      "(?:^|[^A-Z0-9\\\\-_]|[^A-Z0-9\\\\-]_|sprd-|MZ-)(?:Chrome/(\\\\d+))"

  """
  @spec wrap(String.t()) :: String.t()
  def wrap(pattern) when is_binary(pattern) do
    @boundary_prefix <> pattern <> @boundary_suffix
  end

  @doc """
  Compiles a boundary-wrapped Matomo regex pattern using `:re.compile/2`.
  """
  @spec compile(String.t(), [term()]) :: {:ok, :re.mp()} | {:error, term()}
  def compile(pattern, opts \\ [:caseless, :unicode]) when is_binary(pattern) do
    pattern
    |> wrap()
    |> :re.compile(opts)
  end

  @doc """
  Compiles a boundary-wrapped Matomo regex pattern, raising `ArgumentError` on error.
  """
  @spec compile!(String.t(), [term()]) :: :re.mp()
  def compile!(pattern, opts \\ [:caseless, :unicode]) when is_binary(pattern) do
    case compile(pattern, opts) do
      {:ok, mp} ->
        mp

      {:error, reason} ->
        raise ArgumentError, "Failed to compile regex #{inspect(pattern)}: #{inspect(reason)}"
    end
  end

  @doc """
  Compiles a raw regex pattern without adding Matomo's boundary prefix.
  """
  @spec compile_raw(String.t(), [term()]) :: {:ok, :re.mp()} | {:error, term()}
  def compile_raw(pattern, opts \\ [:caseless, :unicode]) when is_binary(pattern) do
    :re.compile(pattern, opts)
  end

  @doc """
  Runs a compiled regex against `subject` and returns `{:match, captures}` or `:nomatch`.
  """
  @spec match(:re.mp(), String.t()) :: {:match, [String.t()]} | :nomatch
  def match(mp, subject) when is_binary(subject) do
    :re.run(subject, mp, [{:capture, :all, :binary}])
  end

  @doc """
  Returns `true` if `mp` matches `subject`, `false` otherwise.
  """
  @spec match?(:re.mp(), String.t()) :: boolean()
  def match?(mp, subject) when is_binary(subject) do
    :re.run(subject, mp, [{:capture, :none}]) == :match
  end

  @doc """
  Interpolates `$1`, `$2`, ... capture placeholders in `template` using `captures`
  (where index `0` is the full match and `1..n` are capture groups), trimming the result.
  """
  @spec interpolate(String.t() | nil, [String.t()]) :: String.t()
  def interpolate(nil, _captures), do: ""

  def interpolate(template, captures) when is_binary(template) and is_list(captures) do
    cap_count = length(captures)

    ~r/\$(\d+)/
    |> Regex.replace(template, fn _full, index_str ->
      index = String.to_integer(index_str)

      cond do
        index < cap_count ->
          Enum.at(captures, index, "")

        byte_size(index_str) > 1 ->
          <<first::binary-size(1), rest::binary>> = index_str
          Enum.at(captures, String.to_integer(first), "") <> rest

        true ->
          ""
      end
    end)
    |> String.trim()
  end

  @doc """
  Normalizes a Matomo version string by replacing underscores with dots and trimming
  whitespace and trailing dots. Returns `:unknown` for empty or missing versions.

  ## Examples

      iex> DeviceIdentifier.Regex.normalize_version("10_15_7")
      "10.15.7"

      iex> DeviceIdentifier.Regex.normalize_version("")
      :unknown

  """
  @spec normalize_version(String.t() | nil | :unknown) :: String.t() | :unknown
  def normalize_version(nil), do: :unknown
  def normalize_version(:unknown), do: :unknown

  def normalize_version(version) when is_binary(version) do
    normalized =
      version
      |> String.replace("_", ".")
      |> String.trim()
      |> String.trim_trailing(".")

    if normalized == "", do: :unknown, else: normalized
  end

  @doc """
  Sanitizes arbitrary binary input so invalid UTF-8 byte sequences are removed
  before running UTF-8 PCRE regexes. Valid UTF-8 strings are returned unchanged.

  ## Examples

      iex> DeviceIdentifier.Regex.sanitize_utf8("Mozilla/5.0")
      "Mozilla/5.0"

      iex> DeviceIdentifier.Regex.sanitize_utf8(<<"abc", 0xFF, 0xFE, "xyz">>)
      "abc xyz"

  """
  @spec sanitize_utf8(String.t()) :: String.t()
  def sanitize_utf8(bin) when is_binary(bin) do
    cleaned =
      if String.valid?(bin) do
        bin
      else
        bin
        |> String.chunk(:valid)
        |> Enum.filter(&String.valid?/1)
        |> Enum.join(" ")
      end

    if String.contains?(cleaned, <<0>>), do: String.replace(cleaned, <<0>>, " "), else: cleaned
  end

  @doc """
  Compares two dotted version strings numerically segment-by-segment, falling back to
  lexicographic comparison for non-numeric segments.
  """
  @spec compare_versions(String.t(), String.t()) :: :lt | :eq | :gt
  def compare_versions(v1, v2) when is_binary(v1) and is_binary(v2) do
    p1 = String.split(v1, ".")
    p2 = String.split(v2, ".")
    compare_segments(p1, p2)
  end

  defp compare_segments([], []), do: :eq
  defp compare_segments([], rest), do: compare_segments(["0"], rest)
  defp compare_segments(rest, []), do: compare_segments(rest, ["0"])

  defp compare_segments([h1 | t1], [h2 | t2]) do
    case compare_segment(h1, h2) do
      :eq -> compare_segments(t1, t2)
      result -> result
    end
  end

  defp compare_segment(s1, s2) do
    case {Integer.parse(s1), Integer.parse(s2)} do
      {{n1, ""}, {n2, ""}} -> compare_values(n1, n2)
      _ -> compare_values(s1, s2)
    end
  end

  defp compare_values(a, b) when a < b, do: :lt
  defp compare_values(a, b) when a > b, do: :gt
  defp compare_values(_a, _b), do: :eq
end
