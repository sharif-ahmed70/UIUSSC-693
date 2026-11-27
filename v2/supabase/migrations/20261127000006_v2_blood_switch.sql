-- One switch for the self-service blood flow, so the public site can go live first.
--
-- Closed (the default for a new project): no student verification, no new request, no number
-- revealed. Requests already open keep "help", outcome reporting and closing, and coordinators
-- keep all their tools, so closing in the middle of the pilot never strands anyone.
-- Open it with one statement (DECISIONS.md D10):
--   update private.settings set value = 'true' where key = 'blood_self_service_open';

insert into private.settings (key, value, description) values
  ('blood_self_service_open', 'false', 'Students can verify, create requests and open numbers themselves')
on conflict (key) do nothing;

create function public.blood_service_open()
returns boolean language sql stable security definer set search_path = '' as $$
  select private.setting_bool('blood_self_service_open')
$$;
revoke execute on function public.blood_service_open() from public;
grant execute on function public.blood_service_open() to anon, authenticated;

create function private.require_blood_service_open()
returns void language plpgsql stable set search_path = '' as $$
begin
  if not private.setting_bool('blood_self_service_open') then
    raise exception 'SERVICE_CLOSED' using errcode = '42501';
  end if;
end;
$$;

-- The three entry points move to private and get a public wrapper that checks the switch first.
alter function public.verify_student_by_email(text, text, text) rename to verify_student_by_email_impl;
alter function public.verify_student_by_email_impl(text, text, text) set schema private;
alter function public.create_blood_request(text, text, integer, uuid, timestamptz) rename to create_blood_request_impl;
alter function public.create_blood_request_impl(text, text, integer, uuid, timestamptz) set schema private;
alter function public.reveal_donor_contact(uuid, uuid) rename to reveal_donor_contact_impl;
alter function public.reveal_donor_contact_impl(uuid, uuid) set schema private;
revoke all on function private.verify_student_by_email_impl(text, text, text) from public, anon, authenticated;
revoke all on function private.create_blood_request_impl(text, text, integer, uuid, timestamptz) from public, anon, authenticated;
revoke all on function private.reveal_donor_contact_impl(uuid, uuid) from public, anon, authenticated;

create function public.verify_student_by_email(p_full_name text, p_student_id text, p_phone text)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_blood_service_open();
  return private.verify_student_by_email_impl(p_full_name, p_student_id, p_phone);
end;
$$;

create function public.create_blood_request(
  p_blood_group text, p_component text, p_units integer, p_hospital_id uuid, p_needed_at timestamptz
) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_blood_service_open();
  return private.create_blood_request_impl(p_blood_group, p_component, p_units, p_hospital_id, p_needed_at);
end;
$$;

create function public.reveal_donor_contact(p_request_id uuid, p_card_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_blood_service_open();
  return private.reveal_donor_contact_impl(p_request_id, p_card_id);
end;
$$;

revoke execute on function public.verify_student_by_email(text, text, text) from public, anon;
revoke execute on function public.create_blood_request(text, text, integer, uuid, timestamptz) from public, anon;
revoke execute on function public.reveal_donor_contact(uuid, uuid) from public, anon;
grant execute on function public.verify_student_by_email(text, text, text) to authenticated;
grant execute on function public.create_blood_request(text, text, integer, uuid, timestamptz) to authenticated;
grant execute on function public.reveal_donor_contact(uuid, uuid) to authenticated;
