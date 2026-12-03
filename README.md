# SaveSquad

**Save solo. Win together.**

SaveSquad is a savings app for students and early-career earners (18–30) that combines **gamified savings** with **community capital**. Your personal streaks and daily challenges power a shared goal you're saving toward with friends, like a group trip. Squads compete on **consistency, not cash**, so everyone can win no matter how much they earn.

> This repo is a **proof of concept**. Saves are **self-reported**: you move the money in your own bank, then log it here ("I saved $12"). The app never connects to a bank or holds money.

The original pitch is in [`PS317-MakerDay2.pptx.pdf`](./PS317-MakerDay2.pptx.pdf) (Team 317, Maker Day 2).

---

## The problem

From 20 interviews (undergrads, grad/MBA students, part-time and full-time workers, Sept 2026):

- **7 of 20** save whatever is left over, or have no set goal.
- **7 of 20** asked for visual progress or radical simplicity.
- **9 of 20** named income or cost of living as their #1 blocker.
- Every option they use today is **solo**. Friend groups planning a trip have no tool for saving together.

Two tensions shape the design:
- **Knowing vs. doing:** everyone knows they should save.
- **Help vs. control:** "make it automatic, but let me decide." Nothing moves without a tap.

## How it works: one loop

1. **Pick a goal.** It becomes your level.
2. **Play a challenge.** Spin to see what you save today.
3. **Get the win.** Streak, XP and badges.
4. **Rally the squad.** Your win moves the shared bar.

## Roadmap

We build from must-haves to nice-to-haves until everything in the deck exists.

### Phase 0: Setup
- [x] Next.js + Tailwind scaffold, brand theme
- [x] Supabase client wiring
- [x] Database schema for Phase 1 (`supabase/migrations/0001_squads.sql`)
- [x] Supabase project created and connected

### Phase 1: Must-haves (the wedge: friend groups planning a trip)
- [x] Sign in with an email magic link
- [x] Create a squad goal (name, target, deadline) and invite friends by link
- [x] Join a squad from an invite link
- [x] Squad screen: one shared progress bar, "Who's in", activity feed
- [x] Chip in any amount, with the bar updating live for everyone
- [x] Weekly streaks per member
- [x] First deploy to Vercel

### Phase 2: The core loop
- [x] Pick-a-goal onboarding (Trip / Emergency fund / Down payment / Something else)
- [x] Home dashboard (goal card, streak row, today's challenge, squad preview)
- [x] **Spin the Save** daily challenge
- [x] "Streak saved!" celebration and share to squad
- [x] XP and levels
- [x] Cheer and Nudge; hide my amount

### Phase 3: Rewards and trust
- [x] Badges (Quarter Streaker, First $100, Squad Starter, …)
- [x] Profile: total saved, best streak, level path, monthly chart, badges
- [x] Streak freezes for tight weeks
- [x] Log withdrawals (no vote: the money is in your own bank); squad-rules toggles
- [x] Contribution modes: chip in anytime / equal split / weekly

### Phase 4: Competition
- [x] Weekly squad leagues ranked by on-time %
- [x] 1-on-1 friend duels
- [x] Multiple solo goals alongside squads

## Key rules

- **Streak:** a week is "on time" when your saves that week reach your weekly target. Consecutive on-time weeks make your streak, and a streak freeze covers one missed week.
- **League score:** a squad's on-time %, not dollars saved.
- **Privacy:** any member can hide their amount; the squad still sees the shared bar.

## Tech stack

| Part | Choice |
|---|---|
| App | [Next.js 16](https://nextjs.org) (App Router, TypeScript) |
| Styling | Tailwind CSS v4, mobile-first |
| Data and auth | [Supabase](https://supabase.com) free tier (Postgres, magic-link auth, row-level security, Realtime) |
| Hosting | [Vercel](https://vercel.com) Hobby (free) |

## Run it locally

You need **Node.js 20+** (`node -v` to check).

```bash
npm install
cp .env.example .env.local   # then paste in your Supabase values
npm run dev
```

Open <http://localhost:3000>. The app is designed for phone width, so use your browser's device toolbar or open it on your phone.

### Set up Supabase (one time)

1. Create a free account at [supabase.com](https://supabase.com) ("Continue with GitHub" works).
2. **New project.** Name it `savesquad`, set a database password (save it), and pick the nearest region.
3. Click **Connect** at the top of the dashboard, or go to **Project Settings → API Keys**. Copy the **Project URL** and the **publishable key** into `.env.local`.
4. Open **SQL Editor → New query**, paste the contents of each file in `supabase/migrations/` **in order**, and click **Run**.
5. In **Authentication → URL Configuration**, set **Site URL** to `http://localhost:3000`. After deploying, add your Vercel URL too.

### Test accounts (skip the email limit)

Supabase's free email sender only allows a few sign-in emails per hour. For testing with several people:

1. Go to Supabase → **Authentication → Users → Add user → Create new user**.
2. Use any email (e.g. `maya@test.dev`) and a password, and tick **Auto Confirm User**.
3. On the login page, tap **Sign in with a password (test accounts)**.

The display name defaults to the part of the email before `@`.

### Demo data (past weeks)

Streaks, leagues and badges take weeks to build up. To demo them now, fill in past weeks for one of your squads:

1. Open [`supabase/demo/seed_past_weeks.sql`](./supabase/demo/seed_past_weeks.sql) and set `v_email` to your login email.
2. Paste it into the Supabase **SQL Editor** and click **Run**.

Everyone in your first squad gets ~6 weeks of on-time saves (friends randomly miss about 1 week in 5). Visit the **Me** tab afterward to collect badges. This file isn't a migration: only run it on purpose, and only once.

### Sign-in emails for real users

Supabase's built-in email sender only allows a few sign-in emails **per hour for the whole project**. Before inviting real friend groups, connect your own sender. The quickest option with no domain needed is a Gmail account (~500 emails/day):

1. On the Gmail account you'll send from, turn on **2-Step Verification**, then create an **App password** at <https://myaccount.google.com/apppasswords> (name it "SaveSquad"). Copy the 16-character password.
2. Supabase → **Authentication → Emails → SMTP Settings** → turn on **Enable custom SMTP**:
   - Sender email: your Gmail address · Sender name: `SaveSquad`
   - Host: `smtp.gmail.com` · Port: `465`
   - Username: your Gmail address · Password: the app password
3. Supabase → **Authentication → Rate Limits**: raise **emails per hour** (e.g. to 100).
4. Send yourself a magic link to test. Check spam the first time and mark it "Not spam."

For a public launch, use a transactional email service such as Resend or Postmark with your own domain instead.

### Environment variables

| Name | Where to find it |
|---|---|
| `NEXT_PUBLIC_SUPABASE_URL` | Supabase → Connect → Project URL |
| `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` | Supabase → Connect → publishable key (older projects call it the "anon" key) |

`.env.local` is git-ignored. Never commit keys.

## Data model

| Table | What it holds |
|---|---|
| `profiles` | display name, avatar color, XP, level, weekly target, onboarded flag, freezes, main goal |
| `goals` | personal goal: kind (trip / emergency / down payment / other), name, target, deadline |
| `squads` | shared goal: name, target, deadline, rules, invite code |
| `squad_members` | who's in, hide-amount flag |
| `saves` | self-reported saves to a goal **or** a squad (amount, source: manual / spin) |
| `spins` | one Spin the Save per person per day |
| `squad_posts` | shared streak wins and nudges in a squad's feed |
| `cheers` | 👏 on squad saves |
| `user_badges` | badges each person has earned (the badge list lives in `src/lib/badges.ts`) |
| `streak_freezes` | weeks a person froze; frozen weeks count as on time |
| `withdrawals`, `withdrawal_votes` | money taken out of a squad goal (votes are no longer used) |
| `events` | pilot tracking: invite opened/shared, signed up, created/joined squad, save logged, Premium seen/tapped |
| `duels`, `duel_checkins` | 1-on-1 week-long friend challenges and each day's check-in |
| `premium_interest` | pricing test: who saw the Premium waitlist card, how often, and who tapped |

Database functions do the work that must not be faked from the browser:

| Function | Does |
|---|---|
| `record_save` | the only way to add a save; awards XP (+10, +20 for spins, +100 for completing your week) |
| `spin_today` | picks today's spin amount once, so refreshing can't reroll |
| `user_streaks` | streak counts for you and your squadmates (frozen weeks count) |
| `use_freeze` | spends a freeze on the current week |
| `check_badges` / `refresh_my_badges` | awards newly earned badges |
| `request_withdrawal` / `vote_withdrawal` | logging withdrawals (votes only on older squads) |
| `claim_attribution` / `log_invite_opened` / `log_invite_shared` | pilot tracking: sign-up source, inviter, invite opens and shares |
| `league_standings` | this week's on-time % for every squad in the league |
| `create_duel` / `respond_duel` / `check_in_duel` / `mark_duel_paid` | friend duels |
| `set_primary_goal` | picks your main goal (Home card, daily spins) |
| `join_squad` / `squad_preview` | joining by invite code |
| `premium_seen` / `join_premium_waitlist` | logs Premium card views and waitlist taps |

Row-level security means you can only read squads you belong to. Migrations live in `supabase/migrations/` and are run **in order** in the Supabase SQL Editor. Run a new migration **before** pushing code that needs it.

## Pilot tracking

Run migration `0006_tracking.sql` first. After that, the app logs these events in the `events` table:
- **Opening an invite:** a real page load of `/join/<code>`, even when signed out. Prefetches and link-preview bots don't count.
- **Sharing an invite**
- **Signing up**
- **Creating or joining a squad**
- **Logging a save**
- **Seeing or tapping the Premium card**

**Separate groups with `?src=`.** Add `?src=class` (or `?src=phd`, any lowercase word) to **any** app link, for example `https://<your-app>.vercel.app/?src=class` or an invite link.
- The tag is remembered for 90 days and attached to the person when they sign up.
- Only new accounts get tagged, so a teammate opening a class link isn't relabeled.

**Who invited whom.** Invite links made with **Invite friends** or **Copy link** carry `?ref=<inviter>` plus the inviter's own `src`. Friends of classmates are therefore counted with the class.

**Reports:** open [`supabase/queries/pilot_tracking.sql`](./supabase/queries/pilot_tracking.sql) in the SQL Editor. It has four reports:
1. Funnel by source
2. Did invitees join within 48 hours (per person, plus a summary)
3. Who invited whom
4. Every save with email, amount and date, to match against bank screenshots

Before the pilot, clear test data with `delete from public.events; delete from public.premium_interest;`.

## Pricing test: Premium waitlist

The Challenges tab shows a **"Join the Premium waitlist, $3.99/month"** button. Tapping it shows "You're on the list!" Nothing is charged. It tests whether people would pay (3 of 20 interviewees pushed back on subscriptions).

- A **view** is logged when the card is at least half on screen, not when the page is merely loaded in the background. A **tap** is logged once per person.
- **Results:** run [`supabase/queries/premium_test_results.sql`](./supabase/queries/premium_test_results.sql) in the SQL Editor. It shows people who saw it, people who tapped, the tap rate, and total views.
- To test another price, change `PREMIUM_PRICE_CENTS` in `src/app/challenges/page.tsx`. Each price is counted separately.
- Leave your own test accounts out of the results, or start the count fresh before the pilot with `delete from public.premium_interest;`.

## Project structure

```
src/
  app/              # pages (App Router)
  lib/supabase/     # Supabase clients: browser, server, proxy session refresh
  proxy.ts          # refreshes the auth session on each request
supabase/
  migrations/       # SQL to paste into the Supabase SQL Editor, in order
```

## Deployment

Hosted on the **Vercel Hobby (free)** plan. Every push to `main` deploys automatically.

**First-time setup**

1. Sign up at [vercel.com](https://vercel.com) with **Continue with GitHub** (choose the Hobby plan).
2. **Add New… → Project**, then import the `SaveSquad` repo. If it isn't listed, click **Adjust GitHub App Permissions** and give Vercel access to it.
3. Leave the framework (Next.js) and build settings as detected. Under **Environment Variables**, add the same two values as in `.env.local`:
   - `NEXT_PUBLIC_SUPABASE_URL`
   - `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`
4. Click **Deploy**. When it finishes you'll get a URL like `https://savesquad-xyz.vercel.app`.
5. In Supabase → **Authentication → URL Configuration**:
   - Add `https://<your-app>.vercel.app/**` to **Redirect URLs** (keep the localhost one for development).
   - Set **Site URL** to `https://<your-app>.vercel.app`.

**Changing env vars later:** Vercel → Project → **Settings → Environment Variables**, then **Deployments → ⋯ → Redeploy**. New values only apply to new deployments.

**Free-tier notes:** Vercel Hobby is for non-commercial use. A Supabase free project pauses after a week with no activity; restore it from the Supabase dashboard.

## Team

**Team 317:** Tenzin Sherap, Keer Hu, Jidechukwu Obioha
