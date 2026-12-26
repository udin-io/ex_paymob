defmodule ExPaymob.Amount do
  @moduledoc false

  alias ExPaymob.Error

  # Paymob documents a refund or capture amount as a positive integer. Its own
  # samples also send whole amounts as text, so text passes. A float does not,
  # also when it is whole: 500.0 is as likely to mean 500 pounds as 500 cents.
  @spec check_whole(term(), String.t()) :: :ok | {:error, Error.t()}
  def check_whole(amount, name) do
    if whole_above_zero?(amount) do
      :ok
    else
      {:error,
       Error.internal_error(
         "The #{name} amount is not a whole number of cents above zero, so no request was sent"
       )}
    end
  end

  # Paymob documents these totals as integers and does not rule out zero. A
  # whole total written as 1000.0 still goes out. The amounts in `items` may be
  # negative: Paymob's own WooCommerce plugin sends a discount as such an item.
  @spec check_total(term()) :: :ok | {:error, Error.t()}
  def check_total(params) when is_map(params) do
    totals =
      for key <- [:amount, "amount", :amount_cents, "amount_cents"], do: Map.get(params, key)

    if Enum.any?(totals, &(negative?(&1) or part_of_a_cent?(&1))) do
      {:error,
       Error.internal_error(
         "The amount is negative or has part of a cent, so no request was sent"
       )}
    else
      :ok
    end
  end

  def check_total(_params), do: :ok

  # Decimal is not a dependency, so its struct is matched by name. It goes out
  # as text, with decimals when its exponent is below zero.
  defp whole_above_zero?(%{__struct__: Decimal, sign: 1, coef: coef, exp: exp}),
    do: is_integer(coef) and coef > 0 and exp >= 0

  defp whole_above_zero?(amount) when is_binary(amount),
    do: amount =~ ~r/\A\s*\+?0*[1-9][0-9]*\s*\z/

  defp whole_above_zero?(amount), do: is_integer(amount) and amount > 0

  defp negative?(%{__struct__: Decimal, sign: -1, coef: coef}), do: coef != 0
  defp negative?(amount) when is_binary(amount), do: amount =~ ~r/\A\s*-[0.]*[1-9]/
  defp negative?(amount), do: is_number(amount) and amount < 0

  # Counts zeros, because 10 to the power of a caller's exponent can be huge.
  defp part_of_a_cent?(%{__struct__: Decimal, coef: coef, exp: exp})
       when is_integer(coef) and coef > 0 and exp < 0 do
    digits = Integer.to_string(coef)
    byte_size(digits) - byte_size(String.trim_trailing(digits, "0")) < -exp
  end

  defp part_of_a_cent?(amount) when is_binary(amount),
    do: amount =~ ~r/\A\s*[+-]?[0-9]*\.0*[1-9]/

  defp part_of_a_cent?(amount), do: is_float(amount) and trunc(amount) != amount
end
