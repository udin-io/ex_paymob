defmodule ExPaymob.Plug.RawBodyReaderTest do
  use ExUnit.Case, async: true

  import Plug.Test
  import Plug.Conn

  alias ExPaymob.Plug.RawBodyReader

  describe "read_body/2" do
    test "caches raw body in conn.private" do
      body = ~s({"amount": 1000})

      conn =
        conn(:post, "/webhook", body)
        |> put_req_header("content-type", "application/json")
        |> Plug.Conn.put_private(:raw_body, nil)

      {:ok, read, conn} = RawBodyReader.read_body(conn)

      assert read == body
      assert conn.private[:raw_body] == body
    end

    test "appends to existing raw body" do
      body = ~s(more data)

      conn =
        conn(:post, "/webhook", body)
        |> put_req_header("content-type", "application/json")
        |> Plug.Conn.put_private(:raw_body, "existing ")

      {:ok, _read, conn} = RawBodyReader.read_body(conn)

      assert conn.private[:raw_body] == "existing more data"
    end
  end
end
