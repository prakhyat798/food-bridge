# FoodBridge — Security & Code Quality Audit

**Date:** 2026-11-26
**Replaces:** the 2026-11-08 version of this file and `AUDIT_REPORT_DETAILED.md` (both still in git history).
**Scope:** Flutter app (`lib/`), Supabase migrations and security rules (`supabase/`), the website (`website/`), tests, build scripts and repository hygiene.
**Method:** Code and migration review only. `flutter analyze`, `flutter test` and `supabase test db` were **not run** for this audit. Run them before relying on this report.

---

## 1. Summary

FoodBridge connects **Donors** (post surplus food), **NGOs** (post food requests) and **Riders** (deliver it). A Flutter app (Android and web) and a separate website share one Supabase database.

Most of the critical problems in the 2026-11-08 audit have been fixed. Login is now real, every table has security rules tied to the user and their role, and matching runs as one locked database function. The remaining issues are outdated libraries and test coverage. NGO and rider accounts now need admin approval before they can act.

| Severity | Open | Fixed since 2026-11-08 |
| :--- | :---: | :---: |
| Critical | 0 | 2 |
| High | 0 | 5 |
| Medium | 2 | 6 |
| Low | 1 | 5 |

---

## 2. Status of the 2026-11-08 findings

| Old finding | Status | Evidence |
| :--- | :--- | :--- |
| Fake OTP login; any code works | **Fixed** | Live builds use Supabase email + password. The `1234` code exists only in builds made with `FOODBRIDGE_DEMO`, which are labelled DEMO MODE. |
| Tables open to everyone (`using (true)` for insert/update) | **Fixed** | `20261119000000_production_hardening.sql` adds owner and role checks. `20261120000000_remove_legacy_policies.sql` drops older rules that would have weakened them. |
| No route guards | **Fixed** | `app_router.dart` sends logged-out users to `/login` and keeps each role on its own pages. |
| Role chosen and stored on the client | **Fixed** | The role lives in `profiles`, is private, and can't be changed after signup. NGO and rider roles now also need admin approval (see the H-1 row below). |
| Predictable client-generated IDs | **Fixed** | `generateUniqueId` makes random UUIDs (covered by tests). Rider job IDs are created inside the database. |
| Supabase key in an untracked script | **Fixed / accepted** | `run_web_supabase.ps1` is git-ignored. The key is a *publishable* key, which is meant to be public now that the security rules are in place. |
| Matching not atomic; two donors could take one request | **Fixed** | `match_donation_request_and_create_job` locks the request row (`for update`), checks the donor owns the donation, and creates the rider job in one step. |
| Riders could set any job status | **Fixed 2026-11-26** | `20261126010000_enforce_job_flow_and_ngo_updates.sql`: forward-only steps, assigned rider only. |
| Donors could set `rider_id` when posting (found 2026-11-26) | **Fixed 2026-11-26** | `20261126020000_block_rider_id_on_donation_insert.sql`: the insert rule now requires `rider_id is null`. |
| Donations linked to NGOs by name; same-named NGOs saw each other's donations (found 2026-11-26) | **Fixed 2026-11-26** | `20261126030000_link_donations_to_request_id.sql` adds `donations.matched_request_id`, set only by the matching function. The NGO incoming list now uses it. |
| H-1: anyone could sign up as an NGO or rider (found 2026-11-26) | **Fixed 2026-11-26** | `20261126040000_verify_ngos_and_riders.sql` adds `profiles.verified` (clients can't set it). Unverified NGOs can't post or change requests, unverified riders can't accept or move jobs, and donors can only match to verified NGOs. The app and website show an "Awaiting verification" notice. Admins (listed in `foodbridge_admins`, which clients can't read) approve or revoke accounts from the **Account approvals** screen (`20261126050000_admin_approvals.sql`). |
| M-2: release build signed with the debug key, package `com.example.foodbridge` (found 2026-11-26) | **Fixed 2026-11-26** | Package is now `org.foodbridge.app`. Release builds use the upload key from git-ignored `android/key.properties` (created by `create_upload_key.ps1`); `build_apk.ps1 -Bundle` also builds a Play-ready `.aab`. Without a key, builds warn and fall back to the debug key. |
| L-4: unrelated and duplicate material in the project folder (found 2026-11-26) | **Fixed 2026-11-26** | `food-bridge-clone/`, `msi-center-analysis/`, `build_proofs/` and old logs moved to git-ignored `_archive/`; empty `test/research project/` removed. |
| L-3: `README.md` was the default Flutter template (found 2026-11-26) | **Fixed 2026-11-26** | Full project README: roles, setup, approvals, signing, tests and a walkthrough. |
| M-1: every signed-in user could read all donations, requests and rider jobs | **Fixed 2026-11-26** | `20261126060000_limit_read_access.sql` replaces the `using (true)` read rules with per-role rules (own data, open requests from verified NGOs, available surplus for verified NGOs, available + own jobs for riders). Realtime follows the same rules. |
| NGOs couldn't update their own requests | **Fixed 2026-11-26** | Same migration: column-level update permission plus edit/close rules. The app now has Edit and Mark fulfilled buttons. |
| App code calling writes the database blocks | **Fixed 2026-11-26** | Removed `updateDonationStatus`, `insertRiderJob`, `setMatched` and `addJob`. |
| 5-second polling on top of Realtime | **Fixed 2026-11-26** | Polling is now a 30-second fallback. Realtime is switched on by `20261126000000_enable_realtime_sync.sql`. |
| Only one smoke test | **Improved** | 12 existing tests, plus 8 + 4 + 3 + 2 + 3 new Flutter tests and 65 database checks (not yet run, see M-4). |

> **Deployment note:** the fixes dated 2026-11-26 only take effect after the seven new migrations are applied to the Supabase project (`supabase db push`).

---

## 3. Open findings

### High

None open. H-1 (anyone could sign up as an NGO or rider) was fixed on 2026-11-26; see section 2.

### Medium

#### M-3 — Outdated libraries
- **Details:** 31 packages are behind, including go_router 12 → 18, Riverpod 2 → 3, flutter_map 6 → 8 and intl 0.18 → 0.20 (from `flutter-web-output.log`).
- **Fix:** upgrade one package at a time, running the tests after each. Riverpod 3 and go_router changed some APIs.

#### M-4 — New tests and migrations have not been run
- **Details:** the 2026-11-26 migrations and the 85 new tests were written without access to Flutter or a Supabase instance.
- **Fix:** run `flutter analyze`, `flutter test`, then `supabase start` → `supabase db reset` → `supabase test db`, and fix anything that fails before the next demo.

### Low

| ID | Finding | Fix |
| :--- | :--- | :--- |
| L-5 | Several widgets use the deprecated `Color.withOpacity`. | Switch to `withValues(alpha: …)` when upgrading Flutter packages. |

---

## 4. What is done well

- **Security rules in depth.** Row-level rules, column-level grants and checks inside triggers work together. Trusted database functions (`security definer`, fixed `search_path`) own the donation lifecycle, and clients cannot write donation status directly.
- **Locked matching.** One transaction, row lock, ownership check, and the request is marked matched so it can't be taken twice.
- **Private, unchangeable roles.** Users can read only their own profile and can't update it.
- **Website escapes user text.** `escapeHtml` is applied to every database value placed into the activity feed.
- **Secrets hygiene.** `.local` files, launch scripts with keys, `.env`, keys and APKs are git-ignored. No passwords are committed.
- **Clean app structure.** Code is organized by feature and role, with one repository class for all database access and Riverpod for state. Updates show instantly and roll back if the database refuses them.
- **Demo mode is honest.** It is a separate build flag, clearly labelled, and uses sample data only.

---

## 5. Recommended order of work

1. Apply the seven 2026-11-26 migrations, add yourself as an admin, approve your NGO and rider test accounts, and run all tests (M-4).
2. Run `create_upload_key.ps1` once and back up the key (see README).
3. Upgrade libraries one at a time (M-3, L-5).
