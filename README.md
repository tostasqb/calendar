# calendar

Every Google calendar you have, from several accounts, in one week, plus
**personal booking links**. You already know what a call is about and how
long it takes. You make a link, send it, and the other person picks a time
that works for both of you and confirms. Google sends them the invite with a
Meet link.

Made for one person who runs their own calendar. It's a small Rails 8 app
(Hotwire, PostgreSQL, no Node), meant to be self-hosted.

<p>
  <img src="docs/screenshots/week.png" width="74%" alt="The week on a desk: every calendar from several Google accounts in one grid, with the times a booking link would offer drawn as dashed Open blocks, a holiday closing its day, and a second clock for Madrid">
  <img src="docs/screenshots/phone-week.png" width="23%" alt="The same week on a phone: a strip of days with a dot per calendar, and each day as a list with its open time">
</p>

[Other screenshots](docs/screenshots/README.md): an event and search on a desk, the guest's side, the phone, the open page, settings.

## Features

**Your calendars, together**
- Every calendar from several Google accounts in one week. A calendar shared
  between your accounts, or an invitation that sits in two of them, shows once.
- Per calendar: show it, let it close booking slots, let its all-day events
  close the day (holidays), and whether it alerts you.
- A second clock beside yours (say, Madrid next to Lisbon).
- **On a desk, nothing leaves the calendar**: the week or month at full
  width; an event opens in a card beside it, and Edit or "+ New" in a dialog
  over the view.
- **On the phone, four views**: Day and 3 days on an hour grid, Week as one
  list under a strip of days, Month with a dot per calendar. Today's next
  event stands out with Join Meet; swipe left and right between days, weeks
  and months (the header stays; the next one is already loaded). The app
  opens on the view you used last.
- Add, edit and delete events, repeating ones too, as Google Calendar offers
  them (every day, every week on Thursday, every month on the first
  Thursday, every year, every weekday, or custom: every N days, weeks on
  chosen days, months or years; ending never, on a date or after so many
  times). Change one date or all of them. Guests get Google's invite, with a
  Meet link if you want one.
- "Where" suggests places you've used before and, with a Google Maps key,
  Google's places as you type.
- Select boxes of the app's own: grouped, with calendar colours, a filter on
  long lists, and the keyboard as a native one. In the desk's card, tap the
  calendar to put the event in another.
- Click an empty spot to add an event there: on a desk a small card opens
  beside the slot (what, Meet, when, who; "More options" for the rest), on
  the phone a sheet slides up over the view. Events open the same way, and
  Edit turns the sheet into the form. A line warns you only when the time
  overlaps something.
- **People**: your saved Google contacts and everyone you've met in an
  event. Guest fields suggest them as you type (name, company or address).
  Each person has a page with what's coming up, your past meetings and who's
  usually there, and two ways to meet: pick one of your open times, or send
  them a booking link with their details filled in.
- Search people, your events (title, place, notes, guests) and your booking
  links; with nothing typed, the people you meet most. A repeating event
  shows once.
- Your own colour per calendar.
- A profile: your name as guests see it, your time zone and second clock,
  and what a new booking link starts with (length, days open, Meet).
- An event page: when (in both zones), where (opens Maps), the Meet link,
  notes, who's coming and their answers. Answer invitations with
  Yes / Maybe / No, and Google tells the organiser.

**Booking links**
- You set the title, length, an optional note, the guest's name and email
  (optional, filled in for them), a window of days, and Google Meet.
- The guest sees free times in their own time zone, in English, Portuguese
  or Spanish, and can reschedule or cancel with the same notice a booking
  needs (or up to the start, with no notice).
- The guest can invite up to 10 others to the call; Google sends each of
  them the invite, and tells them when it moves or is cancelled.
- Honest availability: your hours, minus everything that blocks, with a
  buffer around calls, minimum notice and a daily limit. Google's freeBusy is
  checked again just before booking, so nobody lands on something you added
  a minute ago.
- Edit a link until someone books it; the address they have stays the same.
- Move the booked call in Google (even to another calendar), or delete it,
  and the link follows.
- Guest pages need no sign-in (the link is the key) and are rate-limited.
- An open page (`/open`, off until you switch it on): your free times for
  the next days, read only, in the visitor's time zone and language. Never
  what you're doing; they pick a moment and write to you.

**Notifications** (an installable web app with Web Push)
- A guest booked, moved, cancelled or declined.
- An invitation came in, or someone answered yours.
- Someone else added, moved or cancelled an event in a calendar you share.
- Something landed on top of a booked call.
- Reminders before events, at the times already set in Google.
- One switch per kind, one per calendar, and a list of everything you've
  been told. A repeating event alerts once, not once per week.

**Planned**
- A usual place for in-person calls, offered on links.
- Near-instant sync with Google push channels (today it's every 5 minutes).
- iCloud and Outlook calendars.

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
   API** and the **People API** (for your contacts).
2. OAuth consent screen: External, with the scopes `calendar.readonly`,
   `calendar.events` and `contacts.readonly`. Set it to **In production**. Unverified is fine for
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
