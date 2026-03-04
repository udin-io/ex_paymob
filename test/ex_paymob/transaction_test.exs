defmodule ExPaymob.TransactionTest do
  use ExUnit.Case, async: false

  import Mox

  alias ExPaymob.{Transaction, Error}

  setup :verify_on_exit!

  @transaction_response %{
    "id" => 12345,
    "amount_cents" => 10000,
    "currency" => "EGP",
    "success" => true,
    "pending" => false,
    "is_auth" => false,
    "is_capture" => true,
    "is_refunded" => false,
    "is_voided" => false,
    "is_3d_secure" => true,
    "error_occured" => false,
    "order" => %{"id" => 67890},
    "source_data" => %{"pan" => "2346", "sub_type" => "MasterCard", "type" => "card"},
    "created_at" => "2024-01-01T00:00:00Z"
  }

  describe "retrieve/2" do
    test "retrieves a transaction by ID" do
      expect(ExPaymob.HttpClientMock, :request, fn :get, url, _headers, nil, _opts ->
        assert url == "https://accept.paymob.com/api/acceptance/transactions/12345"
        {:ok, 200, [], Jason.encode!(@transaction_response)}
      end)

      assert {:ok, response} = Transaction.retrieve("12345")
      assert response["id"] == 12345
      assert response["success"] == true
    end

    test "returns error for non-existent transaction" do
      expect(ExPaymob.HttpClientMock, :request, fn :get, _url, _headers, nil, _opts ->
        {:ok, 404, [], Jason.encode!(%{"detail" => "Not found"})}
      end)

      assert {:error, %Error{source: :paymob, status: 404}} = Transaction.retrieve("99999")
    end
  end

  describe "inquire/2" do
    test "inquires about a transaction" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, url, _headers, body, _opts ->
        assert url == "https://accept.paymob.com/api/ecommerce/orders/transaction_inquiry"
        decoded = Jason.decode!(body)
        assert decoded["merchant_order_id"] == "order_123"
        {:ok, 200, [], Jason.encode!(@transaction_response)}
      end)

      assert {:ok, response} =
               Transaction.inquire(%{merchant_order_id: "order_123"})

      assert response["id"] == 12345
    end
  end
end
