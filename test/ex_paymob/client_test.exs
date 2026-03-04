defmodule ExPaymob.ClientTest do
  use ExUnit.Case, async: false

  import Mox

  alias ExPaymob.{Client, Error}

  setup :verify_on_exit!

  describe "request/4" do
    test "makes a POST request with JSON body" do
      expect(ExPaymob.HttpClientMock, :request, fn method, url, headers, body, _opts ->
        assert method == :post
        assert url == "https://accept.paymob.com/v1/intention/"
        assert {"authorization", "Token sk_explicit"} in headers
        assert {"content-type", "application/json"} in headers
        assert Jason.decode!(body) == %{"amount" => 1000}
        {:ok, 200, [], Jason.encode!(%{"id" => "123"})}
      end)

      assert {:ok, %{"id" => "123"}} =
               Client.request(:post, "/v1/intention/", %{amount: 1000}, secret_key: "sk_explicit")
    end

    test "makes a GET request without body" do
      expect(ExPaymob.HttpClientMock, :request, fn method, _url, _headers, body, _opts ->
        assert method == :get
        assert body == nil
        {:ok, 200, [], Jason.encode!(%{"id" => "456"})}
      end)

      assert {:ok, %{"id" => "456"}} =
               Client.request(:get, "/api/acceptance/transactions/456", %{},
                 secret_key: "sk_test"
               )
    end

    test "uses per-request secret key" do
      expect(ExPaymob.HttpClientMock, :request, fn _method, _url, headers, _body, _opts ->
        assert {"authorization", "Token custom_key"} in headers
        {:ok, 200, [], Jason.encode!(%{})}
      end)

      assert {:ok, _} =
               Client.request(:post, "/v1/intention/", %{}, secret_key: "custom_key")
    end

    test "uses per-request base URL" do
      expect(ExPaymob.HttpClientMock, :request, fn _method, url, _headers, _body, _opts ->
        assert url == "https://uae.paymob.com/v1/intention/"
        {:ok, 200, [], Jason.encode!(%{})}
      end)

      assert {:ok, _} =
               Client.request(:post, "/v1/intention/", %{}, base_url: "https://uae.paymob.com")
    end

    test "returns error for non-2xx status" do
      expect(ExPaymob.HttpClientMock, :request, fn _method, _url, _headers, _body, _opts ->
        {:ok, 401, [], Jason.encode!(%{"message" => "Unauthorized", "code" => "auth_error"})}
      end)

      assert {:error, %Error{source: :paymob, status: 401}} =
               Client.request(:post, "/v1/intention/", %{})
    end

    test "returns network error on transport failure" do
      expect(ExPaymob.HttpClientMock, :request, fn _method, _url, _headers, _body, _opts ->
        {:error, :timeout}
      end)

      assert {:error, %Error{source: :network}} =
               Client.request(:post, "/v1/intention/", %{})
    end

    test "handles non-JSON error response" do
      expect(ExPaymob.HttpClientMock, :request, fn _method, _url, _headers, _body, _opts ->
        {:ok, 500, [], "Internal Server Error"}
      end)

      assert {:error, %Error{source: :paymob, status: 500}} =
               Client.request(:post, "/v1/intention/", %{})
    end

    test "omits auth header when no secret key configured" do
      Application.delete_env(:ex_paymob, :secret_key)

      expect(ExPaymob.HttpClientMock, :request, fn _method, _url, headers, _body, _opts ->
        refute Enum.any?(headers, fn {k, _v} -> k == "authorization" end)
        {:ok, 200, [], Jason.encode!(%{})}
      end)

      assert {:ok, _} = Client.request(:post, "/test", %{}, secret_key: nil)
    after
      Application.put_env(:ex_paymob, :secret_key, "test_secret_key")
    end
  end
end
