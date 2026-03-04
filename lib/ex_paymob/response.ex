defmodule ExPaymob.Response do
  @moduledoc """
  Handles JSON response parsing for ExPaymob.
  """

  @doc """
  Parses a JSON response body into a map.
  """
  @spec decode(binary(), keyword()) :: {:ok, map() | list()} | {:error, term()}
  def decode(body, opts \\ []) do
    json_library = ExPaymob.Config.resolve_json_library(opts)
    json_library.decode(body)
  end
end
