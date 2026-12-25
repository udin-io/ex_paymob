defmodule ExPaymob.SecretTest do
  use ExUnit.Case, async: true

  alias ExPaymob.Secret

  doctest Secret

  test "a wrapped key does not turn into text" do
    secret = Secret.wrap("sk_live_1")

    error = assert_raise Protocol.UndefinedError, fn -> "Token #{secret}" end
    refute Exception.message(error) =~ "sk_live_1"
  end

  test "wrapping twice, or wrapping nil, changes nothing" do
    secret = Secret.wrap("sk_live_1")
    assert Secret.reveal(Secret.wrap(secret)) == "sk_live_1"
    assert Secret.wrap(nil) == nil
  end
end
