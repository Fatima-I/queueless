-- NoLine demo queue seed (/demo and /q/demo).
-- Run after 001_schema.sql in the Supabase SQL Editor. Safe to re-run.
-- Stations and tickets come from reset_demo(), the single source of truth for demo data.

insert into public.queues (
  slug, is_demo, owner_id, preset_key, org_name, privacy_mode, labels, intake_options, priority_tags
)
values (
  'demo',
  true,
  null,
  'interview',
  'Walk-In Tech Interviews',
  true,
  '{"visitor": "Candidate", "prefix": "C"}'::jsonb,
  '["Frontend", "Backend", "UI/UX", "Data"]'::jsonb,
  '["Shortlisted", "Referral"]'::jsonb
)
on conflict (slug) do update set
  is_demo = excluded.is_demo,
  owner_id = excluded.owner_id,
  preset_key = excluded.preset_key,
  org_name = excluded.org_name,
  privacy_mode = excluded.privacy_mode,
  labels = excluded.labels,
  intake_options = excluded.intake_options,
  priority_tags = excluded.priority_tags;

-- The demo is publicly operable (is_demo), but every queue gets a secret row for consistency.
insert into public.queue_secrets (queue_id, admin_secret)
select q.id, public.random_code(10)
  from public.queues q
 where q.slug = 'demo'
on conflict (queue_id) do nothing;

select public.reset_demo();
