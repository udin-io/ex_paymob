defmodule ExPaymob.VoidTest do
  use ExUnit.Case, async: false

  import Mox

  alias ExPaymob.{Void, Error}

  setup :verify_on_exit!

  describe "create/2" do
    test "voids a transaction" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, url, _headers, body, _opts ->
        assert url == "https://accept.paymob.com/api/acceptance/void_refund/void"
        decoded = Jason.decode!(body)
        assert decoded["transaction_id"] == "12345"
        {:ok, 200, [], Jason.encode!(%{"id" => 99, "success" => true, "is_voided" => true})}
      end)

      assert {:ok, response} = Void.create("12345")
      assert response["is_voided"] == true
    end

    test "returns error on failure" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, _url, _headers, _body, _opts ->
        {:ok, 400, [], Jason.encode!(%{"message" => "Cannot void"})}
      end)

      assert {:error, %Error{source: :paymob, status: 400}} = Void.create("12345")
    end
  end
end
