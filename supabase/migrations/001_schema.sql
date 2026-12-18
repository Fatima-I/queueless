-- NoLine schema.
-- Run in the Supabase SQL Editor, then run 002_seed_demo.sql.
-- Safe to re-run in development: it DROPS AND RECREATES every NoLine table, so all queue data is lost.
--
-- Deliberate difference from docs/SPEC.md: Realtime streams every row a client can SELECT, so
-- secrets and visitor names live in separate tables (queue_secrets, ticket_names) that have RLS
-- enabled and no policies. Only the security definer functions below can read them.

-- ---------------------------------------------------------------------------
-- 0. Clean slate (dependency order)
-- ---------------------------------------------------------------------------
drop function if exists public.reset_demo();
drop function if exists public.claim_queue(text, text);
drop function if exists public.create_queue(text, text, boolean, jsonb, jsonb, jsonb, text[]);
drop function if exists public.can_manage_queue(uuid, text);
drop function if exists public.random_code(int);

drop table if exists public.ticket_names cascade;
drop table if exists public.tickets cascade;
drop table if exists public.stations cascade;
drop table if exists public.queue_secrets cascade;
drop table if exists public.queues cascade;

-- ---------------------------------------------------------------------------
-- 1. Tables
-- ---------------------------------------------------------------------------

-- One queue per organization or event. NULL owner_id = guest queue.
create table public.queues (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid references auth.users(id) on delete set null,
  slug text unique not null,
  org_name text not null,
  preset_key text not null default 'interview',
  privacy_mode boolean not null default true,
  labels jsonb not null,                                  -- { "visitor": "Candidate", "prefix": "C" }
  intake_options jsonb not null default '[]'::jsonb,
  priority_tags jsonb not null default '[]'::jsonb,
  avg_service_sec int not null default 300,               -- rolling average, updated on complete
  is_demo boolean not null default false,
  created_at timestamptz not null default now()
);

-- Staff secret for guest queues. Never publicly readable.
create table public.queue_secrets (
  queue_id uuid primary key references public.queues(id) on delete cascade,
  admin_secret text not null
);

-- Counters / rooms / interview panels.
create table public.stations (
  id uuid primary key default gen_random_uuid(),
  queue_id uuid not null references public.queues(id) on delete cascade,
  name text not null,
  is_active boolean not null default true,
  sort_order int not null default 0                       -- display order (left to right)
);

-- Individual queue tickets. The visitor's name lives in ticket_names.
create table public.tickets (
  id uuid primary key default gen_random_uuid(),
  queue_id uuid not null references public.queues(id) on delete cascade,
  station_id uuid references public.stations(id) on delete set null,
  token_code text not null,                               -- "C-014"
  intake_tag text,
  priority_level int not null default 0,                  -- 0 = normal, 1 = priority/urgent
  priority_tag text,
  position_order numeric not null,                        -- fractional ordering for O(1) snooze
  status text not null default 'waiting'
    check (status in ('waiting', 'called', 'serving', 'completed', 'snoozed', 'no_show')),
  called_at timestamptz,                                  -- starts the 120 s check-in countdown
  served_at timestamptz,
  completed_at timestamptz,
  created_at timestamptz not null default now()
);

-- Optional visitor names. Never publicly readable.
create table public.ticket_names (
  ticket_id uuid primary key references public.tickets(id) on delete cascade,
  display_name text not null
);

-- ---------------------------------------------------------------------------
-- 2. Indexes
-- ---------------------------------------------------------------------------
create index tickets_queue_status_idx on public.tickets (queue_id, status);
create index tickets_queue_position_idx on public.tickets (queue_id, position_order);
create index stations_queue_idx on public.stations (queue_id);
create index queues_owner_idx on public.queues (owner_id);

-- ---------------------------------------------------------------------------
-- 3. Row level security
-- ---------------------------------------------------------------------------
alter table public.queues enable row level security;
alter table public.queue_secrets enable row level security;
alter table public.stations enable row level security;
alter table public.tickets enable row level security;
alter table public.ticket_names enable row level security;

-- Defense in depth on top of RLS: the API roles get no table privileges on the private tables,
-- anon can only read the public ones, and nobody but the owner role can TRUNCATE (RLS does not
-- apply to TRUNCATE). Queues are only ever inserted through create_queue().
revoke all on public.queue_secrets, public.ticket_names from anon, authenticated;
revoke insert, update, delete, truncate on public.queues, public.stations, public.tickets from anon;
revoke insert, truncate on public.queues from authenticated;
revoke truncate on public.stations, public.tickets from authenticated;

-- queues
create policy "queues: public read" on public.queues
  for select to anon, authenticated
  using (true);

create policy "queues: owner update" on public.queues
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy "queues: owner delete" on public.queues
  for delete to authenticated
  using (owner_id = (select auth.uid()));

-- stations
create policy "stations: public read" on public.stations
  for select to anon, authenticated
  using (true);

create policy "stations: owner manage" on public.stations
  for all to authenticated
  using (exists (
    select 1 from public.queues q
    where q.id = stations.queue_id and q.owner_id = (select auth.uid())
  ))
  with check (exists (
    select 1 from public.queues q
    where q.id = stations.queue_id and q.owner_id = (select auth.uid())
  ));

-- tickets
create policy "tickets: public read" on public.tickets
  for select to anon, authenticated
  using (true);

create policy "tickets: owner manage" on public.tickets
  for all to authenticated
  using (exists (
    select 1 from public.queues q
    where q.id = tickets.queue_id and q.owner_id = (select auth.uid())
  ))
  with check (exists (
    select 1 from public.queues q
    where q.id = tickets.queue_id and q.owner_id = (select auth.uid())
  ));

-- queue_secrets and ticket_names: RLS enabled, no policies on purpose.

-- ---------------------------------------------------------------------------
-- 4. Functions
-- All use an empty search_path with fully qualified names, so callers cannot hijack them.
-- ---------------------------------------------------------------------------

-- Random code from an unambiguous alphabet (no i, l, o, 0, 1), using the CSPRNG behind
-- gen_random_uuid(). Bytes >= 248 are rejected so every character is equally likely.
create function public.random_code(p_length int)
returns text
language plpgsql
volatile
set search_path = ''
as $$
declare
  v_alphabet constant text := 'abcdefghjkmnpqrstuvwxyz23456789';  -- 31 characters
  v_result text := '';
  v_byte int;
begin
  for i in 1..p_length loop
    loop
      v_byte := get_byte(uuid_send(gen_random_uuid()), 0);
      exit when v_byte < 248;  -- 248 = 31 * 8
    end loop;
    v_result := v_result || substr(v_alphabet, (v_byte % 31) + 1, 1);
  end loop;
  return v_result;
end;
$$;

-- True if the caller may run staff actions on the queue:
-- demo queue, signed-in owner, or the correct admin secret.
create function public.can_manage_queue(p_queue_id uuid, p_secret text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.queues q
    where q.id = p_queue_id
      and (
        q.is_demo
        or (q.owner_id is not null and q.owner_id = auth.uid())
        or (
          p_secret is not null
          and exists (
            select 1 from public.queue_secrets s
            where s.queue_id = q.id and s.admin_secret = p_secret
          )
        )
      )
  );
$$;

-- Creates a queue with its secret and stations in one transaction.
-- Works for guests (owner_id NULL) and signed-in users (owner_id = auth.uid()).
create function public.create_queue(
  p_org_name text,
  p_preset_key text,
  p_privacy_mode boolean,
  p_labels jsonb,
  p_intake_options jsonb,
  p_priority_tags jsonb,
  p_station_names text[]
)
returns table (slug text, admin_secret text, queue_id uuid)
language plpgsql
volatile
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_org_name text := btrim(coalesce(p_org_name, ''));
  v_intake jsonb := coalesce(p_intake_options, '[]'::jsonb);
  v_priority jsonb := coalesce(p_priority_tags, '[]'::jsonb);
  v_stations text[];
  v_base text;
  v_slug text;
  v_secret text := public.random_code(10);
  v_queue_id uuid;
  v_attempt int := 0;
begin
  -- Validate input
  if v_org_name = '' then
    raise exception 'Organization name is required.' using errcode = '22023';
  end if;
  if length(v_org_name) > 80 then
    raise exception 'Organization name must be 80 characters or fewer.' using errcode = '22023';
  end if;

  -- Keep in sync with PresetKey in src/config/presets.ts.
  if p_preset_key is null or p_preset_key not in ('interview', 'clinic', 'university', 'salon', 'service') then
    raise exception 'Unknown preset "%".', p_preset_key using errcode = '22023';
  end if;

  if p_labels is null
     or jsonb_typeof(p_labels) <> 'object'
     or jsonb_typeof(p_labels -> 'visitor') is distinct from 'string'
     or jsonb_typeof(p_labels -> 'prefix') is distinct from 'string'
     or btrim(p_labels ->> 'visitor') = ''
     or btrim(p_labels ->> 'prefix') = '' then
    raise exception 'Labels must be an object with non-empty "visitor" and "prefix" strings.' using errcode = '22023';
  end if;

  if jsonb_typeof(v_intake) <> 'array'
     or exists (select 1 from jsonb_array_elements(v_intake) e where jsonb_typeof(e) <> 'string') then
    raise exception 'Intake options must be an array of strings.' using errcode = '22023';
  end if;
  if jsonb_typeof(v_priority) <> 'array'
     or exists (select 1 from jsonb_array_elements(v_priority) e where jsonb_typeof(e) <> 'string') then
    raise exception 'Priority tags must be an array of strings.' using errcode = '22023';
  end if;

  select coalesce(array_agg(btrim(n) order by ord), '{}')
    into v_stations
    from unnest(coalesce(p_station_names, '{}'::text[])) with ordinality as t(n, ord)
   where btrim(coalesce(n, '')) <> '';

  if cardinality(v_stations) = 0 then
    raise exception 'Add at least one station.' using errcode = '22023';
  end if;
  if cardinality(v_stations) > 12 then
    raise exception 'A queue can have at most 12 stations.' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(v_stations) n where length(n) > 40) then
    raise exception 'Station names must be 40 characters or fewer.' using errcode = '22023';
  end if;

  -- URL-safe slug: lowercase, hyphenated, max 40 chars. "demo" is reserved for the demo queue.
  v_base := btrim(regexp_replace(lower(v_org_name), '[^a-z0-9]+', '-', 'g'), '-');
  v_base := btrim(left(v_base, 40), '-');
  if v_base = '' then
    v_base := 'queue';
  end if;
  v_slug := case when v_base = 'demo' then v_base || '-' || public.random_code(4) else v_base end;

  -- Insert, adding a short random suffix if the slug is taken.
  loop
    begin
      insert into public.queues (owner_id, slug, org_name, preset_key, privacy_mode, labels, intake_options, priority_tags)
      values (
        auth.uid(),
        v_slug,
        v_org_name,
        p_preset_key,
        coalesce(p_privacy_mode, true),
        jsonb_build_object('visitor', btrim(p_labels ->> 'visitor'), 'prefix', btrim(p_labels ->> 'prefix')),
        v_intake,
        v_priority
      )
      returning id into v_queue_id;
      exit;
    exception when unique_violation then
      v_attempt := v_attempt + 1;
      if v_attempt >= 10 then
        raise exception 'Could not generate a unique link. Please try again.' using errcode = '23505';
      end if;
      v_slug := v_base || '-' || public.random_code(4);
    end;
  end loop;

  insert into public.queue_secrets (queue_id, admin_secret)
  values (v_queue_id, v_secret);

  insert into public.stations (queue_id, name, sort_order)
  select v_queue_id, n, ord::int
    from unnest(v_stations) with ordinality as t(n, ord);

  return query select v_slug, v_secret, v_queue_id;
end;
$$;

-- Attaches a guest queue to the signed-in user's account when the secret matches.
create function public.claim_queue(p_slug text, p_secret text)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_queue_id uuid;
  v_owner_id uuid;
begin
  if v_uid is null then
    raise exception 'Sign in to save this queue to your account.' using errcode = '42501';
  end if;

  select q.id, q.owner_id
    into v_queue_id, v_owner_id
    from public.queues q
    join public.queue_secrets s on s.queue_id = q.id
   where q.slug = p_slug
     and s.admin_secret = p_secret
     and not q.is_demo;

  if v_queue_id is null then
    raise exception 'Queue not found or the staff secret is incorrect.' using errcode = '42501';
  end if;

  if v_owner_id is not null and v_owner_id <> v_uid then
    raise exception 'This queue already belongs to another account.' using errcode = '42501';
  end if;

  update public.queues set owner_id = v_uid where id = v_queue_id;
  return v_queue_id;
end;
$$;

-- Resets the demo queue. Single source of truth for demo stations and tickets.
create function public.reset_demo()
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_queue_id uuid;
begin
  select q.id into v_queue_id
    from public.queues q
   where q.slug = 'demo' and q.is_demo;

  if v_queue_id is null then
    raise exception 'Demo queue not found. Run supabase/migrations/002_seed_demo.sql first.';
  end if;

  delete from public.tickets t where t.queue_id = v_queue_id;   -- ticket_names cascade
  delete from public.stations s where s.queue_id = v_queue_id;

  update public.queues set avg_service_sec = 300 where id = v_queue_id;

  insert into public.stations (queue_id, name, is_active, sort_order)
  values (v_queue_id, 'Panel A', true, 1),
         (v_queue_id, 'Panel B', true, 2);

  -- C-014 is first in line. created_at is staggered so wait times look realistic.
  with seed (token_code, intake_tag, position_order, waited_min, display_name) as (
    values ('C-014', 'Frontend', 10, 18, 'Ayesha Khan'),
           ('C-015', 'Backend',  20, 15, 'Bilal Ahmed'),
           ('C-016', 'UI/UX',    30, 12, null),
           ('C-017', 'Data',     40,  9, 'Sara Malik'),
           ('C-018', 'Frontend', 50,  6, null),
           ('C-019', 'Backend',  60,  3, 'Hamza Raza')
  ),
  inserted as (
    insert into public.tickets (queue_id, token_code, intake_tag, position_order, status, created_at)
    select v_queue_id, seed.token_code, seed.intake_tag, seed.position_order, 'waiting',
           now() - make_interval(mins => seed.waited_min)
      from seed
    returning id, token_code
  )
  insert into public.ticket_names (ticket_id, display_name)
  select i.id, seed.display_name
    from inserted i
    join seed on seed.token_code = i.token_code
   where seed.display_name is not null;
end;
$$;

-- ---------------------------------------------------------------------------
-- 5. Function privileges
-- Postgres grants EXECUTE to PUBLIC by default and Supabase grants it to the API roles,
-- so revoke everything first, then grant only what the browser needs.
-- ---------------------------------------------------------------------------
revoke all on function public.random_code(int) from public, anon, authenticated;
revoke all on function public.can_manage_queue(uuid, text) from public, anon, authenticated;
revoke all on function public.create_queue(text, text, boolean, jsonb, jsonb, jsonb, text[]) from public, anon, authenticated;
revoke all on function public.claim_queue(text, text) from public, anon, authenticated;
revoke all on function public.reset_demo() from public, anon, authenticated;

grant execute on function public.create_queue(text, text, boolean, jsonb, jsonb, jsonb, text[]) to anon, authenticated;
grant execute on function public.reset_demo() to anon, authenticated;
grant execute on function public.claim_queue(text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Realtime
-- ---------------------------------------------------------------------------
do $$
declare
  v_table text;
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;

  foreach v_table in array array['queues', 'stations', 'tickets'] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = v_table
    ) then
      execute format('alter publication supabase_realtime add table public.%I', v_table);
    end if;
  end loop;
end;
$$;

alter table public.queues replica identity full;
alter table public.stations replica identity full;
alter table public.tickets replica identity full;
