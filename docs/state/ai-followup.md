# AI follow-up (newest first)

## 2026-12-02 — search, the open page, Month's panel (not deployed yet)

- Deployed 85018d3 (the chosen design). Since then, local only (Hugo: ship
  together): phone header has search instead of ‹ › (a desk keeps the
  arrows; search in its top bar); /search (events by title/place/notes/
  guests, links by title/guest; a series once); Month on a desk opens a
  day's list in the panel (/day/:date/list); /open — read-only free times
  (Availability.free_windows ≥ 30 min, next open_days days) in the
  visitor's zone/language, mailto to write; off by default (Profile).
  GuestZone concern shared with the booking pages. Fixed: the guest footer
  link showed the confirm form's privacy sentence (duplicate i18n key).
- pr-review: hold → fixed: /open groups free times by the visitor's own
  days and splits at their midnight (Tokyo spec); search queries upcoming
  and past separately (a long past can't crowd out what's coming); open
  days capped at 30; pt copy gender-neutral; no capitalize on pt/es dates;
  privacy page mentions the open page's cookies. Open question for Hugo:
  /open is guessable (vs /o/<token>), kept as he asked.
- Hugo's desk feedback: the side panel only ever holds an event (or the
  new/edit form). Month on a desk: titles open the event in the panel, the
  day number / "+N more" go to that week (data-desk-href); a phone still
  taps the cell for the list below. The new-event panel drops the Event /
  Booking link switch and the day list (keeps the free/overlap line). A
  panel response without the frame visits the page (turbo:frame-missing).
- Panel from 900px (rail from 1200px); Turbo hover-prefetch off (it
  loaded events as whole pages); the event page's Back goes back in the
  tab's history when there's an in-app page to return to (counted on
  turbo:load), else to the event's day.
- Hugo dropped the desk rail: the planner is the view + side panel (from
  900px); "Open time" moved into the calendar header; calendars on/off live
  in Settings › Calendars. /open stays the address (his call).

## 2026-12-02 — the chosen directions built

- Canvas "Directions" page decided by Hugo: phone bar Calendar · Links · +
  · Inbox · Me (no Today tab); Calendar = Day · 3 days · Week · Month (Day
  and 3 days phone-only); desktop = A, the planner (rail · Week/Month ·
  side panel), forms open in the panel.
- /calendar remembers the last view per device (cookie cal_view; a phone's
  first visit with ?first=day). /today redirects there. Day/3 days on the
  hour grid with today's next event (is-next, Join Meet) and past faded;
  Week = desk grid + phone list (week_strip scrolls/marks days); Month in
  the planner. Panel: planner_controller (links with data-panel, free-time
  clicks), events show/new/edit are turbo-frame "panel"; saving from it
  answers a turbo-stream "visit" (custom StreamAction in application.js)
  back to the week with ?e=.
- pr-review: hold → fixed: event pages are wrapped in turbo-frame#panel
  only for frame requests (panel_frame helper; flashes shown inside), so a
  phone gets plain pages (back/Edit work, errors show); saving from the
  panel returns to the view it was opened on (calendar_return, ?e=) rather
  than forcing Week; the rail's small month turns with ?m= and its days open
  in the view on screen; Day/3 days fit any width (a desk shows their tab
  only when current); all-day chips open in the panel; a rail switch's morph
  keeps an open panel (turbo:before-morph-element); Today leftovers removed.
- Deployed before this: 33b403e (round two + Sentry).

## 2026-12-02 — round two of the plan

- Sentry (production only, SENTRY_DSN_KEY; no PII). Production needs
  `ansible-playbook site.yml --tags env` to get the key.
- Week grid: click empty space → /events/new?date&start (grid_click);
  the form's side panel (/events/context, a turbo-frame) shows that day
  with the new event slotted in and what it overlaps.
- Repeating events: Repeats + Until on new; "This date only / All dates"
  on edit and delete (series = patch/delete the master, keeping its first
  date; then an immediate sync of that calendar brings the dates).
- Booking links editable while open (same address). A booked call moved to
  another of his calendars in Google moves the link (get_event on his other
  writable calendars) instead of cancelling it.
- Links list restyled (date tiles, Copy, Earlier folded); install steps on
  Settings › Notifications; Settings › Profile (name, zones, link
  defaults: length, window, Meet); guest cancelled/expired states (and a
  crash fix: an expired link raised for guests).
- pr-review: hold → fixed: Open blocks accept the click-to-create; an older
  link's edit form no longer blocks a past From; repeat fields only touch
  the rhythm on "All dates" (Until on "As it is" rewrites the series' own
  rule; all-day UNTIL is a date); an existing series can't be set to "Doesn't
  repeat" (delete later dates instead); the save-time resync is quiet and
  tolerates the 5-minute sync racing it; a sync that can't ask another
  calendar leaves a booked call as it is (no cancel, no stall); a new time
  zone re-syncs everything; the panel's clash check counts hidden blocking
  calendars. Unverified against Google: all-day UNTIL format in practice.
- Not doing for now: Google push channels (5 min is fine), Ruby upgrade.

## 2026-12-02 — the design built (step C, first part)

- Phone nav: Today · Calendar · + · Links · Inbox; desktop top bar Today ·
  Calendar · Links, bell, + New, initials → /settings (a settings home).
- /today (installed app starts there), /day/:date, /month/:yyyy-mm, the week
  with a phone strip; one header (calendar/_header) and grid
  (calendar/_grid). User#visible_events loads and dedupes for all of them.
- Swipe (swipe_controller.js, ported): checked with scripted touches in
  headless Chromium (tmp/shots/swipe.rb): Today→tomorrow, days, weeks,
  months, short drag springs back.
- Events: + Event / Booking link switch; EventForm + EventWriter write to
  Google (insert/patch/delete, sendUpdates=all) and mirror at once
  (CalendarSync#absorb); only his own events in writable calendars, not
  booked calls (those move via their link) nor invitations.
- Inbox: New / Earlier, Yes/Maybe/No in place for pending invitations.
- Week grid: events under 30 min get one line (title · time) and never go
  below 20px.
- Day is a list like Today (Hugo dislikes the Google-style day grid; it
  mimics his other app's day): events, open time, all-day/holiday on top,
  "Add to this day". /day/<today> redirects to /today and swipes land
  there. The time grid remains only for the desktop Week; its gutter is
  labelled with city codes (LIS / MAD).
- Invitations show as Google does: outline (not answered), dashed (maybe),
  struck through (declined). Grid gutter says "9h" (68px desk, 56px phone).
- pr-review (fresh agent): hold → fixed: Google/network errors on save show
  the form (EventWriter wraps every call); new events carry a client-chosen
  id so a resubmit after a timeout finds the first (409 → get) instead of a
  second invite; edits send times only when changed (keeps the event's
  zone), keep multi-day all-day spans, keep unlisted/multiple reminders
  ("As set in Google"), keep guests' answers; the organiser's copy is the
  one edited when he invited another of his accounts; Yes/Maybe/No return
  to where he answered; Inbox queries only its invitations; no nested
  <main>; new raw colours moved to tokens (--ink-faint passes AA). Older
  raw hexes in the M1 stylesheets remain.

## 2026-12-02 — goal: replace the other calendar apps

Hugo's goal: use this app alone (phone PWA + notifications), then turn
Google's notifications off. Order agreed: (A) Google→link follow-through,
guest rate limits; (B) PWA + Web Push alerts; (C) Today, event page,
schedule/create/edit events, Day/Month, conflicts, settings. Backups skipped
on purpose (events live in Google).

- A and B done locally (65 specs): CalendarSync follows moved/deleted
  booking events; guest pages rate-limited; Alert + PushDeliveryJob +
  ReminderJob (every minute, Google's reminder minutes); SyncAlerts
  (invitations, others' adds/moves/cancels, replies, guest declines,
  clashes with booked calls; incremental syncs only); /alerts, bell,
  Settings › Notifications, per-calendar "Alerts me"; /e/:google_id event
  page with RSVP. Migration re-syncs every calendar in full once.
- First pr-review (fresh agent) on 2623e72: verdict hold. Fixed: series
  moves/replies alert once per series; "mine"/invited judged by his own
  addresses (Google's `self` is the calendar owner); all-day events don't
  use timed default reminders; device panel survives morphs; bell not
  prefetched; clash check handles NULL google_event_id. Deferred: moving a
  booked call to another calendar in Google probably arrives as "cancelled"
  in the old one and cancels the link (needs a cross-account check after
  the sync). Rejected: a guest reschedule racing a sync reverts the link
  until the next sync (self-heals in ≤ 5 min).
- Design pass (2026-12-02): the canvas's new page "The app" holds the
  phone row (Today, Week, Day, Month, Event, +, Inbox, a mid-swipe board).
  Hugo wants swipe left/right between days/weeks/months, Today ↔ the days
  beside it, exactly as in his other app: only the pane moves, the header
  changes in place, neighbours prefetched, edge/vertical/side-scrollers
  left alone, ‹ › arrows kept (spec in the canvas's blue note).
- Next (C): Today screen, create/edit/delete events + "schedule a call",
  Day/Month, settings pages. Production needs its own VAPID pair in
  group_vars/all.yml, then `--tags env` and a deploy.

## 2026-12-02 — live in production

- deploy/ (Ansible + Capistrano) committed; real values in git-ignored
  files, instance notes in docs/private/ops.md. Two deploys; the box's
  other sites stayed up throughout.
- Next: Hugo connects his accounts in production (fresh DB, separate
  encryption keys from dev). No backups yet (see ops notes).

## 2026-12-02 — real Google accounts, phone pass

- OAuth client exists; the consent screen is External and "In production"
  (unverified: fine for the owner, shows Google's warning). /privacy and
  /terms added for it (CONTACT_EMAIL optional).
- Four real accounts connected locally; demo seed data removed from the dev DB.
- Week shows each event once: shared calendars and invitations arrive once
  per copy with the same Google event id (`WeeksController#once_each`).
- Phone (checked at 390px with headless Chromium, `tmp/shots/phone.rb`):
  bottom tab bar, Sign out under Settings, week agenda first with past days
  folded, settings table stacks per calendar. Switches morph in place
  (`turbo_refreshes_with … scroll: :preserve`), no jump to the top.

## 2026-12-01 — M1 built locally

- Whole first slice works locally with demo seeds (no Google needed):
  week view, booking links, settings, guest flow in EN/PT/ES. 42 specs
  green, RuboCop clean. Verified in Chrome at desktop width (week, settings,
  links) and ~520px (guest pick → confirm → booked, Madrid zone). The week's
  phone layout (`.agenda`, < 720px) was not checked in a browser yet.
- Not done: no Google OAuth client yet (plan § 7); no deploy setup (plan M3;
  instance notes in the git-ignored docs/private/ops.md).
- Repo is public (github.com/tostasqb/calendar): keep secrets, server details
  and personal data out of tracked files.
