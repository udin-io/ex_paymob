defmodule ExPaymob.HttpClient do
  @moduledoc """
  Behaviour for HTTP client adapters.

  Implement this behaviour to swap out the HTTP client used by ExPaymob.
  The default implementation uses `Req`.

  The key is in the `authorization` header. The options hold it only as an
  `ExPaymob.Secret`. Keep that header out of your client's errors: ExPaymob
  cannot take the key out of them.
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
