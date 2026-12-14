# Authorised Railway Provider Integration Checklist

This app intentionally uses an adapter boundary. Provider APIs differ, so do not guess endpoint paths, authentication headers, or booking payloads.

## Required provider material

1. Official API documentation and version.
2. Approved base URL(s) for sandbox and production.
3. Credential type and secure authentication instructions.
4. Explicit scope: train search, station search, availability, fare, booking, booking status/PNR, cancellation/refund (only if granted).
5. Rate limits, request signing, IP allowlisting, callback/webhook requirements and production approval status.
6. Provider's test account/sandbox process.

## App's currently implemented adapter route

`GET /availability`

Query fields: `trainNumber`, `from`, `to`, `journeyDate`, `travelClass`, `quota`.

Expected response keys: `provider`, `availability`, `availableSeats`, `fare`.

## Suggested adapter routes for later modules

These are interface proposals only, not claims about the provider's actual API:

- `GET /stations/search?q=...`
- `GET /trains/search?from=...&to=...&date=...`
- `GET /fare?trainNumber=...&from=...&to=...&journeyDate=...&travelClass=...&quota=...`
- `GET /booking/status?providerBookingId=...`
- `POST /booking/prepare` — only if expressly permitted by provider; should return a reviewable booking summary, not silently submit payment.
- `POST /booking/submit` — only if expressly permitted and implemented with explicit user confirmation and provider-required verification.

## Security requirements

- Keep provider master credentials on the backend, never in the Flutter bundle.
- Use HTTPS, short-lived scoped tokens, server-side request validation and audit logs.
- Never log passenger identity data, tokens, OTPs or payment details.
- Do not collect/store Aadhaar unless the provider's approved flow and applicable law require it; use their compliant flow instead.
- Do not automate or bypass CAPTCHA, OTP, queueing, rate limits or other controls.
- Booking and payment must remain under the user's explicit control and follow the provider's approved flow.
