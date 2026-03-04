defmodule ExPaymob.SubscriptionPlanTest do
  use ExUnit.Case, async: false

  import Mox

  alias ExPaymob.SubscriptionPlan

  setup :verify_on_exit!

  @plan_response %{
    "id" => 10,
    "name" => "Premium Plan",
    "amount" => 5000,
    "currency" => "EGP",
    "interval" => "month",
    "status" => "active"
  }

  describe "create/2" do
    test "creates a subscription plan" do
      expect(ExPaymob.HttpClientMock, :request, fn :post, url, _headers, body, _opts ->
        assert url == "https://accept.paymob.com/v1/subscription/plan/"
        decoded = Jason.decode!(body)
        assert decoded["name"] == "Premium Plan"
        {:ok, 200, [], Jason.encode!(@plan_response)}
      end)

      assert {:ok, response} = SubscriptionPlan.create(%{name: "Premium Plan", amount: 5000})
      assert response["name"] == "Premium Plan"
    end
  end

  describe "update/3" do
    test "updates a subscription plan" do
      expect(ExPaymob.HttpClientMock, :request, fn :put, url, _headers, _body, _opts ->
        assert url == "https://accept.paymob.com/v1/subscription/plan/10/"
        {:ok, 200, [], Jason.encode!(@plan_response)}
      end)

      assert {:ok, _} = SubscriptionPlan.update(10, %{name: "Updated Plan"})
    end
  end

  describe "suspend/2" do
    test "suspends a subscription plan" do
      expect(ExPaymob.HttpClientMock, :request, fn :put, url, _headers, _body, _opts ->
        assert url == "https://accept.paymob.com/v1/subscription/plan/10/suspend/"
        {:ok, 200, [], Jason.encode!(Map.put(@plan_response, "status", "suspended"))}
      end)

      assert {:ok, response} = SubscriptionPlan.suspend(10)
      assert response["status"] == "suspended"
    end
  end

  describe "resume/2" do
    test "resumes a subscription plan" do
      expect(ExPaymob.HttpClientMock, :request, fn :put, url, _headers, _body, _opts ->
        assert url == "https://accept.paymob.com/v1/subscription/plan/10/resume/"
        {:ok, 200, [], Jason.encode!(@plan_response)}
      end)

      assert {:ok, _} = SubscriptionPlan.resume(10)
    end
  end

  describe "list/2" do
    test "lists subscription plans" do
      expect(ExPaymob.HttpClientMock, :request, fn :get, url, _headers, nil, _opts ->
        assert url == "https://accept.paymob.com/v1/subscription/plan/"
        {:ok, 200, [], Jason.encode!(%{"results" => [@plan_response]})}
      end)

      assert {:ok, response} = SubscriptionPlan.list()
      assert length(response["results"]) == 1
    end
  end
end
