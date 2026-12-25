defmodule Utex.MixProject do
  use Mix.Project

  def project do
    [
      app: :utex,
      version: "0.1.0",
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      test_coverage: [tool: :cover]
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:typed_struct, "~> 0.3.0", runtime: false},
      {:decimal, "~> 2.0"},
      {:jason, "~> 1.4", optional: true},
      {:glazer, "~> 1.4", optional: true},
      {:ex_doc, "~> 0.30", only: :dev}
    ]
  end
end
