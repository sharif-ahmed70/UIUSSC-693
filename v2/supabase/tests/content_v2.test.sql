-- Public content access rules (pgTAP). Runs in one transaction and rolls back.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select * from no_plan();

insert into auth.users (instance_id, id, aud, role, email, email_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data) values
  ('00000000-0000-0000-0000-000000000000', 'e0000000-0000-4000-8000-0000000000e1', 'authenticated', 'authenticated', 'editor@student.uiu.ac.bd', now(), now(), now(), '{}', '{}'),
  ('00000000-0000-0000-0000-000000000000', 'e0000000-0000-4000-8000-0000000000e2', 'authenticated', 'authenticated', 'student@student.uiu.ac.bd', now(), now(), now(), '{}', '{}');
insert into private.user_roles (user_id, role) values ('e0000000-0000-4000-8000-0000000000e1', 'content_editor');

insert into public.campaigns (slug, title, summary, starts_on, ends_on, location, is_published)
values ('draft-campaign', 'Draft campaign', 'Not ready for the public yet', current_date, current_date, 'Campus', false);

-- Visitor
set local role anon;
select is((select count(*)::integer from public.campaigns where slug = 'draft-campaign'), 0, 'Visitors do not see drafts');
select ok((select count(*) from public.campaigns where slug = 'winter-clothes-2026') = 1, 'Visitors see published campaigns');
select throws_ok($$ insert into public.updates (slug, title, body) values ('x-y-z', 'Hello there', 'Body') $$,
  '42501', null, 'Visitors cannot write');
select is((select count(*)::integer from public.site_settings where key = 'tagline'), 1, 'Visitors read site texts');
reset role;

-- Signed-in student without the editor role
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"e0000000-0000-4000-8000-0000000000e2","role":"authenticated"}', true);
select set_config('request.jwt.claim.sub', 'e0000000-0000-4000-8000-0000000000e2', true);
select is((select count(*)::integer from public.campaigns where slug = 'draft-campaign'), 0, 'Students do not see drafts');
select throws_ok($$ insert into public.updates (slug, title, body) values ('x-y-z', 'Hello there', 'Body') $$,
  '42501', null, 'Students cannot publish');
update public.campaigns set title = 'Hacked title' where slug = 'winter-clothes-2026';
select isnt((select title from public.campaigns where slug = 'winter-clothes-2026'), 'Hacked title', 'Students cannot edit campaigns');
select throws_ok($$ insert into storage.objects (bucket_id, name, owner) values ('media', 'x/evil.webp', auth.uid()) $$,
  '42501', null, 'Students cannot upload images');

-- Content editor
select set_config('request.jwt.claims', '{"sub":"e0000000-0000-4000-8000-0000000000e1","role":"authenticated"}', true);
select set_config('request.jwt.claim.sub', 'e0000000-0000-4000-8000-0000000000e1', true);
select is((select count(*)::integer from public.campaigns where slug = 'draft-campaign'), 1, 'Editors see drafts');
select lives_ok($$ update public.campaigns set is_published = true where slug = 'draft-campaign' $$, 'Editor publishes a campaign');
select lives_ok($$ insert into public.updates (slug, title, body, kind) values ('new-notice', 'New notice here', 'Body text', 'notice') $$,
  'Editor adds an update');
select lives_ok($$ insert into storage.objects (bucket_id, name, owner) values ('media', 'campaigns/test.webp', auth.uid()) $$,
  'Editor can upload images');
reset role;

select ok((select published_at is not null and updated_by = 'e0000000-0000-4000-8000-0000000000e1'
           from public.campaigns where slug = 'draft-campaign'), 'Publish time and editor are recorded');
select ok(exists (select 1 from private.audit_events where action = 'CONTENT_UPDATE'
                  and actor_id = 'e0000000-0000-4000-8000-0000000000e1'), 'Content changes are audited');
select throws_ok($$ insert into public.campaigns (slug, title, summary, starts_on, ends_on, location, ways)
                    values ('too-many', 'Too many ways', 'Summary that is long enough', current_date, current_date, 'Campus',
                            '[{},{},{},{}]') $$, '23514', null, 'At most three ways to take part');

select * from finish();
rollback;
