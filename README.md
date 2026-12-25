# Clicksone Client Dashboard

The web dashboard for Clicksone clients who come from the website. After a
client logs in or signs up on the website (Get started), the website opens this
dashboard already logged in. It works on the **same Firebase project and
Firestore data as the Clicksone mobile app and the CSR dashboard**, so the
team's replies and offers show here straight away.

## What it shows

- **Header**: official ClicksOne website logo; Dashboard; Services (hover for all 14
  services); Growth & Marketing (portfolio, Instagram and website links); the
  bell with the client's notifications; the client's name with Log out.
- **My orders**: a filter (Active, All, Delivered, Completed, Cancelled) and
  each order with its service picture, status, due date and price.
- **Inbox**: the client's chat with the ClicksOne Team, with photos and files,
  emoji and reactions. Files are limited to 5 MB each. The team's custom offers
  show as cards with Accept and
  Decline. The first message starts the chat if there is none yet.
- **Side panel**: a welcome, the client's numbers (active orders, invested so
  far, completed, unread messages), popular services and a help card.

## Logging in

No sign-up here: new clients sign up on the website. After Log out, clients log
in with the same email and password as in the app or on the website (or with
Google). Forgot password sends the usual Firebase reset email.

## Run locally

```
flutter pub get
flutter run -d chrome --dart-define-from-file=client_web.json
```

This is **live production data**. Open it on `localhost`, not `127.0.0.1`:
only `localhost` is an authorized Firebase sign-in domain. Without
`client_web.json` the dashboard shows an error page; there is no demo mode.
The tests use sample data in `test/support/demo_data.dart`.

## Test

```
flutter analyze
flutter test
```

## Build

```
flutter build web --release --dart-define-from-file=client_web.json
```

Add `--base-href /folder/` when it is hosted in a folder of the website. Add
the website's domain to Firebase Authentication > Settings > Authorized
domains, or logging in does not work there.

## Firebase

- Project `clicksone`. `client_web.json` holds the public web app settings,
  not secrets; the Firestore rules protect the data. Never add service-account
  keys here.
- Security rules live in the mobile app's repository
  (`frontend/firestore.rules`). They already allow everything this dashboard
  does: a client reads only their own orders, chats, offers and
  notifications, writes their own messages, and answers their own open offers.

## Still to confirm

- The portfolio and Instagram links in `lib/client/data/client_models.dart`
  (`companyLinks`) are placeholders until the real addresses are known.
- The website's address for "Get started" (`clicksoneWebsite` in
  `lib/client/client_app.dart`).
