# AGENTS.md

## Session handoff

Read [`docs/state/ai-followup.md`](docs/state/ai-followup.md) at the start of
a session and update it (newest first) at the end of meaningful work.
[`docs/plan.md`](docs/plan.md) is what we build against.

## Project

A one-person app: every Google calendar the owner has in one week, and
**personal booking links**. The owner already knows what a call is about and
how long it is; the guest only picks a time that suits them and confirms.
This repo is public and stands on its own: no secrets, server details,
personal data, or names of other projects or the server it runs on (those
live in `.env` and the git-ignored `docs/private/`). Owner UI in English; the guest's
pages in English, Portuguese or Spanish (from the browser, or ?lang=).

## Tech choices

- Ruby 4.0.5 (devcontainer only), Rails 8.1.3, PostgreSQL 18.4, Hotwire via
  importmap, Propshaft, no Node. Solid Queue in the primary database, inside
  Puma. Secrets from `.env` (dotenv), never Rails credentials.
- Google: OmniAuth for sign-in *and* connecting each account; the Calendar
  API through a small Faraday client (`GoogleCalendar::Client`), stubbed with
  WebMock in specs. Nothing in tests or dev talks to Google unless an account
  has tokens.
- **Inline styles, one exception:** the week grid sets geometry as CSS custom
  properties in `style=` (`--top`, `--len`, `--col`, `--cal`). Only geometry
  and calendar colours, never other styling; everything else is in
  `app/assets/stylesheets/*.css` with tokens in `1_tokens.css`.
- **Never set `RAILS_ENV` in `compose.yml`**: the suite would run against
  the dev database.
- Restart the dev server after a migration or a new `app/` folder.

## Ports

Web 3400 → 3000, Postgres 55435 → 5432.

## Commands

```bash
docker compose -p calendar up -d --build
docker compose -p calendar exec web bash -lc 'bin/rails db:prepare db:seed'
docker compose -p calendar exec web bash -lc 'bin/rails server -b 0.0.0.0 -p 3000'
docker compose -p calendar exec web bash -lc 'bundle exec rspec'
docker compose -p calendar exec web bash -lc 'bundle exec rubocop'   # -a fixes safe ones
```

## Code style

Comments say why; the logic that *is* the product
(`Availability`, `Booker`, `CalendarSync`) is plain Ruby with exhaustive
specs; RuboCop omakase, no offenses committed; verify UI in a real browser.

## Production

- Provision / reconcile (idempotent), from `deploy/ansible/` on the host:
  `ansible-playbook site.yml </dev/null` (`--tags env` rewrites only the
  server's `.env`). Real values in the git-ignored `inventory.ini` and
  `group_vars/all.yml`.
- Deploy from the container:
  `docker compose -p calendar exec -T web bash -lc 'bundle exec cap production deploy'`
  (`DEPLOY_HOST` comes from the local `.env`). Roll back with
  `cap production deploy:rollback`; logs with `cap production logs:tail`.

## Features list

The README's **Features** section is the public list of what the app does,
with **Planned** under it. When a feature ships, move it up (or add it) in
the same commit; never list what isn't built as if it were.

## Sub-review — after each milestone

The skill `pr-review` (`.claude/skills/pr-review`). **At the end of each
milestone, run it in a fresh subagent** — standing practice, not on request.

- **A fresh agent, not a fork.** A fork inherits the assumptions that produced
  the code.
- **The review reports; it doesn't fix.** Findings get reassessed, and only
  the ones that survive get applied.
- **Say what it found** in the handoff, including what was rejected and why.

## Approvals (ask every time)

- Never `git commit` / `git push` without explicit approval for that action.
- Never provision or deploy without explicit approval. The instance's server
  notes are in `docs/private/ops.md` (git-ignored); read them first, and
  never copy them into tracked files.
