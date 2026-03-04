defmodule ExPaymob.WebhookTest do
  use ExUnit.Case, async: true

  alias ExPaymob.Webhook

  @hmac_secret "test_hmac_secret"

  @valid_payload %{
    "obj" => %{
      "amount_cents" => 10000,
      "created_at" => "2024-01-15T10:30:00.000000",
      "currency" => "EGP",
      "error_occured" => false,
      "has_parent_transaction" => false,
      "id" => 12345,
      "integration_id" => 67890,
      "is_3d_secure" => true,
      "is_auth" => false,
      "is_capture" => false,
      "is_refunded" => false,
      "is_standalone_payment" => true,
      "is_voided" => false,
      "order" => %{"id" => 99999},
      "owner" => 11111,
      "pending" => false,
      "source_data" => %{
        "pan" => "2346",
        "sub_type" => "MasterCard",
        "type" => "card"
      },
      "success" => true
    }
  }

  defp compute_expected_hmac(payload, secret) do
    message =
      [
        to_string(payload["obj"]["amount_cents"]),
        payload["obj"]["created_at"],
        payload["obj"]["currency"],
        to_string(payload["obj"]["error_occured"]),
        to_string(payload["obj"]["has_parent_transaction"]),
        to_string(payload["obj"]["id"]),
        to_string(payload["obj"]["integration_id"]),
        to_string(payload["obj"]["is_3d_secure"]),
        to_string(payload["obj"]["is_auth"]),
        to_string(payload["obj"]["is_capture"]),
        to_string(payload["obj"]["is_refunded"]),
        to_string(payload["obj"]["is_standalone_payment"]),
        to_string(payload["obj"]["is_voided"]),
        to_string(payload["obj"]["order"]["id"]),
        to_string(payload["obj"]["owner"]),
        to_string(payload["obj"]["pending"]),
        payload["obj"]["source_data"]["pan"],
        payload["obj"]["source_data"]["sub_type"],
        payload["obj"]["source_data"]["type"],
        to_string(payload["obj"]["success"])
      ]
      |> Enum.join()

    :crypto.mac(:hmac, :sha512, secret, message)
    |> Base.encode16(case: :lower)
  end

  describe "verify_hmac/3" do
    test "returns :ok for valid HMAC" do
      hmac = compute_expected_hmac(@valid_payload, @hmac_secret)
      assert :ok = Webhook.verify_hmac(@valid_payload, hmac, hmac_secret: @hmac_secret)
    end

    test "returns error for invalid HMAC" do
      assert {:error, :invalid_hmac} =
               Webhook.verify_hmac(@valid_payload, "invalid_hmac", hmac_secret: @hmac_secret)
    end

    test "returns error for tampered payload" do
      hmac = compute_expected_hmac(@valid_payload, @hmac_secret)

      tampered =
        put_in(@valid_payload, ["obj", "amount_cents"], 99999)

      assert {:error, :invalid_hmac} =
               Webhook.verify_hmac(tampered, hmac, hmac_secret: @hmac_secret)
    end

    test "returns error for wrong HMAC secret" do
      hmac = compute_expected_hmac(@valid_payload, @hmac_secret)

      assert {:error, :invalid_hmac} =
               Webhook.verify_hmac(@valid_payload, hmac, hmac_secret: "wrong_secret")
    end
  end

  describe "compute_hmac/2" do
    test "produces consistent HMAC for same payload" do
      hmac1 = Webhook.compute_hmac(@valid_payload, hmac_secret: @hmac_secret)
      hmac2 = Webhook.compute_hmac(@valid_payload, hmac_secret: @hmac_secret)
      assert hmac1 == hmac2
    end

    test "produces different HMAC for different payloads" do
      hmac1 = Webhook.compute_hmac(@valid_payload, hmac_secret: @hmac_secret)

      different_payload = put_in(@valid_payload, ["obj", "amount_cents"], 20000)
      hmac2 = Webhook.compute_hmac(different_payload, hmac_secret: @hmac_secret)

      assert hmac1 != hmac2
    end

    test "produces lowercase hex string of correct length" do
      hmac = Webhook.compute_hmac(@valid_payload, hmac_secret: @hmac_secret)
      # SHA-512 produces 128 hex characters
      assert String.length(hmac) == 128
      assert hmac == String.downcase(hmac)
    end

    test "handles boolean values correctly" do
      # Booleans should be stringified as "true"/"false"
      hmac = compute_expected_hmac(@valid_payload, @hmac_secret)
      computed = Webhook.compute_hmac(@valid_payload, hmac_secret: @hmac_secret)
      assert hmac == computed
    end
  end

  describe "verify_and_parse/3" do
    test "returns parsed transaction on valid HMAC" do
      hmac = compute_expected_hmac(@valid_payload, @hmac_secret)

      assert {:ok, transaction} =
               Webhook.verify_and_parse(@valid_payload, hmac, hmac_secret: @hmac_secret)

      assert transaction["id"] == 12345
      assert transaction["amount_cents"] == 10000
      assert transaction["success"] == true
    end

    test "returns error on invalid HMAC" do
      assert {:error, :invalid_hmac} =
               Webhook.verify_and_parse(@valid_payload, "bad_hmac", hmac_secret: @hmac_secret)
    end
  end

  describe "verify_subscription_hmac/3" do
    test "verifies subscription webhook HMAC" do
      payload = %{
        "type" => "SUBSCRIPTION_CREATED",
        "obj" => %{"id" => 42}
      }

      message = "SUBSCRIPTION_CREATEDfor42"

      expected_hmac =
        :crypto.mac(:hmac, :sha512, @hmac_secret, message)
        |> Base.encode16(case: :lower)

      assert :ok =
               Webhook.verify_subscription_hmac(payload, expected_hmac, hmac_secret: @hmac_secret)
    end

    test "returns error for invalid subscription HMAC" do
      payload = %{
        "type" => "SUBSCRIPTION_CREATED",
        "obj" => %{"id" => 42}
      }

      assert {:error, :invalid_hmac} =
               Webhook.verify_subscription_hmac(payload, "invalid", hmac_secret: @hmac_secret)
    end
  end
end
