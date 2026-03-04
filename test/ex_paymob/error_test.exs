defmodule ExPaymob.ErrorTest do
  use ExUnit.Case, async: true

  alias ExPaymob.Error

  describe "network_error/1" do
    test "creates a network error" do
      error = Error.network_error(:timeout)
      assert error.source == :network
      assert error.message =~ "timeout"
      assert error.status == nil
      assert error.code == nil
    end
  end

  describe "api_error/2 with map body" do
    test "extracts message and code from response" do
      body = %{"message" => "Invalid token", "code" => "auth_error"}
      error = Error.api_error(401, body)

      assert error.source == :paymob
      assert error.status == 401
      assert error.message == "Invalid token"
      assert error.code == "auth_error"
      assert error.details == body
    end

    test "falls back to detail field" do
      body = %{"detail" => "Not found"}
      error = Error.api_error(404, body)

      assert error.message == "Not found"
    end

    test "falls back to inspect when no message" do
      body = %{"foo" => "bar"}
      error = Error.api_error(500, body)

      assert error.message == inspect(body)
    end

    test "extracts type as code fallback" do
      body = %{"type" => "validation_error", "message" => "Invalid"}
      error = Error.api_error(422, body)

      assert error.code == "validation_error"
    end
  end

  describe "api_error/2 with string body" do
    test "uses string as message" do
      error = Error.api_error(500, "Internal Server Error")

      assert error.source == :paymob
      assert error.status == 500
      assert error.message == "Internal Server Error"
      assert error.details == nil
    end
  end

  describe "internal_error/1" do
    test "creates an internal error" do
      error = Error.internal_error("Something went wrong")

      assert error.source == :internal
      assert error.message == "Something went wrong"
      assert error.status == nil
    end
  end
end
