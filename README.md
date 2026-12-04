# Stark Group VMS starter — Flutter + Spring Boot + Neon

This is an **overlay for your already-created monorepo**, not a replacement for your Flutter-generated project. Merge its `backend/`, `frontend/lib/`, `scripts/`, and `netlify.toml` paths into the same locations in your Git repository. Back up your changes before overwriting files.

## Architecture / decisions

- Flutter Web on Netlify -> HTTPS REST/JSON -> Spring Boot 4.1.2 on Render -> PostgreSQL on Neon.
- Spring Security resource server verifies HMAC-SHA256 JWT access tokens. Access tokens expire after 15 minutes; seven-day refresh tokens are stored as hashes in Neon and sent to Flutter Web in an HttpOnly cookie.
- BCrypt password hashing, auth validation, CORS restricted to configured web origin, stateless API, no database credentials in Flutter.
- Every vehicle belongs to the authenticated user. A user receives HTTP 404 when attempting to read/edit/archive another user's vehicle.
- `DELETE /api/v1/vehicles/{id}` performs a soft delete. It sets `is_deleted=true` and updates `updated_at`.
- Active number plates are globally unique, backed by a partial PostgreSQL unique index. A plate can be reused after the previous vehicle has been archived.
- Number plate is an uppercase **English transliteration** of your requested sample: `DHAKA METRO - GHA - 12 - 3456`. The app validates the shape but **does not certify** official BRTA class/engine-category correctness. Broaden city and Bengali script support in a later version.
- Mock records are inserted into **PostgreSQL**, never fake front-end arrays, only when Spring profile `dev` is active and `VMS_DEMO_EMAIL`/`VMS_DEMO_PASSWORD` are set.

## Directory changes

```text
<your-monorepo>/
├── backend/
│   ├── pom.xml                  (replace your generated pom.xml)
│   ├── Dockerfile
│   ├── .dockerignore
│   └── src/main/java/com/vms/backend/...
│   └── src/main/resources/application.yml
│   └── src/main/resources/db/migration/V1__init.sql
├── frontend/
│   ├── lib/main.dart            (replace your generated file)
│   ├── lib/api.dart
│   ├── lib/screens.dart
│   ├── lib/dashboard_screen.dart
│   ├── lib/dashboard_summary.dart
│   ├── lib/drivers.dart
│   ├── lib/maintenance.dart
│   ├── lib/vehicle_documents.dart
│   └── pubspec.yaml             (keep generated file; add `http: ^1.3.0`)
├── scripts/
│   ├── build_flutter_web.sh
│   └── smoke_test.sh
└── netlify.toml
```

## Step 1: Merge and install dependencies

Merge the overlay into your existing repo. **Do not delete** `frontend/android`, `frontend/ios`, `frontend/web`, or generated project settings.

In `frontend/pubspec.yaml`, add under `dependencies:` at the same indentation as other packages:

```yaml
  http: ^1.3.0
```

```bash
cd frontend
flutter pub get
cd ../backend
./mvnw clean test       # generated wrapper if present, otherwise: mvn clean test
```

Requires a Java 21 JDK (backend), a currently supported Flutter SDK (frontend), and a network connection to fetch Maven/Pub dependencies.

## Step 2: Neon database

1. Create a Neon project and a PostgreSQL database.
2. Neon Console > **Connect** > choose **direct** connection (disable the pooler). This starter uses a maximum of five Hikari connections, and Flyway migrations work best over direct connections.
3. Use the connection details to set `DB_URL` to a JDBC URL such as `jdbc:postgresql://<host>:5432/<database>?sslmode=verify-full`; set the username and password separately.
4. The JDBC URL uses `sslmode=verify-full` with Java's TLS trust store. Neon uses trusted TLS certificates. Your runtime must contain CA certificates.
5. On first Spring Boot start, Flyway runs `V1__init.sql` to create the `app_users`, `vehicles`, and index structures; Hibernate verifies the schema.

Use **separate Neon databases or branches for development and production**, especially if enabling demo seeding.

## Step 3: Environment variables

Copy `backend/.env.example` to `backend/.env` and fill in the values without surrounding quotes, or set them in your local shell or IDE run configuration. Spring Boot loads the optional `.env` file as properties when launched from the `backend` directory; quoted values are treated literally.

```bash
export DB_URL='jdbc:postgresql://ep-...region.aws.neon.tech:5432/neondb?sslmode=verify-full'
export DB_USERNAME='neondb_owner'
export DB_PASSWORD='your-neon-password'
export JWT_SECRET="$(openssl rand -base64 32)"
export CORS_ALLOWED_ORIGINS='http://localhost:3000'
export REFRESH_COOKIE_SECURE=true
export CLOUDINARY_CLOUD_NAME='your-cloud-name'
export CLOUDINARY_API_KEY='your-api-key'
export CLOUDINARY_API_SECRET='your-api-secret'

# Optional mock data, on your *development* database only:
export SPRING_PROFILES_ACTIVE=dev
export VMS_DEMO_EMAIL='demo@example.com'
export VMS_DEMO_PASSWORD='choose-your-own-strong-demo-password'
```

**Do not run `openssl rand` separately each time you start the server while maintaining sessions.** Store a stable secret in a local, git-ignored `.env` or your IDE's secure run configuration. Rotation immediately invalidates existing JWTs. Do not commit the secret.

Access JWTs expire after 15 minutes. Login and registration also set a
seven-day, HttpOnly refresh cookie; refresh sessions are stored as token hashes
in Neon and rotated whenever a new access token is issued. The Flutter web app
uses the cookie to restore sessions after a page reload and to renew access
tokens when an API request expires. Keep `REFRESH_COOKIE_SECURE=true` in
production and list exact frontend origins in `CORS_ALLOWED_ORIGINS` (wildcard
origins are incompatible with credentialed cookies). For local HTTP development
without localhost secure-cookie support, set `REFRESH_COOKIE_SECURE=false`.

Run:

```bash
cd backend
./mvnw spring-boot:run
```

The API should answer: `http://localhost:8080/api/v2/health` -> `{"status":"UP"}`.

Keep the Cloudinary credentials on the backend, never in Flutter or Netlify.
Documents are stored as authenticated raw Cloudinary assets; downloads are
ownership-checked by the API and proxied from a short-lived signed URL. Uploads
are limited to 15 MB and accept PDF, JPEG, PNG, GIF, and WebP files. Flyway
applies the database migrations in order, including vehicle documents,
maintenance records, driver assignments, and refresh sessions.
In Flutter, documents can be selected or dragged into the upload area from the
vehicle details drawer or while registering a new vehicle. Registration keeps
selected documents queued until the vehicle record has been created. Closing an
upload with unsaved document details prompts before discarding them.

## Step 4: Flutter web

```bash
cd frontend
flutter pub get
flutter run -d chrome --web-port=3000 --dart-define=API_BASE_URL=http://localhost:8080
```

Open `http://localhost:3000`. With `dev` profile and demo vars, sign in using your configured email/password and see six database-backed demo vehicles. Or create your own account and add vehicles.

The Flutter app includes a vehicle registry with document and maintenance history,
a driver registry with vehicle assignment history, and a maintenance registry.
Driver and maintenance registries support filtering, sorting, search, and
six-item pagination. Their add/assign forms use a vehicle name or plate search
field that waits 350 ms after typing before showing matching vehicles; a result
must be selected rather than accepting arbitrary text.

The dashboard action opens the fleet-wide summary for vehicles, drivers,
documents, and maintenance. These figures are aggregated by PostgreSQL through
`GET /api/v1/dashboard/summary`; the existing vehicle summary endpoint remains
available. Vehicle documents can be uploaded from the vehicle details drawer or
queued during vehicle registration, and renewed documents retain archived
versions.

On the login screen, invalid credentials and an unreachable API are shown below
the animated vehicle. The registration form provides a red sign-in action for
users who already have an account.

## REST contract

All vehicle routes require `Authorization: Bearer <token>`.

| Method | Path | Purpose | Success |
| --- | --- | --- | --- |
| GET | `/api/v2/health` | Liveness | 200 |
| POST | `/api/v1/auth/register` | New account + token | 201 |
| POST | `/api/v1/auth/login` | Obtain token | 200 |
| POST | `/api/v1/auth/refresh` | Rotate refresh cookie and issue a new access token | 200 |
| POST | `/api/v1/auth/logout` | Revoke refresh session and clear cookie | 204 |
| GET | `/api/v1/vehicles?page=0&size=10&search=...` | User's active vehicles, paginated | 200 |
| GET | `/api/v1/vehicles/summary` | Legacy vehicle summary | 200 |
| GET | `/api/v1/dashboard/summary` | Aggregated fleet-wide module summary | 200 |
| GET | `/api/v1/notifications` | Current vehicle-document alerts for the signed-in user | 200 |
| GET | `/api/v1/vehicles/{uuid}` | One owned, active vehicle | 200 |
| POST | `/api/v1/vehicles` | Register vehicle | 201 |
| PUT | `/api/v1/vehicles/{uuid}` | Replace vehicle fields | 200 |
| DELETE | `/api/v1/vehicles/{uuid}` | Soft delete only | 204 |
| GET | `/api/v1/drivers` | List the signed-in user's drivers | 200 |
| POST | `/api/v1/drivers` | Add a driver | 201 |
| GET | `/api/v1/drivers/{uuid}` | Get an owned driver | 200 |
| PUT | `/api/v1/drivers/{uuid}` | Update an owned driver | 200 |
| PATCH | `/api/v1/drivers/{uuid}/status` | Change driver status | 200 |
| DELETE | `/api/v1/drivers/{uuid}` | Delete an owned driver | 204 |
| POST | `/api/v1/vehicles/{uuid}/assignments` | Assign an eligible driver | 201 |
| GET | `/api/v1/vehicles/{uuid}/assignments` | List vehicle assignment history | 200 |
| GET | `/api/v1/vehicles/{uuid}/assignments/current` | Get current vehicle assignment | 200 |
| GET | `/api/v1/drivers/{uuid}/assignments` | List driver assignment history | 200 |
| PATCH | `/api/v1/assignments/{uuid}/end` | End an active assignment | 200 |
| GET | `/api/v1/maintenance` | List the signed-in user's maintenance records | 200 |
| POST | `/api/v1/vehicles/{uuid}/maintenance` | Add a vehicle maintenance record | 201 |
| GET | `/api/v1/vehicles/{uuid}/maintenance` | List a vehicle's maintenance history | 200 |
| GET | `/api/v1/maintenance/{uuid}` | Get a maintenance record | 200 |
| PUT | `/api/v1/maintenance/{uuid}` | Update a maintenance record | 200 |
| PATCH | `/api/v1/maintenance/{uuid}/status` | Change maintenance status | 200 |
| POST | `/api/v1/vehicles/{uuid}/documents` | Upload a document (multipart) | 201 |
| GET | `/api/v1/vehicles/{uuid}/documents` | List active and archived versions | 200 |
| GET | `/api/v1/documents/{uuid}` | Get owned document metadata | 200 |
| GET | `/api/v1/documents/{uuid}/download` | Download owned document bytes | 200 |
| PUT | `/api/v1/documents/{uuid}` | Update document metadata | 200 |
| DELETE | `/api/v1/documents/{uuid}` | Soft delete document metadata | 204 |

Document uploads send multipart fields `documentType` (one of `REGISTRATION`,
`TAX_TOKEN`, `INSURANCE`, `FITNESS_CERTIFICATE`, `ROUTE_PERMIT`, `OTHER`),
`issueDate` (`YYYY-MM-DD`), optional `expiryDate`, `documentNumber`,
`documentName`, and a `file` part. Uploading another current document of the
same type archives its predecessor and lists both versions in document history.
Renewals are matched by document type and name, allowing multiple named `OTHER`
documents. Files are validated by their binary signature as well as filename
extension.

The notifications endpoint derives alerts on request from active vehicles and
current document versions. Registration, insurance, tax token, and fitness
certificate are required for every vehicle; route permits are optional.
Expired documents and documents expiring within 30 days are included. Alerts
are refreshed at login and when the dashboard is refreshed; no scheduled
background process is required.

Register JSON:

```json
{"fullName":"Fleet Manager","email":"manager@example.com","password":"your-long-password"}
```

Vehicle create/update JSON:

```json
{
  "vehicleName": "Operations Jeep 01",
  "manufacturer": "Toyota",
  "model": "Land Cruiser",
  "color": "White",
  "seatCapacity": 7,
  "numberPlate": "DHAKA METRO - GHA - 12 - 3456",
  "engineCc": 2800,
  "vehicleType": "SUV",
  "fuelType": "DIESEL",
  "status": "ACTIVE",
  "assignedDepot": "Dhaka Central Depot",
  "manufactureYear": 2023,
  "notes": "Office transport"
}
```

Available vehicle enums are defined in the backend: vehicle types include SEDAN,
HATCHBACK, SUV, JEEP, MICROBUS, MINIBUS, BUS, TRUCK, PICKUP, VAN, MOTORBIKE,
SCOOTER, TAXI, AMBULANCE, TRACTOR, and OTHER; fuel types are PETROL, DIESEL,
CNG, HYBRID, ELECTRIC, and OTHER; vehicle statuses are ACTIVE, MAINTENANCE,
and INACTIVE. Assignment state is tracked separately from vehicle status.

Errors: `400` invalid form, `401` missing/invalid credentials, `403` restricted access, `404` vehicle not found, `409` duplicate email/plate. Duplicate plate is enforced both in service logic and a PostgreSQL partial unique index.

## Step 5: Render backend (after local API tests pass)

- Dashboard > New > **Web Service**, link your existing GitHub monorepo.
- Runtime: **Docker**, root directory `backend`, Dockerfile `Dockerfile`.
- Add environment variables in Render dashboard: `DB_URL`, `DB_USERNAME`, `DB_PASSWORD`, `JWT_SECRET`, `CORS_ALLOWED_ORIGINS`, `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET`.
- Set `DB_URL` to a JDBC URL (`jdbc:postgresql://...`) and `CORS_ALLOWED_ORIGINS` to `https://your-site.netlify.app` (add any custom domain comma-separated). Do not use a wildcard in production.
- Leave `SPRING_PROFILES_ACTIVE`, `VMS_DEMO_EMAIL`, and `VMS_DEMO_PASSWORD` **unset** in Render.
- Set health check path `/api/v2/health`.
- The application binds to `PORT` supplied by Render (fallback 8080), listening on `0.0.0.0`.

The Render URL is **public**. This is expected. Authentication + authorization protects application resources; obscuring URLs does not.

## Step 6: Netlify frontend (after Render URL is known)

- Dashboard > Add new project > Import Git repository. Select the **same monorepo**.
- `netlify.toml` specifies `base = frontend`, build via `scripts/build_flutter_web.sh`, and `publish = build/web`.
- Add Netlify environment variable `API_BASE_URL=https://your-render-service.onrender.com` (no trailing slash needed).
- Netlify fetches a Flutter SDK during the build if one is not installed. This makes builds slower; a CI pipeline caching Flutter is a worthwhile later optimization.
- Set `CORS_ALLOWED_ORIGINS` on Render to your exact final Netlify HTTPS site hostname and redeploy the backend.

Do not add database passwords or JWT secrets to Netlify environment variables; Netlify front-end build values are not secrets.

## Security verification before public release

- `GET /api/v1/vehicles` without bearer token must give `401`.
- A user cannot GET, PUT, or DELETE a vehicle owned by another user (expect `404`).
- Duplicate active plate must yield `409`, even across users. A soft-deleted vehicle must not appear in lists and must remain in PostgreSQL.
- Check Neon with `SELECT id, number_plate, is_deleted, updated_at FROM vehicles ORDER BY updated_at DESC;`.
- Store JWT secret and database password in Render secret environment configuration only.
- Use HTTPS for both Netlify and Render. Set explicit production CORS origins.
- Before broader public use, add login-rate-limiting, email verification, forgot-password flow, audit logs, token revocation/refresh, and integration tests for authorization and concurrent duplicate inserts. This is a starter, not a fully hardened enterprise identity platform.

## Automated quick smoke test (development only)

With backend already running, and `jq` installed:

```bash
bash scripts/smoke_test.sh
```

It checks health, anonymous access denial, registration, vehicle creation, duplicate rejection, soft deletion and post-delete visibility. It creates a throwaway test account in the connected database.

## Notes

- Demo records use illustrative registration plates, not BRTA-certified records.
- Dashboard summary totals are scoped to the signed-in user. Fleet-wide aggregates are computed by PostgreSQL rather than by loading every module record into Flutter.
- The `DELETE` endpoint is intentionally not a true database deletion.
- Flutter Web keeps access tokens in memory and uses the HttpOnly refresh cookie to restore sessions after a page reload.
