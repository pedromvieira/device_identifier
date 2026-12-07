defmodule Mix.Tasks.DeviceIdentifierTasksTest do
  use ExUnit.Case, async: false

  alias Mix.Tasks.DeviceIdentifier.{Compare, Sync, SyncFixtures}

  @moduletag :tmp_dir

  test "mix device_identifier.sync raises on invalid flags" do
    assert_raise Mix.Error, ~r/Invalid options/, fn ->
      Sync.run(["--unknown-flag", "1"])
    end
  end

  test "mix device_identifier.sync_fixtures raises on invalid flags" do
    assert_raise Mix.Error, ~r/Invalid options/, fn ->
      SyncFixtures.run(["--unknown-flag", "1"])
    end
  end

  test "mix device_identifier.compare compares a JSON file and writes report", %{tmp_dir: tmp_dir} do
    input_path = Path.join(tmp_dir, "input.json")
    output_path = Path.join(tmp_dir, "out.json")

    File.write!(
      input_path,
      JSON.encode!([
        %{
          "user_agent" => "",
          "data" =>
            JSON.encode!(%{
              "os" => "unknown",
              "client" => "unknown",
              "device" => "unknown",
              "os_family" => "unknown",
              "browser_family" => "unknown"
            })
        }
      ])
    )

    Mix.shell(Mix.Shell.Process)

    try do
      Compare.run([
        input_path,
        "--output",
        output_path,
        "--mode",
        "parse",
        "--top",
        "5",
        "--include-cpe"
      ])

      assert_received {:mix_shell, :info, [summary]}
      assert summary =~ "Comparison Summary"
      assert summary =~ "CPE 2.3 Comparison Summary:"
      assert File.regular?(output_path)
    after
      Mix.shell(Mix.Shell.IO)
    end
  end
end
