defmodule ExPaymob.Client do
  @moduledoc """
  HTTP client that builds requests and delegates to the configured HTTP adapter.
  """

  alias ExPaymob.{Config, Error, Response, Secret}

  @doc """
  Executes an API request.
  """
  @spec request(atom(), String.t(), map(), keyword()) ::
          {:ok, map() | list()} | {:error, Error.t()}
  def request(method, endpoint, params \\ %{}, opts \\ []) do
    opts = Secret.wrap_opts(opts)
    base_url = Config.resolve_base_url(opts)
    http_client = Config.resolve_http_client(opts)
    json_library = Config.resolve_json_library(opts)

    url = build_url(base_url, endpoint)

    body =
      case method do
        :get -> nil
        _ -> json_library.encode!(params)
      end

    with {:ok, headers} <- build_headers(Config.resolve(:secret_key, opts)) do
      case send_request(http_client, [method, url, headers, body, opts]) do
        {:ok, status, _resp_headers, resp_body} ->
          handle_response(status, resp_body, opts)

        {:error, reason} ->
          {:error, Error.network_error(reason)}

        # Name no value here: it can hold the headers.
        _other ->
          raise "#{inspect(http_client)}.request/5 returned a value that ExPaymob.HttpClient does not allow"
      end
    end
  end

  # A crash report prints the arguments of the call that failed, and the
  # headers hold the key.
  defp send_request(http_client, args) do
    apply(http_client, :request, args)
  rescue
    exception ->
      reraise exception, Plug.Crypto.prune_args_from_stacktrace(__STACKTRACE__)
  end

  defp build_url(base_url, endpoint) do
    base_url
    |> String.trim_trailing("/")
    |> Kernel.<>(endpoint)
  end

  defp build_headers(nil) do
    {:ok, [{"content-type", "application/json"}]}
  end

  defp build_headers(secret_key) when not is_binary(secret_key),
    do: {:error, Error.internal_error("The Paymob secret key is not text")}

  defp build_headers(secret_key) do
    # HTTP drops spaces at the end of a header. The HTTP client refuses a line
    # break, or one inside the key, with an error that quotes the header.
    value = String.trim_trailing("Token #{secret_key}")

    if value =~ ~r/\A[\t\x20-\x7E]*\z/ do
      {:ok, [{"authorization", value}, {"content-type", "application/json"}]}
    else
      {:error,
       Error.internal_error(
         "The Paymob secret key has a character that a header cannot hold, such as a line break"
       )}
    end
  end

  defp handle_response(status, resp_body, opts) when status in 200..299 do
    case Response.decode(resp_body, opts) do
      {:ok, body} -> {:ok, body}
      {:error, _} -> {:error, Error.internal_error("Failed to decode response body")}
    end
  end

  defp handle_response(status, resp_body, opts) do
    case Response.decode(resp_body, opts) do
      {:ok, body} -> {:error, Error.api_error(status, body)}
      {:error, _} -> {:error, Error.api_error(status, resp_body)}
    end
  end
end
