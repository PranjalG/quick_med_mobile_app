-- 013 — Let Firebase users through when their token has no `role` claim.
--
-- Supabase assigns the Postgres role from the JWT `role` claim. Firebase ID
-- tokens have none unless a custom claim is set with the Admin SDK, so every
-- Firebase user runs as `anon`. Checkout functions and prescription storage
-- policies were granted to `authenticated` only, so they were denied.
--
-- This is safe because every object below still checks ownership against the
-- verified Firebase uid in `auth.jwt() ->> 'sub'`:
--   * no token        -> sub is null -> functions raise, policies match nothing
--   * foreign project -> rejected by hosted Supabase before reaching Postgres
--   * valid token     -> sub is the caller's Firebase uid
-- `authenticated` keeps its grants, so adding the custom claim later is fine.
--
-- Run AFTER 011 and 012. Safe to run more than once.

begin;

-- 1. Map-pin columns (from 011), in case it was skipped.
alter table public.profiles
  add column if not exists address_latitude  double precision,
  add column if not exists address_longitude double precision;

alter table public.addresses
  add column if not exists latitude  double precision,
  add column if not exists longitude double precision;

-- 2. Checkout functions. Both are SECURITY DEFINER and raise when sub is null.
grant execute on function public.place_order(jsonb, uuid) to anon;
grant execute on function public.ensure_delivery_address() to anon;

-- 3. Prescription storage policies (from 007), now for anon and authenticated.
drop policy if exists prescriptions_insert_own on storage.objects;
drop policy if exists prescriptions_select_own on storage.objects;
drop policy if exists prescriptions_update_own on storage.objects;
drop policy if exists prescriptions_delete_own on storage.objects;
drop policy if exists prescriptions_staff_read on storage.objects;

create policy prescriptions_insert_own on storage.objects
  for insert to anon, authenticated
  with check (
    bucket_id = 'prescriptions'
    and (storage.foldername(name))[1] = (auth.jwt() ->> 'sub')
  );

create policy prescriptions_select_own on storage.objects
  for select to anon, authenticated
  using (
    bucket_id = 'prescriptions'
    and (storage.foldername(name))[1] = (auth.jwt() ->> 'sub')
  );

create policy prescriptions_update_own on storage.objects
  for update to anon, authenticated
  using (
    bucket_id = 'prescriptions'
    and (storage.foldername(name))[1] = (auth.jwt() ->> 'sub')
  );

-- Lets the app remove its own upload when saving the prescription record
-- fails, so no orphaned images are left behind.
create policy prescriptions_delete_own on storage.objects
  for delete to anon, authenticated
  using (
    bucket_id = 'prescriptions'
    and (storage.foldername(name))[1] = (auth.jwt() ->> 'sub')
  );

create policy prescriptions_staff_read on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'prescriptions' and public.is_staff());

commit;

-- 4. Make the API see the new columns now instead of after its cache expires.
notify pgrst, 'reload schema';
