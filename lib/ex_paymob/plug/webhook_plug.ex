defmodule ExPaymob.Plug.WebhookPlug do
  @moduledoc """
  Plug for handling Paymob webhook endpoints.

  Verifies the HMAC signature, parses the payload, and delegates to a handler module.

  ## Usage

      # In your router
      forward "/webhooks/paymob", ExPaymob.Plug.WebhookPlug,
        handler: MyApp.PaymobWebhookHandler,
        hmac_secret: "your_hmac_secret"  # optional, falls back to config

  ## Handler Module

  Your handler module must implement a `handle_event/2` callback:

      defmodule MyApp.PaymobWebhookHandler do
        def handle_event(conn, event) do
          # event is the parsed transaction map
          # Process the webhook event...
          conn
        end
      end
  """

  @behaviour Plug

  import Plug.Conn

  @impl true
  def init(opts) do
    handler = Keyword.fetch!(opts, :handler)
    hmac_secret = Keyword.get(opts, :hmac_secret)
    path = Keyword.get(opts, :path, "/")
    %{handler: handler, hmac_secret: hmac_secret, path: path}
  end

  @impl true
  def call(%Plug.Conn{} = conn, %{handler: handler} = config) do
    with {:ok, raw_body} <- get_raw_body(conn),
         {:ok, payload} <- decode_body(raw_body, conn),
         {:ok, received_hmac} <- get_hmac(conn),
         :ok <- verify(payload, received_hmac, config) do
      event = payload["obj"]
      conn = assign(conn, :paymob_event, event)

      conn
      |> handler.handle_event(event)
      |> maybe_send_response()
    else
      {:error, :no_raw_body} ->
        send_error(conn, 400, "Missing request body")

      {:error, :invalid_json} ->
        send_error(conn, 400, "Invalid JSON body")

      {:error, :no_hmac} ->
        send_error(conn, 400, "Missing HMAC parameter")

      {:error, :invalid_hmac} ->
        send_error(conn, 401, "Invalid HMAC signature")
    end
  end

  defp get_raw_body(conn) do
    case conn.private[:raw_body] do
      nil ->
        case read_body(conn) do
          {:ok, body, _conn} when byte_size(body) > 0 -> {:ok, body}
          _ -> {:error, :no_raw_body}
        end

      body when is_binary(body) and byte_size(body) > 0 ->
        {:ok, body}

      _ ->
        {:error, :no_raw_body}
    end
  end

  defp decode_body(raw_body, conn) do
    json_library = ExPaymob.Config.resolve_json_library(Keyword.new(conn.private))

    case json_library.decode(raw_body) do
      {:ok, payload} -> {:ok, payload}
      {:error, _} -> {:error, :invalid_json}
    end
  end

  defp get_hmac(conn) do
    case conn.query_params["hmac"] || conn.params["hmac"] do
      hmac when is_binary(hmac) -> {:ok, hmac}
      _missing_or_not_text -> {:error, :no_hmac}
    end
  end

  defp verify(payload, received_hmac, config) do
    opts =
      case config.hmac_secret do
        nil -> []
        secret -> [hmac_secret: secret]
      end

    ExPaymob.Webhook.verify_hmac(payload, received_hmac, opts)
  end

  defp maybe_send_response(%Plug.Conn{state: :sent} = conn), do: conn

  defp maybe_send_response(%Plug.Conn{} = conn) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, ~s({"status":"ok"}))
  end

  defp send_error(conn, status, message) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(status, Jason.encode!(%{error: message}))
    |> halt()
  end
end
