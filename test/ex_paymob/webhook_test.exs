defmodule ExPaymob.WebhookTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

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

  defp sign(message) do
    :crypto.mac(:hmac, :sha512, @hmac_secret, message) |> Base.encode16(case: :lower)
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

    test "refuses a missing or non-text HMAC instead of raising" do
      for received <- [nil, 123, ["abc"], %{"hmac" => "abc"}] do
        assert {:error, :invalid_hmac} =
                 Webhook.verify_hmac(@valid_payload, received, hmac_secret: @hmac_secret)
      end
    end

    test "refuses a payload that is not an object, or whose obj is not one, instead of raising" do
      hmac = compute_expected_hmac(@valid_payload, @hmac_secret)

      for payload <- [[], [1, 2], "text", 5, nil, %{"obj" => "text"}, %{"obj" => [1]}] do
        assert {:error, :invalid_hmac} =
                 Webhook.verify_hmac(payload, hmac, hmac_secret: @hmac_secret)
      end
    end

    test "refuses a payload that is not an object even when the signature covers empty text" do
      for payload <- [[], "text", 5, nil, %{"obj" => "text"}, %{"obj" => [1]}] do
        assert {:error, :invalid_hmac} =
                 Webhook.verify_hmac(payload, sign(""), hmac_secret: @hmac_secret)
      end

      assert {:error, :invalid_hmac} =
               Webhook.verify_and_parse(nil, sign(""), hmac_secret: @hmac_secret)
    end

    test "refuses a signed callback whose null order or source_data was replaced" do
      for key <- ["order", "source_data"] do
        signed = put_in(@valid_payload, ["obj", key], nil)
        hmac = compute_expected_hmac(signed, @hmac_secret)
        assert :ok = Webhook.verify_hmac(signed, hmac, hmac_secret: @hmac_secret)

        for replaced <- ["evil", 5, [1], true] do
          tampered = put_in(@valid_payload, ["obj", key], replaced)

          assert {:error, :invalid_hmac} =
                   Webhook.verify_hmac(tampered, hmac, hmac_secret: @hmac_secret)
        end
      end
    end

    test "refuses a signed field whose value became a list or an object, instead of raising" do
      hmac = compute_expected_hmac(@valid_payload, @hmac_secret)

      for value <- [["100", "00"], ["10000"], %{}, %{"a" => 1}] do
        tampered = put_in(@valid_payload, ["obj", "amount_cents"], value)

        assert {:error, :invalid_hmac} =
                 Webhook.verify_hmac(tampered, hmac, hmac_secret: @hmac_secret)
      end
    end

    test "returns error for wrong HMAC secret" do
      hmac = compute_expected_hmac(@valid_payload, @hmac_secret)

      assert {:error, :invalid_hmac} =
               Webhook.verify_hmac(@valid_payload, hmac, hmac_secret: "wrong_secret")
    end
  end

  describe "compute_hmac/2" do
    # From "HMAC Transaction Callback" on developers.paymob.com, read on
    # 25 December 2026: the sample's values, and the text Paymob signs for them.
    test "signs the text Paymob documents for its sample callback" do
      sample = %{
        "obj" => %{
          "id" => 192_036_465,
          "pending" => false,
          "amount_cents" => 100_000,
          "success" => true,
          "is_auth" => false,
          "is_capture" => false,
          "is_standalone_payment" => true,
          "is_voided" => false,
          "is_refunded" => false,
          "is_3d_secure" => true,
          "integration_id" => 4_097_558,
          "has_parent_transaction" => false,
          "order" => %{"id" => 217_503_754},
          "created_at" => "2024-06-13T11:33:44.592345",
          "currency" => "EGP",
          "source_data" => %{"pan" => "2346", "type" => "card", "sub_type" => "MasterCard"},
          "error_occured" => false,
          "owner" => 302_852
        }
      }

      text =
        "1000002024-06-13T11:33:44.592345EGPfalsefalse1920364654097558truefalsefalsefalse" <>
          "truefalse217503754302852false2346MasterCardcardtrue"

      assert Webhook.compute_hmac(sample, hmac_secret: @hmac_secret) == sign(text)
    end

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

    test "returns the signed fields and no other" do
      unsigned = %{
        "profile_id" => 1,
        "refunded_amount_cents" => 500,
        "order" => %{"id" => 99999, "merchant_order_id" => "order_1"},
        "source_data" => %{
          "pan" => "2346",
          "sub_type" => "MasterCard",
          "type" => "card",
          "tenure" => 6
        }
      }

      payload = update_in(@valid_payload, ["obj"], &Map.merge(&1, unsigned))
      hmac = compute_expected_hmac(payload, @hmac_secret)

      assert Webhook.verify_and_parse(payload, hmac, hmac_secret: @hmac_secret) ==
               {:ok, @valid_payload["obj"]}
    end

    test "returns nil for the source_data a callback does not have" do
      payload = put_in(@valid_payload, ["obj", "source_data"], nil)
      hmac = compute_expected_hmac(payload, @hmac_secret)

      assert {:ok, event} = Webhook.verify_and_parse(payload, hmac, hmac_secret: @hmac_secret)
      assert event["source_data"] == %{"pan" => nil, "sub_type" => nil, "type" => nil}
    end

    test "accepts a source_data value that is a number, because it decides nothing" do
      payload = put_in(@valid_payload, ["obj", "source_data", "pan"], 2346)
      hmac = Webhook.compute_hmac(payload, hmac_secret: @hmac_secret)
      assert {:ok, event} = Webhook.verify_and_parse(payload, hmac, hmac_secret: @hmac_secret)
      assert event["source_data"]["pan"] == 2346
    end

    test "accepts a creation time with a time zone" do
      payload = put_in(@valid_payload, ["obj", "created_at"], "2024-06-25T15:16:25.910710+04:00")
      hmac = compute_expected_hmac(payload, @hmac_secret)
      assert {:ok, _} = Webhook.verify_and_parse(payload, hmac, hmac_secret: @hmac_secret)
    end

    # The type is not signed, so the signature matches in each case.
    test "accepts a transaction, and refuses another callback type" do
      hmac = compute_expected_hmac(@valid_payload, @hmac_secret)
      parse = &Webhook.verify_and_parse(&1, hmac, hmac_secret: @hmac_secret)

      assert {:ok, _} = parse.(@valid_payload)
      assert {:ok, _} = parse.(Map.put(@valid_payload, "type", "TRANSACTION"))

      for type <- ["TOKEN", "transaction", "", 1, ["TRANSACTION"]] do
        log =
          capture_log(fn ->
            assert {:error, :invalid_hmac} = parse.(Map.put(@valid_payload, "type", type))
          end)

        assert log =~ "type is not what Paymob sends"
      end
    end

    test "refuses a signed value of a type Paymob does not send, and logs only its name" do
      whole_numbers = ~w(amount_cents id integration_id owner)

      flags =
        ~w(error_occured has_parent_transaction is_3d_secure is_auth is_capture is_refunded
           is_standalone_payment is_voided pending success)

      wrong =
        for(key <- whole_numbers, value <- ["5x", "5", 5.0, nil, true], do: {[key], value}) ++
          for(value <- ["5x", "5", nil, true], do: {["order", "id"], value}) ++
          for(key <- flags, value <- ["true", "5x", 1, nil], do: {[key], value}) ++
          for(value <- ["5x", 5, nil, "024-01-15T10:30:00"], do: {["created_at"], value}) ++
          for(value <- ["5x", "EG", "EGPX", "EGP\n", 5, nil], do: {["currency"], value}) ++
          for key <- ~w(pan sub_type type),
              value <- [true, false],
              do: {["source_data", key], value}

      for {path, value} <- wrong do
        payload = put_in(@valid_payload, ["obj" | path], value)
        hmac = Webhook.compute_hmac(payload, hmac_secret: @hmac_secret)
        # The signature itself matches, so only the type can refuse it.
        assert :ok = Webhook.verify_hmac(payload, hmac, hmac_secret: @hmac_secret)

        log =
          capture_log(fn ->
            assert {:error, :invalid_hmac} =
                     Webhook.verify_and_parse(payload, hmac, hmac_secret: @hmac_secret),
                   "#{inspect(path)} as #{inspect(value)}"
          end)

        assert log =~ "#{Enum.join(path, "_")} is not what Paymob sends"
        refute log =~ "5x"
      end
    end

    test "returns error on invalid HMAC" do
      assert {:error, :invalid_hmac} =
               Webhook.verify_and_parse(@valid_payload, "bad_hmac", hmac_secret: @hmac_secret)
    end
  end

  # PAYMOB_HMAC_SECRET set to nothing gives an empty key, and anyone can sign
  # with an empty key.
  describe "with an empty HMAC secret" do
    @describetag :capture_log

    test "refuses a callback signed with the empty key, and logs why" do
      forged = compute_expected_hmac(@valid_payload, "")

      log =
        capture_log(fn ->
          assert {:error, :invalid_hmac} =
                   Webhook.verify_hmac(@valid_payload, forged, hmac_secret: "")
        end)

      assert log =~ "PAYMOB_HMAC_SECRET is empty"
    end

    test "refuses every spelling of the empty key" do
      forged = compute_expected_hmac(@valid_payload, "")

      for secret <- [~c"", [""]] do
        assert {:error, :invalid_hmac} =
                 Webhook.verify_hmac(@valid_payload, forged, hmac_secret: secret)
      end
    end

    test "refuses a callback signed with a key of only spaces" do
      for secret <- [" ", "\t\n", ~c"  "] do
        assert {:error, :invalid_hmac} =
                 Webhook.verify_hmac(
                   @valid_payload,
                   compute_expected_hmac(@valid_payload, secret),
                   hmac_secret: secret
                 )
      end
    end

    test "computes no signature, so an app that compares signatures itself is safe too" do
      for secret <- ["", " "] do
        assert_raise ArgumentError, "PAYMOB_HMAC_SECRET is empty", fn ->
          Webhook.compute_hmac(@valid_payload, hmac_secret: secret)
        end
      end
    end

    test "raises for a secret that is not text, without showing it" do
      for secret <- [{:ok, "hmac_live_1"}, %{key: "hmac_live_1"}, [ok: "hmac_live_1"]] do
        {error, stacktrace} =
          try do
            Webhook.verify_hmac(@valid_payload, "abc", hmac_secret: secret)
          rescue
            error -> {error, __STACKTRACE__}
          end

        assert Exception.message(error) == "PAYMOB_HMAC_SECRET is not set, or is not text"
        refute inspect(stacktrace) =~ "hmac_live_1"
      end
    end

    test "refuses a subscription event signed with the empty key" do
      payload = %{"type" => "SUBSCRIPTION_CREATED", "obj" => %{"id" => 42}}

      forged =
        :crypto.mac(:hmac, :sha512, "", "SUBSCRIPTION_CREATEDfor42")
        |> Base.encode16(case: :lower)

      assert {:error, :invalid_hmac} =
               Webhook.verify_subscription_hmac(payload, forged, hmac_secret: "")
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

    test "refuses a missing subscription HMAC instead of raising" do
      payload = %{"type" => "SUBSCRIPTION_CREATED", "obj" => %{"id" => 42}}

      assert {:error, :invalid_hmac} =
               Webhook.verify_subscription_hmac(payload, nil, hmac_secret: @hmac_secret)
    end

    test "refuses a subscription payload that is not an object instead of raising" do
      for payload <- [[], "text", nil, %{"type" => "SUBSCRIPTION_CREATED", "obj" => "text"}] do
        assert {:error, :invalid_hmac} =
                 Webhook.verify_subscription_hmac(payload, "abc", hmac_secret: @hmac_secret)
      end
    end

    test "refuses a subscription obj or id that is not a plain value, whatever the signature" do
      hmac = sign("SUBSCRIPTION_CREATEDfor")

      for obj <- ["text", [1], 5, %{"id" => %{}}, %{"id" => [1]}] do
        payload = %{"type" => "SUBSCRIPTION_CREATED", "obj" => obj}

        assert {:error, :invalid_hmac} =
                 Webhook.verify_subscription_hmac(payload, hmac, hmac_secret: @hmac_secret)
      end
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
