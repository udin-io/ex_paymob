# Changelog

## v0.2.0 (2026-12-26)

- **Breaking:** the event that `ExPaymob.Plug.WebhookPlug` hands to your handler,
  and that `ExPaymob.Webhook.verify_and_parse/3` returns, holds only the 20
  fields Paymob signs. Before, it held the whole callback. If your handler reads
  another field, such as `merchant_order_id`, billing data or
  `refunded_amount_cents`, read it with `ExPaymob.Transaction.retrieve/2` and the
  event's `id`.
- **Breaking:** both refuse a callback whose signed values do not have the types
  Paymob documents, or whose `type` is there and is not `"TRANSACTION"`. The plug
  answers 401, and a warning in the log names the field. The README says which
  values your handler must still compare with your own records.
- **Breaking:** `ExPaymob.Refund.create/3` and `ExPaymob.Capture.create/3` send
  only a whole number of cents above zero. For any other amount they return
  `{:error, %ExPaymob.Error{source: :internal}}` and send no request. Before,
  they sent zero, `-500` and `10.5` to Paymob. A whole number as text (`"500"`)
  or as a `Decimal` still goes out as it is. A float, also `500.0`, and
  `"500.00"` as text or `Decimal` are refused, so convert such an amount to an
  integer first.
- **Breaking:** creating or updating a payment intention, a subscription plan or a
  subscription returns the same kind of error when `amount` or `amount_cents` is
  negative or has part of a cent. Round a price you multiply by 100 as a float:
  `1.1 * 100` is `110.00000000000001`. Zero and `1000.0` still go out, and so does
  an item with a negative amount, such as a discount.
- The config that `mix ex_paymob.install` writes stops the app at boot with
  "PAYMOB_HMAC_SECRET is empty" when the variable is set to nothing or to
  spaces. Before, the app started. An app that ran the installer earlier keeps
  its old line in `config/runtime.exs`.
- An HMAC secret of only spaces refuses every webhook, as an empty one does
  since 0.1.3. Both now log "PAYMOB_HMAC_SECRET is empty". A secret that
  is not text raises an error that does not show it.
- `ExPaymob.Webhook.compute_hmac/2` raises for such a secret. Before, it made a
  signature that anyone can make.
- A `secret_key` or `hmac_secret` passed with an API request prints as
  `#ExPaymob.Secret<redacted>`. Before, inspecting the request showed the key,
  and so did a crash report that prints the arguments of the call to the HTTP
  client. `ExPaymob.Config.resolve/2` still returns the
  plain key. A custom HTTP client finds the key in the `authorization` header,
  and its options now hold it only as an `ExPaymob.Secret`.
- A line break at the end of a secret key is dropped. A key with a character
  inside it that a header cannot hold returns an error that does not quote the
  key. Before, both returned an error whose message showed the key. A key that
  is not text returns an error too.
- `ExPaymob.Plug.WebhookPlug` takes an optional `:seen?` function. When it
  returns `true` for a transaction id and event, the plug answers 200 and skips
  the handler. Without it, the handler gets every copy of a callback, as before.
  The README now says how a handler acts once per transaction.
- ExPaymob compiles in a project without Plug. Before, the compile stopped with
  "module Plug.Conn is not loaded". Without Plug, `ExPaymob.Plug.WebhookPlug` and
  `ExPaymob.Plug.RawBodyReader` are not there, and the rest works the same.
- `mix igniter.upgrade ex_paymob` prints a notice about the breaking changes. It
  changes no file.

## v0.1.4 (2026-12-25)

- The GitHub and Changelog links on Hex, the source links in the docs and the
  license badge in the README now point to `github.com/udin-io/ex_paymob`.
  Before, they pointed to a page that does not exist. The library's code does
  not change.

## v0.1.3 (2026-12-22)

- An empty HMAC secret, such as `PAYMOB_HMAC_SECRET=`, now refuses every
  webhook. Before, a webhook signed with the empty key passed, and anyone can
  make that signature. Set the secret if webhooks start to fail with 401.
- `ExPaymob.Webhook.verify_hmac/3` and `verify_subscription_hmac/3` return
  `{:error, :invalid_hmac}` for a missing or non-text signature, a payload that
  is not a map, a signed field that is not text, a number, a boolean or `nil`,
  or another value where a signed field needs a map. `verify_hmac/3` also
  refuses a payload with no `obj` map. Before, these raised, passed, or were
  signed as text another payload also signs as.
- `ExPaymob.Plug.WebhookPlug` answers 400 for a non-text `hmac` parameter and
  401 for any of those payloads. Before, some answered 500, and others had
  their signature compared over text another payload also signs as.
- A Lean proof, checked by Lynx in the test suite, covers two steps of the
  check: the last one passes only when the comparison reports a match, and, for
  text values, the list of signed texts takes Paymob's fields in order.
- `mix igniter.upgrade ex_paymob` finds an upgrade task. It changes no file.

## v0.1.2 (2026-10-24)

- Every dependency in the lock moves to its latest release, including req 0.7.5,
  plug 1.20.3 and plug_crypto 2.2.1 (CVE-2026-105963). The version ranges in
  `mix.exs` do not change, so your own lock decides which versions you get.

## v0.1.1 (2026-03-07)

- `ExPaymob.Intention.checkout_url/3` builds the URL for the configured region.
  (Published to Hex on 2026-03-07; the repository never recorded it.)

## v0.1.0 (2026-03-04)

Initial release.

### Features

- Payment Intentions API (create, update, checkout URL)
- Transaction retrieval and inquiry
- Refund, void, and capture operations
- Subscription and subscription plan management
- Webhook HMAC-SHA512 verification (timing-safe)
- Subscription webhook HMAC verification
- Phoenix Plug for webhook endpoints with automatic HMAC verification
- Raw body reader for preserving request body before JSON parsing
- Layered configuration (per-request opts > app env > system env)
- Multi-region support (Egypt, UAE, KSA, Oman)
- Swappable HTTP client via behaviour (default: Req)
- Igniter installer (`mix ex_paymob.install`)
