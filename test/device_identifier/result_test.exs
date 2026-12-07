defmodule DeviceIdentifier.ResultTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.Result

  doctest DeviceIdentifier.Result

  test "Result structs default unresolved fields to :unknown" do
    assert %Result{
             user_agent: nil,
             browser_family: :unknown,
             client: :unknown,
             device: :unknown,
             os: :unknown,
             os_family: :unknown
           } = %Result{}

    assert %Result.Bot{
             user_agent: nil,
             name: :unknown,
             category: :unknown,
             url: :unknown,
             producer: :unknown
           } = %Result.Bot{}

    assert %Result.BotProducer{name: :unknown, url: :unknown} = %Result.BotProducer{}

    assert %Result.Client{
             type: :unknown,
             name: :unknown,
             version: :unknown,
             engine: :unknown,
             engine_version: :unknown
           } = %Result.Client{}

    assert %Result.Device{type: :unknown, brand: :unknown, model: :unknown} = %Result.Device{}
    assert %Result.OS{name: :unknown, version: :unknown, platform: :unknown} = %Result.OS{}
  end
end
