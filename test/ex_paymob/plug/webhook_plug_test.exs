defmodule ExPaymob.Plug.WebhookPlugTest do
  use ExUnit.Case, async: true

  import Plug.Test
  import Plug.Conn

  alias ExPaymob.Plug.WebhookPlug

  @hmac_secret "test_hmac_secret"

  @valid_payload %{
    "obj" => %{
      "amount_cents" => 10000,
      "created_at" => "2024-01-15T10:30:00.000000",
      "currency" => "EGP",
      "error_occured" => false,
      "has_parent_transaction" => false,
      "id" => 12345,
      "integration_id" => 67890,
      "is_3d_secure" => true,
      "is_auth" => false,
      "is_capture" => false,
      "is_refunded" => false,
      "is_standalone_payment" => true,
      "is_voided" => false,
      "order" => %{"id" => 99999},
      "owner" => 11111,
      "pending" => false,
      "source_data" => %{
        "pan" => "2346",
        "sub_type" => "MasterCard",
        "type" => "card"
      },
      "success" => true
    }
  }

  defmodule TestHandler do
    def handle_event(conn, event) do
      Plug.Conn.assign(conn, :handled_event, event)
    end
  end

  defmodule SendingHandler do
    def handle_event(conn, _event) do
      conn
      |> Plug.Conn.put_resp_content_type("text/plain")
      |> Plug.Conn.send_resp(202, "accepted")
    end
  end

  defp compute_hmac(payload) do
    ExPaymob.Webhook.compute_hmac(payload, hmac_secret: @hmac_secret)
  end

  defp build_conn_with_payload(payload, hmac) do
    body = Jason.encode!(payload)

    conn(:post, "/webhook?hmac=#{hmac}", body)
    |> put_req_header("content-type", "application/json")
    |> Plug.Conn.put_private(:raw_body, body)
    |> Plug.Conn.fetch_query_params()
  end

  describe "call/2 with valid HMAC" do
    test "verifies and assigns event" do
      hmac = compute_hmac(@valid_payload)

      conn =
        build_conn_with_payload(@valid_payload, hmac)
        |> WebhookPlug.call(WebhookPlug.init(handler: TestHandler, hmac_secret: @hmac_secret))

      assert conn.status == 200
      assert conn.assigns[:paymob_event] == @valid_payload["obj"]
    end

    test "allows handler to send custom response" do
      hmac = compute_hmac(@valid_payload)

      conn =
        build_conn_with_payload(@valid_payload, hmac)
        |> WebhookPlug.call(WebhookPlug.init(handler: SendingHandler, hmac_secret: @hmac_secret))

      assert conn.status == 202
      assert conn.resp_body == "accepted"
    end
  end

  describe "call/2 with invalid HMAC" do
    test "returns 401" do
      conn =
        build_conn_with_payload(@valid_payload, "invalid_hmac")
        |> WebhookPlug.call(WebhookPlug.init(handler: TestHandler, hmac_secret: @hmac_secret))

      assert conn.status == 401
      assert conn.halted
      body = Jason.decode!(conn.resp_body)
      assert body["error"] =~ "Invalid HMAC"
    end
  end

  describe "call/2 with missing HMAC" do
    test "returns 400 when hmac query param is missing" do
      body = Jason.encode!(@valid_payload)

      conn =
        conn(:post, "/webhook", body)
        |> put_req_header("content-type", "application/json")
        |> Plug.Conn.put_private(:raw_body, body)
        |> Plug.Conn.fetch_query_params()
        |> WebhookPlug.call(WebhookPlug.init(handler: TestHandler, hmac_secret: @hmac_secret))

      assert conn.status == 400
      assert conn.halted
    end
  end

  describe "call/2 with a malformed request" do
    test "returns 400 when the hmac query param is not text" do
      body = Jason.encode!(@valid_payload)

      conn =
        conn(:post, "/webhook?hmac[]=abc", body)
        |> put_req_header("content-type", "application/json")
        |> Plug.Conn.put_private(:raw_body, body)
        |> Plug.Conn.fetch_query_params()
        |> WebhookPlug.call(WebhookPlug.init(handler: TestHandler, hmac_secret: @hmac_secret))

      assert conn.status == 400
      assert conn.halted
      refute conn.assigns[:handled_event]
    end

    test "returns 401 when the body is JSON but not an object" do
      for body <- ["[1,2]", "5", ~s("text"), ~s({"obj":"text"})] do
        conn =
          conn(:post, "/webhook?hmac=abc", body)
          |> put_req_header("content-type", "application/json")
          |> Plug.Conn.put_private(:raw_body, body)
          |> Plug.Conn.fetch_query_params()
          |> WebhookPlug.call(WebhookPlug.init(handler: TestHandler, hmac_secret: @hmac_secret))

        assert conn.status == 401
        assert conn.halted
        refute conn.assigns[:handled_event]
      end
    end

    test "returns 401 for a null body or an object field, even when the signature covers empty text" do
      hmac = :crypto.mac(:hmac, :sha512, @hmac_secret, "") |> Base.encode16(case: :lower)

      for body <- ["null", ~s({"obj":null}), ~s({"obj":{"amount_cents":{}}})] do
        conn =
          conn(:post, "/webhook?hmac=#{hmac}", body)
          |> put_req_header("content-type", "application/json")
          |> Plug.Conn.put_private(:raw_body, body)
          |> Plug.Conn.fetch_query_params()
          |> WebhookPlug.call(WebhookPlug.init(handler: TestHandler, hmac_secret: @hmac_secret))

        assert conn.status == 401, "body #{body}"
        assert conn.halted
        refute conn.assigns[:handled_event]
      end
    end
  end

  describe "call/2 with missing body" do
    test "returns 400 when body is empty" do
      conn =
        conn(:post, "/webhook?hmac=abc", "")
        |> put_req_header("content-type", "application/json")
        |> Plug.Conn.put_private(:raw_body, "")
        |> Plug.Conn.fetch_query_params()
        |> WebhookPlug.call(WebhookPlug.init(handler: TestHandler, hmac_secret: @hmac_secret))

      assert conn.status == 400
      assert conn.halted
    end
  end

  describe "init/1" do
    test "requires handler option" do
      assert_raise KeyError, ~r/handler/, fn ->
        WebhookPlug.init([])
      end
    end

    test "accepts handler and hmac_secret" do
      config = WebhookPlug.init(handler: TestHandler, hmac_secret: "secret")
      assert config.handler == TestHandler
      assert config.hmac_secret == "secret"
    end
  end
end
