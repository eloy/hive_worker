defmodule HiveWorker.Connection do
  require Lager

  @watchdog_delay 10000
  @module Application.get_env(:hive_worker, :module)
  @task_timeout Application.get_env(:hive_worker, :task_timeout) || 10000

  defstruct manager: nil, last_seen: nil

  def start(manager, server_address, server_port) do
    Lager.debug "Starting #{@server} #{@port} #{@cacert_file}"
    state = %__MODULE__{manager: manager}
    connect(state, server_address, server_port)
  end

  defp connect(state, server_address, server_port) do
    :ssl.start()
    case :ssl.connect(String.to_charlist(server_address), server_port, [:binary, packet: 2, active: true, reuseaddr: true, verify: :verify_none], :infinity) do
      {:ok, socket} -> setup_session(socket, state)
      {:error, cause} ->
        Lager.error "Connection Error: #{inspect(cause)}"
        send(state.manager, {:connection_error, cause})
        :error
    end
  end

  defp setup_session(socket, state) do
    Lager.debug "Connected"
    send(state.manager, :connected)
    watchdog_ping(socket, state)
    connection_loop(socket, state);
  end

  defp connection_loop(socket, state) do
    receive do
      {:ssl, _socket, message} ->
        # Lager.info "message received #{inspect(data)}"
        case Poison.decode(message) do
          {:error, error} ->
            Lager.error "Invalid message received: #{message} #{inspect(error)}"
            connection_loop(socket, state)

          {:ok, data} ->
            {:ok, state} = handle_message(data, socket, state)
            connection_loop(socket, state)
        end

        connection_loop(socket, state)

      {:ssl_closed, cause} ->
        Lager.debug "ssl_closed"
        Process.exit(self(), :ssl_error)

      {:ssl_error, _} ->
        Lager.error "ssl error"

      {:send_msg, msg} ->
        :ok = send_msg(socket, msg)
        connection_loop(socket, state)

      :watchdog_ping ->
        case watchdog_ping(socket, state) do
          :disconnected -> :error
          ref -> connection_loop(socket, state)
        end

      other ->
        Lager.debug "Other: #{inspect(other)}"
        connection_loop(socket, state)
    end
  end

  defp handle_message(%{"action" => "ping"}, _socket, state), do: {:ok, state}

  defp handle_message(message, socket, state) do
    task = Task.Supervisor.async_nolink(HiveWorker.TaskSupervisor, @module, :handle_message, [message])
    case Task.yield(task, @task_timeout) || Task.shutdown(task) do
      {:ok, :ok} -> {:ok, state}
      {:ok, {:reply, message}} ->
        send_msg(socket, message)
        {:ok, state}

      nil ->
        Lager.error("Can't execute task #{inspect(message)}")
        {:ok, state}
    end
  end

  defp send_msg(socket, message) do
    {:ok, json} = Poison.encode message
    :ssl.send socket, json
  end

  defp watchdog_ping(socket, state) do
    # Lager.info "Sending watchdog message"
    case send_msg socket, %{action: :ping} do
      :ok -> Process.send_after self(), :watchdog_ping, @watchdog_delay
      _ -> :disconnected
    end
  end

end
