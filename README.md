# MealMate

A mobile app connecting Sabaragamuwa University students with campus food shops
for faster pre-ordering. IS5109 – IS Project for Community (Group 12).

## Tech stack
| Layer | Technology |
|---|---|
| Mobile | Flutter / Dart |
| Backend | Node.js + Express |
| Database | PostgreSQL (Supabase) |
| Auth | JWT + bcrypt |
| Notifications | Firebase Cloud Messaging |
| Hosting | Render |

## Structure
- `mobile/` Flutter app
- `backend/` REST API
- `docs/` proposal, diagrams, API notes

## Getting started
### Backend
    cd backend
    cp .env.example .env    # then fill in values
    npm install
    npm run dev

Required environment variables:
- `PORT` — port used by the API.
- `DATABASE_URL` — PostgreSQL connection string; get it from a teammate.
- `JWT_SECRET` — secret used to sign authentication tokens.

Optional environment variables:
- Email (`BREVO_API_KEY`, `MAIL_FROM`) — enables password recovery emails.
- Photo upload (`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`) — enables profile pictures.
- Push notifications (`FIREBASE_SERVICE_ACCOUNT`) — enables Firebase Cloud Messaging.
- Google sign-in (`GOOGLE_CLIENT_ID`) — enables Google OAuth sign-in.
- `JWT_EXPIRES_IN` — sets token lifetime; defaults to `7d`.

Keep `.env` local and never commit it.

### Mobile
    cd mobile
    flutter pub get
    flutter run

## Run locally
To run the Flutter app in a browser:
    cd mobile
    flutter pub get
    flutter run -d web-server --web-port 8080

Open http://localhost:8080. In Chrome, use the device toolbar to preview a mobile viewport.

## Troubleshooting
If `flutter` is not recognised, install Flutter and add its `bin` folder to `PATH`.

## Documentation
- [Setup guide](docs/setup.md): database, settings, Android and hosting
- [API](docs/api.md)
- [Database](docs/database.md)
- [Orders and notifications](docs/orders-and-notifications.md)

## Contributing
See [CONTRIBUTING.md](CONTRIBUTING.md).