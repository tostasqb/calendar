# AI follow-up (newest first)

## 2026-12-09 — guests change with his notice; guests invite others

- The guest's window to move or cancel was a fixed 12 hours (BookingLink::CHANGE_CUTOFF, gone). It's now his Notice (BookingLink#change_until = starts_at − min_notice_minutes), read live, so changing Notice changes it for calls already booked. Notice has "No notice" (0): book anything from now on, change until it starts ("You can until it starts."). Terms and README say so.
- The confirm step has "Invite others" (others_controller.js, _other partial): up to BookingLink::MAX_OTHERS (10) rows of name (optional) + email. Stored in booking_links.other_guests (jsonb, migration 20261209100000); empty rows, repeats and the guest's own address are dropped; a bad email re-renders with the rows kept. Booker adds them as attendees, so Google invites them and tells them of moves and cancels; only the booker has the link. Shown on the guest's booked page ("Also invited"), the owner's link page ("They invited") and in the booked alert's body. Decided with Hugo: on every link, no owner-side pre-fill.
- With others invited, the Google event's description keeps only his note: no "Booked through <link>" (the token moves and cancels, and every attendee reads the description) and no guest message (written to him; it stays on the link's page and in the alert). Privacy page says what's kept about invitees; terms and privacy dated 9 Dec.
- Fixed on the way: a missing name showed a missing translation (guest.confirm.missing → guest.missing).
- pr-review (fresh agent): applied the token-in-description leak, the guest message reaching invitees, the privacy page, docs/plan.md's "12 h", the terms date, and the alert body order (message before names, so the 240-char cut takes names first). Not applied: the reschedule rate (each move re-emails up to 11; guest writes are already capped at 10/min per address and links are personal), and Google refusing an address like rui@example (pre-existing for the guest's own email; unconfirmed that Google rejects it).

## 2026-12-06 — README screenshots from the app

- docs/screenshots now come from the app itself (were the design's mock-ups), with invented data: a throwaway database (calendar_screens, via DATABASE_URL in the container) seeded by an untracked script, the dev server pointed at it, Ferrum shots (desk 1440x960 @1x, phone 390x844 @2x). Never the dev database (real accounts). Added desk-event, desk-search, phone-week, open-page; phone-today became phone-day. The "later" two stay mock-ups (kinds of call aren't built).

## 2026-12-04 — today stands out in Week and 3 days

- Today's column is tinted (--today-fill) from its name through all-day to midnight, with a blue bar over its name and its date in --accent. Not in Day (one column, nothing to stand out from).
- Every event that has ended is faded (was: only today's), and an earlier day's all-day ones.
- Search results (top-bar panel and /search) open what's clicked as a page: their frames have target="_top" (a data-turbo-frame on a wrapping div wasn't followed, so a person's page loaded inside the frame and nothing seemed to happen). The panel's sections are spaced like the page's.
- Contacts in production: the first account has synced (35); the other three still say "reconnect" (Settings › Calendars › Sign in again). Contacts without an e-mail are skipped by design (ContactsSync), so a family member with no address never shows.

## 2026-12-04 — edit events others added; "+" on the day in view

- Desk top-bar search now searches as he types (top_search_controller.js): the search page's results load into a panel under the box (frame "search-pop"; search/index picks its frame id from Turbo-Frame). Esc, a click elsewhere, emptying the box or following a result closes it; Enter still opens /search. Before, it only searched on Enter, so typing looked like nothing happened.
- Event#editable? (view and controller): a writable calendar's event that belongs to that calendar (organiser = the calendar) is editable even when someone else made it in Google Calendar (a shared family calendar). Invitations (organiser elsewhere) and booked calls stay as before.
- "+" (phone) and "+ New" (desk) add ?date= for the day in view (new_here_controller.js): the header's data-new-date (Day's day; Week/3 days: today if in range, else the first day; Month: the chosen day), and on the phone's Week list the day the strip marks as at the top, never before new-date. Elsewhere: today. Checked in headless Chromium, phone and desk.

## 2026-12-04 — booked link → its event; the address stays

- A booked link's page: "See it in the calendar" (and the When date) go to /calendar?date=…&e=<event>, which opens his usual view on that day with the event open (desk card, phone sheet: the planner now dispatches sheet:open on a phone). ?e= is dropped from the address once opened, so Back/refresh don't reopen it.
- The link's address stays on its page once booked, cancelled or past (a "Link" row with Copy), since the guest still changes or cancels there.

## 2026-12-04 — security pass (logged-out, read-only) and hardening

- Checked as a signed-out visitor: owner routes all go to sign-in; public are /open, /privacy, /terms, /up, /b/<24-char token> (rate-limited); no dev sign-in in production; Google sign-in only for OWNER_EMAILS or connected accounts, CSRF-protected; .env/.git/keys/logs 404; secure/httponly/lax session cookie; HSTS, nosniff, SAMEORIGIN; noindex everywhere. Brakeman: only the known Ruby 4.0.5 CVE (box-wide upgrade pending) and a weak HEAD/GET note.
- Added: a strict Content-Security-Policy (self scripts with a per-request nonce, Google Fonts, style attributes allowed for the grid's geometry, form-action self + accounts.google.com); csp_meta_tag in all layouts. Walked every screen (desk and phone) in headless Chromium with no violations; an injected inline script is blocked.
- /open has no e-mail any more (its readers already know him); copy in en/pt/es says to let him know.
- /auth/failure shows only OmniAuth's known messages, never text from the URL.
- Not done (needs Caddy, Hugo's call): Caddy and Rails both send HSTS/nosniff/Referrer-Policy (HSTS 1 vs 2 years).

## 2026-12-04 — booking link in the dialog, phone grid fixes (not deployed)

- "+ New" › Booking link left the dialog/sheet for a full page (the kind switch had `turbo_frame: "_top"`). booking_links/new is now in `panel_frame(full: true)`; create from a frame answers a turbo-stream visit to the link's page. Spec in event_frames_spec.
- Phone Day opened at 0h after a swipe: the swipe's neighbour preview (an imported copy of the pane) connected grid_scroll, had no height, and its window-scroll handler reset the remembered position to 0. Previews now get the pane's height (swipe_controller) and never write the remembered position. Checked with CDP touch swipes.
- No 0h label (it sat half under the pinned rows); the grid opens 12px above its hour so that label shows; on the phone's Day the zones (LIS · MAD) show in the all-day label, since the day-names row is hidden there.
- An event's guests: the reply words became a badge on each avatar (tick / cross / ? ; none while unanswered; words kept visually hidden), with a "1 going · 2 haven't answered" line under the heading (PeopleHelper#reply_badge, #replies_summary).
- GOOGLE_MAPS_API_KEY: in .env and group_vars; Places answers 403 PERMISSION_DENIED from the Mac (key restrictions / API / billing on Hugo's side, or an IP restriction to the server).

## 2026-12-04 — holidays closed nothing (fix, deployed)

- Google marks every holiday "Free" (transparency: transparent), and `Event#blocks?` returned false for "Free" before reading the calendar's "All-day closes the day": the Portuguese holiday on Tue 8 Dec showed as Open and on /open. Now an all-day event blocks exactly when its calendar says so; timed "Free" events and declined invitations still don't. Spec uses a transparent holiday.

## 2026-12-04 — Settings › Profile reorganised, switches, scrolling day (deployed, 7fbdaab)

- Three cards (You, Booking links, Free-times page), each with a title, what it's for, and its action at the right (a "Your links" link; an On/Off switch).
- Profile now saves on every change (autosubmit, like Notifications); no Save button. Before, the checkbox needed Save and "Open it" read like a second way to open the page. It only viewed it. Now the switch is the one action; when on, the address shows with Copy and View ↗; when off, a line says the address shows "closed".
- Every on/off checkbox is now a switch (one `:where(input[type=checkbox])` rule in 3_forms.css, knob drawn with a gradient, no markup); Repeats' weekday circles excluded. The header's Open time uses a smaller one.
- The hour grid spans 0h-24h and scrolls (WeekLayout#hours is fixed; `opens_at` = now - 2h on today's week, else 7h; `grid_scroll_controller` scrolls there under the pinned day names and remembers the position across Turbo visits). Phone Day / 3 days now scroll inside the grid too (header stays), via `:has(.week__scroll--narrow)` in 8_planner.css.
- /privacy and /terms: `CONTACT_URL` (env) shows "Talk with <owner's first name>" linking there instead of the e-mail. Set in the git-ignored group_vars; the server needs `--tags env` to get it.
- The phone sheet has no X: drag down, tap outside, Back or Escape close it; a visually hidden Close stays for screen readers. The desk card and dialog keep theirs.
- New CSS: `.settings-card`, `.switch` (over a real checkbox, role=switch), `.address` in 6_links.css. Spec: open_page_spec covers On/Off on the profile.

## 2026-12-03 — sheets, the desk's quick card, People, select boxes (deployed 2026-12-04, 7fbdaab)

- Evening tweaks (Hugo): Settings drops "Booking links" (it's in the nav).
  Repeats as Google Calendar has them (EventForm: DAILY, WEEKLY,
  MONTHLY_NTH, YEARLY, WEEKDAYS, CUSTOM with interval / weekdays / monthly
  by day or nth weekday; Ends never / on / after N → UNTIL or COUNT; "As it
  is" keeps a series' end unless he picks one); repeat_controller rewords on
  a date change. Every <select> gets select_controller (application.js adds
  it): our own button + menu hung on <body> (cards and sheets scroll), groups,
  calendar dots (data-color; a main calendar's button shows its account via
  data-face), filter over 12 options, keyboard. The desk card's calendar is
  an inline select ("Goes in ● … ▾"). "Where" suggests his past locations and
  Google Places (New) autocomplete through /places/suggest (server key
  GOOGLE_MAPS_API_KEY, optional; "Powered by Google" shown with its rows).

- Later the same day, Hugo ("I meant the modal" — desk tests opened events
  in the side panel): the desk has no side panel any more. The planner is
  the view at full width plus one card (planner_controller, frame "quick"):
  an event's details beside the event, a new event beside the clicked slot;
  Edit, "+ New" and "More options" grow it into a centred dialog over a dim
  (a page with [data-sheet-full]). Saves answer "visit … replace" to the
  view without ?e= (?e= still opens an event's card on arrival). Checked in
  his Chrome: event card, Edit dialog, + New dialog, empty-slot card.

- Hugo: new/edit sent him to another screen; wanted a slide-up sheet with
  the context he's in (as Google Calendar does), and contacts: start from a
  person, then set up a call. Designed on the canvas page "Sheets & people";
  his calls there: no "Free in all your calendars" line (only clashes
  show), Meet checkbox right under What, desk = the quick card at the slot
  (not the panel), people inside search (he liked "You meet most"), import
  his saved Google contacts too, and nicer select boxes.
- Built: phone (< 900px) sheet in the layout (sheet_controller: data-panel /
  data-sheet links, empty-time taps, Edit at full height, More, drag, Esc,
  Back). Desk: grid click → quick card (planner#quick; More options GETs
  /events/new with what was typed into the panel). panel_frame wraps in
  whichever frame asked (panel / sheet / quick). Form reordered: What, Meet,
  [open times], Day/Starts, Length, Guests (chips + suggestions:
  guests_controller, /people/suggest), then "More". People service (saved
  contacts + everyone in events he's in, one aggregate query), /people/:email,
  search people first, OpenTimes for "Meet" from a person; "Send a link"
  prefills the link's guest. ContactsSync (People API, contacts.readonly,
  hourly at :07 and on connect); Settings › Calendars shows contact counts
  and "Sign in again" where consent is missing. Selects: no native bevel,
  one chevron, same field border; dates/times match.
- History (the subtle part): while the sheet is open the view's entry carries
  no Turbo state, so a step back over the sheet isn't a Turbo "restore" from
  cache; leaving (save, link out) goes back over the sheet's step first, a
  save then replaces the view's entry. Checked in headless Chromium
  (tmp/shots/sheet.rb, sheet_history.rb). turbo-rails 2.0.23 never treats a
  restore as same-page, which is why this matters.
- pr-review (fresh agent): hold → fixed: the history 🔴 above (confirmed in
  a browser: × used to re-render the page from Turbo's cache); sheet only
  below 900px (a desk outside the planner gets plain pages); typed guest text
  that isn't an address now fails validation instead of vanishing; one
  account's contacts failure no longer stops the others (and the connect /
  hourly race on a contact); a deleted event in the sheet answers in the
  sheet's frame; a person's page lists only events he's in (as `met`
  counts); "Sign in again" only when consent is what's missing; raw colours
  and inline margins moved to tokens/classes. Not taken: the second clock in
  the context line went with the "Free" line, by Hugo's call.
- Before deploy, Hugo: enable the People API in the Google Cloud project and
  add contacts.readonly to the consent screen; after deploy, sign in again
  with each account (Settings › Calendars says which).
- Dev note: the dev database holds his real accounts (User.owner is a stale
  owner@example.com). `db:seed` deletes that user's booking links; seeds now
  also add demo attendees and contacts to the demo accounts.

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
