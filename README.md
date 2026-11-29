# FoodBridge

**FoodBridge gets surplus food to people who need it.** Restaurants, caterers and households post leftover food, NGOs post what they need, and volunteer riders deliver it. Everyone sees each step happen live.

It has a **Flutter app** (Android and web) and a **website**, both connected to the same **Supabase** database. Donors, NGOs and riders can work from either one: anything done on the phone appears on the website within seconds, and the other way round.

![Donor creating a donation](docs/screenshots/03_donor_creation_wizard.png)

---

## How it works

```
 Donor posts food ──► Donor matches it to an NGO request ──► Rider job is created
                                                                    │
 NGO sees the incoming donation ◄── Donation marked delivered ◄── Rider: accept → pickup → transit → drop-off → delivered
```

| Role | What they can do |
| :--- | :--- |
| **Donor** | Post surplus food in a short step-by-step form, match it to an open NGO request, track it live until it's delivered. |
| **NGO** | Post food requests (category, people to feed, deadline, urgency), edit them while open, mark them fulfilled, see donations coming to them. |
| **Rider** | See available delivery jobs, accept one, move it through each step, and track completed deliveries. |

Matching happens inside the database in one step. It checks that the donor owns the donation, locks the NGO request so two donors can't take it, and creates the rider job.

---

## Tech stack

| Part | Technology |
| :--- | :--- |
| App | Flutter 3 (Dart), Riverpod for state, go_router for navigation, flutter_map (OpenStreetMap) for maps |
| Website | Plain HTML, CSS and JavaScript with the Supabase JS client |
| Backend | Supabase: Postgres, email/password login, Realtime for live updates |
| Security | Row-level security rules per role and owner, column-level permissions, checks that run inside the database |

---

## Security

- **Real login:** email and password through Supabase. Each user's role (donor, NGO, rider) is stored privately and can't be changed after signup.
- **NGOs and riders need approval:** new NGO and rider accounts can look around, but can't post requests, accept deliveries or receive donations until an admin verifies them. Donors don't need approval.
- **Every table is protected:** users can only create their own donations or requests. Donors can't change a donation's status, because the database does that itself.
- **Each role only sees what it needs:** donors see their own donations and open requests from verified NGOs; NGOs see their own requests, donations matched to them and (once verified) available surplus; riders see available jobs and their own deliveries. The same rules apply to live updates.
- **Riders must follow the steps in order:** accepted → at pickup → in transit → at drop-off → delivered. Only the rider who accepted a job can move it, and *delivered* is final.
- **NGOs** can only edit their own open requests, and can't change their organization name once posted.
- **Website** escapes all text from the database before showing it.
- **Supabase key:** the key in the code is a *publishable* key, which is meant to be public. The service-role key is never used in the app or website.

See [`AUDIT_REPORT.md`](AUDIT_REPORT.md) for the full security review and known open issues.

---

## Project structure

```
lib/
├── main.dart                  App start, desktop "phone frame" layout
├── core/
│   ├── config/                Supabase settings (passed in at build time)
│   ├── data/                  FoodBridgeRepository: all database calls
│   ├── providers/             Data models and Riverpod state
│   ├── routing/               Routes, login guard, role guard
│   └── theme/ · widgets/      Colors, theme, shared widgets
└── features/
    ├── auth/                  Splash, onboarding, role choice, sign up, login
    ├── donor/                 Home, create donation, matching, tracking
    ├── ngo/                   Home, create and edit requests, incoming donations
    ├── admin/                 Account approvals screen (admins only)
    ├── rider/                 Jobs list, active delivery with map
    └── shared/                Impact screen, notifications
supabase/
├── migrations/                Database tables, security rules and functions (apply in order)
└── tests/database/            Database security tests (pgTAP)
website/                       Website (index.html, css/, js/) and a small local server
test/                          Flutter tests
```

---

## Getting started

### What you need
- [Flutter SDK](https://docs.flutter.dev/get-started/install) 3.x
- A [Supabase](https://supabase.com) project, or Docker + the Supabase CLI to run one locally
- Chrome, Edge or Brave to run the web version

### 1. Set up the database
Apply everything in `supabase/migrations/`, in order:

```powershell
supabase link --project-ref <your-project-ref>
supabase db push
```

### Approve NGO and rider accounts
New NGO and rider accounts start out unverified. Approve them from the **Account approvals** screen.

1. **Make yourself an admin (one time).** Sign up normally (any role), then run this in the Supabase SQL editor:
   ```sql
   insert into public.foodbridge_admins (user_id)
   select id from auth.users where email = 'you@example.com';
   ```
2. Sign in again. A **shield icon** appears in the app's top bar and opens **Account approvals**, with Pending and Approved tabs. On the website, the same list appears at the top of **My FoodBridge Workspace**.
3. Tap **Approve**, or **Revoke** to take access away again. The user taps **Check again**, or signs in again.

Without an admin, you can still tick **verified** in the Supabase dashboard (**Table editor → profiles**).

### 2. Run the app

**Demo mode (no database needed):** uses sample data, and you sign in with any 10-digit number and code `1234`.

```powershell
.\run_web.ps1          # opens at http://127.0.0.1:8080
```

**Connected to Supabase:** pass your project URL and publishable key at build time.

```powershell
flutter run -d chrome `
  --dart-define=SUPABASE_URL=https://<project-id>.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key>
```

`run_web_supabase.example.ps1` is a template for this. Copy it to `run_web_supabase.ps1` (that file is git-ignored) and fill in your values.

### 3. Run the website
Put your Supabase URL and publishable key in `website/js/supabase-config.js`, then:

```powershell
.\run_website.ps1      # website at http://127.0.0.1:8081, app at http://127.0.0.1:8080
```

Use these addresses rather than opening `index.html` directly, because login doesn't work from a file.

### 4. Build an Android APK

**One time: create your upload key.** Release builds must be signed with your own key, not the debug key.

```powershell
.\create_upload_key.ps1
```

It asks for a password and creates `android/upload-keystore.jks` and `android/key.properties`. Both are git-ignored. **Back up both files and the password.** If you lose them, you can't publish updates under the same key.

**Then build:**

```powershell
.\build_apk.ps1           # signed APK, copied to your Desktop and website/downloads/
.\build_apk.ps1 -Bundle   # also a .aab for uploading to Google Play
```

The app's package name is `org.foodbridge.app`. Without an upload key, `build_apk.ps1` still works but warns and signs with the debug key, which Google Play won't accept.

---

## Tests

```powershell
flutter analyze
flutter test                       # app tests

supabase start                     # needs Docker
supabase db reset                  # applies all migrations to the local database
supabase test db                   # database security tests
```

- **App tests:** ID generation, data models, login state, the rider delivery screens, NGO request editing and closing (including switching back when a save fails), and NGO incoming donations.
- **Database tests:** check that each role can only do what it should, that riders follow the delivery steps in order, the NGO request rules, the donation posting rules, and that matching still works.

---

## Trying it end to end

1. Start the website and the connected app (steps 2 and 3).
2. Create three accounts (**Get Started → choose role → Create Account**): one donor, one NGO, one rider. Supabase may send a confirmation email the first time. Approve the NGO and rider accounts (see above).
3. **NGO:** post a request.
4. **Donor:** post a donation, then match it to that request.
5. **Rider:** accept the new job and go through each step to *delivered*.
6. Watch the donor's tracking screen and the website's activity feed update as you go.

You can do any of these steps on the website instead: sign in there and use the **My FoodBridge Workspace** panel, which shows the actions for your role.

---

## Known limitations

- Admins are added by hand in the Supabase SQL editor. There's no screen for managing admins yet.
- Distances, map positions and arrival times are placeholders, not real GPS.
- Push notifications and rider payouts aren't connected yet. Those screens say so.
- `supabase/schema.sql` is an older one-file copy of the database setup. `supabase/migrations/` is the up-to-date version.

---

## Screenshots

| Donor | NGO | Rider |
| :---: | :---: | :---: |
| ![Donation wizard](docs/screenshots/03_donor_creation_wizard.png) | ![NGO surplus radar](docs/screenshots/04_ngo_live_surplus_radar.png) | ![Rider route](docs/screenshots/02_rider_navigation_route.png) |
