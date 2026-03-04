defmodule ExPaymob.Client.ReqAdapter do
  @moduledoc """
  Default HTTP client adapter using Req.
  """

  @behaviour ExPaymob.HttpClient

  @impl true
  def request(method, url, headers, body, opts \\ []) do
    req_opts =
      [
        method: method,
        url: url,
        headers: headers,
        body: body,
        retry: Keyword.get(opts, :retry, :safe_transient),
        receive_timeout: Keyword.get(opts, :receive_timeout, 30_000)
      ]
      |> Keyword.reject(fn {_k, v} -> is_nil(v) end)

    case Req.request(req_opts) do
      {:ok, %Req.Response{status: status, headers: resp_headers, body: resp_body}} ->
        flat_headers =
          Enum.flat_map(resp_headers, fn {key, values} ->
            values
            |> List.wrap()
            |> Enum.map(&{key, &1})
          end)

        resp_body = if is_binary(resp_body), do: resp_body, else: Jason.encode!(resp_body)
        {:ok, status, flat_headers, resp_body}

      {:error, %Req.TransportError{reason: reason}} ->
        {:error, reason}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
