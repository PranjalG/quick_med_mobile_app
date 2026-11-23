# Requirements — Profile sync, order placement, prescription upload

## Problem

Three customer flows fail against the live Supabase project:

1. **Profile sync.** Edits save on the phone but never reach Supabase. The app
   says "could not reach the server" even when the server was reached.
2. **Order placement.** Checkout fails; no order is created.
3. **Prescription upload.** Upload fails; no image or record is stored.

## Root causes (verified)

| # | Cause | Evidence | Affects |
|---|-------|----------|---------|
| C1 | Migration 011 not applied: `profiles.address_latitude/longitude` and `addresses.latitude/longitude` missing. | Live API: `column profiles.address_latitude does not exist`; app log `PGRST204`. | 1, 2 |
| C2 | Firebase tokens carry no `role: authenticated` claim, so Supabase runs every request as `anon`. `place_order`, `ensure_delivery_address` and the storage policies are granted to `authenticated` only. | Live API: `permission denied for function place_order`; app log "no role: authenticated claim". | 2, 3 |
| C3 | The app reports every sync failure as "could not reach the server" and never retries until the next profile load. Checkout reads the server address, so an unsynced address blocks ordering. | Code review (`profile_service.dart`, `cart_view.dart`). | 1, 2 |
| C4 | Transient network loss on the device (`Failed host lookup`). | App log. | 1 |

## Requirements

**R1 — Profile reaches the server.**
- R1.1 When the user saves their profile and Supabase is reachable, the system shall store all fields, including the map pin, in `profiles`.
- R1.2 When a save does not fully reach Supabase, the system shall keep it on the phone and retry when the app returns to the foreground, on pull-to-refresh, and before checkout.
- R1.3 The system shall tell the user why a save did not sync: no connection, or server setup incomplete.

**R2 — Orders can be placed.**
- R2.1 When a signed-in user with a saved address and map pin taps Place order, the system shall create the order through `place_order` and show it in Order history.
- R2.2 Before placing an order, the system shall upload any pending profile changes, so checkout uses the latest address.
- R2.3 If the order cannot be placed, the system shall show a specific, actionable reason.

**R3 — Prescriptions can be uploaded.**
- R3.1 When a signed-in user uploads a JPG/PNG/WebP up to 10 MB, the system shall store it in the private `prescriptions` bucket under `{uid}/…` and insert a `prescriptions` row.
- R3.2 If the row insert fails after the image uploaded, the system shall delete the uploaded image so no orphaned files remain.
- R3.3 Upload errors shall name the actual cause.

**R4 — Security is preserved.**
- R4.1 A user shall only read and write their own profile, addresses, orders and prescription files.
- R4.2 Requests without a Firebase token shall still be denied.
- R4.3 No `service_role` key in the app.

## Out of scope

- Payments, rider flows, iOS-specific setup.
- Adding the `role: authenticated` custom claim (see design, option A).
