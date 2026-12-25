defmodule ExPaymob.Request do
  @moduledoc """
  Request builder struct and pipeline for constructing API requests.

  Every resource module uses this pipeline pattern to build and execute requests.
  """

  @type t :: %__MODULE__{
          method: :get | :post | :put | :patch | :delete,
          endpoint: String.t(),
          params: map(),
          opts: keyword()
        }

  defstruct method: :post,
            endpoint: "",
            params: %{},
            opts: []

  @doc """
  Creates a new request with the given options.

  Wraps the `:secret_key` and `:hmac_secret` options in `ExPaymob.Secret`, so
  inspecting the request does not show them.
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{opts: ExPaymob.Secret.wrap_opts(opts)}
  end

  @doc """
  Sets the HTTP method.
  """
  @spec put_method(t(), atom()) :: t()
  def put_method(%__MODULE__{} = request, method) do
    %{request | method: method}
  end

  @doc """
  Sets the API endpoint path.
  """
  @spec put_endpoint(t(), String.t()) :: t()
  def put_endpoint(%__MODULE__{} = request, endpoint) do
    %{request | endpoint: endpoint}
  end

  @doc """
  Sets the request parameters (body for POST/PUT, query for GET).
  """
  @spec put_params(t(), map()) :: t()
  def put_params(%__MODULE__{} = request, params) when is_map(params) do
    %{request | params: params}
  end

  @doc """
  Adds a single parameter to the request.
  """
  @spec put_param(t(), atom() | String.t(), term()) :: t()
  def put_param(%__MODULE__{} = request, key, value) do
    %{request | params: Map.put(request.params, key, value)}
  end

  @doc """
  Executes the request via `ExPaymob.Client`.
  """
  @spec make_request(t()) :: {:ok, map() | list()} | {:error, ExPaymob.Error.t()}
  def make_request(%__MODULE__{} = request) do
    ExPaymob.Client.request(
      request.method,
      request.endpoint,
      request.params,
      request.opts
    )
  end
end
