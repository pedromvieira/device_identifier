defmodule DeviceIdentifier.Store do
  @moduledoc """
  Zero-copy `:persistent_term` storage for compiled Matomo regex databases.

  `reload/1` compiles the database in a short-lived isolated process so all
  temporary YAML parsing structures are reclaimed immediately upon completion,
  then swaps the `:persistent_term` reference atomically.
  """

  alias DeviceIdentifier.{Compiler, Config}

  @key {__MODULE__, :database}

  @doc """
  Returns the currently loaded compiled regex database, or `nil` if not loaded.
  """
  @spec get() :: Compiler.database() | nil
  def get do
    :persistent_term.get(@key, nil)
  end

  @doc """
  Returns `true` if a compiled regex database is loaded and ready for lookups.

  ## Examples

      iex> is_boolean(DeviceIdentifier.Store.ready?())
      true

  """
  @spec ready?() :: boolean()
  def ready? do
    get() != nil
  end

  @doc """
  Returns the Matomo database version string currently loaded in `:persistent_term`,
  or `:unknown` if the database is not loaded.
  """
  @spec database_version() :: String.t() | :unknown
  def database_version do
    case get() do
      %{metadata: %{version: version}} when is_binary(version) -> version
      _ -> :unknown
    end
  end

  @doc """
  Returns metadata (`:version`, `:source_url`, `:synced_at`) for the loaded database,
  or `:unknown` if the database is not loaded.
  """
  @spec database_info() :: map() | :unknown
  def database_info do
    case get() do
      %{metadata: metadata} when is_map(metadata) -> metadata
      _ -> :unknown
    end
  end

  @doc """
  Stores a pre-compiled database in `:persistent_term`.
  """
  @spec put(Compiler.database()) :: :ok
  def put(db) when is_map(db) do
    :persistent_term.put(@key, db)
  end

  @doc """
  Clears any stored database from `:persistent_term`.
  """
  @spec clear() :: :ok
  def clear do
    _ = :persistent_term.erase(@key)
    :ok
  end

  @doc """
  Compiles the YAML database at `path` inside an isolated process and atomically
  replaces the stored database on success.

  If compilation fails, any previously loaded database remains intact.
  """
  @spec reload(String.t()) :: :ok | {:error, term()}
  def reload(path \\ Config.database_path()) when is_binary(path) do
    parent = self()
    ref = make_ref()

    {_pid, monitor_ref} =
      spawn_monitor(fn ->
        result = Compiler.compile_dir(path)
        send(parent, {ref, result})
      end)

    receive do
      {^ref, {:ok, db}} ->
        Process.demonitor(monitor_ref, [:flush])
        :persistent_term.put(@key, db)

      {^ref, {:error, _} = error} ->
        Process.demonitor(monitor_ref, [:flush])
        error

      {:DOWN, ^monitor_ref, :process, _pid, reason} ->
        {:error, {:compiler_crashed, reason}}
    end
  end
end
