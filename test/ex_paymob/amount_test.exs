defmodule ExPaymob.AmountTest do
  use ExUnit.Case, async: true

  import Mox

  alias ExPaymob.{Capture, Error, Intention, Refund, Subscription, SubscriptionPlan}

  @moduletag :sensitive

  setup do
    test = self()

    stub(ExPaymob.HttpClientMock, :request, fn _method, _url, _headers, body, _opts ->
      send(test, {:sent, Jason.decode!(body)})
      {:ok, 200, [], ~s({"success": true})}
    end)

    :ok
  end

  for {name, module} <- [refund: Refund, capture: Capture] do
    describe "a #{name}" do
      @module module

      test "of zero, less than zero or part of a cent is refused before any request" do
        for amount <-
              [0, -1, 0.5, 10.5, 500.0, "0", "-500", "10.50", "", "500 EGP", nil] ++
                Enum.map(["0", "-500", "10.50"], &Decimal.new/1) do
          assert {:error, %Error{source: :internal, message: message}} =
                   @module.create("12345", amount)

          assert message =~ "not a whole number of cents above zero"
          refute_received {:sent, _}, "sent #{inspect(amount)}"
        end
      end

      test "of a whole number of cents is sent as the caller wrote it" do
        for {amount, sent} <- [
              {1, 1},
              {500, 500},
              {"500", "500"},
              {" 500\n", " 500\n"},
              {Decimal.new("500"), "500"},
              {Decimal.new("5E+2"), "500"}
            ] do
          assert {:ok, _} = @module.create("12345", amount)
          assert_received {:sent, %{"amount_cents" => ^sent}}
        end
      end
    end
  end

  test "a payment, plan or subscription amount below zero or with part of a cent is not sent" do
    for call <- [
          &Intention.create/1,
          &Intention.update("cs_test", &1),
          &SubscriptionPlan.create/1,
          &SubscriptionPlan.update(10, &1),
          &Subscription.create/1,
          &Subscription.update(1, &1)
        ],
        key <- [:amount, "amount", :amount_cents, "amount_cents"],
        amount <- [-1, 10.5, "-500", "10.50", Decimal.new("-500"), Decimal.new("10.50")] do
      assert {:error, %Error{source: :internal, message: message}} = call.(%{key => amount})
      assert message =~ "negative or has part of a cent"
      refute_received {:sent, _}, "sent #{inspect(amount)} as #{inspect(key)}"
    end
  end

  # Paymob's own WooCommerce plugin sends a discount as an item below zero.
  test "a payment of zero, of a whole amount in any form, or with a discount item is sent" do
    for {amount, sent} <- [
          {0, 0},
          {1000.0, 1000.0},
          {"65000", "65000"},
          {"1000.00", "1000.00"},
          {Decimal.new("1000.00"), "1000.00"}
        ] do
      items = [%{"name" => "Discount", "amount" => -500}]
      assert {:ok, _} = Intention.create(%{amount: amount, items: items})
      assert_received {:sent, %{"amount" => ^sent, "items" => ^items}}
    end
  end
end
