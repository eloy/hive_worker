defmodule HiveWorker.PythonBridge do
  use GenServer
  require Lager
  defstruct [pid: nil, ref: nil]

  @server_name :python_bridge
  @model_bridge_module :model_bridge

  # Client API
  #----------------------------------------------------------------------

  def start_link(config) do
    GenServer.start_link(__MODULE__, config, name: @server_name)
  end

  def infer(data) do
    GenServer.call(@server_name, {:infer, data}, 50000)
  end

  def shutdown do
    GenServer.call(@server_name, :shutdown)
  end


  # Server callbacks
  #----------------------------------------------------------------------

  def init(config) do
    {:ok, pid, ref} = start_python(config)
    state = %__MODULE__{pid: pid, ref: ref}
    {:ok, state}
  end

  def handle_call(:shutdown, _from, state) do
    stop_python(state.pid, state.ref)
    state = %{state | pid: nil, ref: nil}
    {:reply, :ok, state}
  end

  def handle_call({:infer, data}, _from, state) do
    {:ok, prediction, score} = :python.call state.pid, @model_bridge_module, :infer, [data]
    {:reply, {:ok, prediction, score}, state}
  end

  defp start_python(config) do
    Lager.info "Starting python model"
    path = [:code.priv_dir(:hive_worker), "python"] |> Path.join()

    python = "#{config["conda_env"]}/bin/python"
    {:ok, pid} = :python.start([{:python_path, to_charlist(path)}, {:python, to_charlist(python)}])
    ref = Process.monitor(pid)
    :python.call pid, @model_bridge_module, :init_model, [config["model_path"]]
    {:ok, pid, ref}
  end

  defp stop_python(pid, ref) do
    Process.demonitor(ref)
    :python.stop(pid)
  end

  def handle_info({:DOWN, _ref, :process, _pid, cause}, state) do
    Lager.info "Python model exited: #{cause}"
    state = %{state | pid: nil, ref: nil, current_model: nil}
    {:noreply, state}
  end
end
