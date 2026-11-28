defmodule ArrMovementBridge.MixProject do
  use Mix.Project

  def project do
    [
      app: :arr_movement_bridge,
      version: "1.0.0",
      elixir: "~> 1.14",
      start_permanent: false,
      deps: [],
      description: "ARR from billing lines, and an ARR bridge (new, expansion, downgrade, churn) between two snapshots.",
      package: [licenses: ["MIT"], links: %{"GitHub" => "https://github.com/jaizendra-netizen/arr-movement-bridge", "Glossary page" => "https://www.onegtmlab.dev/glossary/annual-recurring-revenue"}]
    ]
  end

  def application, do: [extra_applications: [:logger]]
end
