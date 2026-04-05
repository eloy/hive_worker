defmodule HiveWorker.ConnectionManager do
  require Logger
  use GenServer
  import Supervisor.Spec

  defmodule ConnectionState do
    defstruct connected: false, connection: nil, last_error: nil
  end

  @server_name :connection_manager
  @reconnect_timeout 5000
  @server_address Application.get_env(:hive_worker, :server_address)
  @server_port Application.get_env(:hive_worker, :server_port)

  def start_link() do
    # Logger.info("Module: #{inspect(module)}")
    GenServer.start_link(__MODULE__, :ok, name: @server_name)
  end

  def send_msg(msg) do
    GenServer.call(@server_name, {:send_msg, msg})
  end


  # callbacks
  #----------------------------------------------------------------------

  def init(:ok) do
    state = %ConnectionState{}
    state = start_connection(state)
    {:ok, state}
  end

  defp start_connection(state) do
    {:ok, pid} = Task.Supervisor.start_child(HiveWorker.TaskSupervisor, HiveWorker.Connection, :start, [self(), @server_address, @server_port])
    Process.monitor(pid)
    state = %{state | connection: pid}
  end

  defp reconnect_after(delay) do
    _timer_ref = Process.send_after(self(), :reconnect, delay)
    :ok
  end

  # Events handling
  #----------------------------------------------------------------------


  def handle_info(:connected, state) do
    state = %{state | connected: true}
    {:noreply, state}
  end

  def handle_info({:connection_error, cause}, state) do
    Logger.error "Connection error: #{inspect cause}"
    state = %{state | last_error: :connection_error}
    # reconnect_after(@reconnect_timeout)
    {:noreply, state}
  end

  def handle_info(:reconnect, state) do
    state = start_connection(state)
    {:noreply, state}
  end

  def handle_info({:DOWN, ref, :process, _pid, reason}, state) do
    Logger.info "Connection down #{inspect(reason)}"
    reconnect_after(3000)
    state = %{state | connection: nil}
    {:noreply, state}
  end
end
