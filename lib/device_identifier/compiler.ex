defmodule DeviceIdentifier.Compiler do
  @moduledoc """
  Loads Matomo YAML regex databases from disk and compiles every rule into OTP
  `:re.mp()` patterns ready for zero-copy storage in `:persistent_term`.

  Uses `:yamerl_constr.file/2` for mapping-based YAML files (`device/*.yml` and
  `vendorfragments.yml`) so upstream brand evaluation order is strictly preserved.
  """

  alias DeviceIdentifier.{Config, RuleIndex, Sync}
  alias DeviceIdentifier.Regex, as: UARegex

  @type bot_rule :: %{
          regex: :re.mp(),
          name: String.t(),
          category: String.t() | nil,
          url: String.t() | nil,
          producer: %{name: String.t() | nil, url: String.t() | nil} | nil
        }

  @type os_version_rule :: %{
          regex: :re.mp(),
          version: String.t()
        }

  @type os_rule :: %{
          regex: :re.mp(),
          name: String.t(),
          version: String.t() | nil,
          versions: [os_version_rule()]
        }

  @type client_rule :: %{
          regex: :re.mp(),
          name: String.t(),
          version: String.t() | nil,
          url: String.t() | nil,
          engine: %{default: String.t() | nil, versions: [{String.t(), String.t()}]} | nil
        }

  @type browser_engine_rule :: %{
          regex: :re.mp(),
          name: String.t()
        }

  @type device_model_rule :: %{
          regex: :re.mp(),
          model: String.t() | nil,
          device: String.t() | nil,
          brand: String.t() | nil
        }

  @type device_brand_rule :: %{
          brand: String.t(),
          regex: :re.mp(),
          device: String.t() | nil,
          model: String.t() | nil,
          models: [device_model_rule()],
          models_index: RuleIndex.t() | nil
        }

  @type vendor_fragment_rule :: {String.t(), [:re.mp()]}

  @type database :: %{
          bots: [bot_rule()],
          oss: [os_rule()],
          browsers: [client_rule()],
          browser_engines: [browser_engine_rule()],
          feed_readers: [client_rule()],
          libraries: [client_rule()],
          mediaplayers: [client_rule()],
          mobile_apps: [client_rule()],
          pim: [client_rule()],
          hint_apps: %{String.t() => String.t()},
          hint_browsers: %{String.t() => String.t()},
          devices: %{
            cameras: [device_brand_rule()],
            car_browsers: [device_brand_rule()],
            consoles: [device_brand_rule()],
            mobiles: [device_brand_rule()],
            notebooks: [device_brand_rule()],
            portable_media_player: [device_brand_rule()],
            shell_tv: [device_brand_rule()],
            televisions: [device_brand_rule()]
          },
          vendor_fragments: [vendor_fragment_rule()],
          rule_index: RuleIndex.t(),
          metadata: %{
            version: String.t(),
            source_url: String.t() | nil,
            synced_at: String.t() | nil
          }
        }

  @min_indexed_models 8

  @required_files [
    "bots.yml",
    "oss.yml",
    "vendorfragments.yml",
    "client/browser_engine.yml",
    "client/browsers.yml",
    "client/feed_readers.yml",
    "client/hints/apps.yml",
    "client/hints/browsers.yml",
    "client/libraries.yml",
    "client/mediaplayers.yml",
    "client/mobile_apps.yml",
    "client/pim.yml",
    "device/cameras.yml",
    "device/car_browsers.yml",
    "device/consoles.yml",
    "device/mobiles.yml",
    "device/notebooks.yml",
    "device/portable_media_player.yml",
    "device/shell_tv.yml",
    "device/televisions.yml"
  ]

  @doc """
  Compiles all 20 Matomo YAML databases inside `dir` into a structured map of
  pre-compiled rules.

  ## Examples

      iex> DeviceIdentifier.Compiler.compile_dir("/tmp/nonexistent_matomo_db")
      {:error, {:missing_database, "/tmp/nonexistent_matomo_db"}}

  """
  @spec compile_dir(String.t()) :: {:ok, database()} | {:error, term()}
  def compile_dir(dir) when is_binary(dir) do
    with :ok <- validate_database_dir(dir),
         {:ok, _} <- Application.ensure_all_started(:yamerl) do
      compile_all(dir)
    end
  end

  defp validate_database_dir(dir) do
    if File.dir?(dir) do
      check_required_files(dir)
    else
      {:error, {:missing_database, dir}}
    end
  end

  defp check_required_files(dir) do
    case Enum.find(@required_files, fn rel -> not File.regular?(Path.join(dir, rel)) end) do
      nil -> :ok
      missing -> {:error, {:missing_file, Path.join(dir, missing)}}
    end
  end

  defp compile_all(dir) do
    tasks = [
      {:bots, fn -> compile_bots(Path.join(dir, "bots.yml")) end},
      {:oss, fn -> compile_oss(Path.join(dir, "oss.yml")) end},
      {:browsers, fn -> compile_clients(Path.join(dir, "client/browsers.yml")) end},
      {:browser_engines,
       fn -> compile_browser_engines(Path.join(dir, "client/browser_engine.yml")) end},
      {:feed_readers, fn -> compile_clients(Path.join(dir, "client/feed_readers.yml")) end},
      {:libraries, fn -> compile_clients(Path.join(dir, "client/libraries.yml")) end},
      {:mediaplayers, fn -> compile_clients(Path.join(dir, "client/mediaplayers.yml")) end},
      {:mobile_apps, fn -> compile_clients(Path.join(dir, "client/mobile_apps.yml")) end},
      {:pim, fn -> compile_clients(Path.join(dir, "client/pim.yml")) end},
      {:hint_apps, fn -> load_hints_map(Path.join(dir, "client/hints/apps.yml")) end},
      {:hint_browsers, fn -> load_hints_map(Path.join(dir, "client/hints/browsers.yml")) end},
      {:cameras, fn -> compile_devices(Path.join(dir, "device/cameras.yml")) end},
      {:car_browsers, fn -> compile_devices(Path.join(dir, "device/car_browsers.yml")) end},
      {:consoles, fn -> compile_devices(Path.join(dir, "device/consoles.yml")) end},
      {:mobiles, fn -> compile_devices(Path.join(dir, "device/mobiles.yml")) end},
      {:notebooks, fn -> compile_devices(Path.join(dir, "device/notebooks.yml")) end},
      {:portable_media_player,
       fn -> compile_devices(Path.join(dir, "device/portable_media_player.yml")) end},
      {:shell_tv, fn -> compile_devices(Path.join(dir, "device/shell_tv.yml")) end},
      {:televisions, fn -> compile_devices(Path.join(dir, "device/televisions.yml")) end},
      {:vendor_fragments,
       fn -> compile_vendor_fragments(Path.join(dir, "vendorfragments.yml")) end}
    ]

    results =
      tasks
      |> Task.async_stream(
        fn {key, fun} -> {key, fun.()} end,
        max_concurrency: System.schedulers_online(),
        timeout: 60_000,
        ordered: true
      )
      |> Enum.map(fn
        {:ok, {key, result}} -> {key, result}
        {:exit, reason} -> {:error, {:compile_exit, reason}}
      end)

    assemble_database(results, dir)
  end

  defp assemble_database(results, dir) do
    case Enum.find(results, &match?({:error, _}, &1)) do
      {:error, reason} ->
        {:error, reason}

      nil ->
        map = Map.new(results, fn {key, value} -> {key, rules_of(value)} end)

        rule_index =
          RuleIndex.build(
            for {key, {:indexed, rules, sources}} <- results, do: {key, sources, rules}
          )

        {:ok,
         %{
           bots: map.bots,
           oss: map.oss,
           browsers: map.browsers,
           browser_engines: map.browser_engines,
           feed_readers: map.feed_readers,
           libraries: map.libraries,
           mediaplayers: map.mediaplayers,
           mobile_apps: map.mobile_apps,
           pim: map.pim,
           hint_apps: map.hint_apps,
           hint_browsers: map.hint_browsers,
           devices: %{
             cameras: map.cameras,
             car_browsers: map.car_browsers,
             consoles: map.consoles,
             mobiles: map.mobiles,
             notebooks: map.notebooks,
             portable_media_player: map.portable_media_player,
             shell_tv: map.shell_tv,
             televisions: map.televisions
           },
           vendor_fragments: map.vendor_fragments,
           rule_index: rule_index,
           metadata: load_metadata(dir)
         }}
    end
  end

  defp rules_of({:indexed, rules, _sources}), do: rules
  defp rules_of(value), do: value

  defp load_metadata(dir) do
    case Sync.read_metadata(dir) do
      {:ok, meta} ->
        %{
          version: Map.get(meta, "version") || Config.version(),
          source_url: Map.get(meta, "source_url"),
          synced_at: Map.get(meta, "synced_at")
        }

      {:error, _reason} ->
        %{
          version: Config.version(),
          source_url: nil,
          synced_at: nil
        }
    end
  end

  defp read_yaml_list!(path) do
    case YamlElixir.read_from_file(path) do
      {:ok, list} when is_list(list) -> list
      {:ok, nil} -> []
      {:error, reason} -> raise ArgumentError, "YAML parse error in #{path}: #{inspect(reason)}"
    end
  end

  defp read_ordered_yamerl!(path) do
    case :yamerl_constr.file(String.to_charlist(path), [:str_node_as_binary]) do
      [doc] when is_list(doc) -> doc
      [] -> []
    end
  end

  defp compile_bots(path) do
    path
    |> read_yaml_list!()
    |> compile_indexed(fn entry ->
      %{
        regex: UARegex.compile!(to_string_required(entry["regex"])),
        name: to_string_required(entry["name"]),
        category: to_optional_string(entry["category"]),
        url: to_optional_string(entry["url"]),
        producer: compile_producer(entry["producer"])
      }
    end)
  end

  defp compile_producer(nil), do: nil

  defp compile_producer(producer) when is_map(producer) do
    %{
      name: to_optional_string(producer["name"]),
      url: to_optional_string(producer["url"])
    }
  end

  defp compile_oss(path) do
    path
    |> read_yaml_list!()
    |> compile_indexed(fn entry ->
      %{
        regex: UARegex.compile!(to_string_required(entry["regex"])),
        name: to_string_required(entry["name"]),
        version: to_optional_string(entry["version"]),
        versions: compile_os_versions(entry["versions"] || [])
      }
    end)
  end

  defp compile_os_versions(versions) do
    Enum.map(versions, fn entry ->
      %{
        regex: UARegex.compile!(to_string_required(entry["regex"])),
        version: to_string_required(entry["version"])
      }
    end)
  end

  defp compile_clients(path) do
    path
    |> read_yaml_list!()
    |> compile_indexed(fn entry ->
      %{
        regex: UARegex.compile!(to_string_required(entry["regex"])),
        name: to_string_required(entry["name"]),
        version: to_optional_string(entry["version"]),
        url: to_optional_string(entry["url"]),
        engine: compile_engine(entry["engine"])
      }
    end)
  end

  defp compile_engine(nil), do: nil

  defp compile_engine(engine) when is_map(engine) do
    versions =
      engine
      |> Map.get("versions", %{})
      |> Enum.map(fn {min_ver, name} -> {to_string(min_ver), to_string(name)} end)
      |> Enum.sort(fn {v1, _}, {v2, _} -> UARegex.compare_versions(v1, v2) != :gt end)

    %{
      default: to_optional_string(engine["default"]),
      versions: versions
    }
  end

  defp compile_browser_engines(path) do
    path
    |> read_yaml_list!()
    |> compile_indexed(fn entry ->
      %{
        regex: UARegex.compile!(to_string_required(entry["regex"])),
        name: to_string_required(entry["name"])
      }
    end)
  end

  defp load_hints_map(path) do
    case YamlElixir.read_from_file(path) do
      {:ok, map} when is_map(map) ->
        Map.new(map, fn {k, v} -> {to_string(k), to_string(v)} end)

      {:ok, nil} ->
        %{}

      {:error, reason} ->
        raise ArgumentError, "YAML parse error in #{path}: #{inspect(reason)}"
    end
  end

  # Compiles YAML list entries with `fun` and keeps their `regex` sources for
  # the rule index.
  defp compile_indexed(entries, fun) do
    rules = Enum.map(entries, fun)
    sources = Enum.map(entries, &to_string_required(&1["regex"]))
    {:indexed, rules, sources}
  end

  defp compile_devices(path) do
    entries = read_ordered_yamerl!(path)
    chunk_size = max(div(length(entries), System.schedulers_online()), 50)

    rules =
      entries
      |> Enum.chunk_every(chunk_size)
      |> Task.async_stream(&Enum.map(&1, fn entry -> compile_device_entry(entry) end),
        max_concurrency: System.schedulers_online(),
        timeout: 60_000,
        ordered: true
      )
      |> Enum.flat_map(fn {:ok, compiled} -> compiled end)

    sources =
      Enum.map(entries, fn {_brand, props} ->
        props |> Map.new() |> Map.get("regex") |> to_string_required()
      end)

    {:indexed, rules, sources}
  end

  defp compile_device_entry({brand, props}) when is_list(props) do
    prop_map = Map.new(props)
    models = prop_map |> Map.get("models", []) |> ensure_list()
    compiled_models = Enum.map(models, &compile_device_model/1)

    %{
      brand: to_string_required(brand),
      regex: UARegex.compile!(to_string_required(Map.get(prop_map, "regex"))),
      device: to_optional_string(Map.get(prop_map, "device")),
      model: to_optional_string(Map.get(prop_map, "model")),
      models: compiled_models,
      models_index: build_models_index(models, compiled_models)
    }
  end

  # Brands with few models gain nothing from an index.
  defp build_models_index(models, compiled_models) when length(models) >= @min_indexed_models do
    sources =
      Enum.map(models, fn props ->
        props |> Map.new() |> Map.get("regex") |> to_string_required()
      end)

    RuleIndex.build([{:models, sources, compiled_models}])
  end

  defp build_models_index(_models, _compiled_models), do: nil

  defp compile_device_model(props) when is_list(props) do
    prop_map = Map.new(props)

    %{
      regex: UARegex.compile!(to_string_required(Map.get(prop_map, "regex"))),
      model: to_optional_string(Map.get(prop_map, "model")),
      device: to_optional_string(Map.get(prop_map, "device")),
      brand: to_optional_string(Map.get(prop_map, "brand"))
    }
  end

  defp compile_vendor_fragments(path) do
    path
    |> read_ordered_yamerl!()
    |> Enum.map(fn {brand, patterns} ->
      compiled =
        patterns
        |> ensure_list()
        |> Enum.map(fn pattern -> UARegex.compile!(to_string(pattern) <> "[^a-z0-9]+") end)

      {to_string_required(brand), compiled}
    end)
  end

  defp ensure_list(:null), do: []
  defp ensure_list(nil), do: []
  defp ensure_list(list) when is_list(list), do: list

  defp to_optional_string(nil), do: nil
  defp to_optional_string(:null), do: nil
  defp to_optional_string(val) when is_binary(val), do: val
  defp to_optional_string(val), do: to_string(val)

  defp to_string_required(val) when is_binary(val), do: val
  defp to_string_required(val) when val not in [nil, :null], do: to_string(val)
end
