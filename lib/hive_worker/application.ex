defmodule HiveWorker.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    {:ok, config} = read_config()

    children = [
      {Task.Supervisor, name: HiveWorker.TaskSupervisor},
      %{id: Connection, start: {HiveWorker.ConnectionManager, :start_link, [config]}},
      # %{id: PythonBridge, start: {HiveWorker.PythonBridge, :start_link, [config]}}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: HiveWorker.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp read_config do
    config_file = Application.get_env(:hive_worker, :config_file)
    YamlElixir.read_from_file(config_file)
  end
end
