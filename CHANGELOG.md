# Changelog

## Unreleased

- `ExPaymob.Webhook.verify_hmac/3` and `verify_subscription_hmac/3` return
  `{:error, :invalid_hmac}` for a missing or non-text signature, a payload or
  `obj` that is not a map, or a signed field that is a list or a map. Before,
  these raised, or signed as text another payload also signs as.
- `ExPaymob.Plug.WebhookPlug` answers 400 for a non-text `hmac` parameter and
  401 for any of those payloads. Before, some answered 500, and others had
  their signature compared over text another payload also signs as.
- A Lean proof, checked by Lynx in the test suite, shows that only a matching
  signature passes and that the signed text takes Paymob's fields in order.

## v0.1.2 (2026-10-24)

- Every dependency in the lock moves to its latest release, including req 0.7.5,
  plug 1.20.3 and plug_crypto 2.2.1 (CVE-2026-105963). The version ranges in
  `mix.exs` do not change, so your own lock decides which versions you get.

## v0.1.1 (2026-03-07)

- `ExPaymob.Intention.checkout_url/3` builds the URL for the configured region.
  (Published to Hex on 2026-03-07; the repository never recorded it.)

## v0.1.0 (2024-03-04)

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
