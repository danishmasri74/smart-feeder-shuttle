# Smart Car Feeder Shuttle

One Flutter mobile app for students, drivers and Facilities Management (admin). It runs the shared-car feeder service from the ISB46903 proposal: Jalan Tandok Hostel ↔ Bank Rakyat–Bangsar LRT, RM6 a seat, minimum 3 students, up to 4 seats.

The account's role decides which screens open after sign-in.

| Role | Screens |
|---|---|
| Student | Home (departures), book seat, QR boarding pass, my trips and cancel, wallet, top-up, notifications, profile, report an issue |
| Driver | Trip requests with an availability switch, trip detail (passengers, start, complete), QR scanner, earnings, profile and vehicle |
| Admin | Overview, trips (assign a driver, expiry check), users, driver approval, finance (trips per day, P&L, settlements), routes and rules, transactions and refunds |

## How fares work

1. **Hold.** Booking reserves RM6 in the wallet (`reserved`). Nothing is charged yet.
2. **Minimum and driver.** At 3 bookings the trip waits for a driver. When a driver accepts, the trip is confirmed and each student gets a QR pass.
3. **Scan.** The driver scans the QR. One Firestore transaction then creates `boardings/{bookingId}`, deducts the fare and writes the ledger entry `fare_{bookingId}`. A second scan finds the boarding record and charges nothing.
4. **Expiry.** If the cutoff (15 minutes before departure) passes without 3 students or a driver, the trip expires and every hold is released.
5. **Complete.** Finishing a trip creates `payouts/{tripId}` with the 85% driver and 15% platform split. Anyone who was not scanned is marked no-show and their hold is released.

QR codes are single-use tokens that expire after 60 seconds (plus 10 seconds of grace). The pass fetches a new one automatically.

## Setup (once)

You need a Firebase project on the free Spark plan. Install the tools:

```powershell
npm install -g firebase-tools
```

```powershell
firebase login
```

```powershell
dart pub global activate flutterfire_cli
```

Then, in this folder:

```powershell
flutterfire configure --platforms=android,web
```

This replaces `lib/firebase_options.dart`. Until you run it, the app only shows a "Firebase not configured" screen.

In the Firebase console:

1. **Authentication → Sign-in method:** enable **Email/Password**.
2. **Firestore Database:** create the database, then publish the rules with:

```powershell
firebase deploy --only firestore:rules
```

### Seeding the routes and the first admin

```powershell
node tool/seed.js
```

This adds the proposal's four routes (routes that already exist are left alone) and creates the first admin login. It asks for the email, name and password; the password is hidden and is not saved anywhere. It uses your `firebase login`. Run `node tool/seed.js routes` for routes only.

### More admins

Admins are appointed, never self-registered; the security rules reject an "admin" sign-up. An existing admin can:

- **Users → Admins → Add admin:** create a staff login with any email and a temporary password. Hand the password over in person; the new admin changes it with **Forgot password?**.
- **Users → Students → (a student) → Make admin:** promote an existing account.

An admin can't change their own role, so at least one admin always remains.

### Username logins

The sign-in field takes an email or a username. A username such as `admin` signs in as `admin@feeder-shuttle.test`. The `.test` domain can never receive mail, so nobody outside the team can request a password reset for these accounts, and **Forgot password?** does not work for them. The main admin login is the username `admin`; ask the project owner for its password.

### Making a driver

1. Tap **Apply as driver** on the sign-in screen.
2. Sign in as admin, open **Users → Drivers**, tick each document and approve.

## Run

```powershell
flutter run
```

## Publish the web version

The live copy is at https://feeder-shuttle.web.app (Firebase Hosting, free plan). To update it after a change:

```powershell
flutter build web --release
```

```powershell
firebase deploy --only hosting --project feeder-shuttle
```

To scan a QR on a phone you need a second device. On web or the emulator, the scanner's keyboard button lets you paste the pass code instead.

## Prototype limits (for the report)

- **Wallet credit is simulated.** No payment gateway is connected.
- **Fare logic runs in the app**, as Firestore transactions, so it works on the free plan without Cloud Functions. The consequence is that `firestore.rules` must let signed-in active users write wallets and the ledger. For production, hold, scan, refund and settlement would move into Cloud Functions.
- **Expiry runs from the app.** The check starts when a student or admin opens the app, and admins can run it from Overview. A scheduled function would replace this.
- **Driver documents are not uploaded.** The admin checks the originals and ticks each one.
- **The late-cancellation fee is RM0** (`lib/config.dart`) until the policy is decided.
- **Email verification is optional.** Set `requireEmailVerification` in `lib/config.dart` to require it.

## Code map

```
lib/
  main.dart            Firebase start-up and role routing
  config.dart          Policy values (fee, overhead, targets)
  models.dart          Firestore documents as Dart classes
  theme.dart           Colours, fonts, shared widgets
  services/
    db.dart            Collections and live queries
    fare_service.dart  Hold, cancel, expiry, QR, scan, accept, complete, refund
    account_service.dart  Auth, registration, approvals, routes, reports
  screens/
    auth/ student/ driver/ admin/
firestore.rules
```
