defmodule HiveWorker.ConnectionManager do
  require Lager
  use GenServer
  import Supervisor.Spec

  defmodule ConnectionState do
    defstruct connected: false, connection: nil, last_error: nil
  end

  @server_name :connection_manager
  @reconnect_timeout 5000

  def start_link() do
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
    {:ok, pid} = Task.Supervisor.start_child(HiveWorker.TaskSupervisor, HiveWorker.Connection, :start, [self()])
    Process.monitor(pid)
    state = %ConnectionState{connection: pid}
  end

  defp reconnect_after(delay) do
    _timer_ref = Process.send_after(self(), :reconnect, delay)
    :ok
  end

  def handle_call({:send_msg, msg}, _from, state) do
    Lager.info "Sending message"
    send(state.connection, {:send_msg, msg})
    {:reply, :ok, state}
  end

  # Events handling
  #----------------------------------------------------------------------


  def handle_info(:connected, state) do
    state = %{state | connected: true}
    {:noreply, state}
  end

  # def handle_info({:connection_closed, cause}, state) do
  #   Lager.info "Connection closed"
  #   state = %{state | last_error: :connection_closed}
  #   reconnect_after(@reconnect_timeout)
  #   {:noreply, state}
  # end

  def handle_info({:connection_error, cause}, state) do
    Lager.info "Connection error"
    state = %{state | last_error: :connection_error}
    # reconnect_after(@reconnect_timeout)
    {:noreply, state}
  end

  def handle_info(:reconnect, state) do
    state = start_connection(state)
    {:noreply, state}
  end

  def handle_info({:DOWN, ref, :process, _pid, reason}, state) do
    Lager.info "Connection down #{inspect(reason)}"
    reconnect_after(3000)
    state = %{state | connection: nil}
    {:noreply, state}
  end

  def handle_info({:send_msg, msg}, state) do
    Lager.info "Sending message"
    send(state.connection, {:send_msg, msg})

    {:noreply, state}
  end
end
