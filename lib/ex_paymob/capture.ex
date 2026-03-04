defmodule ExPaymob.Capture do
  @moduledoc """
  Capture API for authorized Paymob transactions.
  """

  alias ExPaymob.Request

  @endpoint "/api/acceptance/capture"

  @doc """
  Captures an authorized transaction.

  ## Parameters

    * `transaction_id` - The authorized transaction to capture
    * `amount_cents` - Amount to capture in cents

  ## Examples

      ExPaymob.Capture.create("12345", 10000)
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
