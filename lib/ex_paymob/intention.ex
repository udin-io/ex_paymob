defmodule ExPaymob.Intention do
  @moduledoc """
  Payment intention API.

  Create and update payment intentions via the Paymob V1 API.
  """

  alias ExPaymob.{Amount, Request}

  @create_endpoint "/v1/intention/"

  @doc """
  Creates a payment intention.

  ## Parameters

    * `amount` - Amount in cents (e.g., 10000 for 100.00 EGP). A negative
      amount, or one with part of a cent, returns an `ExPaymob.Error` and sends
      no request.
    * `currency` - ISO currency code (e.g., "EGP", "AED")
    * `payment_methods` - List of integration IDs
    * `billing_data` - Customer billing information
    * `items` - List of order items (can be empty list)

  ## Optional Parameters

    * `special_reference` - Custom order reference
    * `notification_url` - Webhook URL for this payment
    * `redirection_url` - URL to redirect after payment
    * `expiration` - Expiration time in seconds
    * `extras` - Additional metadata

  ## Examples

      ExPaymob.Intention.create(%{
        amount: 10000,
        currency: "EGP",
        payment_methods: [12345],
        billing_data: %{
          first_name: "John",
          last_name: "Doe",
          email: "john@example.com",
          phone_number: "+201234567890"
        },
        items: []
      })
  """
  @spec create(map(), keyword()) :: {:ok, map()} | {:error, ExPaymob.Error.t()}
  def create(params, opts \\ []) do
    with :ok <- Amount.check_total(params) do
      Request.new(opts)
      |> Request.put_method(:post)
      |> Request.put_endpoint(@create_endpoint)
      |> Request.put_params(params)
      |> Request.make_request()
    end
  end

  @doc """
  Updates a payment intention.

  ## Parameters

    * `client_secret` - The client secret from intention creation
    * `params` - Map of fields to update
  """
  @spec update(String.t(), map(), keyword()) :: {:ok, map()} | {:error, ExPaymob.Error.t()}
  def update(client_secret, params, opts \\ []) do
    with :ok <- Amount.check_total(params) do
      Request.new(opts)
      |> Request.put_method(:put)
      |> Request.put_endpoint("/v1/intention/#{client_secret}")
      |> Request.put_params(params)
      |> Request.make_request()
    end
  end

  @doc """
  Builds the checkout URL for a given client secret and public key.

  Uses the configured region's base URL. Accepts the same per-request
  config opts as `create/2` and `update/3`.
  """
  @spec checkout_url(String.t(), String.t(), keyword()) :: String.t()
  def checkout_url(client_secret, public_key, opts \\ []) do
    base_url = ExPaymob.Config.resolve_base_url(opts)
    "#{base_url}/unifiedcheckout/?publicKey=#{public_key}&clientSecret=#{client_secret}"
  end
end
