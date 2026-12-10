-- TriloWMS: let admin@ and whadmin@ create a login or set a temporary password from the app.
-- Run once in Supabase -> SQL Editor. Safe to run again.
create or replace function public.admin_set_temp_password(p_email text, p_password text, p_full_name text default null, p_role text default null)
returns text language plpgsql security definer set search_path = public, auth, extensions as $$
declare uid uuid; caller text := lower(coalesce(auth.jwt() ->> 'email', ''));
begin
  if caller not in ('admin@trilowms.com', 'whadmin@trilowms.com') then raise exception 'not allowed'; end if;
  if length(coalesce(p_password, '')) < 8 then raise exception 'password too short'; end if;
  select id into uid from auth.users where lower(email) = lower(p_email);
  if uid is null then
    if p_role is null or p_role = '' then raise exception 'role required for a new login'; end if;
    uid := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, email_change, email_change_token_new, recovery_token)
    values ('00000000-0000-0000-0000-000000000000', uid, 'authenticated', 'authenticated', lower(p_email),
      crypt(p_password, gen_salt('bf')), now(),
      jsonb_build_object('provider','email','providers',jsonb_build_array('email'),'wms_role',p_role),
      jsonb_build_object('full_name', coalesce(p_full_name, p_email)), now(), now(), '', '', '', '');
    insert into auth.identities (id, user_id, identity_data, provider, provider_id, last_sign_in_at, created_at, updated_at)
    values (gen_random_uuid(), uid, jsonb_build_object('sub', uid::text, 'email', lower(p_email), 'email_verified', true), 'email', uid::text, now(), now(), now());
    return 'created';
  end if;
  update auth.users set encrypted_password = crypt(p_password, gen_salt('bf')), updated_at = now() where id = uid;
  return 'updated';
end $$;
revoke all on function public.admin_set_temp_password(text, text, text, text) from public, anon;
grant execute on function public.admin_set_temp_password(text, text, text, text) to authenticated;
