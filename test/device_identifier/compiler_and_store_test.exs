defmodule DeviceIdentifier.CompilerAndStoreTest do
  use ExUnit.Case, async: false

  alias DeviceIdentifier.{Compiler, Config, Store}

  doctest DeviceIdentifier.Compiler
  doctest DeviceIdentifier.Store

  setup do
    original = Store.get()

    on_exit(fn ->
      if original do
        Store.put(original)
      else
        Store.clear()
      end
    end)

    :ok
  end

  test "compile_dir/1 compiles all 20 Matomo datasets and preserves YAML key order" do
    assert {:ok, db} = Compiler.compile_dir(Config.database_path())

    assert length(db.bots) > 100
    assert length(db.oss) > 50
    assert length(db.browsers) > 100
    assert length(db.browser_engines) > 5
    assert length(db.feed_readers) > 10
    assert length(db.libraries) > 50
    assert length(db.mediaplayers) > 10
    assert length(db.mobile_apps) > 100
    assert length(db.pim) > 5
    assert map_size(db.hint_apps) > 50
    assert map_size(db.hint_browsers) > 50

    assert Enum.take(db.vendor_fragments, 3) |> Enum.map(&elem(&1, 0)) == [
             "Dell",
             "Acer",
             "Sony"
           ]

    assert Enum.take(db.devices.mobiles, 3) |> Enum.map(& &1.brand) == [
             "Ace",
             "Tunisie Telecom",
             "SFR"
           ]

    assert length(db.devices.televisions) > 20
    assert length(db.devices.consoles) > 2
  end

  test "compile_dir/1 returns error for missing database directory" do
    assert {:error, {:missing_database, "/tmp/definitely_missing_db_dir"}} =
             Compiler.compile_dir("/tmp/definitely_missing_db_dir")
  end

  test "Store.ready?/0 is true on boot and failed reload preserves existing database" do
    assert Store.ready?()
    before_db = Store.get()

    assert {:error, {:missing_database, "/tmp/definitely_missing_db_dir"}} =
             Store.reload("/tmp/definitely_missing_db_dir")

    assert Store.ready?()
    assert Store.get() == before_db
  end
end
