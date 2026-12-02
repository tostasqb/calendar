---
name: pr-review
description: Review one batch of calendar work (the uncommitted diff, a branch, or the last N commits / a milestone) before it ships. Produces a compact highlights report with a verdict, through this app's lenses a generic review misses — what guest pages can leak, writes to Google that email real people, sync transactions and duplicates, notification noise, time zones, availability, public-repo hygiene and the promise check on copy. Read-only — never commits, pushes or deploys.
user-invocable: true
---

# Reviewing a batch of calendar work

The output is a **compact highlights report**, not a line-by-line crawl. Run
it in a **fresh subagent, not a fork**: a fork inherits the assumptions that
wrote the code (AGENTS.md § Sub-review).

## What to review

| The ask | Diff |
|---|---|
| "review my changes", uncommitted | `git diff` + `git diff --cached` |
| a branch | `git diff main...<branch>` |
| "review the last N commits" / a milestone | `git diff <base>..HEAD` |

On a large batch, ask which slice is meant.

## Step 1 — Context

```bash
git log --oneline <base>..<head>
git diff --stat <base>...<head>
```

Read [`docs/plan.md`](../../../docs/plan.md) and the README's Features list
for what the batch claims to implement. Commit subjects say what the author
believed they did, and that belief is what you're checking.

Run the suite and RuboCop in the container (an offense is a finding):

```bash
docker compose -p calendar exec -T web bash -lc 'bundle exec rspec'
docker compose -p calendar exec -T web bash -lc 'bundle exec rubocop'
```

## Step 2 — Classify

Type (refactor / behaviour / feature / fix / mixed), blast radius (a
migration? `Availability` / `Booker` / `CalendarSync`? a new write to
Google? guest-visible copy? new routes?), stated intent.

## Step 3 — Read with intent, in this order

1. **The guest surface.** `/b/<token>` needs no sign-in: the token is the
   credential. Nothing about the owner's calendar may reach a guest beyond
   free/busy-derived slots and the link's own fields: no event titles,
   other links, emails or calendar names. New unauthenticated routes need a
   reason and a rate limit. Owner pages go through `Current.user`
   (`Current.user.booking_links.find_by!`, never `BookingLink.find`).
2. **Writes to Google are real.** `insert_event` / `patch_event` /
   `delete_event` run with `sendUpdates=all`: Google emails the attendees.
   Any new write path is a 🟡 at least: who triggers it, can it repeat
   (retries, double submits), does the local mirror follow, does it survive
   a demo account with no tokens?
3. **Sync.** Incremental vs full (a full sync must stay silent and may
   delete and recreate rows, so row ids aren't stable — link by Google id).
   Everything in `CalendarSync#sync_events` runs in one transaction: an
   exception rescued inside it (a unique violation, say) still aborts the
   transaction — use `insert … on conflict`, savepoints, or check first.
   The same event arrives once per account that can see it (shared
   calendars, invitations), and repeating events arrive per instance.
4. **Alerts and noise.** Would this change flood his phone (a first sync, a
   series, a busy shared calendar)? Is there a stable dedupe `key`, the right
   per-kind switch (`Alert::KINDS`), the per-calendar `notify`, and nothing
   for events already over? Reminders: due within `ReminderJob::GRACE`,
   never twice.
5. **Time.** The owner's zone (`user.zone`), the guest's zone, the second
   clock. A time of day becomes a timestamp only via `zone.local(y, m, d, h,
   min)`, never `beginning_of_day + n.hours` (DST drifts an hour).
   `Date.current`, not `Date.today`. All-day events end exclusively.
6. **Availability and booking.** Busy = blocking events (not transparent, not
   declined, calendar `blocks`, all-day only if `all_day_blocks`) + booked
   links, with the buffer, notice and daily cap. `Booker` locks the user row
   and re-checks Google freeBusy before writing. Edges: `<` vs `<=`, and SQL
   `NULL` (`where.not(x: v)` drops NULL rows; `IS DISTINCT FROM`).
7. **Silent behaviour changes**: a tweaked constant, a moved guard, a changed
   default on a migration.
8. **Hotwire.** Forms answer `303` on success and `422` on failure. Settings
   switches autosubmit and morph in place (`turbo-refresh-method` morph,
   scroll preserve): a redirect elsewhere or a flash at the top breaks that.
9. **Styles.** Colours from `1_tokens.css`. `style=` only for the week
   grid's geometry and calendar colours (`--top`, `--len`, `--col`, `--cal`)
   or one-off `--gap`. Every owner page works at 390px with no sideways
   scroll (`tmp/shots/phone.rb` in the container checks it).
10. **Public-repo hygiene.** No secrets, server addresses, personal data or
    names of other projects in tracked files, comments included. Those live
    in `.env`, `deploy/ansible/{inventory.ini,group_vars/all.yml}` and
    `docs/private/` (all git-ignored). A 🔴 if found.
11. **Tests reach the code the way production does.** Request specs for
    flows, unit specs for the domain objects, Google stubbed with WebMock.
    A green suite that only covers a helper proves nothing about the screen.
12. **Comment fidelity.** A comment still stating the old behaviour is a
    defect, not a nit.

### 3a — The promise check

Every user-visible string is a claim. A 🔴 is a promise the code can't keep:

1. Copy that promises automation we don't do ("we'll email you" when
   nothing sends mail).
2. A control whose handler refuses or doesn't exist yet: hide it or say
   "coming later".
3. A feature that only works behind an env var (VAPID keys, say), shown as
   if always on.
4. A value interpolated from something that can be nil.
5. Guest copy in one locale but not the other two (`en`, `pt`, `es`).
6. The README's Features list claiming what isn't built, or missing what is.

## Step 4 — Ground every question before it becomes a finding

Chase "what if X?" to `file:line` before reporting it. Drop what the code
disproves. Escalate to ❓ only what the repo can't answer (production data,
Google's behaviour).

## Step 5 — Report

```markdown
## <batch> — <what it does>
+<add>/-<del> · <files> files · <N> commits

**Type:** … **Risk:** <low|medium|high> — <why>

### Highlights
- ✅ non-obviously good choice (don't pad)
- 🔴 bug / leak / broken promise — file:line
- 🟡 risk — where
- 🔵 nit (at most two)
- ❓ question that blocks the verdict

### Verdict
<ship | ship with nits | hold | needs discussion> — <one line>
```

## Boundaries

Read-only: no commits, pushes or deploys, no writes to Google or the server.
Don't fix while reviewing; the report comes first. A "ship" verdict is an
opinion, not permission.
