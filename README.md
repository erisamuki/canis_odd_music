# Canis Odd Music

Canis Odd Music is a Flutter storefront and Node.js API for music discovery,
paid downloads, bookings, donations, and administration.

For the full architecture, setup instructions, API overview, payment flow, and
deployment checklist, see the [Project Guide](docs/PROJECT_GUIDE.md).

## Features

- Browse and play published music.
- Purchase music downloads using Uganda MTN or Airtel Mobile Money through
  Flutterwave. Buyers approve the payment in the provider flow; the app never
  asks for a Mobile Money PIN.
- Submit event booking requests and donation/support requests.
- Admin sign-in, dashboard reporting, and music upload.

The music download price defaults to **700 UGX** per track. The donation form
currently records a support request; provider payment confirmation for
donations is not connected yet.

## Business rules
- Music downloads default to **700 UGX**; checkout uses each track's stored price.
- Donations have **no fixed maximum**; supporters choose the amount.
- Payment confirmation must come from the backend/payment provider webhook.
- Flutter must never contain database credentials, payment secrets, or admin secrets.

## Stack
- Frontend: Flutter / Dart
- Backend: Node.js / Express / TypeScript
- ORM: Prisma
- Database: PostgreSQL
- Music payments: Flutterwave Uganda Mobile Money

## Structure
- `frontend/` Flutter storefront and admin UI
- `backend/` Express REST API and Prisma database schema
- `docs/` project notes and the [full project guide](docs/PROJECT_GUIDE.md)

## Quick start
### Backend
```powershell
cd backend
Copy-Item .env.example .env
npm install
npx prisma generate
npx prisma migrate dev
npm run dev
```

### Flutter
```bash
cd frontend
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:4000
```

The backend example environment uses port `4000`; configure `DATABASE_URL` and
`JWT_SECRET` in `backend/.env`. Flutterwave checkout also requires
`FLW_SECRET_KEY`, `FLW_WEBHOOK_SECRET_HASH`, and
`FLW_DEFAULT_CUSTOMER_EMAIL`. See the [Project Guide](docs/PROJECT_GUIDE.md)
before configuring production payments.

## Firebase Hosting (Flutter web)

The Firebase project is selected in `.firebaserc`. Build the Flutter web app
with the deployed backend's HTTPS origin, then deploy from the repository root:

```bash
firebase login
cd frontend
flutter build web --release --dart-define=API_BASE_URL=https://canis-odd-music.onrender.com
cd ..
firebase deploy --only hosting
```

The API base URL is compiled into the Flutter web app. Use the deployed
backend origin without a trailing slash. Configure the backend to allow the
Firebase Hosting origin (`https://canis-odd-music.web.app`) in its CORS
settings before deploying.
