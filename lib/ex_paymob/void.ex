defmodule ExPaymob.Void do
  @moduledoc """
  Void API for Paymob transactions.
  """

  alias ExPaymob.Request

  @endpoint "/api/acceptance/void_refund/void"

  @doc """
  Voids a transaction.

  ## Parameters

    * `transaction_id` - The transaction to void

  ## Examples

      ExPaymob.Void.create("12345")
  """
  @spec create(String.t() | integer(), keyword()) :: {:ok, map()} | {:error, ExPaymob.Error.t()}
  def create(transaction_id, opts \\ []) do
    Request.new(opts)
    |> Request.put_method(:post)
    |> Request.put_endpoint(@endpoint)
    |> Request.put_params(%{transaction_id: to_string(transaction_id)})
    |> Request.make_request()
  end
end
