# Staff – mobile app (Android + iOS) and web version (GitHub Pages)

A phone-only app for field employees: punch in/out, schedule, requests, payslips and inbox. It talks to your staff
server over HTTPS; no secret is stored inside the app.

```
Phone app (Flutter)  ──https──▶  staff server  ──▶  main system
```

## Features

* E-mail + 6-digit code sign-in (token kept in Keychain / Android Keystore)
* Punch in/out with GPS fix, server-clock offset, and an offline queue (saved on the phone, sent in order, retried every 30 s)
* Approved-leave handling ("Cancel your leave and go to work?")
* Shift card, next shift, today's sessions
* Schedule and payslips (cached for offline reading)
* Requests: vacation, advance / employee loan, maintenance; edit a pending request, cancel with confirmation
* Inbox (received / sent, unread badge, reply, photo attachment) and notifications
* Fingerprint / Face / phone-PIN lock after 30 s in the background
* Light and dark themes, offline banner, portrait-only, edge-to-edge display, Android back button returns to the first tab

## Requirements

* Flutter SDK 3.24 or newer (Dart ≥ 3.5), Android Studio and/or Xcode (iOS builds need a Mac)
* Python 3 (only for the one-time `tool/bootstrap.sh`)

## First run

```bash
cd staff_flutter
APP_ORG=com.yourcompany ./tool/bootstrap.sh   # creates android/ + ios/, permissions, icons, splash, pub get
flutter analyze && flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000     # Android emulator
flutter run --dart-define=API_BASE_URL=http://localhost:3000    # iOS simulator
```

`APP_ORG` is your reverse-domain prefix; the application / bundle ID becomes `$APP_ORG.staff`.
**Choose it before the first store upload – it cannot be changed afterwards.**

The server address is mandatory and is set at build time. A build without `API_BASE_URL` shows a clear
"missing server address" screen instead of failing silently.

## Release builds

```bash
flutter build appbundle --release --dart-define=API_BASE_URL=https://your-server.example   # Google Play
flutter build apk       --release --dart-define=API_BASE_URL=https://your-server.example   # direct install
flutter build ipa       --release --dart-define=API_BASE_URL=https://your-server.example   # App Store (Mac)
```

Before the first store upload:

1. **Android signing**: create an upload keystore and `android/key.properties`, and reference it from
   `android/app/build.gradle(.kts)` – see https://docs.flutter.dev/deployment/android#sign-the-app. Keep the keystore out of git.
2. **iOS signing**: set your team in Xcode (Runner → Signing & Capabilities).
3. Bump `version:` in `pubspec.yaml` for every upload (`1.0.0+1` → the number after `+` is the build number).
4. Store listings need a privacy policy. The app collects **precise location (only when punching)** and **photos the
   employee chooses to attach**. Declare both.

## Web version on GitHub Pages

The same code also builds as a web app (installable as a PWA). It is deployed by
`.github/workflows/pages.yml` every time you push to `main`.

**One-time setup**

1. Create the repository `staff-app` on GitHub and push this project to the `main` branch
   (the `web/` folder must be committed; `android/` and `ios/` are not needed for the web build).
2. Repository → **Settings → Pages → Build and deployment → Source: GitHub Actions**.
3. Push (or run the workflow from the **Actions** tab). The app appears at
   `https://<your-username>.github.io/staff-app/`.

If you use a different repository name, change `--base-href "/staff-app/"` in the workflow
(and in the local command below) to `"/<your-repo>/"`.

**Build locally**

```bash
flutter build web --release --base-href "/staff-app/"
# test it: serve build/web under /staff-app/ (e.g. copy it into a folder named staff-app and run
#   python3 -m http.server 8080 from the parent folder), then open http://localhost:8080/staff-app/
```

**The server must allow the web app (CORS).** A browser blocks calls to another address unless the server
says it is allowed. Without this the web app shows "No connection" even though the server is running.
For a Node/Express server, before the `/api` routes:

```js
const ALLOWED = ['https://<your-username>.github.io'];       // add http://localhost:8080 while testing
app.use((req, res, next) => {
  const origin = req.headers.origin;
  if (origin && ALLOWED.includes(origin)) {
    res.setHeader('Access-Control-Allow-Origin', origin);
    res.setHeader('Vary', 'Origin');
    res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  }
  if (req.method === 'OPTIONS') return res.sendStatus(204);   // answer the preflight request
  next();
});
```

(The origin is only `https://<username>.github.io` – no `/staff-app` path.) The server address must be `https://`;
a browser will not call plain `http://` from an https page.

**Differences from the phone app**

* The fingerprint / Face lock is not available in a browser (the option is hidden).
* The sign-in token is kept in the browser's own storage, which is weaker than Keychain / Keystore. Use the web
  version on trusted devices only, and sign out on shared computers.
* The saved-punch queue is sent only while the page is open; there is no background sync.
* Browser location is less accurate than a phone's GPS and needs the permission prompt to be accepted.
* After a new deployment, a browser may show the old version once until the page is reloaded (service worker cache).

## Code map

```
lib/
  main.dart, app.dart          start-up, error guard, providers, auth gate, lock overlay, per-sign-in controllers
  core/                        config, JSON API client, formatters, loan calculator
  models/                      typed JSON models
  data/                        LocalStore (secure token + cache + punch queue), StaffRepository, device services
  state/                       ChangeNotifier controllers (auth, punch, schedule, requests, payslips, inbox, notifications)
  ui/                          theme (light/dark), shared widgets, one file per screen
test/                          unit tests + widget smoke test
tool/bootstrap.sh              one-time platform setup
```

State management is `provider` + `ChangeNotifier`. Controllers are created once per sign-in and discarded on sign-out,
so nothing of the previous person survives.

## Push notifications

Today the app refreshes notifications and inbox every 60 s while open, when it returns from the background, and when the
connection comes back. For background push, add Firebase Cloud Messaging (Android) / APNs via FCM (iOS): store each
device token per employee on your server, send through FCM, register the token in the app after sign-in, and route a tapped
notification to the tab named in the payload (`req`, `pay`, `inbox` – `HomeShell` already maps these). This needs server
changes, so it is not included.

## Security notes

* Sign-in token in Keychain / Android Keystore; signing out revokes it on the server. Android auto-backup is switched off
  so the token never leaves the phone in a backup.
* The biometric lock uses the phone's own prompt (fingerprint, face, or PIN fallback) and is switched off on sign-out.
* Cached data (schedule, payslips, notifications, last status) is kept in app-private storage. To stop caching payslips,
  remove the cache calls in `staff_repository.dart` (`payslips()`).
* Release builds only talk to `https`; plain `http` is allowed in debug builds only.

## Status

This project has **not been compiled or run on a device** – no Flutter SDK was available when it was prepared. Run
`flutter analyze` and `flutter test`, then check on real hardware: punching with and without GPS/internet, the offline
queue, camera attach, the biometric lock, and sign-in/out.


## One server instead of two (optional)

If the main system (EcoShield) has the patched `server.js` + `lib/staff.js`, the phone app can talk to it directly:
set the server address in the app to `https://<your-main-system>/staff` (note the `/staff` at the end). The separate
staff-app server is then not needed for the phone app. The main system must have `STAFF_API_KEY` set.
