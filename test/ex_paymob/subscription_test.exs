defmodule ExPaymob.SubscriptionTest do
  use ExUnit.Case, async: false

  import Mox

  alias ExPaymob.Subscription

  setup :verify_on_exit!

  @subscription_response %{
    "id" => 1,
    "plan" => %{"id" => 10},
    "status" => "active",
    "created_at" => "2024-01-01T00:00:00Z"
  }

  describe "create/2" do
    test "creates a subscription" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, url, _headers, body, _opts ->
        assert url == "https://accept.paymob.com/v1/subscription/"
        decoded = Jason.decode!(body)
        assert decoded["plan_id"] == 10
        {:ok, 200, [], Jason.encode!(@subscription_response)}
      end)

      assert {:ok, response} = Subscription.create(%{plan_id: 10})
      assert response["status"] == "active"
    end
  end

  describe "update/3" do
    test "updates a subscription" do
      expect(ExPaymob.HttpClientMock, :request, fn :put, url, _headers, _body, _opts ->
        assert url == "https://accept.paymob.com/v1/subscription/1/"
        {:ok, 200, [], Jason.encode!(@subscription_response)}
      end)

      assert {:ok, _} = Subscription.update(1, %{})
    end
  end

  describe "suspend/2" do
    test "suspends a subscription" do
      expect(ExPaymob.HttpClientMock, :request, fn :put, url, _headers, _body, _opts ->
        assert url == "https://accept.paymob.com/v1/subscription/1/suspend/"
        {:ok, 200, [], Jason.encode!(Map.put(@subscription_response, "status", "suspended"))}
      end)

      assert {:ok, response} = Subscription.suspend(1)
      assert response["status"] == "suspended"
    end
  end

  describe "resume/2" do
    test "resumes a subscription" do
      expect(ExPaymob.HttpClientMock, :request, fn :put, url, _headers, _body, _opts ->
        assert url == "https://accept.paymob.com/v1/subscription/1/resume/"
        {:ok, 200, [], Jason.encode!(@subscription_response)}
      end)

      assert {:ok, response} = Subscription.resume(1)
      assert response["status"] == "active"
    end
  end

  describe "list/2" do
    test "lists subscriptions" do
      expect(ExPaymob.HttpClientMock, :request, fn :get, url, _headers, nil, _opts ->
        assert url == "https://accept.paymob.com/v1/subscription/"
        {:ok, 200, [], Jason.encode!(%{"results" => [@subscription_response]})}
      end)

      assert {:ok, response} = Subscription.list()
      assert length(response["results"]) == 1
    end
  end
end
