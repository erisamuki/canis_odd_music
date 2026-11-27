# Canis Odd Music - Project Guide

This guide describes the current Flutter application, Node.js API, database,
local setup, and payment flow. It reflects the code as it is implemented today;
see [Known limitations](#known-limitations-and-production-checklist) before
launching publicly.

## What the project does

Canis Odd Music is a Flutter storefront and an Express API backed by PostgreSQL.
The storefront lets visitors browse and play music, request a booking, submit a
donation/support request, and open the admin sign-in screen. The API also
supports music and video catalogs, file uploads, payment records, and admin
reporting.

Music purchases use Flutterwave Uganda Mobile Money when the server is
configured. Buyers choose MTN or Airtel and enter a phone number; Flutterwave
handles the payment prompt and PIN entry. The app does not collect Mobile Money
PINs. The default track price is 700 UGX, and the checkout charges the price
stored for that track.

## Main user flows

### Music purchase

1. Flutter loads published tracks from `GET /api/music`.
2. The buyer can play or pause a track, then choose to buy it.
3. Flutter sends the selected network and phone number to
   `POST /api/payments/music/:musicId`.
4. The backend creates a pending payment and asks Flutterwave to start a
   Uganda Mobile Money charge. Flutterwave requires an email in its charge
   request; the server supplies `FLW_DEFAULT_CUSTOMER_EMAIL`, so the buyer does
   not enter an email.
5. Flutter opens the returned HTTPS payment URL. The buyer approves the prompt
   through the provider flow.
6. Flutter checks the payment status. The backend verifies the Flutterwave
   transaction directly before completing the payment; the authenticated
   webhook provides an additional confirmation path.
7. After verified success, the backend creates a download key that expires
   after 24 hours. Flutter checks the payment status and opens the returned
   download URL.

The client cannot mark a payment complete. A payment remains pending until the
backend verifies a successful provider transaction. Status checks can perform
this verification even if the webhook is delayed or unavailable.

### Booking and support

- The booking form submits contact and event details to `POST /api/bookings`.
- The donation form currently submits an amount and optional contact/message
  details to `POST /api/payments/donation`. This records a pending payment and
  donation request; it does not yet initiate a Flutterwave charge or confirm a
  donation payment.

## Technology and architecture

| Area | Implementation |
| --- | --- |
| Client | Flutter / Dart |
| API | Node.js, Express 5, TypeScript |
| Database | PostgreSQL |
| ORM | Prisma |
| Music playback | `just_audio` |
| External links and payment redirect | `url_launcher` |
| File upload | Multer; MP3/WAV, up to 50 MB |
| Music checkout | Flutterwave v3 Uganda Mobile Money |
| Web hosting configuration | Firebase Hosting for Flutter web |

The Flutter app calls the API through `ApiService` and uses the compile-time
`API_BASE_URL` value. The Express app is started from `backend/src/server.ts`,
mounts the API route groups, serves uploaded media under `/uploads`, and uses
Prisma to read and write PostgreSQL records.

## Repository map

```text
backend/
  prisma/schema.prisma       Database models and relations
  prisma/migrations/         Versioned database migrations
  src/server.ts              Express entry point and middleware
  src/routes/                HTTP route definitions
  src/controllers/           API request handling and database operations
  src/services/               Prisma and Flutterwave service integrations
  src/middleware/             Authentication and audio upload handling
  .env.example               Backend environment-variable template

frontend/
  lib/main.dart              Flutter entry point
  lib/app.dart               App theme, initial page, and named routes
  lib/screens/               Active home, music, booking, and donation screens
  lib/features/auth/         Admin sign-in screen
  lib/features/admin/        Admin dashboard
  lib/services/api_service.dart
                              HTTP calls to the backend
  lib/models/music.dart      Music API model
  assets/                    Images, audio, and video assets
  test/                      Flutter widget tests

docs/
  PROJECT_GUIDE.md           This guide
  PROJECT_NOTES.md           Business contacts and project notes
```

The active customer home and music screens are under `frontend/lib/screens/`.
Admin sign-in and dashboard screens are under `frontend/lib/features/auth/`
and `frontend/lib/features/admin/`. The `features/home/` and `features/music/`
screens are not mounted by the current app entry point, and several feature
README files still contain starter placeholder text.

## Data model

The Prisma schema is in `backend/prisma/schema.prisma`.

- **User**: name, unique email, password hash, and `ADMIN` or `STAFF` role.
- **Music**: title and media metadata, audio URL, price, publication state;
  related to payments and downloads.
- **Video**: title, media metadata, video URL, and publication state.
- **Booking**: customer contact details, event date/type/location, message,
  status, and optional user relation.
- **Payment**: amount, method, status, unique optional reference, optional
  Flutterwave transaction ID, phone/email, and optional music relation.
- **Download**: music and payment relations, unique download key, expiration,
  and download timestamp.
- **Donation**: amount and optional supporter details/message and payment
  relation.
- **Slider**, **SocialLink**, and **SiteSetting**: homepage content and
  configuration data.

Payment statuses are `PENDING`, `COMPLETED`, `FAILED`, and `REFUNDED`.
Booking statuses are `PENDING`, `CONFIRMED`, `CANCELLED`, and `COMPLETED`.

## Local development

### Prerequisites

- Node.js and npm
- Flutter SDK compatible with the Dart SDK constraint in
  `frontend/pubspec.yaml`
- PostgreSQL

### 1. Configure and start the backend

Create a PostgreSQL database, then copy `backend/.env.example` to
`backend/.env`. Set `DATABASE_URL` to the local database connection. Set
`JWT_SECRET` to a private, strong value, even for a shared development
environment.

From the repository root:

```powershell
cd backend
npm install
npx prisma generate
npx prisma migrate dev
npm run dev
```

The example `.env` sets `PORT=4000`. If `PORT` is omitted, the current server
entry point defaults to port `5000`. Check that the API is responding:

```text
GET http://localhost:4000/api/health
```

Use the port configured in your `.env` in the health-check URL.

### 2. Configure and start Flutter

From the repository root:

```powershell
cd frontend
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:4000
```

`ApiService` defaults to the deployed Render API,
`https://canis-odd-music.onrender.com`. Set `API_BASE_URL` to
`http://localhost:4000` when running against the local backend. For a physical
device or emulator, use an API host reachable from that device instead of
`localhost`.

### 3. Run checks

```powershell
cd backend
npm run build

cd ..\frontend
flutter analyze
flutter test
```

The Flutter test suite currently contains a widget smoke test. The backend
package currently provides a TypeScript build command but no automated test
script.

## Backend configuration

Configure these values in `backend/.env`; never put backend secrets in Flutter,
commit a populated `.env`, or share live credentials.

| Variable | Purpose | Current behavior |
| --- | --- | --- |
| `DATABASE_URL` | PostgreSQL connection used by Prisma | Required |
| `PORT` | Express listening port | Example is `4000`; server fallback is `5000` |
| `JWT_SECRET` | Signs and verifies admin login tokens | Set a strong private value; code has a development fallback |
| `FLW_SECRET_KEY` | Authenticates backend requests to Flutterwave | Required for music checkout |
| `FLW_WEBHOOK_SECRET_HASH` | Checks Flutterwave's `verif-hash` webhook header | Required for webhook confirmation |
| `FLW_DEFAULT_CUSTOMER_EMAIL` | Email sent to Flutterwave for music charges | Required; used instead of collecting buyer email |
| `CORS_ORIGIN` | Intended allowed web origin | Present in the sample configuration; the current server does not apply it |
| `DOWNLOAD_PRICE_UGX` | Intended default download price | Present in configuration; checkout currently uses the track's database price (default 700 UGX) |

`MEDIA_BASE_URL` is also present in the sample environment file. Uploaded files
are served by the API from its `/uploads` path; the current server does not use
`MEDIA_BASE_URL` to construct those URLs.

## API overview

All paths below are relative to the API origin, for example
`http://localhost:4000`.

| Route | Purpose |
| --- | --- |
| `GET /api/health` | Health check |
| `/api/auth` | Registration, login, logout, and current-user lookup |
| `/api/music` | Published music catalog and track details; authenticated admin music management |
| `/api/videos` | Published video catalog and video details |
| `/api/bookings` | Booking submissions and booking records |
| `/api/donations` | Donation records |
| `/api/payments` | Music checkout, donation request, payment status, and Flutterwave webhook |
| `/api/downloads/:key` | Resolves a valid paid download key to its audio URL |
| `/api/uploads/music` | Admin audio upload |
| `/api/admin` | Admin dashboard and reporting data |
| `/uploads/...` | Uploaded static media |

Admin dashboard and music upload operations use a bearer token for an account
with the `ADMIN` role. New registrations default to `STAFF`; provision admin
accounts through a controlled administrative process. Review authentication
coverage for all management operations before production deployment.

### Music checkout endpoints

Start a purchase:

```http
POST /api/payments/music/123
Content-Type: application/json

{
  "network": "MTN",
  "phone": "0771234567"
}
```

`network` must be `MTN` or `AIRTEL`. The backend accepts a Uganda mobile number
and normalizes it for Flutterwave. A successful response includes `reference`,
`amount`, `status`, and an HTTPS `redirectUrl`.

Poll payment status:

```http
GET /api/payments/{reference}
```

The response contains `data.status` and, after confirmed success,
`data.downloadKey`. Resolve the download key with
`GET /api/downloads/{downloadKey}`. Download keys expire 24 hours after issue.

Configure the provider webhook in the Flutterwave dashboard as:

```text
https://<your-api-host>/api/payments/flutterwave/webhook
```

Use the matching webhook secret hash in `FLW_WEBHOOK_SECRET_HASH`. The backend
verifies each transaction with Flutterwave and checks its ID, reference,
currency, status, and amount before creating a download entitlement. The
payment status endpoint also verifies the transaction ID returned when the
charge is created, so the download can proceed when a webhook is delayed.
Apply backend database migrations before deploying this version:

```powershell
cd backend
npm run prisma:migrate:deploy
```

## Admin and media

The app's `/admin` named route opens the admin login screen. After login, the
dashboard loads counts and records for music, bookings, videos, payments,
donations, downloads, homepage content, and site settings. The music upload
flow accepts MP3 and WAV files up to 50 MB, stores them under
`backend/uploads/music` locally or in Neon Object Storage in production, then
creates the catalog record.
Admins can remove tracks from the Music list. Removal may fail when payment or
download records still reference a track.

Music uploads use the local backend filesystem in development and Neon Object
Storage in production. Set `MUSIC_STORAGE_DRIVER=neon`,
`NEON_STORAGE_BUCKET`, `AWS_ENDPOINT_URL_S3`, `AWS_REGION`,
`AWS_ACCESS_KEY_ID`, and `AWS_SECRET_ACCESS_KEY` on the production backend.
Create the bucket on the production branch with `public_read` access and
configure its CORS rules to allow `GET` and `HEAD` from the Firebase Hosting
origin, including the `Range` request header and range response headers. Create
a Neon storage credential with read and write scopes, and store its values in
Render's environment settings only. Existing tracks whose files were lost must
be re-uploaded after storage is configured; the admin upload creates new catalog
records, so remove the old broken entries afterward.

## Web deployment

The root `firebase.json` publishes `frontend/build/web` and routes unmatched
paths to Flutter's `index.html`. The current hosting project is selected in
`.firebaserc`.

From the repository root, build with the public HTTPS backend origin, then
deploy:

```powershell
firebase login
cd frontend
flutter build web --release --dart-define=API_BASE_URL=https://canis-odd-music.onrender.com
cd ..
firebase deploy --only hosting
```

The API URL is compiled into the web app. The backend must be publicly
reachable over HTTPS and configured for the deployed web origin.

## Known limitations and production checklist

- Configure Flutterwave test credentials, verify end-to-end in test mode, then
  complete merchant onboarding and add live credentials and a public HTTPS
  webhook before accepting real payments.
- Music charges are integrated; the donation screen currently stores a support
  request and does not complete a provider transaction.
- Restrict CORS to the deployed storefront. The current Express server uses
  default `cors()` settings; `CORS_ORIGIN` is not wired into that middleware.
- Review access control for all API write/management operations before
  exposing the backend publicly.
- Replace development secret fallbacks with strong secrets and keep all
  provider/database secrets on the backend.
- Configure persistent media storage and backups for uploaded audio.
- Ensure the track price stored in the database matches the intended public
  price; the current music checkout charges that stored value.
- Confirm production database migrations have been applied before deploying
  the API.
