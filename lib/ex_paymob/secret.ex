defmodule ExPaymob.Secret do
  @moduledoc """
  A Paymob key that prints as `#ExPaymob.Secret<redacted>`.

  ExPaymob wraps the `:secret_key` and `:hmac_secret` of each API request's
  options in this struct when it receives them, so a log line or a crash report
  that shows the request does not show the key.

      iex> secret = ExPaymob.Secret.wrap("sk_example")
      iex> inspect(secret)
      "#ExPaymob.Secret<redacted>"
      iex> ExPaymob.Secret.reveal(secret)
      "sk_example"

  Pass `secret_key: ExPaymob.Secret.wrap(key)` to keep the key out of your own
  log lines and crash reports too. A router that prepares its plugs when it
  compiles cannot store this struct, so give `ExPaymob.Plug.WebhookPlug` its
  secret through the config.
  """

  # The value sits in a closure, so a printer that skips Inspect, such as
  # Erlang's ~p, shows a function and not the key.
  @enforce_keys [:value]
  defstruct [:value]

  @opaque t :: %__MODULE__{value: (-> term())}

  @secret_opts [:secret_key, :hmac_secret]

  @doc "Wraps `value`. `nil` and a value that is already wrapped come back unchanged."
  @spec wrap(term()) :: t() | nil
  def wrap(nil), do: nil
  def wrap(%__MODULE__{} = secret), do: secret
  def wrap(value), do: %__MODULE__{value: fn -> value end}

  @doc "Returns the wrapped value. Any other term comes back unchanged."
  @spec reveal(t() | term()) :: term()
  def reveal(%__MODULE__{value: value}), do: value.()
  def reveal(other), do: other

  @doc false
  @spec wrap_opts(keyword()) :: keyword()
  def wrap_opts(opts) do
    # Name no value here: the options can hold a key.
    if not Keyword.keyword?(opts),
      do: raise(ArgumentError, "ExPaymob request options must be a keyword list")

    Enum.map(opts, fn
      {key, value} when key in @secret_opts -> {key, wrap(value)}
      other -> other
    end)
  end

  defimpl Inspect do
    def inspect(_secret, _opts), do: "#ExPaymob.Secret<redacted>"
  end
end
