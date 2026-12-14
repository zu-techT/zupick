# zupick

**Auto-accept smarter. Earn more per shift.**

**Live** — site <https://zupick-production.up.railway.app> · admin <https://zupick-production.up.railway.app/admin> · APK [v1.3.1](https://github.com/zu-techT/zupick/releases/download/v1.3.1/app-release.apk)

zupick is a full ride-hailing assistant product for Indian driver-partners. It watches incoming ride offers on **Rapido, Uber and Porter**, checks them against your own fare / pickup / area rules, and taps **Accept** (or rejects out-of-range rides) while you focus on riding.

This repository contains the whole product:

| Part | Tech | Lives in |
| --- | --- | --- |
| Android app | Flutter 3.24 + Kotlin Accessibility Service | `lib/`, `android/` |
| API + subscription engine | Node.js 22, Express, PostgreSQL | `backend/` |
| Marketing site, checkout, account, admin | Static HTML/CSS/JS served by the API | `web/` |
| CI | GitHub Actions release APK | `.github/workflows/build.yml` |

---

## Features

### Driver app
- Language picker: **English, हिन्दी, मराठी, ಕನ್ನಡ, తెలుగు**
- Phone + password signup / login, forgot-password OTP flow
- Home dashboard with greeting, live pass chips, announcement banner
- Big animated **master Auto Accept** switch + safety checks (pass + accessibility)
- Per-platform cards for **Rapido / Uber / Porter**
- Per-platform rules: min fare, max fare, max pickup km, auto-reject, include / exclude area keywords
- Accessibility onboarding, battery-optimisation shortcut, service status
- **Passes** tab: 1 / 7 / 15 / 30-day plans per platform, coupon codes, live countdown
- Payment: Razorpay checkout **or** UPI intent / QR with UTR verification
- **History** of accepted / auto-rejected rides, filters, delete, swipe-to-dismiss
- **Earnings**: referral code, WhatsApp / Telegram / SMS sharing, referral activity
- **Smart Help** chat with instant answers + FAQ + human reply from admin
- In-app update prompt, legal links, profile editing, logout

### Backend
- JWT auth, bcrypt password hashing, OTP reset, referral codes
- Plans, coupons, orders, UTR verification, subscriptions
- Razorpay order creation + signature verification + webhook
- Mock payment mode for development
- Referral credits on first paid order
- Ride history sync from the phone
- Accessible support threads (bot + human)
- Admin API: stats, orders, users, grants, plans, coupons, support, settings

### Admin panel (`/admin`)
- Dashboard with 14-day revenue chart and pending verifications
- Approve / reject UPI orders (activates the pass atomically)
- User search, block / unblock, manual pass grants
- Edit plan price / MRP / label / badge / active state
- Create coupons, enable / disable, expiry
- Support inbox with replies
- UPI ID, app release/APK URL, WhatsApp-new, support contacts, announcement, referral bonus

---

## Quick start (local)

### 1. Backend

```bash
cd backend
cp .env.example .env        # edit DATABASE_URL + JWT_SECRET
npm install
npm run dev                 # http://localhost:8080
```

The database schema and default plans/coupons/settings are created automatically on boot.

Useful env values:

```ini
DATABASE_URL=postgresql://postgres@127.0.0.1:5432/zupick
JWT_SECRET=long-random-string
APP_BASE_URL=http://localhost:8080   # used in checkout links
PAYMENT_MODE=mock
ALLOW_MOCK_PAY=true
ADMIN_EMAIL=admin@zupick.app
ADMIN_PASSWORD=zupick@2026
MOCK_OTP=true
```

Then open:

- Marketing site — <http://localhost:8080>
- Login — <http://localhost:8080/login>
- Account / buy passes — <http://localhost:8080/account>
- Checkout — `/checkout?order=<id>`
- Admin — <http://localhost:8080/admin>

> Change `ADMIN_EMAIL` / `ADMIN_PASSWORD` before deploying. In mock mode the checkout shows a **Simulate successful payment** button; disable it in production with `ALLOW_MOCK_PAY=false`.

### 2. Android app

```bash
flutter pub get
flutter build apk --release \
  --dart-define=API_BASE_URL=http://10.0.2.2:8080/api/v1
```

`API_BASE_URL` must include `/api/v1`. If omitted it defaults to the production Railway URL. Install the APK, open zupick, allow **Accessibility Service**, buy a pass, then tap the big green ring.

---

## Deploy to Railway

1. Push this repo to GitHub.
2. In Railway: **New Project → Deploy from GitHub repo**, pick the repo. The root `Dockerfile` builds one service with the API **and** the web frontend.
3. Add **PostgreSQL** from the Railway marketplace. Railway injects `DATABASE_URL` (or set it from the Postgres service variables).
4. Set variables:

   ```ini
   JWT_SECRET=<64-char random>
   APP_BASE_URL=https://<your-service>.up.railway.app
   ADMIN_EMAIL=<ops email>
   ADMIN_PASSWORD=<strong password>
   PAYMENT_MODE=mock            # switch to razorpay when keys are ready
   ALLOW_MOCK_PAY=false
   UPI_ID=<your UPI ID>
   UPI_NAME=<payee name>
   RAZORPAY_KEY_ID=
   RAZORPAY_KEY_SECRET=
   RAZORPAY_WEBHOOK_SECRET=
   SUPPORT_TELEGRAM=https://t.me/zupick_official
   SUPPORT_EMAIL=support@zupick.app
   APP_VERSION=1.2.0
   ```

5. Generate a domain, open `/api/health` to confirm `{ ok: true }`.
6. In GitHub, add repository variable **`API_BASE_URL`** = `https://<domain>/api/v1`. The APK workflow reads it.
7. Build/download the APK from the Actions run, upload it somewhere public (GitHub Release asset) and paste that URL into **Admin → Settings → App release → APK URL**.

Full checklist: [docs/DEPLOY.md](docs/DEPLOY.md). API reference: [docs/API.md](docs/API.md).

---

## Payment modes

| Mode | How it works |
| --- | --- |
| `mock` | Checkout shows a demo pay button. Only for development. |
| UPI / QR (always available) | User scans the UPI QR or opens their UPI app, pays, submits the UTR. Order → `pending_review`; admin approves; pass activates. |
| `razorpay` | Backend creates a Razorpay order. Checkout opens Razorpay. Signature is verified server-side; pass activates instantly. Webhook is also supported. |

Referral bonuses are credited inside the activating transaction so a pass and its bonus can never go out of sync.

---

## Repository layout

```
zupick/
├── lib/                    Flutter app
│   ├── core/               API client, models, theme, settings, native bridge
│   ├── screens/            splash, language, auth, home, passes, history…
│   └── widgets/            glass cards, pills, countdown, buttons
├── android/                Kotlin accessibility service + manifest
├── backend/
│   └── src/
│       ├── db.js           schema, defaults, settings
│       ├── auth.js         JWT middleware
│       ├── subscriptions.js pass activation & expiry
│       ├── lib.js          validation, Razorpay, helpers
│       └── routes/         auth, catalog, orders, user, admin
├── web/                    landing, login, account, checkout, admin, legal
├── docs/                   deploy + API notes
├── Dockerfile
├── railway.json
└── .github/workflows/build.yml
```

## Accessibility & privacy

zupick uses Android's Accessibility Service only to read the ride-offer screen of the selected driver apps and perform the accept/reject gesture. Processing happens on-device. The app does not read SMS, contacts, photos or other apps, does not log in to Rapido/Uber/Porter, and only uploads the ride summary visible in History when history sync runs. See the in-app privacy policy and `/privacy`.

## Disclaimer

zupick is an independent utility. It is **not affiliated with, endorsed by or partnered with Rapido, Uber or Porter**. Use it in line with each platform's terms and your local transport rules.
