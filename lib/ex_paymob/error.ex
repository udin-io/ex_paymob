defmodule ExPaymob.Error do
  @moduledoc """
  Structured error type for ExPaymob operations.
  """

  @type source :: :network | :paymob | :internal

  @type t :: %__MODULE__{
          source: source(),
          code: String.t() | nil,
          message: String.t(),
          status: pos_integer() | nil,
          details: map() | nil
        }

  defstruct [:source, :code, :message, :status, :details]

  @doc """
  Creates a network error.
  """
  @spec network_error(term()) :: t()
  def network_error(reason) do
    %__MODULE__{
      source: :network,
      message: "Network error: #{inspect(reason)}"
    }
  end

  @doc """
  Creates an API error from a Paymob response.
  """
  @spec api_error(pos_integer(), map() | String.t()) :: t()
  def api_error(status, body) when is_map(body) do
    %__MODULE__{
      source: :paymob,
      code: extract_code(body),
      message: extract_message(body),
      status: status,
      details: body
    }
  end

  def api_error(status, body) when is_binary(body) do
    %__MODULE__{
      source: :paymob,
      message: body,
      status: status
    }
  end

  @doc """
  Creates an internal error.
  """
  @spec internal_error(String.t()) :: t()
  def internal_error(message) do
    %__MODULE__{
      source: :internal,
      message: message
    }
  end

  defp extract_message(body) do
    body["message"] || body["detail"] || inspect(body)
  end

  defp extract_code(body) do
    body["code"] || body["type"]
  end
end
