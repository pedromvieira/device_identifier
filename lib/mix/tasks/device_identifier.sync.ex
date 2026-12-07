defmodule Mix.Tasks.DeviceIdentifier.Sync do
  @shortdoc "Downloads and extracts Matomo YAML regex databases"

  @moduledoc """
  Downloads Matomo `device-detector` YAML regex databases and `LICENSE` into
  the configured database directory (`priv/regexes` by default).

  ## Options

    * `--version` - Matomo release tag to download (e.g. `6.5.0`)
    * `--url` - Custom `.tar.gz` archive URL (overrides `--version` and config)
    * `--path` - Target output directory
  """

  use Mix.Task

  alias DeviceIdentifier.{Config, Sync}

  @switches [version: :string, url: :string, path: :string]

  @impl Mix.Task
  def run(args) do
    {opts, _argv, invalid} = OptionParser.parse(args, strict: @switches)

    if invalid != [] do
      Mix.raise("Invalid options for mix device_identifier.sync: #{inspect(invalid)}")
    end

    requested_version = opts[:version] || Config.version()
    target_url = opts[:url] || Config.source_url(requested_version)

    Mix.shell().info(
      "Downloading Matomo device-detector v#{requested_version} from #{target_url}..."
    )

    case Sync.sync(opts) do
      {:ok, %{files: count, path: path, version: version}} ->
        Mix.shell().info("Synced #{count} files (Matomo v#{version}) into #{path}")

      {:error, reason} ->
        Mix.raise("Failed to sync Matomo regexes: #{inspect(reason)}")
    end
  end
end
