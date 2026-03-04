defmodule ExPaymob.HttpClient do
  @moduledoc """
  Behaviour for HTTP client adapters.

  Implement this behaviour to swap out the HTTP client used by ExPaymob.
  The default implementation uses `Req`.
  """

  @type method :: :get | :post | :put | :patch | :delete
  @type url :: String.t()
  @type headers :: [{String.t(), String.t()}]
  @type body :: String.t() | nil
  @type status :: pos_integer()
  @type opts :: keyword()

  @callback request(method(), url(), headers(), body(), opts()) ::
              {:ok, status(), headers(), binary()} | {:error, term()}
end
