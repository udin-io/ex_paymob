defmodule ExPaymob.RequestTest do
  use ExUnit.Case, async: true

  alias ExPaymob.Request

  describe "new/1" do
    test "creates a request with defaults" do
      request = Request.new()
      assert request.method == :post
      assert request.endpoint == ""
      assert request.params == %{}
      assert request.opts == []
    end

    test "creates a request with opts" do
      request = Request.new(secret_key: "sk_test", region: :uae)
      assert request.opts[:region] == :uae
      assert ExPaymob.Config.resolve(:secret_key, request.opts) == "sk_test"
    end

    test "a request does not show its keys when inspected" do
      request = Request.new(secret_key: "sk_live_1", hmac_secret: "hmac_live_1", region: :uae)

      for shown <- [inspect(request), inspect(request, structs: false)] do
        refute shown =~ "sk_live_1"
        refute shown =~ "hmac_live_1"
        assert shown =~ "region: :uae"
      end
    end

    test "options that are not a keyword list raise without showing the key" do
      error = assert_raise ArgumentError, fn -> Request.new(%{secret_key: "sk_live_1"}) end
      refute Exception.message(error) =~ "sk_live_1"
    end
  end

  describe "pipeline functions" do
    test "put_method sets the HTTP method" do
      request = Request.new() |> Request.put_method(:get)
      assert request.method == :get
    end

    test "put_endpoint sets the endpoint" do
      request = Request.new() |> Request.put_endpoint("/v1/intention/")
      assert request.endpoint == "/v1/intention/"
    end

    test "put_params sets the params map" do
      params = %{amount: 1000, currency: "EGP"}
      request = Request.new() |> Request.put_params(params)
      assert request.params == params
    end

    test "put_param adds a single parameter" do
      request =
        Request.new()
        |> Request.put_param(:amount, 1000)
        |> Request.put_param(:currency, "EGP")

      assert request.params == %{amount: 1000, currency: "EGP"}
    end

    test "full pipeline builds a complete request" do
      request =
        Request.new(secret_key: "sk_test")
        |> Request.put_method(:post)
        |> Request.put_endpoint("/v1/intention/")
        |> Request.put_params(%{amount: 1000})

      assert request.method == :post
      assert request.endpoint == "/v1/intention/"
      assert request.params == %{amount: 1000}
      assert ExPaymob.Config.resolve(:secret_key, request.opts) == "sk_test"
    end
  end
end
