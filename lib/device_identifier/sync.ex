defmodule DeviceIdentifier.Sync do
  @moduledoc """
  Downloads and extracts Matomo `device-detector` YAML regexes and test fixtures.

  Uses OTP built-in `:httpc`, `:ssl`, `:public_key`, and `:erl_tar` with strict
  path-traversal checks and file whitelisting so only YAML files and Matomo's
  `LICENSE` attribution file are ever written to disk.
  """

  alias DeviceIdentifier.Config

  @type sync_option ::
          {:version, String.t()}
          | {:url, String.t()}
          | {:path, String.t()}
          | {:fetcher, (String.t() -> {:ok, binary()} | {:error, term()})}

  @type sync_result ::
          {:ok,
           %{
             files: non_neg_integer(),
             path: String.t(),
             version: String.t(),
             source_url: String.t(),
             synced_at: String.t()
           }}
          | {:error, term()}

  @metadata_filename "METADATA.json"

  @doc """
  Downloads and extracts Matomo regex YAML files and `LICENSE` into `target_dir`.

  ## Options

    * `:version` - Matomo release tag to download (overrides configured version).
    * `:url` - Explicit `.tar.gz` URL to fetch (overrides `:version` and `:source_url`).
    * `:path` - Target output directory (defaults to `DeviceIdentifier.Config.database_path/0`).
    * `:fetcher` - Optional 1-arity function `(url -> {:ok, binary} | {:error, term})`
      for dependency injection in tests.
  """
  @spec sync([sync_option()]) :: sync_result()
  def sync(opts \\ []) do
    run_sync(opts, Config.database_path(), &extract_regexes/2)
  end

  @doc """
  Downloads and extracts Matomo YAML test fixtures and `LICENSE` into `target_dir`.

  When `:url` is provided, downloads that `.tar.gz` archive and extracts matching
  fixtures via `extract_fixtures/2`. Otherwise, queries the GitHub Git Trees API
  for the configured `:version` tag and downloads only whitelisted
  `Tests/**/fixtures/**/*.yml` files and `LICENSE` directly from
  `raw.githubusercontent.com` (because GitHub release tarballs omit `Tests/`).

  Accepts the same options as `sync/1`, defaulting `:path` to
  `DeviceIdentifier.Config.fixtures_path/0`.
  """
  @spec sync_fixtures([sync_option()]) :: sync_result()
  def sync_fixtures(opts \\ []) do
    if is_binary(opts[:url]) do
      run_sync(opts, Config.fixtures_path(), &extract_fixtures/2)
    else
      sync_fixtures_from_github(opts)
    end
  end

  @doc """
  Downloads a `.tar.gz` archive over HTTPS using `:httpc` with peer TLS verification.
  """
  @spec download(String.t()) :: {:ok, binary()} | {:error, term()}
  def download(url) when is_binary(url) do
    with {:ok, _} <- Application.ensure_all_started(:inets),
         {:ok, _} <- Application.ensure_all_started(:ssl) do
      ssl_opts = [
        verify: :verify_peer,
        cacerts: :public_key.cacerts_get(),
        depth: 3,
        customize_hostname_check: [
          match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
        ]
      ]

      http_opts = [
        ssl: ssl_opts,
        autoredirect: true,
        timeout: 60_000,
        connect_timeout: 15_000
      ]

      headers = [{~c"user-agent", ~c"device_identifier"}]
      request = {String.to_charlist(url), headers}

      case :httpc.request(:get, request, http_opts, body_format: :binary) do
        {:ok, {{_, 200, _}, _resp_headers, body}} when is_binary(body) ->
          {:ok, body}

        {:ok, {{_, status, _}, _resp_headers, _body}} ->
          {:error, {:http_status, status}}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Extracts only `regexes/**/*.yml` and the top-level `LICENSE` file from a
  gzipped tar archive binary into `target_dir`.
  """
  @spec extract_regexes(binary(), String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def extract_regexes(tar_gz_binary, target_dir)
      when is_binary(tar_gz_binary) and is_binary(target_dir) do
    extract_whitelisted(tar_gz_binary, target_dir, &regex_target_rel_path/1)
  end

  @doc """
  Extracts only YAML fixture files under `Tests/**/fixtures/**/*.yml` and the
  top-level `LICENSE` file from a gzipped tar archive binary into `target_dir`.
  """
  @spec extract_fixtures(binary(), String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def extract_fixtures(tar_gz_binary, target_dir)
      when is_binary(tar_gz_binary) and is_binary(target_dir) do
    extract_whitelisted(tar_gz_binary, target_dir, &fixture_target_rel_path/1)
  end

  @doc """
  Reads the `METADATA.json` file written by `sync/1` or `sync_fixtures/1` in `dir`.

  Returns `{:ok, metadata_map}` with string keys (`"version"`, `"source_url"`,
  `"synced_at"`, `"files"`) or `{:error, reason}` if missing or invalid.

  ## Examples

      iex> DeviceIdentifier.Sync.read_metadata("/tmp/nonexistent_sync_dir")
      {:error, :enoent}

  """
  @spec read_metadata(String.t()) :: {:ok, map()} | {:error, term()}
  def read_metadata(dir) when is_binary(dir) do
    meta_path = Path.join(dir, @metadata_filename)

    with {:ok, content} <- File.read(meta_path),
         {:ok, decoded} when is_map(decoded) <- JSON.decode(content) do
      {:ok, decoded}
    else
      {:ok, _other} -> {:error, :invalid_metadata}
      {:error, _} = err -> err
    end
  end

  defp run_sync(opts, default_path, extractor) do
    url = resolve_url(opts)
    version = resolve_version(opts, url)
    target_dir = Keyword.get(opts, :path, default_path)
    fetcher = Keyword.get(opts, :fetcher, &download/1)

    with {:ok, archive_binary} <- fetcher.(url),
         {:ok, count} <- extractor.(archive_binary, target_dir) do
      write_metadata(target_dir, version, url, count)
    end
  end

  defp sync_fixtures_from_github(opts) do
    version = opts[:version] || Config.version()
    target_dir = Keyword.get(opts, :path, Config.fixtures_path())
    fetcher = Keyword.get(opts, :fetcher, &download/1)

    tree_url =
      "https://api.github.com/repos/matomo-org/device-detector/git/trees/#{version}?recursive=1"

    with {:ok, tree_json} <- fetcher.(tree_url),
         {:ok, decoded} <- JSON.decode(tree_json),
         {:ok, targets} <- select_fixture_tree_entries(decoded),
         {:ok, count} <- download_and_write_fixtures(targets, version, target_dir, fetcher) do
      write_metadata(target_dir, version, tree_url, count)
    end
  end

  defp resolve_version(opts, url) do
    cond do
      is_binary(opts[:version]) ->
        opts[:version]

      is_binary(opts[:url]) ->
        extract_version_from_url(url)

      true ->
        Config.version()
    end
  end

  defp extract_version_from_url(url) do
    case Regex.run(~r{/tags/([^/]+)\.tar\.gz$}, url) do
      [_full, tag] -> tag
      _ -> "custom"
    end
  end

  defp write_metadata(target_dir, version, source_url, count) do
    synced_at = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()

    metadata = %{
      "version" => version,
      "source_url" => source_url,
      "synced_at" => synced_at,
      "files" => count
    }

    File.mkdir_p!(target_dir)
    File.write!(Path.join(target_dir, @metadata_filename), JSON.encode!(metadata))

    {:ok,
     %{
       files: count,
       path: target_dir,
       version: version,
       source_url: source_url,
       synced_at: synced_at
     }}
  end

  defp select_fixture_tree_entries(%{"tree" => tree}) when is_list(tree) do
    Enum.reduce_while(tree, {:ok, []}, fn entry, {:ok, acc} ->
      case classify_tree_entry(entry) do
        {:ok, pair} -> {:cont, {:ok, [pair | acc]}}
        :skip -> {:cont, {:ok, acc}}
        {:error, _} = err -> {:halt, err}
      end
    end)
  end

  defp select_fixture_tree_entries(_other), do: {:error, :invalid_github_tree_response}

  defp classify_tree_entry(%{"path" => path} = entry) when is_binary(path) do
    type = Map.get(entry, "type")

    cond do
      type != nil and type != "blob" -> :skip
      unsafe_relative_path?(path) -> {:error, {:unsafe_path, path}}
      true -> map_fixture_tree_path(path)
    end
  end

  defp classify_tree_entry(_entry), do: :skip

  defp map_fixture_tree_path(path) do
    case fixture_target_rel_path(path) do
      rel_path when is_binary(rel_path) -> {:ok, {path, rel_path}}
      :skip -> :skip
    end
  end

  defp download_and_write_fixtures(targets, version, target_dir, fetcher) do
    File.mkdir_p!(target_dir)
    expanded_target = Path.expand(target_dir)

    targets
    |> Enum.reverse()
    |> Task.async_stream(
      &fetch_and_write_fixture(&1, version, expanded_target, fetcher),
      max_concurrency: 8,
      timeout: 60_000,
      ordered: false
    )
    |> Enum.reduce_while({:ok, 0}, fn
      {:ok, :ok}, {:ok, count} -> {:cont, {:ok, count + 1}}
      {:ok, {:error, _} = err}, _acc -> {:halt, err}
      {:exit, reason}, _acc -> {:halt, {:error, {:task_exit, reason}}}
    end)
  end

  defp fetch_and_write_fixture({repo_path, rel_path}, version, expanded_target, fetcher) do
    raw_url =
      "https://raw.githubusercontent.com/matomo-org/device-detector/#{version}/#{repo_path}"

    with {:ok, content} <- fetcher.(raw_url) do
      write_safe_file(expanded_target, rel_path, content, repo_path)
    end
  end

  defp unsafe_relative_path?(path) do
    String.starts_with?(path, "/") or ".." in String.split(path, "/", trim: true)
  end

  defp resolve_url(opts) do
    cond do
      is_binary(opts[:url]) -> opts[:url]
      is_binary(opts[:version]) -> Config.source_url(opts[:version])
      true -> Config.source_url()
    end
  end

  defp extract_whitelisted(tar_gz_binary, target_dir, mapper) do
    case :erl_tar.extract({:binary, tar_gz_binary}, [:compressed, :memory]) do
      {:ok, entries} ->
        File.mkdir_p!(target_dir)
        expanded_target = Path.expand(target_dir)
        write_entries(entries, expanded_target, mapper)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp write_entries(entries, expanded_target, mapper) do
    Enum.reduce_while(entries, {:ok, 0}, fn {raw_name, content}, {:ok, count} ->
      case write_tar_entry(to_string(raw_name), content, expanded_target, mapper) do
        :ok -> {:cont, {:ok, count + 1}}
        :skip -> {:cont, {:ok, count}}
        {:error, _} = err -> {:halt, err}
      end
    end)
  end

  defp write_tar_entry(name, content, expanded_target, mapper) do
    with {:ok, stripped} <- strip_top_level(name),
         rel_path when is_binary(rel_path) <- mapper.(stripped) do
      write_safe_file(expanded_target, rel_path, content, name)
    end
  end

  defp write_safe_file(expanded_target, rel_path, content, source_name) do
    dest = Path.expand(rel_path, expanded_target)

    if safe_destination?(dest, expanded_target) do
      dest |> Path.dirname() |> File.mkdir_p!()
      File.write!(dest, content)
      :ok
    else
      {:error, {:unsafe_path, source_name}}
    end
  end

  defp strip_top_level(name) do
    if unsafe_relative_path?(name) do
      {:error, {:unsafe_path, name}}
    else
      case String.split(name, "/", trim: true) do
        [_root | [_ | _] = rest] -> {:ok, Enum.join(rest, "/")}
        _ -> :skip
      end
    end
  end

  defp regex_target_rel_path("LICENSE"), do: "LICENSE"

  defp regex_target_rel_path("regexes/" <> rest) when rest != "" do
    if String.ends_with?(rest, ".yml"), do: rest, else: :skip
  end

  defp regex_target_rel_path(_other), do: :skip

  defp fixture_target_rel_path("LICENSE"), do: "LICENSE"

  defp fixture_target_rel_path("Tests/" <> rest) when rest != "" do
    segments = String.split(rest, "/")

    if "fixtures" in segments and String.ends_with?(rest, ".yml") do
      rest
    else
      :skip
    end
  end

  defp fixture_target_rel_path(_other), do: :skip

  defp safe_destination?(dest, expanded_target) do
    dest == expanded_target or String.starts_with?(dest, expanded_target <> "/")
  end
end
