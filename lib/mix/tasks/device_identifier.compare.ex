defmodule Mix.Tasks.DeviceIdentifier.Compare do
  @shortdoc "Compares DeviceIdentifier output against legacy ua_inspector data"

  @moduledoc """
  Streams a saved `ua_inspector` `.json` array (such as `priv/uainspector_examples.json`)
  or `.jsonl` snapshot file across CPU cores, compares every field against
  `DeviceIdentifier`, writes a JSON diff report, and prints a summary.

  ## Usage

      mix device_identifier.compare priv/uainspector_examples.json

  ## Options

    * `--output` - Report JSON output path (defaults to `tmp/compare_report.json`)
    * `--limit` - Maximum number of entries to compare
    * `--mode` - Parser mode: `parse` (default) or `client` (`parse_client/2`)
    * `--top` - Number of top diff signatures to display (defaults to `30`)
    * `--include-cpe` - Also compare `DeviceIdentifier.CPE.from_result/1` against legacy `cpe` fields
  """

  use Mix.Task

  alias DeviceIdentifier.Compare

  @switches [
    output: :string,
    limit: :integer,
    mode: :string,
    top: :integer,
    include_cpe: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, positional, invalid} = OptionParser.parse(args, strict: @switches)

    if invalid != [] do
      Mix.raise("Invalid options for mix device_identifier.compare: #{inspect(invalid)}")
    end

    Mix.Task.run("app.start")

    input_path = List.first(positional) || "priv/uainspector_examples.json"
    output_path = Keyword.get(opts, :output, "tmp/compare_report.json")
    mode = parse_mode(Keyword.get(opts, :mode, "parse"))

    compare_opts =
      [
        mode: mode,
        top_diffs: Keyword.get(opts, :top, 30),
        include_cpe: Keyword.get(opts, :include_cpe, false)
      ]
      |> maybe_put_limit(Keyword.get(opts, :limit))

    case Compare.compare_file(input_path, compare_opts) do
      {:ok, report} ->
        :ok = Compare.write_report(report, output_path)
        Mix.shell().info(Compare.format_summary(report))
        Mix.shell().info("\nDetailed diff report written to #{output_path}")

      {:error, reason} ->
        Mix.raise("Failed to compare #{input_path}: #{inspect(reason)}")
    end
  end

  defp parse_mode("parse"), do: :parse
  defp parse_mode("client"), do: :client
  defp parse_mode(other), do: Mix.raise("Invalid --mode #{inspect(other)} (use parse or client)")

  defp maybe_put_limit(opts, nil), do: opts
  defp maybe_put_limit(opts, limit), do: Keyword.put(opts, :limit, limit)
end
