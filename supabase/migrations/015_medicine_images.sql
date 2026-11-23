-- 015 — Product photos for medicines.
--
-- Adds `medicines.image_url` and a PUBLIC `medicine-images` bucket. Product
-- photos are not sensitive, so anyone may read them; only the dashboard /
-- service role may upload (no client write policy exists).
--
-- To add a photo: Storage → medicine-images → upload, copy the public URL,
-- then set it on the row:
--   update public.medicines set image_url = '<public url>' where name = '...';
--
-- The app reads medicines with select(*), so this column is optional: rows
-- without a photo show a dosage-form illustration. Safe to run more than once.

begin;

alter table public.medicines
  add column if not exists image_url text;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'medicine-images',
  'medicine-images',
  true,
  2 * 1024 * 1024,                                   -- 2 MB per photo
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
  set public             = excluded.public,
      file_size_limit    = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

commit;

notify pgrst, 'reload schema';
