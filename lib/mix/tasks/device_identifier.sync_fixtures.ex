defmodule Mix.Tasks.DeviceIdentifier.SyncFixtures do
  @shortdoc "Downloads and extracts Matomo YAML test fixtures"

  @moduledoc """
  Downloads Matomo `device-detector` YAML test fixtures and `LICENSE` into
  the configured fixtures directory (`test/fixtures` by default).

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
      Mix.raise("Invalid options for mix device_identifier.sync_fixtures: #{inspect(invalid)}")
    end

    requested_version = opts[:version] || Config.version()
    Mix.shell().info("Downloading Matomo test fixtures for v#{requested_version}...")

    case Sync.sync_fixtures(opts) do
      {:ok, %{files: count, path: path, version: version}} ->
        Mix.shell().info("Synced #{count} fixture files (Matomo v#{version}) into #{path}")

      {:error, reason} ->
        Mix.raise("Failed to sync Matomo fixtures: #{inspect(reason)}")
    end
  end
end
