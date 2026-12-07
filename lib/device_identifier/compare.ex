defmodule DeviceIdentifier.Compare do
  @moduledoc """
  Decodes legacy `ua_inspector` snapshots (`priv/uainspector_examples.json` or
  `.jsonl`), runs `DeviceIdentifier` across every entry concurrently, and
  reports exact matches, resolution upgrades, resolution drops, and value
  mismatches.
  """

  alias DeviceIdentifier.{CPE, Result}

  @type bucket :: :exact_match | :resolution_upgrade | :resolution_drop | :value_mismatch

  @type normalized_example :: %{
          user_agent: String.t(),
          headers: [{String.t(), String.t()}],
          expected: map(),
          legacy_cpe: %{String.t() => String.t()}
        }

  @type field_diff :: %{
          field: String.t(),
          bucket: bucket(),
          old_value: String.t(),
          new_value: String.t()
        }

  @type entry_comparison :: %{
          user_agent: String.t(),
          bucket: bucket(),
          diffs: [field_diff()]
        }

  @type compare_option ::
          {:mode, :parse | :client}
          | {:limit, pos_integer() | nil}
          | {:top_diffs, pos_integer()}
          | {:max_samples, pos_integer()}
          | {:include_cpe, boolean()}

  @type report :: map()

  @doc """
  Decodes a raw example entry from either `priv/uainspector_examples.json`
  (`%{"user_agent" => ..., "data" => json_string}`) or JSONL format
  (`%{"ua" => ..., "headers" => [...], "expected" => %{...}}`).

  ## Examples

      iex> raw = %{
      ...>   "user_agent" => "Mozilla/5.0",
      ...>   "data" => ~s({"os": "unknown", "client": "unknown", "device": "unknown", "os_family": "unknown", "browser_family": "unknown"})
      ...> }
      iex> {:ok, decoded} = DeviceIdentifier.Compare.decode_example(raw)
      iex> {decoded.user_agent, decoded.expected["os"], decoded.expected["os_family"]}
      {"Mozilla/5.0", "unknown", "unknown"}

  """
  @spec decode_example(map()) :: {:ok, normalized_example()} | {:error, term()}
  def decode_example(%{"user_agent" => ua, "data" => data_json} = entry)
      when is_binary(ua) and is_binary(data_json) do
    case JSON.decode(data_json) do
      {:ok, data_map} when is_map(data_map) ->
        headers = normalize_headers(Map.get(entry, "headers", []))

        {:ok,
         %{
           user_agent: ua,
           headers: headers,
           expected: normalize_legacy_data(data_map),
           legacy_cpe: normalize_legacy_cpe(Map.get(data_map, "cpe") || Map.get(entry, "cpe"))
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def decode_example(%{"ua" => ua, "expected" => expected} = entry)
      when is_binary(ua) and is_map(expected) do
    headers = normalize_headers(Map.get(entry, "headers", []))

    {:ok,
     %{
       user_agent: ua,
       headers: headers,
       expected: normalize_legacy_data(expected),
       legacy_cpe: normalize_legacy_cpe(Map.get(expected, "cpe") || Map.get(entry, "cpe"))
     }}
  end

  def decode_example(%{"user_agent" => ua, "expected" => expected} = entry)
      when is_binary(ua) and is_map(expected) do
    headers = normalize_headers(Map.get(entry, "headers", []))

    {:ok,
     %{
       user_agent: ua,
       headers: headers,
       expected: normalize_legacy_data(expected),
       legacy_cpe: normalize_legacy_cpe(Map.get(expected, "cpe") || Map.get(entry, "cpe"))
     }}
  end

  def decode_example(_other), do: {:error, :unsupported_example_format}

  @doc """
  Converts a `%DeviceIdentifier.Result{}` or `%DeviceIdentifier.Result.Bot{}`
  into a normalized legacy `ua_inspector` map representation with `"unknown"`
  string sentinels.

  ## Examples

      iex> res = %DeviceIdentifier.Result{
      ...>   os: %DeviceIdentifier.Result.OS{name: "Android", version: "14", platform: :unknown},
      ...>   os_family: "Android"
      ...> }
      iex> legacy = DeviceIdentifier.Compare.to_legacy_map(res)
      iex> {legacy["os"], legacy["client"], legacy["os_family"]}
      {%{"name" => "Android", "version" => "14", "platform" => "unknown"}, "unknown", "Android"}

  """
  @spec to_legacy_map(Result.t() | Result.Bot.t()) :: map()
  def to_legacy_map(%Result.Bot{} = bot) do
    %{
      "is_bot" => true,
      "bot" => %{
        "name" => sentinel_str(bot.name),
        "category" => sentinel_str(bot.category),
        "url" => sentinel_str(bot.url)
      }
    }
  end

  def to_legacy_map(%Result{} = result) do
    %{
      "os" => serialize_os(result.os),
      "client" => serialize_client(result.client),
      "device" => serialize_device(result.device),
      "os_family" => sentinel_str(result.os_family),
      "browser_family" => sentinel_str(result.browser_family)
    }
  end

  @doc """
  Compares a single raw or decoded example against `DeviceIdentifier`.

  Accepts `:mode` (`:parse` default, or `:client` to invoke `parse_client/2`).

  ## Examples

      iex> example = %{
      ...>   "ua" => "",
      ...>   "expected" => %{"os" => "unknown", "client" => "unknown", "device" => "unknown", "os_family" => "unknown", "browser_family" => "unknown"}
      ...> }
      iex> cmp = DeviceIdentifier.Compare.compare_entry(example)
      iex> {cmp.bucket, cmp.diffs}
      {:exact_match, []}

  """
  @spec compare_entry(map(), [compare_option()]) :: entry_comparison()
  def compare_entry(raw_or_decoded, opts \\ [])

  def compare_entry(%{user_agent: ua, headers: headers, expected: expected} = example, opts) do
    mode = Keyword.get(opts, :mode, :parse)
    parsed = run_parser(ua, headers, mode)
    actual = to_legacy_map(parsed)
    diffs = collect_diffs(expected, actual)

    base = %{
      user_agent: ua,
      bucket: overall_bucket(diffs),
      diffs: diffs
    }

    if Keyword.get(opts, :include_cpe, false) do
      actual_cpe = parsed |> CPE.from_result() |> serialize_cpes()
      legacy_cpe = Map.get(example, :legacy_cpe, %{"os" => "unknown", "client" => "unknown"})
      cpe_diffs = collect_cpe_diffs(legacy_cpe, actual_cpe)
      Map.put(base, :cpe, %{bucket: overall_bucket(cpe_diffs), diffs: cpe_diffs})
    else
      base
    end
  end

  def compare_entry(raw, opts) when is_map(raw) do
    case decode_example(raw) do
      {:ok, decoded} -> compare_entry(decoded, opts)
      {:error, reason} -> raise ArgumentError, "Invalid compare entry: #{inspect(reason)}"
    end
  end

  @doc """
  Streams and compares a `.json` array file (such as `priv/uainspector_examples.json`)
  or a `.jsonl` snapshot file across CPU cores and returns an aggregated report.
  """
  @spec compare_file(String.t(), [compare_option()]) :: {:ok, report()} | {:error, term()}
  def compare_file(path, opts \\ []) when is_binary(path) do
    started_ms = System.monotonic_time(:millisecond)

    with {:ok, raw_entries} <- load_entries(path, Keyword.get(opts, :limit)) do
      comparisons =
        raw_entries
        |> Enum.chunk_every(500)
        |> Task.async_stream(
          fn chunk -> Enum.map(chunk, &compare_safe(&1, opts)) end,
          max_concurrency: System.schedulers_online(),
          timeout: 120_000,
          ordered: false
        )
        |> Enum.flat_map(fn {:ok, chunk_results} -> chunk_results end)

      elapsed_ms = System.monotonic_time(:millisecond) - started_ms
      report = build_report(path, comparisons, elapsed_ms, opts)
      {:ok, report}
    end
  end

  @doc """
  Writes a comparison report map as pretty-printed JSON to `path`.
  """
  @spec write_report(report(), String.t()) :: :ok | {:error, term()}
  def write_report(report, path \\ "tmp/compare_report.json") when is_map(report) do
    path |> Path.dirname() |> File.mkdir_p!()
    File.write(path, JSON.encode!(report))
  end

  @doc """
  Formats a human-readable comparison summary for terminal output.
  """
  @spec format_summary(report()) :: String.t()
  def format_summary(report) when is_map(report) do
    b = report.buckets
    p = report.percentages

    header = [
      "Comparison Summary (#{report.file})",
      "Database Version: #{report.database_version} | Mode: #{report.mode} | Total: #{report.total} | Elapsed: #{report.elapsed_ms}ms",
      "  exact_match:        #{b.exact_match} (#{p.exact_match}%)",
      "  resolution_upgrade: #{b.resolution_upgrade} (#{p.resolution_upgrade}%)",
      "  resolution_drop:    #{b.resolution_drop} (#{p.resolution_drop}%)",
      "  value_mismatch:     #{b.value_mismatch} (#{p.value_mismatch}%)",
      "  decode_error:       #{report.decode_errors}",
      "",
      "Top Diff Signatures:"
    ]

    diff_lines =
      Enum.map(report.top_diffs, fn d ->
        "  [#{d.bucket}] #{d.field}: #{inspect(d.old_value)} -> #{inspect(d.new_value)} (count: #{d.count})"
      end)

    cpe_lines = format_cpe_summary(Map.get(report, :cpe))

    Enum.join(header ++ diff_lines ++ cpe_lines, "\n")
  end

  defp format_cpe_summary(nil), do: []

  defp format_cpe_summary(cpe) when is_map(cpe) do
    b = cpe.buckets
    p = cpe.percentages

    cpe_header = [
      "",
      "CPE 2.3 Comparison Summary:",
      "  exact_match:        #{b.exact_match} (#{p.exact_match}%)",
      "  resolution_upgrade: #{b.resolution_upgrade} (#{p.resolution_upgrade}%)",
      "  resolution_drop:    #{b.resolution_drop} (#{p.resolution_drop}%)",
      "  value_mismatch:     #{b.value_mismatch} (#{p.value_mismatch}%)",
      "",
      "Top CPE Diff Signatures:"
    ]

    cpe_diff_lines =
      Enum.map(cpe.top_diffs, fn d ->
        "  [#{d.bucket}] #{d.field}: #{inspect(d.old_value)} -> #{inspect(d.new_value)} (count: #{d.count})"
      end)

    cpe_header ++ cpe_diff_lines
  end

  defp run_parser(ua, headers, :client), do: DeviceIdentifier.parse_client(ua, headers)
  defp run_parser(ua, headers, _parse), do: DeviceIdentifier.parse(ua, headers)

  defp compare_safe(raw, opts) do
    case decode_example(raw) do
      {:ok, decoded} -> {:ok, compare_entry(decoded, opts)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp load_entries(path, limit) do
    if File.regular?(path) do
      entries =
        if String.ends_with?(path, ".jsonl") do
          read_jsonl_entries(path)
        else
          read_json_array(path)
        end

      {:ok, apply_limit(entries, limit)}
    else
      {:error, {:enoent, path}}
    end
  end

  defp read_json_array(path) do
    path
    |> File.read!()
    |> JSON.decode!()
  end

  defp read_jsonl_entries(path) do
    path
    |> File.stream!()
    |> Stream.map(&String.trim/1)
    |> Stream.reject(&(&1 == ""))
    |> Stream.map(&JSON.decode!/1)
    |> Enum.to_list()
  end

  defp apply_limit(entries, nil), do: entries

  defp apply_limit(entries, limit) when is_integer(limit) and limit > 0,
    do: Enum.take(entries, limit)

  defp normalize_headers(headers) when is_list(headers) do
    Enum.flat_map(headers, fn
      [k, v] when is_binary(k) and is_binary(v) -> [{k, v}]
      {k, v} when is_binary(k) and is_binary(v) -> [{k, v}]
      _ -> []
    end)
  end

  defp normalize_headers(headers) when is_map(headers), do: Enum.into(headers, [])
  defp normalize_headers(_), do: []

  defp normalize_legacy_data(data) do
    base = %{
      "os" => normalize_legacy_section(Map.get(data, "os"), ["name", "version", "platform"]),
      "client" =>
        normalize_legacy_section(Map.get(data, "client"), [
          "type",
          "name",
          "version",
          "engine",
          "engine_version"
        ]),
      "device" => normalize_legacy_section(Map.get(data, "device"), ["type", "brand", "model"])
    }

    base
    |> maybe_put_legacy_key(data, "os_family")
    |> maybe_put_legacy_key(data, "browser_family")
    |> maybe_put_is_bot(data)
  end

  defp maybe_put_legacy_key(acc, data, key) do
    if Map.has_key?(data, key) do
      Map.put(acc, key, normalize_scalar(Map.get(data, key)))
    else
      acc
    end
  end

  defp maybe_put_is_bot(acc, %{"is_bot" => is_bot}) when is_boolean(is_bot) do
    Map.put(acc, "is_bot", is_bot)
  end

  defp maybe_put_is_bot(acc, _data), do: acc

  defp normalize_legacy_section(nil, _keys), do: "unknown"
  defp normalize_legacy_section(:unknown, _keys), do: "unknown"
  defp normalize_legacy_section("unknown", _keys), do: "unknown"

  defp normalize_legacy_section(section, keys) when is_map(section) do
    Map.new(keys, fn k -> {k, normalize_scalar(Map.get(section, k))} end)
  end

  defp normalize_legacy_cpe(cpe) when is_map(cpe) do
    %{
      "os" => legacy_cpe_id(Map.get(cpe, "os")),
      "client" => legacy_cpe_id(Map.get(cpe, "client"))
    }
  end

  defp normalize_legacy_cpe(_other), do: %{"os" => "unknown", "client" => "unknown"}

  defp legacy_cpe_id(%{"vendor" => vendor, "product" => product})
       when is_binary(vendor) and is_binary(product) and vendor != "" and product != "" do
    "#{vendor}:#{product}"
  end

  defp legacy_cpe_id(%{"cpe" => cpe}) when is_binary(cpe) and cpe != "" do
    case String.split(cpe, ":") do
      ["cpe", "2.3", _part, vendor, product | _] -> "#{vendor}:#{product}"
      _ -> cpe
    end
  end

  defp legacy_cpe_id(_other), do: "unknown"

  defp serialize_cpes(%{os: os_entry, client: client_entry}) do
    %{
      "os" => cpe_entry_id(os_entry),
      "client" => cpe_entry_id(client_entry)
    }
  end

  defp cpe_entry_id(%CPE.Entry{vendor: vendor, product: product}), do: "#{vendor}:#{product}"
  defp cpe_entry_id(:unknown), do: "unknown"

  defp collect_cpe_diffs(legacy_cpe, actual_cpe) do
    Enum.flat_map(["os", "client"], fn key ->
      classify_leaf(
        "cpe.#{key}",
        Map.get(legacy_cpe, key, "unknown"),
        Map.get(actual_cpe, key, "unknown")
      )
    end)
  end

  defp normalize_scalar(nil), do: "unknown"
  defp normalize_scalar(:unknown), do: "unknown"
  defp normalize_scalar(""), do: "unknown"
  defp normalize_scalar(val) when is_binary(val), do: val
  defp normalize_scalar(val), do: to_string(val)

  defp serialize_os(:unknown), do: "unknown"

  defp serialize_os(%Result.OS{} = os) do
    %{
      "name" => sentinel_str(os.name),
      "version" => sentinel_str(os.version),
      "platform" => sentinel_str(os.platform)
    }
  end

  defp serialize_client(:unknown), do: "unknown"

  defp serialize_client(%Result.Client{} = client) do
    %{
      "type" => sentinel_str(client.type),
      "name" => sentinel_str(client.name),
      "version" => sentinel_str(client.version),
      "engine" => sentinel_str(client.engine),
      "engine_version" => sentinel_str(client.engine_version)
    }
  end

  defp serialize_device(:unknown), do: "unknown"

  defp serialize_device(%Result.Device{} = device) do
    %{
      "type" => sentinel_str(device.type),
      "brand" => sentinel_str(device.brand),
      "model" => sentinel_str(device.model)
    }
  end

  defp sentinel_str(:unknown), do: "unknown"
  defp sentinel_str(nil), do: "unknown"
  defp sentinel_str(""), do: "unknown"
  defp sentinel_str(val) when is_binary(val), do: val

  defp collect_diffs(expected, %{"is_bot" => true} = actual) do
    if Map.get(expected, "is_bot") == true do
      compare_bot_fields(expected, actual)
    else
      [
        %{
          field: "is_bot",
          bucket: :value_mismatch,
          old_value: "false",
          new_value: "true (#{get_in(actual, ["bot", "name"])})"
        }
      ]
    end
  end

  defp collect_diffs(expected, actual) do
    expected
    |> expected_leaf_pairs()
    |> Enum.flat_map(fn {field, old_val} ->
      new_val = actual_leaf_value(actual, field)
      classify_leaf(field, old_val, new_val)
    end)
  end

  defp compare_bot_fields(expected, actual) do
    old_name = get_in(expected, ["bot", "name"]) || "unknown"
    new_name = get_in(actual, ["bot", "name"]) || "unknown"
    classify_leaf("bot.name", old_name, new_name)
  end

  defp expected_leaf_pairs(expected) do
    os_pairs = section_pairs("os", expected["os"], ["name", "version", "platform"])

    client_pairs =
      section_pairs("client", expected["client"], [
        "type",
        "name",
        "version",
        "engine",
        "engine_version"
      ])

    device_pairs = section_pairs("device", expected["device"], ["type", "brand", "model"])

    family_pairs =
      ["os_family", "browser_family"]
      |> Enum.filter(&Map.has_key?(expected, &1))
      |> Enum.map(fn k -> {k, expected[k]} end)

    os_pairs ++ client_pairs ++ device_pairs ++ family_pairs
  end

  defp section_pairs(prefix, "unknown", keys) do
    Enum.map(keys, fn k -> {"#{prefix}.#{k}", "unknown"} end)
  end

  defp section_pairs(prefix, map, keys) when is_map(map) do
    Enum.map(keys, fn k -> {"#{prefix}.#{k}", Map.get(map, k, "unknown")} end)
  end

  defp actual_leaf_value(actual, field) do
    case String.split(field, ".", parts: 2) do
      [section, key] ->
        case Map.get(actual, section) do
          map when is_map(map) -> Map.get(map, key, "unknown")
          _ -> "unknown"
        end

      [top_key] ->
        Map.get(actual, top_key, "unknown")
    end
  end

  defp classify_leaf(_field, val, val), do: []

  defp classify_leaf(field, "unknown", new_val) do
    [%{field: field, bucket: :resolution_upgrade, old_value: "unknown", new_value: new_val}]
  end

  defp classify_leaf(field, old_val, "unknown") do
    [%{field: field, bucket: :resolution_drop, old_value: old_val, new_value: "unknown"}]
  end

  defp classify_leaf(field, old_val, new_val) do
    [%{field: field, bucket: :value_mismatch, old_value: old_val, new_value: new_val}]
  end

  defp overall_bucket([]), do: :exact_match

  defp overall_bucket(diffs) do
    buckets = MapSet.new(diffs, & &1.bucket)

    cond do
      MapSet.member?(buckets, :resolution_drop) -> :resolution_drop
      MapSet.member?(buckets, :value_mismatch) -> :value_mismatch
      true -> :resolution_upgrade
    end
  end

  defp build_report(path, comparisons, elapsed_ms, opts) do
    top_n = Keyword.get(opts, :top_diffs, 30)
    max_samples = Keyword.get(opts, :max_samples, 3)
    mode = Keyword.get(opts, :mode, :parse)
    include_cpe? = Keyword.get(opts, :include_cpe, false)

    {valid, errors} = Enum.split_with(comparisons, &match?({:ok, _}, &1))
    entries = Enum.map(valid, fn {:ok, entry} -> entry end)
    total = length(entries)

    buckets = count_buckets(entries)
    top_diffs = aggregate_top_diffs(entries, top_n, max_samples)
    field_stats = aggregate_field_stats(entries)

    base = %{
      file: path,
      database_version: DeviceIdentifier.database_version(),
      mode: to_string(mode),
      total: total,
      decode_errors: length(errors),
      elapsed_ms: elapsed_ms,
      buckets: buckets,
      percentages: compute_percentages(buckets, total),
      field_stats: field_stats,
      top_diffs: top_diffs
    }

    if include_cpe? do
      Map.put(base, :cpe, build_cpe_report(entries, total, top_n, max_samples))
    else
      base
    end
  end

  defp build_cpe_report(entries, total, top_n, max_samples) do
    cpe_bucket_entries = Enum.map(entries, & &1.cpe)

    cpe_diff_entries =
      Enum.map(entries, fn %{user_agent: ua, cpe: cpe} ->
        %{user_agent: ua, diffs: cpe.diffs}
      end)

    cpe_buckets = count_buckets(cpe_bucket_entries)

    %{
      buckets: cpe_buckets,
      percentages: compute_percentages(cpe_buckets, total),
      field_stats: aggregate_field_stats(cpe_bucket_entries),
      top_diffs: aggregate_top_diffs(cpe_diff_entries, top_n, max_samples)
    }
  end

  defp count_buckets(entries) do
    init = %{exact_match: 0, resolution_upgrade: 0, resolution_drop: 0, value_mismatch: 0}

    Enum.reduce(entries, init, fn %{bucket: bucket}, acc ->
      Map.update!(acc, bucket, &(&1 + 1))
    end)
  end

  defp compute_percentages(buckets, 0) do
    Map.new(buckets, fn {k, _} -> {k, 0.0} end)
  end

  defp compute_percentages(buckets, total) do
    Map.new(buckets, fn {k, count} ->
      {k, Float.round(count * 100.0 / total, 2)}
    end)
  end

  defp aggregate_field_stats(entries) do
    entries
    |> Enum.flat_map(& &1.diffs)
    |> Enum.reduce(%{}, fn %{field: field, bucket: bucket}, acc ->
      Map.update(acc, field, %{bucket => 1}, fn counts ->
        Map.update(counts, bucket, 1, &(&1 + 1))
      end)
    end)
  end

  defp aggregate_top_diffs(entries, top_n, max_samples) do
    entries
    |> Enum.flat_map(fn %{user_agent: ua, diffs: diffs} ->
      Enum.map(diffs, fn diff -> {diff, ua} end)
    end)
    |> Enum.reduce(%{}, fn {diff, ua}, acc ->
      sig = {diff.field, diff.bucket, diff.old_value, diff.new_value}

      Map.update(acc, sig, %{count: 1, samples: [ua]}, fn existing ->
        %{
          count: existing.count + 1,
          samples: append_sample(existing.samples, ua, max_samples)
        }
      end)
    end)
    |> Enum.map(fn {{field, bucket, old_val, new_val}, stats} ->
      %{
        field: field,
        bucket: bucket,
        old_value: old_val,
        new_value: new_val,
        count: stats.count,
        samples: stats.samples
      }
    end)
    |> Enum.sort_by(& &1.count, :desc)
    |> Enum.take(top_n)
  end

  defp append_sample(samples, ua, max_samples) do
    if length(samples) < max_samples, do: samples ++ [ua], else: samples
  end
end
