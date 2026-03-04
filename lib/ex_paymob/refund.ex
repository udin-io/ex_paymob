defmodule ExPaymob.Refund do
  @moduledoc """
  Refund API for Paymob transactions.
  """

  alias ExPaymob.Request

  @endpoint "/api/acceptance/void_refund/refund"

  @doc """
  Creates a refund for a transaction.

  ## Parameters

    * `transaction_id` - The transaction to refund
    * `amount_cents` - Amount to refund in cents

  ## Examples

      ExPaymob.Refund.create("12345", 5000)
  """
  @spec create(String.t() | integer(), pos_integer(), keyword()) ::
          {:ok, map()} | {:error, ExPaymob.Error.t()}
  def create(transaction_id, amount_cents, opts \\ []) do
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
