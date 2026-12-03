-- SaveSquad · Pilot tracking: one event log, sign-up source (?src=class),
-- who invited whom. Also drops the "withdrawals need a vote" rule: the money
-- lives in each person's own bank, so withdrawals are just logged.
-- Run once in Supabase → SQL Editor → New query → paste → Run.
-- Reports: supabase/queries/pilot_tracking.sql

-- ─── Where people came from ──────────────────────────────────────────────────
-- src: the ?src= tag on the first link they used before signing up.
-- referred_by: the person whose invite link they used.
-- visitor_id: the anonymous id from before sign-up, to tie early events to them.
alter table public.profiles
  add column src         text check (src ~ '^[a-z0-9_-]{1,32}$'),
  add column referred_by uuid references public.profiles (id) on delete set null,
  add column visitor_id  uuid;

alter table public.squad_members
  add column invited_by uuid references public.profiles (id) on delete set null;

-- ─── Event log ───────────────────────────────────────────────────────────────
-- Written only by the functions and triggers below. Nobody reads it from the
-- app; the team reads it in the SQL Editor.
create table public.events (
  id           bigint generated always as identity primary key,
  event        text not null check (event in (
                 'invite_opened', 'invite_shared', 'signed_up', 'created_squad',
                 'joined_squad', 'save_logged', 'premium_seen', 'premium_tap')),
  user_id      uuid references public.profiles (id) on delete cascade,
  visitor_id   uuid,
  src          text,
  squad_id     uuid references public.squads (id) on delete set null,
  ref          uuid,
  amount_cents integer,
  created_at   timestamptz not null default now()
);
create index events_event_idx on public.events (event, created_at);
create index events_user_idx on public.events (user_id);
create index events_visitor_idx on public.events (visitor_id);
alter table public.events enable row level security;

-- Clean a ?src= tag: lowercase letters, digits, - and _, up to 32 characters.
create function public.clean_src(p_src text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case when lower(p_src) ~ '^[a-z0-9_-]{1,32}$' then lower(p_src) end;
$$;

-- ─── Signed up ───────────────────────────────────────────────────────────────
-- Same as before, plus the sign-up event. The source is attached right after
-- sign-in by claim_attribution().
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
declare
  colors text[] := array['#5b3ff0', '#ff6b2c', '#22a06b', '#e5487a', '#2f80ed', '#f2b01e'];
begin
  insert into public.profiles (id, display_name, avatar_color)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'display_name', split_part(new.email, '@', 1)),
    colors[1 + floor(random() * array_length(colors, 1))::int]
  );
  insert into public.events (event, user_id) values ('signed_up', new.id);
  return new;
end;
$$;

-- Called after every sign-in with the visitor id, ?src= and ?ref= the browser
-- carried. Only new people (not yet through onboarding) get a source and an
-- inviter, so a teammate opening a class link doesn't get relabeled.
create function public.claim_attribution(p_visitor uuid, p_src text, p_ref uuid)
returns void
language plpgsql
security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  my_src text;
begin
  if uid is null then raise exception 'Not signed in'; end if;

  update public.profiles
  set src = coalesce(src, public.clean_src(p_src)),
      referred_by = coalesce(
        referred_by,
        (select id from public.profiles where id = p_ref and id <> uid)
      ),
      visitor_id = coalesce(visitor_id, p_visitor)
  where id = uid and not onboarded;

  select src into my_src from public.profiles where id = uid;

  -- Tie this browser's events from before sign-up (invite opens) to the person.
  if p_visitor is not null then
    update public.events set user_id = uid
    where visitor_id = p_visitor and user_id is null;
  end if;
  if my_src is not null then
    update public.events set src = my_src where user_id = uid and src is null;
  end if;
end;
$$;

-- ─── Invite opened (also works signed out) ───────────────────────────────────
-- Logged by the proxy on a real page load of /join/<code>, never on prefetches
-- or link-preview bots. Repeat opens by the same browser within an hour count
-- once.
create function public.log_invite_opened(p_code text, p_visitor uuid, p_src text, p_ref uuid)
returns void
language plpgsql
security definer set search_path = ''
as $$
declare
  sid uuid;
  uid uuid := auth.uid();
begin
  select id into sid from public.squads where invite_code = p_code;
  if sid is null or (p_visitor is null and uid is null) then return; end if;

  if exists (
    select 1 from public.events
    where event = 'invite_opened' and squad_id = sid
      and created_at > now() - interval '1 hour'
      and (visitor_id = p_visitor or user_id = uid)
  ) then
    return;
  end if;

  insert into public.events (event, user_id, visitor_id, src, squad_id, ref)
  values (
    'invite_opened', uid, p_visitor,
    coalesce(public.clean_src(p_src), (select src from public.profiles where id = uid)),
    sid,
    (select id from public.profiles where id = p_ref)
  );
end;
$$;

-- Someone tapped "Invite friends" (share sheet or copy).
create function public.log_invite_shared(p_squad_id uuid)
returns void
language plpgsql
security definer set search_path = ''
as $$
begin
  if not public.is_squad_member(p_squad_id) then return; end if;
  insert into public.events (event, user_id, src, squad_id)
  values ('invite_shared', auth.uid(),
          (select src from public.profiles where id = auth.uid()), p_squad_id);
end;
$$;

-- ─── Joined a squad (now remembers who invited you) ──────────────────────────
drop function public.join_squad(text);
create function public.join_squad(code text, p_ref uuid default null)
returns uuid
language plpgsql
security definer set search_path = ''
as $$
declare
  sid uuid;
  inviter uuid;
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  select id into sid from public.squads where invite_code = code;
  if sid is null then
    raise exception 'Invite link is invalid';
  end if;
  -- Only count the inviter if they're actually in this squad.
  select user_id into inviter from public.squad_members
  where squad_id = sid and user_id = p_ref and user_id <> auth.uid();

  insert into public.squad_members (squad_id, user_id, invited_by)
  values (sid, auth.uid(), inviter)
  on conflict do nothing;
  return sid;
end;
$$;

-- ─── Triggers: squad joins and saves ─────────────────────────────────────────
create function public.log_member_event()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  insert into public.events (event, user_id, src, squad_id, ref, created_at)
  values (
    case when exists (
      select 1 from public.squads where id = new.squad_id and created_by = new.user_id
    ) then 'created_squad' else 'joined_squad' end,
    new.user_id,
    (select src from public.profiles where id = new.user_id),
    new.squad_id,
    new.invited_by,
    new.joined_at
  );
  return new;
end;
$$;
create trigger squad_members_log
  after insert on public.squad_members
  for each row execute function public.log_member_event();

create function public.log_save_event()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  insert into public.events (event, user_id, src, squad_id, amount_cents, created_at)
  values (
    'save_logged', new.user_id,
    (select src from public.profiles where id = new.user_id),
    new.squad_id, new.amount_cents, new.created_at
  );
  return new;
end;
$$;
create trigger saves_log
  after insert on public.saves
  for each row execute function public.log_save_event();

-- ─── Premium card: also write to the event log ───────────────────────────────
create or replace function public.premium_seen(p_price_cents integer)
returns void
language plpgsql
security definer set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'Not signed in'; end if;
  insert into public.premium_interest (user_id, price_cents)
  values (auth.uid(), p_price_cents)
  on conflict (user_id, price_cents) do update
    set views = public.premium_interest.views + 1, last_seen_at = now();
  insert into public.events (event, user_id, src, amount_cents)
  values ('premium_seen', auth.uid(),
          (select src from public.profiles where id = auth.uid()), p_price_cents);
end;
$$;

create or replace function public.join_premium_waitlist(p_price_cents integer)
returns void
language plpgsql
security definer set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'Not signed in'; end if;
  insert into public.premium_interest (user_id, price_cents, joined_at)
  values (auth.uid(), p_price_cents, now())
  on conflict (user_id, price_cents) do update
    set joined_at = coalesce(public.premium_interest.joined_at, now());
  insert into public.events (event, user_id, src, amount_cents)
  values ('premium_tap', auth.uid(),
          (select src from public.profiles where id = auth.uid()), p_price_cents);
end;
$$;

-- ─── Withdrawals: no vote, just logged ───────────────────────────────────────
alter table public.squads alter column withdrawals_need_vote set default false;
update public.squads set withdrawals_need_vote = false;

-- ─── Function permissions ────────────────────────────────────────────────────
revoke execute on function public.claim_attribution(uuid, text, uuid) from anon, public;
revoke execute on function public.log_invite_opened(text, uuid, text, uuid) from public;
revoke execute on function public.log_invite_shared(uuid) from anon, public;
revoke execute on function public.join_squad(text, uuid) from anon, public;
grant execute on function public.claim_attribution(uuid, text, uuid) to authenticated;
grant execute on function public.log_invite_opened(text, uuid, text, uuid) to anon, authenticated;
grant execute on function public.log_invite_shared(uuid) to authenticated;
grant execute on function public.join_squad(text, uuid) to authenticated;
