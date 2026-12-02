# calendar

Every Google calendar you have, from several accounts, in one week, plus
**personal booking links**. You already know what a call is about and how
long it takes. You make a link, send it, and the other person picks a time
that works for both of you and confirms. Google sends them the invite with a
Meet link.

Made for one person who runs their own calendar. It's a small Rails 8 app
(Hotwire, PostgreSQL, no Node), meant to be self-hosted.

![The week: every calendar from several Google accounts in one grid, with the times a booking link would offer drawn as dashed "Open" blocks, and a second clock for Madrid](docs/screenshots/week.png)

## Screenshots

These come from the design the app is built against (made with Claude
Design), with invented people and events.

**The guest.** They get a link for one call, pick a time in their own time
zone, and confirm.

<p>
  <img src="docs/screenshots/guest-pick-time.png" width="260" alt="Guest: the invite (title, 45 min, Google Meet, a note) and the free times on Thursday, shown in Madrid time">
  <img src="docs/screenshots/guest-confirm.png" width="260" alt="Guest: confirm the call, with name and email filled in from the link">
</p>

**You, on the phone.** Today at a glance, and a new link in a few taps.

<p>
  <img src="docs/screenshots/phone-today.png" width="260" alt="Phone: today and tomorrow, a booked intro call with its Meet link, and the times still open to book">
  <img src="docs/screenshots/phone-new-link.png" width="260" alt="Phone: a new booking link with its title, length, guest, note and Meet">
</p>

**Settings.** Per calendar: does it show, does it close slots, do its
all-day events close the day, and where new bookings are written.

![Settings: two Google accounts, each calendar with its switches](docs/screenshots/settings-calendars.png)

**Later, not built yet:** a public page with kinds of call people can pick
from themselves.

<p>
  <img src="docs/screenshots/later-public-page.png" width="260" alt="Idea: a public page listing an intro call and a workshop">
  <img src="docs/screenshots/later-kinds-of-call.png" width="260" alt="Idea: kinds of call, each with its own link">
</p>

## What it does

- **One week, all calendars.** Connect as many Google accounts as you like.
  For each calendar, choose whether it shows, whether it closes slots, and
  whether its all-day events close the day (holidays). A second clock shows
  another time zone beside yours.
- **Booking links.** Set the title, length, an optional note, the guest's
  name and email (optional, filled in for them), a window of days, and
  Google Meet. The guest sees free times in their own time zone, in English,
  Portuguese or Spanish, and can reschedule or cancel up to 12 hours before.
- **Honest availability.** Your hours, minus everything that blocks, with a
  buffer around calls, minimum notice and a daily limit. Before a booking is
  written, Google's freeBusy is checked again, so a guest never lands on
  something you added a minute ago.

## Run it locally

```bash
docker compose -p calendar up -d --build
docker compose -p calendar exec web bash -lc 'bin/rails db:prepare db:seed'
docker compose -p calendar exec web bash -lc 'bin/rails server -b 0.0.0.0 -p 3000'
# → http://localhost:3400 — "Sign in as the demo owner" works without Google
docker compose -p calendar exec web bash -lc 'bundle exec rspec'
```

## Connect Google

1. In Google Cloud Console, create a project and enable the **Google Calendar
   API**.
2. OAuth consent screen: External, with the scopes `calendar.readonly` and
   `calendar.events`. Set it to **In production**. Unverified is fine for
   your own use; Google warns you once per account. In "Testing", refresh
   tokens expire after 7 days.
3. Credentials → OAuth client ID (Web application), with the redirect URIs
   `http://localhost:3400/auth/google_oauth2/callback` and
   `https://<your domain>/auth/google_oauth2/callback`.
4. Copy `.env.example` to `.env` and fill in `GOOGLE_CLIENT_ID`,
   `GOOGLE_CLIENT_SECRET` and `OWNER_EMAILS` (the Google addresses allowed
   to sign in).

## Production

Any host that runs Rails and PostgreSQL. Set the variables in `.env.example`:
`SECRET_KEY_BASE`, `DATABASE_URL`, `APP_HOST`, and the three
`AR_ENCRYPTION_*` keys (`bin/rails db:encryption:init` prints a set). Google
tokens are encrypted at rest. Background sync runs inside Puma (Solid
Queue), so there's no separate worker.

What's in the repo assumes a Linux box that already has a `deploy` user,
Ruby under rbenv, Docker and Caddy:

1. `deploy/ansible`: copy `inventory.ini.example` and
   `group_vars/all.yml.example` (both git-ignored once copied), fill them in,
   and run `ansible-playbook site.yml`. It adds the app's own Postgres
   container, a systemd unit for Puma, a Caddy site with automatic TLS, and
   the server's `.env`.
2. Put `DEPLOY_HOST=<your server>` in your local `.env`, then run
   `bundle exec cap production deploy` from the dev container.

## How it's built

- **Availability** (`app/services/availability.rb`) is plain Ruby: working
  hours per weekday, minus busy time, with buffers, notice, a daily limit
  and a 30-minute grid. Times are built in the owner's zone, so daylight
  saving changes don't shift slots.
- **Booking is race-safe** (`app/services/booker.rb`): it locks the owner's
  row, re-checks local availability *and* Google's freeBusy, then writes the
  event with the guest invited and a Meet link, and mirrors it locally so
  the slot disappears at once.
- **Sync is incremental** (`app/services/calendar_sync.rb`): Google sync
  tokens every 5 minutes, a full resync when Google expires one, all applied
  in one transaction.
- **Guest pages** are in English, Portuguese or Spanish, in the guest's own
  time zone. OAuth tokens are encrypted at rest.
- Specs cover the parts that are the product (availability, sync, booking,
  the guest flow), with Google stubbed by WebMock.

## More

- [`docs/plan.md`](docs/plan.md): the design decisions, the domain and the
  milestones.
- [`AGENTS.md`](AGENTS.md): working rules for contributors, human or AI.

## License

MIT, see [`LICENSE`](LICENSE). Made by Hugo Bento ([@tostasqb](https://github.com/tostasqb)).
