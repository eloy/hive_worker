defmodule HiveWorker.Ollama do
  require Logger

  @ollama_server "http://127.0.0.1:11434"
  @chat_endpoint "/api/chat"
  @model "deepseek-r1:14b"
  # @model "ministral-3:14b"

  def infer(raw_convo) do
    {:ok, convo} = Poison.decode(raw_convo)
    {:ok, response} = send_request(convo)
    {:ok, response}
  end
  def send_request(messages), do: send_request(messages, %{})

  def send_request(messages, options) do
    model = options[:model] || @model
    temperature = 0.6
    num_ctx = options[:num_ctx] || 10000
    options = %{temperature: temperature, num_ctx: num_ctx}
    payload = %{model: model,  messages: messages, think: false, format: :json, stream: false}
    request(payload)
  end

  defp headers do
    [
      {"Content-Type", "application/json"},
      {"Accept", "application/json"},
    ]
  end


  defp request(input_data) do
    url = @ollama_server <> @chat_endpoint
    {:ok, payload} = Poison.encode(input_data)
    case :hackney.request(:post, url, headers(), payload, [recv_timeout: :infinity]) do
      {:ok, 200, _headers, ref} ->
        {:ok, body} = :hackney.body(ref)
        {:ok, data} = Poison.decode(body)
        {:ok, data["message"]}
      {:ok, _status, _headers, ref} ->
        {:ok, body} = :hackney.body(ref)
        {:error, body}
      {:error, :closed} ->
        {:error, "Connection closed"}
    end
  end

end
