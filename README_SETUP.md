# FoodBridge Project — Setup & Development Guide

This project has been set up and configured for this Windows machine.

---

## 🛠️ What Was Installed & Configured

1. **Git for Windows (MinGit / Portable)**:
   - Location: `C:\tools\git`
   - Added permanently to User `PATH`.
2. **Flutter SDK (Stable 3.47.9 / Dart 3.13.7)**:
   - Location: `C:\src\flutter`
   - Added permanently to User `PATH`.
3. **Web Browser Integration**:
   - `CHROME_EXECUTABLE` configured to use installed Chromium browser (`Brave Browser` at `C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe`).
4. **Project Dependencies & Codebase Cleaned**:
   - Removed conflicting Windows `Hidden` file attributes that were blocking file writes.
   - Cleared stale platform ephemeral caches.
   - Fixed `test/widget_test.dart` to properly mount `FoodBridgeApp` within Riverpod `ProviderScope`.
   - Cleaned unused imports and fixed `analysis_options.yaml`.
   - All tests passing (`flutter test` passes 100%).
   - Connected web production build verified and generated at `build/web`.
   - The Android SDK is installed; `build_apk.ps1` produces a release APK for the shared Supabase project.

---

## 🚀 How to Run the Project

### Live judge showcase (website and app share Supabase)
1. Run `run_website.ps1` and open `http://127.0.0.1:8081/`.
2. Run `run_web_supabase.ps1` and open `http://127.0.0.1:8080/`.
3. For a new account, use **Get Started → role → Create Account** in the app.
   Confirm the email if Supabase sends a link, then sign in on both clients
   with the same email and password. Existing users can choose **Sign In**.
4. Select **Donor** in both clients. Create a small donation in either client;
   it appears in the website activity feed and the app's **Recent Donations**
   within about five seconds. The website's **OPEN LIVE APP** button opens the
   same Flutter web app.
5. A newly built `FoodBridge.apk` also uses this Supabase project. Install that
   APK on an Android phone with Internet access to demonstrate native mobile
   sync. Copy it from the Desktop or use the website's **DOWNLOAD APK** button.

### Offline UI preview (does not sync)
Run `run_web.ps1` from this folder, then open `http://127.0.0.1:8080`
in a browser. Sign in with any 10-digit demo phone number and code `1234`.
Choose Donor, NGO, or Rider on the sign-in screen to show each workflow.
This build is labeled DEMO MODE and uses sample data. Keep the PowerShell
window open while presenting.

The separate `website/` and Flutter app use the same Supabase project. Signed-in
users see the same donations, NGO requests, and rider job statuses. The website
refreshes its shared activity feed every five seconds, and the app refreshes
its shared data every five seconds while those screens are open. Website
pledges are written directly to the shared donations table. Run the website
through `run_website.ps1` over localhost; opening `index.html` as a file will
not support Supabase authentication.

Live sign-in uses email and password; no SMS or Twilio setup is needed.
Use the same email address, password, and account role in the app and website. Supabase's
default email provider may restrict delivery to project team members and
limits its rate, so use a team email for the showcase unless custom SMTP is
configured. New accounts may need to click a confirmation link once; after
that, they can sign in on either client without another email. The Supabase
project must have the migrations in
`supabase/migrations` applied for the shared tables, profile roles, and matching
flow to work. Apply both `20261119000000_production_hardening.sql` and
`20261120010000_match_request_and_status_sync.sql` from `supabase/migrations`.
The latter migration was applied to the connected showcase project on
20 Nov 2026.

### Showcase scope
Donor activity and profile totals, NGO requests and matched donations, and
rider delivery counts use shared records in the connected build. Payout
tracking and push notifications are not connected; those screens say so instead
of showing sample transactions. The Android APK is built for this Supabase
project, but still needs an install and flow check on a physical Android phone.

### 1. Run Flutter Web App (Live Development with Hot Reload)
In PowerShell, run:
```powershell
.\run_web.ps1
```
or:
```powershell
flutter run -d chrome
```

### 2. Run the Showcase Website
Run `run_website.ps1` and open `http://127.0.0.1:8081/`. Opening
`website/index.html` directly as a file does not support live authentication.

### 3. Run the Flutter Web App with Supabase
The fresh FoodBridge Supabase project is configured in:
```powershell
.\run_web_supabase.ps1
```

The public publishable key is safe for client-side use. Never place a Supabase
secret/service-role key in Flutter code or a client build.

For the website and app to share live rows, sign in to the website using the
`SIGN IN & SYNC` button and the same email and role as the app. Then the
**Shared FoodBridge Activity** panel shows donations, NGO requests, and rider
jobs from Supabase.

### 4. Run Tests
```powershell
flutter test
```

### 5. Build for Web
```powershell
.\build_web_supabase.ps1
```
The script uses the website's public Supabase configuration so the release web
build connects to the same database. A plain `flutter build web` creates an
offline preview unless the Supabase `--dart-define` values are supplied.

### 6. Build for Android (APK)
```powershell
.\build_apk.ps1
```
The script copies `FoodBridge.apk` to the Desktop and to
`website/downloads/`, which powers the website's download button. Rebuild
after changing Flutter code so the APK stays current.
