defmodule ExPaymob.CaptureTest do
  use ExUnit.Case, async: false

  import Mox

  alias ExPaymob.{Capture, Error}

  setup :verify_on_exit!

  describe "create/3" do
    test "captures an authorized transaction" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, url, _headers, body, _opts ->
        assert url == "https://accept.paymob.com/api/acceptance/capture"
        decoded = Jason.decode!(body)
        assert decoded["transaction_id"] == "12345"
        assert decoded["amount_cents"] == 10000
        {:ok, 200, [], Jason.encode!(%{"id" => 99, "success" => true, "is_capture" => true})}
      end)

      assert {:ok, response} = Capture.create("12345", 10000)
      assert response["is_capture"] == true
    end

    test "returns error on failure" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, _url, _headers, _body, _opts ->
        {:ok, 400, [], Jason.encode!(%{"message" => "Already captured"})}
      end)

      assert {:error, %Error{source: :paymob, status: 400}} = Capture.create("12345", 10000)
    end
  end
end
