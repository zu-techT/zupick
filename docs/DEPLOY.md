# Deploying zupick on Railway

One Railway service serves the API, the marketing website, checkout, account pages and the admin panel. A Railway PostgreSQL plugin provides the database.

```
GitHub repo ──► Railway (Dockerfile) ──► /            landing site
                                      ├─ /login       auth + account
                                      ├─ /account     passes, orders, referral
                                      ├─ /checkout    Razorpay / UPI + UTR
                                      ├─ /admin       operations panel
                                      └─ /api/v1/*    JSON API
                     │
                     └──► PostgreSQL (Railway plugin)
```

## 1. Push the repository

```bash
git add .
git commit -m "zupick v1.2 — app, web, backend"
git push origin master
```

The APK workflow also starts on push (see step 6).

## 2. Create the Railway project

1. Go to <https://railway.app> → **New Project**.
2. Choose **Deploy from GitHub repo** → select `zu-techT/zupick`.
3. Railway detects the root `Dockerfile` (also declared in `railway.json`). Keep the default service name, e.g. `zupick`.
4. Wait for the first build. It runs `node backend/src/server.js`; the schema migrates automatically.

## 3. Add PostgreSQL

1. In the same project: **New → Database → Add PostgreSQL**.
2. On the zupick service open **Variables → New Variable → Reference** and map:
   - `DATABASE_URL` → `${{Postgres.DATABASE_URL}}`

   Railway's Postgres URL includes SSL parameters; `pg` accepts it as-is.

## 4. Environment variables

Set these on the **zupick** service (not the database):

| Variable | Required | Example / notes |
| --- | --- | --- |
| `DATABASE_URL` | yes | `${{Postgres.DATABASE_URL}}` |
| `JWT_SECRET` | yes | 64 random characters. Rotating it logs everyone out. |
| `APP_BASE_URL` | yes | `https://zupick-production.up.railway.app` — used in checkout links |
| `ADMIN_EMAIL` | yes | e.g. `ops@yourdomain.com` |
| `ADMIN_PASSWORD` | yes | strong password; do not keep the demo one |
| `PAYMENT_MODE` | yes | `mock` while testing, `razorpay` when keys are set |
| `ALLOW_MOCK_PAY` | yes | `false` in production |
| `UPI_ID` / `UPI_NAME` | yes | e.g. `zupick@ybl` / `ZUPICK` |
| `RAZORPAY_KEY_ID` | optional | test keys start with `rzp_test_` |
| `RAZORPAY_KEY_SECRET` | optional | |
| `RAZORPAY_WEBHOOK_SECRET` | optional | for `/api/v1/payments/razorpay/webhook` |
| `SUPPORT_TELEGRAM` | optional | `https://t.me/zupick_official` |
| `SUPPORT_EMAIL` | optional | `support@zupick.app` |
| `APP_VERSION` | optional | `1.2.0` (must match the APK you publish) |
| `MOCK_OTP` | yes | `true` logs OTPs to the server log (production hides them from the API). Connect an SMS provider before public launch and set `false`. |

`PORT` is provided by Railway; do not set it.

> Default admin credentials exist only for local development: `admin@zupick.app / zupick@2026`. Always override `ADMIN_EMAIL` / `ADMIN_PASSWORD` in Railway.

## 5. Domain and health check

1. **Settings → Networking → Generate Domain**. Copy the public URL.
2. Update `APP_BASE_URL` to exactly that URL (no trailing slash).
3. Visit `/api/health` → `{"ok":true,"service":"zupick-api",...}`.
4. Visit `/` and `/admin`, log in with the ops credentials.

If links inside orders still point to `localhost`, `APP_BASE_URL` is missing — fix it and redeploy.

## 6. Build and publish the APK

The workflow `.github/workflows/build.yml` builds a release APK on every push to `master`/`main` and on manual dispatch.

1. GitHub repo → **Settings → Secrets and variables → Actions → Variables**:
   - `API_BASE_URL` = `https://<railway-domain>/api/v1`
2. Push, or run **Actions → Build zupick APK → Run workflow**.
3. Download the `zupick-release-apk` artifact.
4. Upload `app-release.apk` to a public URL (GitHub Release asset is easiest).
5. In `/admin → Settings → App release`, set:
   - Latest version = `1.2.0`
   - APK / download URL = the public asset link
   - What's new = short release note
6. The app compares its version and shows an update card in Settings when they differ.

Build locally instead:

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://<domain>/api/v1
```

The APK is signed with the debug keystore by default (`android/app/build.gradle`). For Play Store distribution, create a release keystore and update the signing config.

## 7. Razorpay (optional, recommended)

1. Create test keys in the Razorpay dashboard.
2. Set `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `PAYMENT_MODE=razorpay`, `ALLOW_MOCK_PAY=false`.
3. Add a webhook pointing to `https://<domain>/api/v1/payments/razorpay/webhook` with events `payment.captured` and `payment.failed`; put its secret in `RAZORPAY_WEBHOOK_SECRET`.
4. Make one ₹1 test purchase from `/account`, confirm the pass activates instantly, then check the order in `/admin`.
5. Switch to live keys when ready. Keep UPI/QR + UTR as a fallback — it always works without Razorpay.

## 8. Launch checklist

- [ ] `/api/health` returns ok and stays green for 10 minutes
- [ ] Landing site, `/login`, `/account`, `/checkout`, `/admin` all load over HTTPS
- [ ] Register a new number; referral code is created
- [ ] Buy a pass with UPI/UTR → admin approves → pass timer starts
- [ ] Razorpay test payment activates the pass without admin action
- [ ] Coupon `ZUPICK10` reduces the total by 10%
- [ ] Referral friend purchase credits ₹25 to the referrer
- [ ] APK installs, language picker works, login works against production
- [ ] Accessibility service shows enabled; master switch requires an active pass
- [ ] Accepted ride appears in History after a test order
- [ ] Smart Help reply arrives; admin can reply from the Support inbox
- [ ] Announcement, UPI ID, support contacts and APK URL are set in Settings
- [ ] `ALLOW_MOCK_PAY=false`, default admin password replaced

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| Build fails on `npm ci` | `backend/package-lock.json` must be committed |
| Health check 503 | `DATABASE_URL` missing or Postgres still starting; check logs |
| 500 on register | Schema migration failed; read deploy logs for `[db] migration failed` |
| Orders link to localhost | Set `APP_BASE_URL` to the Railway domain and redeploy |
| Admin login 401 with correct password | Deploy has `ADMIN_PASSWORD` overridden; check service variables |
| Razorpay "not configured" | Both key id and secret must be set, then restart |
| Codec / SQL errors after manual edits | `npm run seed` re-runs defaults; migrations are idempotent |
| Auto-accept stops after screen lock | Allow background activity / disable battery optimisation for zupick |
| Accessibility enabled but no taps | Open the driver app's new-order screen once, verify master + platform toggles, then check in-app logs |

## Local PostgreSQL (optional)

```bash
initdb -D ./pgdata
pg_ctl -D ./pgdata -o "-p 5544" -l pg.log start
createdb -p 5544 zupick
DATABASE_URL=postgresql://postgres@127.0.0.1:5544/zupick npm run dev --prefix backend
```
