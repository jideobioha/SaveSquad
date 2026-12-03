-- SaveSquad · Pilot tracking reports. Read-only; run any time in Supabase →
-- SQL Editor. Run one block at a time (select it, then Run).
-- Times are UTC. Before the pilot, clear test data with:
--   delete from public.events; delete from public.premium_interest;

-- ─── 1. Funnel by source (?src=) ─────────────────────────────────────────────
-- People, not clicks: each column counts distinct people (or browsers, for
-- invite opens before sign-up). "(none)" = arrived without a ?src= tag.
select
  coalesce(src, '(none)') as source,
  count(distinct coalesce(user_id::text, visitor_id::text)) filter (where event = 'invite_opened') as opened_invite,
  count(distinct user_id) filter (where event = 'signed_up')     as signed_up,
  count(distinct user_id) filter (where event = 'joined_squad')  as joined_squad,
  count(distinct user_id) filter (where event = 'created_squad') as created_squad,
  count(distinct user_id) filter (where event = 'save_logged')   as logged_a_save,
  count(distinct user_id) filter (where event = 'premium_seen')  as saw_premium,
  count(distinct user_id) filter (where event = 'premium_tap')   as tapped_premium
from public.events
group by 1
order by 1;

-- ─── 2. Did invitees join within 48 hours? ───────────────────────────────────
-- For each person/browser that opened an invite: when they first opened it,
-- when (if ever) they joined that squad, and whether it was within 48 hours.
with opens as (
  select
    squad_id,
    coalesce(user_id::text, visitor_id::text) as who,
    max(user_id::text)::uuid                 as user_id,
    max(src)                                 as src,
    max(ref::text)::uuid                     as ref,
    min(created_at)                          as first_opened
  from public.events
  where event = 'invite_opened'
  group by 1, 2
)
select
  coalesce(p.display_name, '(didn''t sign up)')           as person,
  coalesce(o.src, p.src, '(none)')                        as source,
  inv.display_name                                        as invited_by,
  s.name                                                  as squad,
  o.first_opened,
  m.joined_at,
  round(extract(epoch from m.joined_at - o.first_opened) / 3600, 1) as hours_to_join,
  m.joined_at is not null and m.joined_at <= o.first_opened + interval '48 hours' as within_48h
from opens o
join public.squads s on s.id = o.squad_id
left join public.profiles p on p.id = o.user_id
left join public.squad_members m on m.squad_id = o.squad_id and m.user_id = o.user_id
left join public.profiles inv on inv.id = coalesce(m.invited_by, o.ref)
order by o.first_opened desc;

-- Summary of the above: what share of invite openers joined within 48 hours.
with opens as (
  select squad_id, coalesce(user_id::text, visitor_id::text) as who,
         max(user_id::text)::uuid as user_id, max(src) as src, min(created_at) as first_opened
  from public.events where event = 'invite_opened' group by 1, 2
)
select
  coalesce(o.src, '(none)') as source,
  count(*) as opened_invite,
  count(*) filter (where m.joined_at <= o.first_opened + interval '48 hours') as joined_within_48h,
  round(100.0 * count(*) filter (where m.joined_at <= o.first_opened + interval '48 hours') / count(*), 1) as pct
from opens o
left join public.squad_members m on m.squad_id = o.squad_id and m.user_id = o.user_id
group by 1
order by 1;

-- ─── 3. Who invited whom ─────────────────────────────────────────────────────
-- Everyone who joined a squad they didn't create. invited_by is empty for
-- people who joined from an older link without ?ref= (squad creator shown).
select
  p.display_name as person,
  p.src          as source,
  coalesce(inv.display_name, creator.display_name || ' (squad creator)') as invited_by,
  s.name         as squad,
  m.joined_at
from public.squad_members m
join public.squads s on s.id = m.squad_id
join public.profiles p on p.id = m.user_id
join public.profiles creator on creator.id = s.created_by
left join public.profiles inv on inv.id = m.invited_by
where m.user_id <> s.created_by
order by m.joined_at desc;

-- ─── 4. Every save, to match against bank screenshots ────────────────────────
select
  u.email,
  p.display_name,
  p.src                                as source,
  sv.created_at                        as logged_at,
  sv.amount_cents / 100.0              as amount,
  sv.source                            as how,      -- manual or spin
  coalesce(sq.name, g.name)            as saved_to
from public.saves sv
join public.profiles p on p.id = sv.user_id
join auth.users u on u.id = sv.user_id
left join public.squads sq on sq.id = sv.squad_id
left join public.goals g on g.id = sv.goal_id
order by u.email, sv.created_at;
