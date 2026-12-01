# AI follow-up (newest first)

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
