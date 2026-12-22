defmodule ExPaymob.WebhookLawsTest do
  # ex_paymob accepts a Paymob webhook only when the signature it receives
  # matches the one it computes over the payload's fields. Lynx proves the
  # two steps of that rule: the last one passes only on a match, and for any
  # text values the list of signed texts takes Paymob's 20 fields in order.
  # That verification uses both, the HMAC in :crypto and the constant-time
  # comparison in Plug.Crypto are left to the ordinary webhook tests.
  use ExUnit.Case, async: false
  use Lynx.Case

  alias ExPaymob.Webhook

  laws "webhook signature" do
    # Field values other than text, numbers, booleans and nil go through
    # String.Chars. The laws' values never reach it.
    cutoff(&String.Chars.to_string/1)

    law(only_a_match_passes(matched),
      ensures:
        Webhook.verdict(matched) ===
          if(matched === true, do: :ok, else: {:error, :invalid_hmac}),
      proof: ~LEAN"""
      unfold «only_a_match_passes:ensures/1» Elixir.ExPaymob.Webhook.«verdict/1»
      split <;> simp_all [Erlang.erlang.«=:=/2»]
      """
    )

    law(
      fields_in_paymob_order(
        amount_cents,
        created_at,
        currency,
        error_occured,
        has_parent_transaction,
        id,
        integration_id,
        is_3d_secure,
        is_auth,
        is_capture,
        is_refunded,
        is_standalone_payment,
        is_voided,
        order_id,
        owner,
        pending,
        pan,
        sub_type,
        type,
        success
      ),
      requires:
        texts?([
          amount_cents,
          created_at,
          currency,
          error_occured,
          has_parent_transaction,
          id,
          integration_id,
          is_3d_secure,
          is_auth,
          is_capture,
          is_refunded,
          is_standalone_payment,
          is_voided,
          order_id,
          owner,
          pending,
          pan,
          sub_type,
          type,
          success
        ]),
      ensures:
        Webhook.hmac_fields(
          callback(
            amount_cents,
            created_at,
            currency,
            error_occured,
            has_parent_transaction,
            id,
            integration_id,
            is_3d_secure,
            is_auth,
            is_capture,
            is_refunded,
            is_standalone_payment,
            is_voided,
            order_id,
            owner,
            pending,
            pan,
            sub_type,
            type,
            success
          )
        ) ===
          [
            amount_cents,
            created_at,
            currency,
            error_occured,
            has_parent_transaction,
            id,
            integration_id,
            is_3d_secure,
            is_auth,
            is_capture,
            is_refunded,
            is_standalone_payment,
            is_voided,
            order_id,
            owner,
            pending,
            pan,
            sub_type,
            type,
            success
          ],
      proof: ~LEAN"""
      -- A text field becomes the text Paymob signs, unchanged.
      have text (value : Lynx.Term)
          (binary : Erlang.erlang.«is_binary/1» value = .ok Lynx.Term.true) :
          Elixir.ExPaymob.Webhook.«to_hmac_string/1» value = .ok value := by
        unfold Erlang.erlang.«is_binary/1» at binary
        split at binary
        · simp [Elixir.ExPaymob.Webhook.«to_hmac_string/1»]
        · simp at binary
      have next (value rest : Lynx.Term)
          (valid : «texts?/1» (.cons value rest) = .ok Lynx.Term.true) :
          Erlang.erlang.«is_binary/1» value = .ok Lynx.Term.true ∧
            «texts?/1» rest = .ok Lynx.Term.true := by
        simp only [«texts?/1»] at valid
        unfold Erlang.erlang.«is_binary/1» at valid ⊢
        split at valid <;> simp_all
      simp only [«fields_in_paymob_order:requires/20»] at requires
      obtain ⟨b0, requires⟩ := next _ _ requires
      obtain ⟨b1, requires⟩ := next _ _ requires
      obtain ⟨b2, requires⟩ := next _ _ requires
      obtain ⟨b3, requires⟩ := next _ _ requires
      obtain ⟨b4, requires⟩ := next _ _ requires
      obtain ⟨b5, requires⟩ := next _ _ requires
      obtain ⟨b6, requires⟩ := next _ _ requires
      obtain ⟨b7, requires⟩ := next _ _ requires
      obtain ⟨b8, requires⟩ := next _ _ requires
      obtain ⟨b9, requires⟩ := next _ _ requires
      obtain ⟨b10, requires⟩ := next _ _ requires
      obtain ⟨b11, requires⟩ := next _ _ requires
      obtain ⟨b12, requires⟩ := next _ _ requires
      obtain ⟨b13, requires⟩ := next _ _ requires
      obtain ⟨b14, requires⟩ := next _ _ requires
      obtain ⟨b15, requires⟩ := next _ _ requires
      obtain ⟨b16, requires⟩ := next _ _ requires
      obtain ⟨b17, requires⟩ := next _ _ requires
      obtain ⟨b18, requires⟩ := next _ _ requires
      obtain ⟨b19, -⟩ := next _ _ requires
      -- Lynx compiles the field list to a constant named after its contents.
      simp [«fields_in_paymob_order:ensures/20», «callback/20»,
        Elixir.ExPaymob.Webhook.«hmac_fields/1», Elixir.ExPaymob.Webhook.lynx_literal_7falokhj,
        Elixir.ExPaymob.Webhook.«hmac_texts/2», Elixir.ExPaymob.Webhook.«field/2»,
        Elixir.Map.«get/2», Elixir.Map.«get/3», Lynx.Term.getMapKeys_single,
        Lynx.Term.mapLookup_cons, Lynx.Term.binary_compareExact_eq,
        text _ b0, text _ b1, text _ b2, text _ b3, text _ b4, text _ b5, text _ b6, text _ b7,
        text _ b8, text _ b9, text _ b10, text _ b11, text _ b12, text _ b13, text _ b14,
        text _ b15, text _ b16, text _ b17, text _ b18, text _ b19]
      """
    )
  end

  defp texts?([]), do: true
  defp texts?([text | rest]), do: is_binary(text) and texts?(rest)

  # A Paymob transaction callback with each signed field set, and the
  # unsigned fields Paymob also sends.
  def callback(
        amount_cents,
        created_at,
        currency,
        error_occured,
        has_parent_transaction,
        id,
        integration_id,
        is_3d_secure,
        is_auth,
        is_capture,
        is_refunded,
        is_standalone_payment,
        is_voided,
        order_id,
        owner,
        pending,
        pan,
        sub_type,
        type,
        success
      ) do
    %{
      "type" => "TRANSACTION",
      "obj" => %{
        "amount_cents" => amount_cents,
        "created_at" => created_at,
        "currency" => currency,
        "error_occured" => error_occured,
        "has_parent_transaction" => has_parent_transaction,
        "id" => id,
        "integration_id" => integration_id,
        "is_3d_secure" => is_3d_secure,
        "is_auth" => is_auth,
        "is_capture" => is_capture,
        "is_refunded" => is_refunded,
        "is_standalone_payment" => is_standalone_payment,
        "is_voided" => is_voided,
        "order" => %{"id" => order_id, "merchant_order_id" => "unsigned"},
        "owner" => owner,
        "pending" => pending,
        "source_data" => %{"pan" => pan, "sub_type" => sub_type, "type" => type},
        "success" => success,
        "data" => %{"message" => "unsigned"}
      }
    }
  end
end
