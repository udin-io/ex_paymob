defmodule ExPaymob.IntentionTest do
  use ExUnit.Case, async: false

  import Mox

  alias ExPaymob.{Intention, Error}

  setup :verify_on_exit!

  @valid_params %{
    amount: 10000,
    currency: "EGP",
    payment_methods: [12345],
    billing_data: %{
      first_name: "John",
      last_name: "Doe",
      email: "john@example.com",
      phone_number: "+201234567890"
    },
    items: []
  }

  @intention_response %{
    "id" => "int_abc123",
    "client_secret" => "cs_test_secret",
    "payment_methods" => [12345],
    "amount" => 10000,
    "currency" => "EGP",
    "billing_data" => %{
      "first_name" => "John",
      "last_name" => "Doe",
      "email" => "john@example.com",
      "phone_number" => "+201234567890"
    },
    "items" => [],
    "created_at" => "2024-01-01T00:00:00Z"
  }

  describe "create/2" do
    test "creates a payment intention" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, url, _headers, body, _opts ->
        assert url == "https://accept.paymob.com/v1/intention/"
        decoded = Jason.decode!(body)
        assert decoded["amount"] == 10000
        assert decoded["currency"] == "EGP"
        {:ok, 200, [], Jason.encode!(@intention_response)}
      end)

      assert {:ok, response} = Intention.create(@valid_params)
      assert response["id"] == "int_abc123"
      assert response["client_secret"] == "cs_test_secret"
    end

    test "returns error on API failure" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, _url, _headers, _body, _opts ->
        {:ok, 422, [],
         Jason.encode!(%{"message" => "Invalid params", "code" => "validation_error"})}
      end)

      assert {:error, %Error{source: :paymob, status: 422}} = Intention.create(@valid_params)
    end

    test "supports per-request config" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, url, headers, _body, _opts ->
        assert url == "https://uae.paymob.com/v1/intention/"
        assert {"authorization", "Token uae_key"} in headers
        {:ok, 200, [], Jason.encode!(@intention_response)}
      end)

      assert {:ok, _} =
               Intention.create(@valid_params,
                 secret_key: "uae_key",
                 base_url: "https://uae.paymob.com"
               )
    end
  end

  describe "update/3" do
    test "updates a payment intention" do
      expect(ExPaymob.HttpClientMock, :request, fn :put, url, _headers, body, _opts ->
        assert url == "https://accept.paymob.com/v1/intention/cs_test_secret"
        decoded = Jason.decode!(body)
        assert decoded["amount"] == 20000
        {:ok, 200, [], Jason.encode!(Map.put(@intention_response, "amount", 20000))}
      end)

      assert {:ok, response} = Intention.update("cs_test_secret", %{amount: 20000})
      assert response["amount"] == 20000
    end
  end

  describe "checkout_url/3" do
    test "defaults to configured region base URL" do
      url = Intention.checkout_url("cs_secret", "pk_public")

      assert url ==
               "https://accept.paymob.com/unifiedcheckout/?publicKey=pk_public&clientSecret=cs_secret"
    end

    test "uses per-request base_url when provided" do
      url = Intention.checkout_url("cs_secret", "pk_public", base_url: "https://uae.paymob.com")

      assert url ==
               "https://uae.paymob.com/unifiedcheckout/?publicKey=pk_public&clientSecret=cs_secret"
    end

    test "uses per-request region when provided" do
      url = Intention.checkout_url("cs_secret", "pk_public", region: :ksa)

      assert url ==
               "https://ksa.paymob.com/unifiedcheckout/?publicKey=pk_public&clientSecret=cs_secret"
    end
  end
end
