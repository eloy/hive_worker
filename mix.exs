defmodule HiveWorker.MixProject do
  use Mix.Project

  def project do
    [
      app: :hive_worker,
      version: "0.1.0",
      elixir: "~> 1.12",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :lager, :poison, :ssl, :erlport, :hackney],
      mod: {HiveWorker.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:lager, github: "basho/lager", override: true},
      {:exlager, github: "khia/exlager"},
      {:poison, "~> 3.1"},
      {:yaml_elixir, "~> 2.9"},
      {:erlport, "~> 0.10.1"},
      {:hackney, "~> 1.23"},
    ]
  end
end
