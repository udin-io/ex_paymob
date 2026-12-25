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

  # Records each event it handles in the test's own process.
  defmodule RecordingHandler do
    def handle_event(conn, event) do
      Process.put(:handled, handled() ++ [{event["id"], event["is_refunded"]}])
      conn
    end

    def handled, do: Process.get(:handled, [])

    def seen?(id, event), do: {id, event["is_refunded"]} in handled()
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

    test "the handler gets the signed fields and no other" do
      payload =
        @valid_payload
        |> put_in(["obj", "merchant_note"], "unsigned")
        |> put_in(["obj", "order", "merchant_order_id"], "unsigned")

      conn =
        build_conn_with_payload(payload, compute_hmac(payload))
        |> WebhookPlug.call(WebhookPlug.init(handler: TestHandler, hmac_secret: @hmac_secret))

      assert conn.status == 200
      assert conn.assigns[:handled_event] == @valid_payload["obj"]
      assert conn.assigns[:paymob_event] == @valid_payload["obj"]
    end

    @tag :capture_log
    test "returns 401 for a callback that is not a transaction" do
      payload = Map.put(@valid_payload, "type", "TOKEN")

      conn =
        build_conn_with_payload(payload, compute_hmac(payload))
        |> WebhookPlug.call(WebhookPlug.init(handler: TestHandler, hmac_secret: @hmac_secret))

      assert conn.status == 401
      assert conn.halted
      refute conn.assigns[:handled_event]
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

  describe "call/2 with a callback that arrives again" do
    defp deliver(changes, opts) do
      payload = update_in(@valid_payload, ["obj"], &Map.merge(&1, changes))
      opts = [handler: RecordingHandler, hmac_secret: @hmac_secret] ++ opts

      payload
      |> build_conn_with_payload(compute_hmac(payload))
      |> WebhookPlug.call(WebhookPlug.init(opts))
    end

    test "the handler runs once when seen? knows the callback" do
      for _copy <- 1..2 do
        conn = deliver(%{}, seen?: &RecordingHandler.seen?/2)
        assert conn.status == 200
        assert conn.resp_body == ~s({"status":"ok"})
      end

      assert RecordingHandler.handled() == [{12345, false}]
    end

    test "another transaction, and a new state of the same one, still reach the handler" do
      for changes <- [%{}, %{"id" => 12346}, %{"is_refunded" => true}] do
        assert deliver(changes, seen?: &RecordingHandler.seen?/2).status == 200
      end

      assert RecordingHandler.handled() == [{12345, false}, {12346, false}, {12345, true}]
    end

    test "without seen?, the handler gets every copy" do
      for _copy <- 1..2, do: assert(deliver(%{}, []).status == 200)

      assert RecordingHandler.handled() == [{12345, false}, {12345, false}]
    end

    test "seen? is not asked about a callback with a wrong signature" do
      conn =
        build_conn_with_payload(@valid_payload, "wrong")
        |> WebhookPlug.call(
          WebhookPlug.init(
            handler: RecordingHandler,
            hmac_secret: @hmac_secret,
            seen?: fn _id, _event -> flunk("asked about an unverified callback") end
          )
        )

      assert conn.status == 401
    end

    test "an answer other than true or false raises, and the callback is not dropped as seen" do
      for answer <- [{:error, :db_down}, nil, :ok] do
        assert_raise ArgumentError, ~r/true or false/, fn ->
          deliver(%{}, seen?: fn _id, _event -> answer end)
        end
      end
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

    test "refuses a seen? that is not a function of two arguments" do
      for seen? <- [fn _id -> true end, true, MyApp.Payments] do
        assert_raise ArgumentError, ~r/:seen\?/, fn ->
          WebhookPlug.init(handler: TestHandler, seen?: seen?)
        end
      end
    end

    # Plug.Router and Phoenix's router run init/1 when the app compiles, and
    # store its result in the compiled module.
    test "a router can hold a seen? function" do
      defmodule Router do
        use Plug.Router, init_mode: :compile
        plug :fetch_query_params
        plug :match
        plug :dispatch

        forward "/paymob",
          to: WebhookPlug,
          init_opts: [
            handler: RecordingHandler,
            hmac_secret: "test_hmac_secret",
            seen?: &RecordingHandler.seen?/2
          ]
      end

      for _copy <- 1..2 do
        body = Jason.encode!(@valid_payload)
        conn = conn(:post, "/paymob?hmac=#{compute_hmac(@valid_payload)}", body)
        assert Router.call(conn, Router.init([])).status == 200
      end

      assert RecordingHandler.handled() == [{12345, false}]
    end

    test "accepts handler and hmac_secret" do
      config = WebhookPlug.init(handler: TestHandler, hmac_secret: "secret")
      assert config.handler == TestHandler
      assert config.hmac_secret == "secret"
    end
  end
end
