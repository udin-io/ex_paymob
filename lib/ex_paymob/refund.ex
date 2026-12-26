defmodule ExPaymob.Refund do
  @moduledoc """
  Refund API for Paymob transactions.
  """

  alias ExPaymob.{Amount, Request}

  @endpoint "/api/acceptance/void_refund/refund"

  @doc """
  Creates a refund for a transaction.

  ## Parameters

    * `transaction_id` - The transaction to refund
    * `amount_cents` - Amount to refund in cents, a whole number above zero. Text
      that holds one, such as `"5000"`, and a whole `Decimal` work too. Any other
      amount returns an `ExPaymob.Error` and sends no request.

  ## Examples

      ExPaymob.Refund.create("12345", 5000)
  """
  @spec create(String.t() | integer(), pos_integer() | String.t() | struct(), keyword()) ::
          {:ok, map()} | {:error, ExPaymob.Error.t()}
  def create(transaction_id, amount_cents, opts \\ []) do
    with :ok <- Amount.check_whole(amount_cents, "refund") do
      Request.new(opts)
      |> Request.put_method(:post)
      |> Request.put_endpoint(@endpoint)
      |> Request.put_params(%{
        transaction_id: to_string(transaction_id),
        amount_cents: amount_cents
      })
      |> Request.make_request()
    end
  end
end
