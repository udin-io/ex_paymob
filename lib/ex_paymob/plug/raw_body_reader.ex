if Code.ensure_loaded?(Plug) do
  defmodule ExPaymob.Plug.RawBodyReader do
    @moduledoc """
    Custom body reader that caches the raw request body in `conn.private[:raw_body]`.

    This is needed for HMAC verification, which must be computed on the raw body
    before any JSON parsing modifies it.

    ## Usage in your endpoint

        plug Plug.Parsers,
          parsers: [:json],
          json_decoder: Jason,
          body_reader: {ExPaymob.Plug.RawBodyReader, :read_body, []}
    """

    @doc """
    Reads the body and caches it in `conn.private[:raw_body]`.

    Conforms to the `Plug.Parsers` `:body_reader` callback format.
    """
    @spec read_body(Plug.Conn.t(), keyword()) ::
            {:ok, binary(), Plug.Conn.t()} | {:more, binary(), Plug.Conn.t()} | {:error, term()}
    def read_body(%Plug.Conn{} = conn, opts \\ []) do
      case Plug.Conn.read_body(conn, opts) do
        {:ok, body, conn} ->
          existing = conn.private[:raw_body] || ""
          conn = Plug.Conn.put_private(conn, :raw_body, existing <> body)
          {:ok, body, conn}

        {:more, body, conn} ->
          existing = conn.private[:raw_body] || ""
          conn = Plug.Conn.put_private(conn, :raw_body, existing <> body)
          {:more, body, conn}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end
end
