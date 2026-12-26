defmodule ExPaymob.SubscriptionPlan do
  @moduledoc """
  Subscription plan management API.
  """

  alias ExPaymob.{Amount, Request}

  @base_endpoint "/v1/subscription/plan/"

  @doc """
  Creates a subscription plan.
  """
  @spec create(map(), keyword()) :: {:ok, map()} | {:error, ExPaymob.Error.t()}
  def create(params, opts \\ []) do
    with :ok <- Amount.check_total(params) do
      Request.new(opts)
      |> Request.put_method(:post)
      |> Request.put_endpoint(@base_endpoint)
      |> Request.put_params(params)
      |> Request.make_request()
    end
  end

  @doc """
  Updates a subscription plan.
  """
  @spec update(String.t() | integer(), map(), keyword()) ::
          {:ok, map()} | {:error, ExPaymob.Error.t()}
  def update(id, params, opts \\ []) do
    with :ok <- Amount.check_total(params) do
      Request.new(opts)
      |> Request.put_method(:put)
      |> Request.put_endpoint("#{@base_endpoint}#{id}/")
      |> Request.put_params(params)
      |> Request.make_request()
    end
  end

  @doc """
  Suspends a subscription plan.
  """
  @spec suspend(String.t() | integer(), keyword()) :: {:ok, map()} | {:error, ExPaymob.Error.t()}
  def suspend(id, opts \\ []) do
    Request.new(opts)
    |> Request.put_method(:put)
    |> Request.put_endpoint("#{@base_endpoint}#{id}/suspend/")
    |> Request.put_params(%{})
    |> Request.make_request()
  end

  @doc """
  Resumes a suspended subscription plan.
  """
  @spec resume(String.t() | integer(), keyword()) :: {:ok, map()} | {:error, ExPaymob.Error.t()}
  def resume(id, opts \\ []) do
    Request.new(opts)
    |> Request.put_method(:put)
    |> Request.put_endpoint("#{@base_endpoint}#{id}/resume/")
    |> Request.put_params(%{})
    |> Request.make_request()
  end

  @doc """
  Lists subscription plans.
  """
  @spec list(map(), keyword()) :: {:ok, map() | list()} | {:error, ExPaymob.Error.t()}
  def list(params \\ %{}, opts \\ []) do
    Request.new(opts)
    |> Request.put_method(:get)
    |> Request.put_endpoint(@base_endpoint)
    |> Request.put_params(params)
    |> Request.make_request()
  end
end
