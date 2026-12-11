defmodule DeviceIdentifier.MixProject do
  use Mix.Project

  @version "0.2.0"
  @source_url "https://github.com/pedromvieira/device_identifier"

  def project do
    [
      app: :device_identifier,
      version: @version,
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: description(),
      package: package(),
      docs: docs(),
      source_url: @source_url,
      homepage_url: @source_url,
      dialyzer: [
        plt_add_apps: [:mix]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :inets, :ssl, :public_key],
      mod: {DeviceIdentifier.Application, []}
    ]
  end

  defp deps do
    [
      {:yaml_elixir, "~> 2.11"},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.34", only: [:dev], runtime: false},
      {:benchee, "~> 1.3", only: [:dev, :test], runtime: false}
    ]
  end

  defp description do
    "High-performance, Apache 2.0-licensed Elixir User-Agent and Client Hints parser with UAInspector API parity."
  end

  defp package do
    [
      name: "device_identifier",
      maintainers: ["Pedro Vieira"],
      licenses: ["Apache-2.0"],
      links: %{
        "GitHub" => @source_url,
        "Changelog" => "#{@source_url}/blob/main/CHANGELOG.md"
      },
      files: ~w(lib priv/.gitkeep .formatter.exs mix.exs README.md LICENSE CHANGELOG.md),
      exclude_patterns: [
        ~r/\.yml$/i,
        ~r/\.yaml$/i,
        ~r/\.php$/i,
        ~r/\.jsonl?$/i,
        ~r/priv\/regexes/,
        ~r/test\/fixtures/,
        ~r/test\/snapshots/,
        ~r/\.DS_Store$/
      ]
    ]
  end

  defp docs do
    [
      main: "readme",
      source_url: @source_url,
      source_ref: "v#{@version}",
      extras: ["README.md", "CHANGELOG.md", "LICENSE"]
    ]
  end
end
