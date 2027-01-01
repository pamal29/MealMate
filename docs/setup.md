# Setup guide

## What you need

- Node.js 22 or newer
- Flutter with Dart 3.13.3 or newer
- Android Studio with the Android SDK, to run the app on Android
- A PostgreSQL database (the project uses Supabase)

## Database

- **New, empty database:** run `backend/db/schema.sql` in the Supabase SQL editor.
- **Existing database:** run `backend/db/updates.sql`. It is safe to run again.

To make an administrator, register a normal account in the app, then run:

```sql
update users set role = 'admin' where email = lower('someone@example.com');
```

## Backend

```
cd backend
npm install
npm run dev
```

First copy `.env.example` to `.env` and fill it in. Never commit `.env`.

| Variable | Needed | Purpose |
|---|---|---|
| `DATABASE_URL` | Yes | PostgreSQL connection string |
| `JWT_SECRET` | Yes | A long random secret that signs logins |
| `JWT_EXPIRES_IN` | No | How long a login lasts, `7d` by default |
| `PORT` | No | `3000` by default |
| `BREVO_API_KEY`, `MAIL_FROM` | For password reset | Brevo key and a verified sender address |
| `GOOGLE_CLIENT_ID` | For Google sign-in | OAuth client ID of type "Web application" |
| `FIREBASE_SERVICE_ACCOUNT` | For phone alerts | Service account key as one line of JSON |
| `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` | For photos | Also needs a public storage bucket named `avatars` |

Without an optional setting the rest of the app still works. Check that the
backend is running at `http://localhost:3000/health`.

## Hosting the backend

**Render:** choose New > Blueprint and this repository. `render.yaml` holds the
settings, and Render asks for the secret values. On the free plan the server
sleeps when unused, so the first request can be slow. Build the app with the
address Render gives you.

**Docker:** fill in `backend/.env`, then run `docker compose up --build`.

## App

```
cd mobile
flutter pub get
flutter run
```

In development the Android emulator finds a backend on the same computer by
itself. For a real phone or a release build, give the address:

```
flutter run --dart-define=API_BASE_URL=http://YOUR-COMPUTER-IP:3000
flutter build apk --dart-define=API_BASE_URL=https://YOUR-SERVER
```

A release build needs an `https` address.

- **Google sign-in** (Android only): add
  `--dart-define=GOOGLE_CLIENT_ID=...` with the same web client ID as the
  backend. In Google Cloud, also create an Android client for the package
  `lk.ac.sab.mealmate.mealmate` with the SHA-1 of your signing key.
- **Phone alerts** (Android only): put `google-services.json` from Firebase in
  `mobile/android/app/`. Do not commit it.

People stay signed in after closing the app, until they log out, the login
expires or an administrator deactivates the account.

## Tests

```
cd backend && npm test
cd mobile && flutter analyze && flutter test
```

The tests use stand-ins for the database and outside services, so they need no
keys. GitHub runs them on every pull request.
