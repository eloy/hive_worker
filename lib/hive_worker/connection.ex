defmodule HiveWorker.Connection do
  require Logger

  @watchdog_delay 10000
  @module Application.get_env(:hive_worker, :module)
  @task_timeout Application.get_env(:hive_worker, :task_timeout) || :infinity

  defstruct manager: nil, last_seen: nil

  def start(manager, server_address, server_port) do
    Logger.debug "Starting connection #{server_address} #{server_port}"
    state = %__MODULE__{manager: manager}
    connect(state, server_address, server_port)
  end

  defp connect(state, server_address, server_port) do
    :ssl.start()
    case :ssl.connect(String.to_charlist(server_address), server_port, [:binary, packet: 2, active: true, reuseaddr: true, verify: :verify_none], :infinity) do
      {:ok, socket} -> setup_session(socket, state)
      {:error, cause} ->
        Logger.error "Connection Error: #{inspect(cause)}"
        send(state.manager, {:connection_error, cause})
        :error
    end
  end

  defp setup_session(socket, state) do
    Logger.debug "Connected"
    send(state.manager, :connected)
    watchdog_ping(socket, state)
    connection_loop(socket, state);
  end

  defp connection_loop(socket, state) do
    receive do
      {:ssl, _socket, message} ->
        # Logger.info "message received #{inspect(data)}"
        case Poison.decode(message) do
          {:error, error} ->
            Logger.error "Invalid message received: #{message} #{inspect(error)}"
            connection_loop(socket, state)

          {:ok, data} ->
            {:ok, state} = handle_message(data, socket, state)
            connection_loop(socket, state)
        end

        connection_loop(socket, state)

      {:ssl_closed, cause} ->
        Logger.debug "ssl_closed"
        Process.exit(self(), :ssl_error)

      {:ssl_error, _} ->
        Logger.error "ssl error"

      {:send_msg, msg} ->
        :ok = send_msg(socket, msg)
        connection_loop(socket, state)

      :watchdog_ping ->
        case watchdog_ping(socket, state) do
          :disconnected -> :error
          ref -> connection_loop(socket, state)
        end

      other ->
        Logger.debug "Other: #{inspect(other)}"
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
        Logger.error("Can't execute task #{inspect(message)}")
        {:ok, state}
    end
  end

  defp send_msg(socket, message) do
    {:ok, json} = Poison.encode message
    :ssl.send socket, json
  end

  defp watchdog_ping(socket, state) do
    # Logger.info "Sending watchdog message"
    case send_msg socket, %{action: :ping} do
      :ok -> Process.send_after self(), :watchdog_ping, @watchdog_delay
      _ -> :disconnected
    end
  end

end
