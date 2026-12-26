defmodule ExPaymob.Capture do
  @moduledoc """
  Capture API for authorized Paymob transactions.
  """

  alias ExPaymob.{Amount, Request}

  @endpoint "/api/acceptance/capture"

  @doc """
  Captures an authorized transaction.

  ## Parameters

    * `transaction_id` - The authorized transaction to capture
    * `amount_cents` - Amount to capture in cents, a whole number above zero. Text
      that holds one, such as `"10000"`, and a whole `Decimal` work too. Any other
      amount returns an `ExPaymob.Error` and sends no request.

  ## Examples

      ExPaymob.Capture.create("12345", 10000)
  """
  @spec create(String.t() | integer(), pos_integer() | String.t() | struct(), keyword()) ::
          {:ok, map()} | {:error, ExPaymob.Error.t()}
  def create(transaction_id, amount_cents, opts \\ []) do
    with :ok <- Amount.check_whole(amount_cents, "capture") do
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
