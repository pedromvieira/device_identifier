defmodule DeviceIdentifier.ConfigTest do
  use ExUnit.Case, async: false

  alias DeviceIdentifier.Config

  doctest DeviceIdentifier.Config

  setup do
    keys = [:version, :source_url, :database_path, :fixtures_path, :load_on_start]

    original =
      Enum.map(keys, fn key ->
        {key, Application.fetch_env(:device_identifier, key)}
      end)

    on_exit(fn ->
      Enum.each(original, fn
        {key, {:ok, value}} -> Application.put_env(:device_identifier, key, value)
        {key, :error} -> Application.delete_env(:device_identifier, key)
      end)
    end)

    :ok
  end

  test "returns sensible defaults" do
    assert Config.version() == "6.5.0"

    assert Config.source_url() ==
             "https://github.com/matomo-org/device-detector/archive/refs/tags/6.5.0.tar.gz"

    assert String.ends_with?(Config.database_path(), "/priv/regexes")
    assert String.ends_with?(Config.fixtures_path(), "/test/fixtures")
    assert Config.load_on_start?() == true
  end

  test "source_url/1 builds archive URL for a specific version" do
    assert Config.source_url("6.4.2") ==
             "https://github.com/matomo-org/device-detector/archive/refs/tags/6.4.2.tar.gz"
  end

  test "respects application environment overrides" do
    Application.put_env(:device_identifier, :version, "6.4.8")
    assert Config.version() == "6.4.8"

    assert Config.source_url() ==
             "https://github.com/matomo-org/device-detector/archive/refs/tags/6.4.8.tar.gz"

    Application.put_env(:device_identifier, :source_url, "https://mirror.example.com/db.tar.gz")
    assert Config.source_url() == "https://mirror.example.com/db.tar.gz"

    Application.put_env(:device_identifier, :database_path, "/tmp/custom_regexes")
    assert Config.database_path() == "/tmp/custom_regexes"

    Application.put_env(:device_identifier, :fixtures_path, "/tmp/custom_fixtures")
    assert Config.fixtures_path() == "/tmp/custom_fixtures"

    Application.put_env(:device_identifier, :load_on_start, false)
    assert Config.load_on_start?() == false
  end
end
