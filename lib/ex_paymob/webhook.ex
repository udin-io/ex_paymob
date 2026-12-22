defmodule ExPaymob.Webhook do
  @moduledoc """
  Webhook HMAC-SHA512 verification and parsing for Paymob callbacks.

  Paymob sends transaction callbacks with an HMAC signature in the query parameter `hmac`.
  The signature is computed by concatenating 20 specific fields (no separator) and
  computing HMAC-SHA512 with your HMAC secret key.

  ## HMAC Fields (in order)

  1. `amount_cents`
  2. `created_at`
  3. `currency`
  4. `error_occured`
  5. `has_parent_transaction`
  6. `id`
  7. `integration_id`
  8. `is_3d_secure`
  9. `is_auth`
  10. `is_capture`
  11. `is_refunded`
  12. `is_standalone_payment`
  13. `is_voided`
  14. `order.id`
  15. `owner`
  16. `pending`
  17. `source_data.pan`
  18. `source_data.sub_type`
  19. `source_data.type`
  20. `success`
  """

  @hmac_fields [
    {:amount_cents, ["obj", "amount_cents"]},
    {:created_at, ["obj", "created_at"]},
    {:currency, ["obj", "currency"]},
    {:error_occured, ["obj", "error_occured"]},
    {:has_parent_transaction, ["obj", "has_parent_transaction"]},
    {:id, ["obj", "id"]},
    {:integration_id, ["obj", "integration_id"]},
    {:is_3d_secure, ["obj", "is_3d_secure"]},
    {:is_auth, ["obj", "is_auth"]},
    {:is_capture, ["obj", "is_capture"]},
    {:is_refunded, ["obj", "is_refunded"]},
    {:is_standalone_payment, ["obj", "is_standalone_payment"]},
    {:is_voided, ["obj", "is_voided"]},
    {:order_id, ["obj", "order", "id"]},
    {:owner, ["obj", "owner"]},
    {:pending, ["obj", "pending"]},
    {:source_data_pan, ["obj", "source_data", "pan"]},
    {:source_data_sub_type, ["obj", "source_data", "sub_type"]},
    {:source_data_type, ["obj", "source_data", "type"]},
    {:success, ["obj", "success"]}
  ]

  @doc """
  Verifies the HMAC signature of a webhook payload.

  Uses timing-safe comparison via `Plug.Crypto.secure_compare/2`. Returns
  `{:error, :invalid_hmac}` without comparing for a missing or non-text HMAC,
  a payload whose `"obj"` is not a map, or a signed field that is a list, a
  map, or sits under a value that is neither a map nor nil. An empty HMAC
  secret refuses every webhook.

  ## Parameters

    * `payload` - The decoded JSON payload from the webhook body
    * `received_hmac` - The HMAC from the `hmac` query parameter
    * `opts` - Options, can include `hmac_secret` override
  """
  @spec verify_hmac(map(), String.t(), keyword()) :: :ok | {:error, :invalid_hmac}
  def verify_hmac(payload, received_hmac, opts \\ [])

  def verify_hmac(%{"obj" => obj} = payload, received_hmac, opts)
      when is_map(obj) and is_binary(received_hmac) do
    if keyed?(opts) and Enum.all?(@hmac_fields, fn {_name, path} -> signable?(payload, path) end) do
      payload
      |> compute_hmac(opts)
      |> Plug.Crypto.secure_compare(received_hmac)
      |> verdict()
    else
      verdict(false)
    end
  end

  def verify_hmac(_payload, _received_hmac, _opts), do: verdict(false)

  @doc """
  Computes the HMAC-SHA512 hex digest for a webhook payload.
  """
  @spec compute_hmac(map(), keyword()) :: String.t()
  def compute_hmac(payload, opts \\ []) do
    hmac_secret = ExPaymob.Config.resolve(:hmac_secret, opts)
    message = payload |> hmac_fields() |> Enum.join()

    :crypto.mac(:hmac, :sha512, hmac_secret, message)
    |> Base.encode16(case: :lower)
  end

  @doc """
  Verifies HMAC and parses the webhook payload in one step.

  Returns the transaction object on success.
  """
  @spec verify_and_parse(map(), String.t(), keyword()) ::
          {:ok, map()} | {:error, :invalid_hmac}
  def verify_and_parse(payload, received_hmac, opts \\ []) do
    case verify_hmac(payload, received_hmac, opts) do
      :ok -> {:ok, payload["obj"]}
      error -> error
    end
  end

  @doc """
  Verifies the HMAC for subscription webhook events.

  Subscription HMACs use the format: `"{trigger_type}for{subscription_id}"`.
  A non-text HMAC, a payload that is not a map, or a type or id that is not
  text, a number, a boolean or nil returns `{:error, :invalid_hmac}`, and so
  does an empty HMAC secret.
  """
  @spec verify_subscription_hmac(map(), String.t(), keyword()) ::
          :ok | {:error, :invalid_hmac}
  def verify_subscription_hmac(payload, received_hmac, opts \\ [])

  def verify_subscription_hmac(payload, received_hmac, opts)
      when is_map(payload) and is_binary(received_hmac) do
    if keyed?(opts) and signable?(payload, ["type"]) and signable?(payload, ["obj", "id"]) do
      subscription_verdict(payload, received_hmac, opts)
    else
      verdict(false)
    end
  end

  def verify_subscription_hmac(_payload, _received_hmac, _opts), do: verdict(false)

  defp subscription_verdict(payload, received_hmac, opts) do
    hmac_secret = ExPaymob.Config.resolve(:hmac_secret, opts)

    trigger_type = payload["type"] || ""
    subscription_id = field(payload, ["obj", "id"]) || ""

    message = "#{trigger_type}for#{subscription_id}"

    :crypto.mac(:hmac, :sha512, hmac_secret, message)
    |> Base.encode16(case: :lower)
    |> Plug.Crypto.secure_compare(received_hmac)
    |> verdict()
  end

  # PAYMOB_HMAC_SECRET set to nothing gives an empty key, and anyone can sign
  # with an empty key.
  defp keyed?(opts), do: IO.iodata_length(ExPaymob.Config.resolve(:hmac_secret, opts)) > 0

  # Whether the value at path is one Paymob signs: text, a number, a boolean
  # or nil, under maps or a nil. Anything else would sign as text that some
  # other payload also signs as, or raise.
  defp signable?(value, []),
    do: is_binary(value) or is_number(value) or is_boolean(value) or is_nil(value)

  defp signable?(map, [key | rest]) when is_map(map), do: signable?(Map.get(map, key), rest)
  defp signable?(nil, _path), do: true
  defp signable?(_not_a_map, _path), do: false

  # The texts Paymob signs, one per field of @hmac_fields, in that order.
  # test/ex_paymob/webhook_laws_test.exs proves the order with Lynx.
  @doc false
  @spec hmac_fields(map()) :: [String.t()]
  def hmac_fields(payload), do: hmac_texts(payload, @hmac_fields)

  defp hmac_texts(_payload, []), do: []

  defp hmac_texts(payload, [{_name, path} | rest]),
    do: [to_hmac_string(field(payload, path)) | hmac_texts(payload, rest)]

  # get_in/2 for the decoded JSON maps Paymob sends. Lynx cannot translate
  # get_in/2 itself, because Kernel and Access call each other. The verify
  # functions check signable?/2 first, so a path never meets another value.
  defp field(value, []), do: value
  defp field(map, [key | rest]) when is_map(map), do: field(Map.get(map, key), rest)
  defp field(nil, _path), do: nil

  # Whether a webhook passes, given whether the signatures matched. Only an
  # exact match passes; the laws test proves no other answer gives :ok.
  @doc false
  @spec verdict(boolean()) :: :ok | {:error, :invalid_hmac}
  def verdict(true), do: :ok
  def verdict(_mismatch), do: {:error, :invalid_hmac}

  defp to_hmac_string(true), do: "true"
  defp to_hmac_string(false), do: "false"
  defp to_hmac_string(nil), do: ""
  defp to_hmac_string(value) when is_integer(value), do: Integer.to_string(value)
  defp to_hmac_string(value) when is_float(value), do: Float.to_string(value)
  defp to_hmac_string(value) when is_binary(value), do: value
  defp to_hmac_string(value), do: to_string(value)
end
