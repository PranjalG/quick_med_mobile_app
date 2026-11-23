# Design — Profile sync, order placement, prescription upload

## Decision: how Supabase recognises Firebase users (C2)

| Option | What | Pros | Cons |
|--------|------|------|------|
| A. Custom claim | Firebase Admin SDK sets `role: authenticated` on every user; a Cloud Function sets it for new sign-ups. | Supabase's documented setup. | Needs a service-account key, a one-off script, and Cloud Functions on the Blaze (billing) plan. New users are broken until the function runs. |
| **B. Grant to `anon` (chosen)** | Let the `anon` role run the checkout functions and the prescription storage policies. Ownership checks stay on the verified Firebase uid (`auth.jwt() ->> 'sub'`). | One SQL migration, no billing, works for new users immediately. | Deviates from the documented setup. |

**Why B is safe.** Every affected function and policy already checks the token's
`sub`:
- No token → `sub` is null → functions raise `not authenticated`, policies match nothing (R4.2).
- Token from an unregistered Firebase project → rejected by hosted Supabase before it reaches Postgres.
- Valid token → `sub` is the Firebase uid, the same ownership check as today (R4.1).

B does not block A later: `authenticated` keeps its grants, so adding the claim
afterwards changes nothing.

## Server — migration `013_firebase_anon_access.sql`

Run after 011 and 012. Idempotent.
1. Add the coordinate columns if missing (guards against C1 even if 011 is skipped).
2. `grant execute` on `place_order(jsonb, uuid)` and `ensure_delivery_address()` to `anon`.
3. Recreate the four `prescriptions` storage policies `to anon, authenticated`.
4. `notify pgrst, 'reload schema'` so the API sees the new columns immediately.

Table RLS policies (003) have no role restriction and already key on `sub`, so they need no change.

## App

**Profile sync (R1)** — `ProfileService`
- `saveProfile` returns a `ProfileSyncStatus`: `synced`, `offline` (network error), `serverSetupIncomplete` (missing column / permission), `failed`.
- New `syncPending(uid)` uploads a pending local edit. It's called from `fetchProfile`, on app resume (`AppLifecycleListener` in `HomeScreen`), and before checkout.
- `ProfileUpdateSuccess` carries the status; screens show a message per status.

**Orders (R2)** — `CartView._checkout`
- Calls `ProfileService.syncPending` first. If the address is still unsynced, shows the status message and stops.
- Error messages for permission and missing setup name migration 013 in debug builds.

**Prescriptions (R3)** — `PrescriptionService.upload`
- On row-insert failure, removes the uploaded object (best effort).
- Storage 403 / RLS errors map to "server setup incomplete" instead of the old Firebase third-party-auth hint.

## Verification

- `flutter analyze` clean, `flutter test` passes.
- After 011 → 012 → 013 are run: on the phone, save the address (green "saved" snackbar), place a non-Rx order (appears in Order history), upload a prescription (no error). Check logcat for Supabase errors.
