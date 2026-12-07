defmodule DeviceIdentifier.Config do
  @moduledoc """
  Runtime configuration helpers for `DeviceIdentifier`.

  Supports configuration under `:device_identifier`:

    * `:version` - Pinned Matomo `device-detector` release tag (defaults to `"6.5.0"`).
    * `:source_url` - Optional custom `.tar.gz` mirror URL. When `nil`, defaults to the
      GitHub release tarball for the configured `:version`.
    * `:database_path` - Directory where synced YAML regex databases are stored.
      Defaults to `Application.app_dir(:device_identifier, "priv/regexes")`.
    * `:fixtures_path` - Directory where synced test fixtures are stored.
      Defaults to `Path.join(File.cwd!(), "test/fixtures")`.
    * `:load_on_start` - Whether `DeviceIdentifier.Application` loads regexes on boot
      (defaults to `true`).
  """

  @default_version "6.5.0"

  @doc """
  Returns the configured Matomo `device-detector` version tag.
  """
  @spec version() :: String.t()
  def version do
    Application.get_env(:device_identifier, :version, @default_version)
  end

  @doc """
  Returns the tarball download URL for the configured Matomo database.
  """
  @spec source_url() :: String.t()
  def source_url do
    case Application.get_env(:device_identifier, :source_url) do
      nil -> source_url(version())
      url -> url
    end
  end

  @doc """
  Builds the default GitHub archive URL for a specific Matomo `version` tag.

  ## Examples

      iex> DeviceIdentifier.Config.source_url("6.5.0")
      "https://github.com/matomo-org/device-detector/archive/refs/tags/6.5.0.tar.gz"

  """
  @spec source_url(String.t()) :: String.t()
  def source_url(version) when is_binary(version) do
    "https://github.com/matomo-org/device-detector/archive/refs/tags/#{version}.tar.gz"
  end

  @doc """
  Returns the target directory path for compiled YAML regex databases.
  """
  @spec database_path() :: String.t()
  def database_path do
    case Application.get_env(:device_identifier, :database_path) do
      nil -> Application.app_dir(:device_identifier, "priv/regexes")
      path -> path
    end
  end

  @doc """
  Returns the target directory path for Matomo YAML test fixtures.
  """
  @spec fixtures_path() :: String.t()
  def fixtures_path do
    case Application.get_env(:device_identifier, :fixtures_path) do
      nil -> Path.join(File.cwd!(), "test/fixtures")
      path -> path
    end
  end

  @doc """
  Returns whether the regex database should be loaded automatically on application start.
  """
  @spec load_on_start?() :: boolean()
  def load_on_start? do
    Application.get_env(:device_identifier, :load_on_start, true)
  end
end
