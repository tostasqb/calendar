# calendar — plan

> Written 2026-12-01. Design: "Calendar Design Hub" canvas
> (https://claude.ai/artifact/QnYEqtubBWULzo1H5yGy1X). When a decision
> changes, change it here.

## 1. Who and what

One person running their own business, with calendars spread over several
Google accounts (a Workspace, a personal Gmail, a shared family calendar).
Two jobs:

1. **See everything in one week**, with their zone and a second clock.
2. **Send a booking link** when they already know what a call is about and
   how long it is (decided 2026-12-01). The guest picks a time inside the
   window and confirms; no event types to choose from. A public page with
   event types (canvas: "Later · public page") is deferred.

## 2. The one rule

"What's in my calendars closes the slot. What I book here shows up in my
calendar." Timed events block; all-day ones only where the calendar says so
(holidays); "Free" events and declined invitations never do.

## 3. Domain

| Model | Notes |
|---|---|
| `User` | The owner (one row). Zone, second zone, working hours `{wday => [[from, to] minutes]}`, buffer, notice, max per day, target calendar |
| `Session` | Signed-in browser, cookie for a year |
| `GoogleAccount` | Encrypted refresh/access tokens; none = demo account |
| `Calendar` | Google calendar + switches: shown, blocks, all_day_blocks; sync token |
| `Event` | Mirror of a Google event instance (singleEvents); `booking_link_id` from our private extended property |
| `BookingLink` | Token, title, duration, notes, optional guest name/email, window (opens_on..closes_on, ≤ 90 days), Meet, target calendar; becomes the booking (status open → booked → cancelled) |

## 4. Logic that is the product

- `Availability` — hours − busy (blocking events + booked links) with a
  buffer, after notice, on a 30-min grid, ≤ max per day. DST-safe.
- `Booker` — re-checks Availability *and* Google freeBusy under a lock, then
  writes the event (guest attendee and up to 10 they invite, Meet,
  `sendUpdates=all` so Google sends the invites). Reschedule/cancel
  patch/delete it. Guests can change until his notice before.
- `CalendarSync` — calendar list, then events per calendar: full from 30
  days ago, then incremental by sync token; 410 → full again. Every 5 min
  (Solid Queue recurring) and right after connecting.

## 5. Routes

| Path | What |
|---|---|
| `/`, `/week/:date` | The week |
| `/links`, `/links/new`, `/links/:token` | Booking links |
| `/settings/calendars`, `/settings/hours` | Switches, target calendar; hours & limits |
| `/sign_in`, `/auth/google_oauth2[/callback]` | Sign in with Google; same flow connects more accounts |
| `/b/:token` (+ `/confirm`, `/change`, `/invite.ics`) | The guest's side |

## 6. Milestones

| # | What | State |
|---|---|---|
| M1 | Skeleton, models, Availability, sync, Booker, week, links, settings, guest flow EN/PT/ES, demo seeds, specs | ✅ local, 2026-12-01 |
| M2 | Google OAuth client + real accounts connected locally | needs the owner (§ 7) |
| M3 | Production deploy (instance notes: `docs/private/ops.md`) | needs approval |
| M4 | Google push channels (events.watch) for near-instant sync; a booking notification to the owner; owner "Today" on the phone | |
| Later | Public page with event types; iCloud/Outlook | |

## 7. Google Cloud setup

1. console.cloud.google.com → new project "calendar".
2. Enable **Google Calendar API** and **People API** (contacts, read only).
3. OAuth consent screen: External; add scopes `calendar.readonly`,
   `calendar.events` and `contacts.readonly`. **Publish to "In production"** (unverified is fine for
   personal use: Google warns once per account). In "Testing", refresh
   tokens die after 7 days and every account would need reconnecting weekly.
4. Credentials → OAuth client ID (Web). Redirect URIs:
   `http://localhost:3400/auth/google_oauth2/callback` and
   `https://<your domain>/auth/google_oauth2/callback`.
5. Put `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` and `OWNER_EMAILS` in `.env`.

## 8. Open questions

- Can guests reschedule/cancel themselves? (built: yes, until his notice before; with no notice, until it starts)
- Spanish holidays: should they close days while he still has Spanish clients?
- Ruby 4.0.5 has a Brakeman-flagged CVE: upgrade to ≥ 4.0.10.
