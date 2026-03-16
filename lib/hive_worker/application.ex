defmodule HiveWorker.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Task.Supervisor, name: HiveWorker.TaskSupervisor},
      %{id: Connection, start: {HiveWorker.ConnectionManager, :start_link, []}},
      # %{id: PythonBridge, start: {HiveWorker.PythonBridge, :start_link, [config]}}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: HiveWorker.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
