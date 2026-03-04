defmodule ExPaymob.RefundTest do
  use ExUnit.Case, async: false

  import Mox

  alias ExPaymob.{Refund, Error}

  setup :verify_on_exit!

  describe "create/3" do
    test "creates a refund" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, url, _headers, body, _opts ->
        assert url == "https://accept.paymob.com/api/acceptance/void_refund/refund"
        decoded = Jason.decode!(body)
        assert decoded["transaction_id"] == "12345"
        assert decoded["amount_cents"] == 5000
        {:ok, 200, [], Jason.encode!(%{"id" => 99, "success" => true, "is_refunded" => true})}
      end)

      assert {:ok, response} = Refund.create("12345", 5000)
      assert response["success"] == true
    end

    test "handles integer transaction_id" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, _url, _headers, body, _opts ->
        decoded = Jason.decode!(body)
        assert decoded["transaction_id"] == "12345"
        {:ok, 200, [], Jason.encode!(%{"success" => true})}
      end)

      assert {:ok, _} = Refund.create(12345, 5000)
    end

    test "returns error on failure" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, _url, _headers, _body, _opts ->
        {:ok, 400, [], Jason.encode!(%{"message" => "Insufficient balance"})}
      end)

      assert {:error, %Error{source: :paymob, status: 400}} = Refund.create("12345", 5000)
    end
  end
end
