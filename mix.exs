defmodule Utex.MixProject do
  use Mix.Project

  def project do
    [
      app: :utex,
      version: "0.1.0",
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      dialyzer: [
        plt_add_deps: :app_tree,
        ignore_warnings: ".dialyzer_ignore.exs"
      ]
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
      {:decimal, "~> 3.0"},
      {:jason, "~> 1.4", optional: true},
      # {:glazer, "~> 1.4", optional: true, manager: :mix},
      {:glazer, "~> 1.4", optional: true},
      {:ex_doc, "~> 0.30", only: :dev},
      {:exalign, "~> 0.1", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: :dev, runtime: false},
      {:dialyxir, "~> 1.4", only: :dev, runtime: false}
    ]
  end
end
