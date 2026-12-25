# Uses no Mox, because bin/ci also runs this file in a project that has only
# ExPaymob.
defmodule ExPaymob.SecretKeyTest do
  use ExUnit.Case, async: true

  alias ExPaymob.{Client, Error}

  # Paymob accepts whatever holds this key, so no log line or crash report may
  # show it.
  @key "sk_live_1"

  defmodule RecordingAdapter do
    def request(_method, _url, headers, _body, opts) do
      send(self(), {:sent, headers, opts})
      {:ok, 200, [], "{}"}
    end
  end

  defmodule OddAdapter do
    def request(_method, _url, headers, _body, _opts), do: {:oops, headers}
  end

  defmodule PickyAdapter do
    # Matches no request, so the call itself fails.
    def request(:never, _url, _headers, _body, _opts), do: :ok
  end

  defmodule BrokenHelperAdapter do
    def request(_method, _url, headers, _body, _opts), do: send_headers(headers)
    defp send_headers(:never), do: :ok
  end

  test "reaches Paymob when it is wrapped" do
    assert {:ok, _} =
             ExPaymob.Intention.create(%{},
               secret_key: ExPaymob.Secret.wrap(@key),
               http_client: RecordingAdapter
             )

    assert_received {:sent, headers, opts}
    assert {"authorization", "Token #{@key}"} in headers
    refute inspect(opts) =~ @key
  end

  test "is in no crash report of an HTTP client that fails" do
    for {adapter, error} <- [
          {NoSuchAdapter, UndefinedFunctionError},
          {PickyAdapter, FunctionClauseError},
          {BrokenHelperAdapter, FunctionClauseError}
        ] do
      {exception, stacktrace} =
        try do
          request(@key, http_client: adapter)
        rescue
          exception -> {exception, __STACKTRACE__}
        end

      assert exception.__struct__ == error
      {blamed, _} = Exception.blame(:error, exception, stacktrace)
      refute Exception.format(:error, blamed, stacktrace) =~ @key
      refute inspect(stacktrace) =~ @key
    end
  end

  test "is in no error when a header cannot hold it" do
    opts = [http_client: ExPaymob.Client.ReqAdapter, base_url: listen(), retry: false]

    for key <- [@key <> "\n2", "\0" <> @key, @key <> "é"] do
      assert {:error, %Error{message: message} = error} = request(key, opts)
      assert message =~ "secret key"
      refute inspect(error) =~ @key
    end
  end

  test "is in no error when it is not text" do
    for key <- [{:ok, @key}, %{key: @key}] do
      assert {:error, %Error{message: "The Paymob secret key is not text"}} =
               request(key, http_client: RecordingAdapter)
    end
  end

  test "is in no error when the HTTP client returns something else" do
    error =
      assert_raise RuntimeError, ~r/OddAdapter.request/, fn ->
        request(@key, http_client: OddAdapter)
      end

    refute Exception.message(error) =~ @key
  end

  test "works with a line break at its end" do
    assert {:ok, _} = request(@key <> "\n", http_client: RecordingAdapter)
    assert_received {:sent, headers, _opts}
    assert {"authorization", "Token #{@key}"} in headers
  end

  defp request(key, opts),
    do: Client.request(:post, "/v1/intention/", %{}, [secret_key: key] ++ opts)

  # The address of a local socket that accepts connections and answers none.
  defp listen do
    {:ok, socket} = :gen_tcp.listen(0, [:binary, ip: {127, 0, 0, 1}])
    {:ok, port} = :inet.port(socket)
    "http://127.0.0.1:#{port}"
  end
end
