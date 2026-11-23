-- 016 — Fix `column reference "lat" is ambiguous` (42702) at checkout.
--
-- The live `addresses` table predates these migrations and already has `lat`
-- and `lng` columns; 011 added `latitude` / `longitude` next to them.
-- ensure_delivery_address (011) used PL/pgSQL variables named `lat` and `lng`,
-- so inside `update public.addresses set latitude = lat` Postgres could not
-- tell the variable from the column.
--
-- Fix: rename the variables (v_lat / v_lng). `#variable_conflict use_column`
-- would be wrong here — it would copy the table's own old `lat` instead of
-- the profile pin. Both coordinate pairs are written so anything still reading
-- `lat`/`lng` sees the same location.
--
-- Logic is otherwise identical to 011. Safe to run more than once.

begin;

create or replace function public.ensure_delivery_address()
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid           text := auth.jwt() ->> 'sub';
  v_addr_id       uuid;
  v_detail        text;
  v_area          text;
  v_resolved_line text;
  v_lat           double precision;
  v_lng           double precision;
begin
  if v_uid is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;

  select a.id
    into v_addr_id
    from public.addresses a
   where a.user_id = v_uid
   order by a.created_at asc
   limit 1;

  select p.address_detail,
         p.kota_area,
         p.address_latitude,
         p.address_longitude
    into v_detail, v_area, v_lat, v_lng
    from public.profiles p
   where p.id = v_uid;

  v_detail := coalesce(trim(v_detail), '');
  v_area := coalesce(trim(v_area), '');
  v_resolved_line := array_to_string(
    array_remove(array[v_detail, v_area], ''),
    ', '
  );

  if v_addr_id is not null then
    if v_resolved_line <> '' or v_lat is not null or v_lng is not null then
      update public.addresses a
         set full_address = case
               when v_resolved_line <> '' then v_resolved_line
               else a.full_address
             end,
             label = coalesce(a.label, 'Home'),
             latitude = v_lat,
             longitude = v_lng,
             lat = v_lat,
             lng = v_lng
       where a.id = v_addr_id and a.user_id = v_uid;
    end if;
    return v_addr_id;
  end if;

  if v_resolved_line = '' then
    raise exception 'add a delivery address to your profile before ordering'
      using errcode = '22023';
  end if;

  if v_lat is null or v_lng is null then
    raise exception 'add delivery location coordinates to your profile before ordering'
      using errcode = '22023';
  end if;

  insert into public.addresses
    (user_id, label, full_address, latitude, longitude, lat, lng)
  values
    (v_uid, 'Home', v_resolved_line, v_lat, v_lng, v_lat, v_lng)
  returning id into v_addr_id;

  return v_addr_id;
end;
$$;

revoke all on function public.ensure_delivery_address() from public;
grant execute on function public.ensure_delivery_address() to anon, authenticated;

commit;

notify pgrst, 'reload schema';
