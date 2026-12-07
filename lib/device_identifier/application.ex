defmodule DeviceIdentifier.Application do
  @moduledoc """
  OTP Application callback and supervision tree for `DeviceIdentifier`.

  Loads the compiled Matomo regex database into `:persistent_term` on boot when
  `:load_on_start` is `true`, logging a warning instead of crashing if `priv/regexes`
  has not been synced yet.
  """

  use Application

  require Logger

  alias DeviceIdentifier.{Config, Store}

  @impl true
  def start(_type, _args) do
    maybe_load_database()
    children = []
    opts = [strategy: :one_for_one, name: DeviceIdentifier.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp maybe_load_database do
    if Config.load_on_start?() do
      case Store.reload() do
        :ok ->
          :ok

        {:error, reason} ->
          Logger.warning(
            "DeviceIdentifier regex database could not be loaded (#{inspect(reason)}). " <>
              "Run `mix device_identifier.sync` to download Matomo YAML databases."
          )
      end
    end
  end
end
