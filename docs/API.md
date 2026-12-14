# zupick API reference

Base URL: `https://<railway-domain>/api/v1`

All requests and responses are JSON. Authenticated routes need:

```
Authorization: Bearer <jwt>
```

Errors always look like:

```json
{ "error": "Human readable message", "code": "machine_code" }
```

Common status codes: `400` validation, `401` login required / expired, `403` blocked, `404` missing, `409` conflict, `503` payment provider missing.

---

## Auth

### `POST /auth/register`

```json
{
  "name": "Vikas Kumar",
  "phone": "9876543210",
  "password": "secret123",
  "email": "vikas@example.com",
  "language": "hi",
  "referralCode": "ABC123"
}
```

`201` →

```json
{
  "token": "jwt",
  "user": { "id": "uuid", "name": "Vikas Kumar", "phone": "9876543210", "referralCode": "ZP4K7Q" }
}
```

Referral codes are optional and case-insensitive. A new user's own code is generated automatically. Self-referral and reuse are rejected.

### `POST /auth/login`

```json
{ "identifier": "9876543210", "password": "secret123" }
```

`identifier` accepts a phone number or an email. Returns the same shape as register. Blocked users get `403`.

### `POST /auth/forgot`

```json
{ "phone": "9876543210" }
```

Creates a 6-digit OTP valid for 10 minutes. With `MOCK_OTP=true` the code is written to the server log for ops. Outside production the response also includes `devCode` for local testing. In production, connect an SMS provider before launch.

### `POST /auth/reset`

```json
{ "phone": "9876543210", "code": "123456", "password": "newSecret1" }
```

Consumes the OTP and updates the password.

---

## Catalog

### `GET /config`

Public. Everything the apps need to render before login:

```json
{
  "brand": "zupick",
  "tagline": "Auto-accept smarter. Earn more.",
  "platforms": [{ "id": "rapido", "name": "Rapido", "tagline": "Bike taxi & auto", "accent": "#FFCC00" }],
  "durations": [1, 7, 15, 30],
  "plans": [{ "platform": "rapido", "code": "rp_7d", "days": 7, "label": "Weekly Pass", "price": 149, "mrp": 199, "badge": "Save ₹50" }],
  "upi": { "id": "zupick@ybl", "name": "ZUPICK" },
  "support": { "telegram": "https://t.me/zupick_official", "email": "support@zupick.app", "whatsapp": "" },
  "app": { "version": "1.3.0", "apkUrl": "https://…/zupick.apk", "whatsNew": "…", "forceUpdate": false },
  "announcement": null,
  "payments": { "mode": "razorpay", "razorpayKeyId": "rzp_test_…" },
  "serverTime": "2026-12-14T09:00:00.000Z"
}
```

### `GET /plans`

Public plan list (same `plans` array as config).

### `POST /coupons/validate`

Public, does not consume the coupon.

```json
{ "code": "ZUPICK10", "planCode": "rp_7d" }
```

→ `{ "code": "ZUPICK10", "kind": "percent", "value": 10, "discount": 15, "total": 134 }`

Rejects unknown / expired / exhausted coupons and coupons restricted to another platform.

---

## Account

### `GET /me`

```json
{
  "user": {
    "id": "uuid",
    "name": "Vikas Kumar",
    "email": "vikas@example.com",
    "phone": "9876543210",
    "language": "hi",
    "referralCode": "ZP4K7Q",
    "createdAt": "2026-12-14T09:00:00.000Z"
  },
  "subscriptions": [
    { "platform": "rapido", "active": true, "startsAt": "…", "endsAt": "…", "msLeft": 518400000, "orderId": "uuid" }
  ],
  "activePasses": 1,
  "earnings": 25
}
```

Every platform is returned, active or not.

### `PATCH /me`

Accepts any of `name`, `email`, `language`. Returns `{ "user": { … } }`.

---

## Orders & payments

### `POST /orders`

```json
{ "platform": "rapido", "planCode": "rp_7d", "method": "upi", "couponCode": "ZUPICK10" }
```

`method` is `upi` or `razorpay`. Razorpay orders are only created when the server has both keys configured.

`201` →

```json
{
  "order": {
    "id": "uuid",
    "platform": "rapido",
    "planCode": "rp_7d",
    "days": 7,
    "amount": 149,
    "discount": 15,
    "total": 134,
    "couponCode": "ZUPICK10",
    "method": "upi",
    "status": "pending",
    "createdAt": "…"
  },
  "checkout": {
    "url": "https://<domain>/checkout?order=uuid",
    "upiIntent": "upi://pay?pa=zupick%40ybl&pn=ZUPICK&am=134&cu=INR&tn=…",
    "razorpayOrderId": null,
    "razorpayKeyId": null
  }
}
```

### `GET /orders`

Latest 50 orders for the user, newest first. Fields: `id, platform, plan_code, days, amount, discount, total, coupon_code, method, status, utr, admin_note, created_at, paid_at`.

### `GET /orders/:id`

Adds `checkout.url`, `checkout.upiIntent`, Razorpay ids and payment reference.

Order statuses: `pending` → `pending_review` (UTR submitted) → `paid` or `rejected`. Razorpay goes `pending` → `paid`.

### `POST /orders/:id/utr`

```json
{ "utr": "123456789012" }
```

6–24 alphanumeric characters. Moves a `pending` order to `pending_review`. UTR is stored uppercase. A pass does **not** activate until an admin approves.

### `POST /orders/:id/verify`

```json
{ "razorpay_payment_id": "pay_…", "razorpay_signature": "…" }
```

Verifies the HMAC signature server-side and activates the pass atomically. Used by the web checkout and Razorpay webhook.

### `POST /orders/:id/mock-pay`

Only allowed when `PAYMENT_MODE=mock` **or** `ALLOW_MOCK_PAY=true`. Activates the pass immediately. Keep disabled in production.

### `POST /payments/razorpay/webhook`

Raw-body webhook for `payment.captured` / `payment.failed`. Verify the `X-Razorpay-Signature` header with `RAZORPAY_WEBHOOK_SECRET`. Idempotent by order id.

---

## History

### `POST /history`

```json
{
  "items": [
    {
      "platform": "uber",
      "outcome": "auto_reject",
      "fare": 210,
      "pickup": "T2 Airport",
      "dropoff": "Bandra",
      "pickupKm": 6.4,
      "dropKm": 19.2,
      "externalId": "uber-2026-12-14T09:00:00.000Z",
      "createdAt": "2026-12-14T09:00:00.000Z"
    }
  ]
}
```

Max 100 items. `outcome` is `accepted`, `rejected` or `auto_reject`. `externalId` makes uploads idempotent. → `{ "ok": true, "stored": 1 }`

### `GET /history?limit=60&platform=rapido&outcome=accepted`

`limit` max 200. Returns `{ "history": [ … ] }` with `id, platform, outcome, fare, pickup, dropoff, pickupKm, dropKm, createdAt`.

### `DELETE /history/:id`

Deletes one record belonging to the user.

---

## Earnings

### `GET /earnings`

```json
{
  "referralCode": "ZP4K7Q",
  "referralBonus": 25,
  "totalEarned": 50,
  "pending": 0,
  "referralCount": 3,
  "joinedCount": 2,
  "referrals": [
    { "id": "uuid", "name": "Ravi", "phone": "98••••1234", "status": "credited", "bonus": 25, "createdAt": "…" }
  ],
  "items": [{ "id": "uuid", "kind": "referral", "amount": 25, "status": "credited", "note": null, "created_at": "…" }]
}
```

A referral becomes `credited` when the referred user's first paid order is activated. Phone numbers are masked.

---

## Support

### `GET /support/faqs`

Public. `{ "faqs": [{ "q": "…", "a": "…" }], "support": { … } }`

### `GET /support/messages`

Full conversation for the logged-in user, oldest first: `{ "messages": [{ "id", "role", "body", "created_at" }] }`. Roles: `user`, `bot`, `admin`.

### `POST /support/messages`

```json
{ "body": "My payment was successful but pass is not active" }
```

Creates the user message and an instant bot reply, returns both: `{ "messages": [userMsg, botMsg] }`. The bot is keyword-based and covers payments, refunds, accessibility, plans, referrals and filters.

### `POST /devices`

Registers a device for support diagnostics.

```json
{ "deviceId": "android-id", "model": "Redmi Note 12", "os": "Android 14", "appVersion": "1.2.0" }
```

---

## Admin

Admin routes are under `/api/v1/admin`. Get a token from the login route, then send it as a Bearer token. There is no user JWT fallback.

### `POST /admin/login`

```json
{ "email": "ops@example.com", "password": "…" }
```

→ `{ "token": "…", "email": "…" }`

### `GET /admin/stats`

```json
{
  "users": { "total": 120, "week": 14, "blocked": 1 },
  "subscriptions": { "active_passes": 37, "active_users": 31 },
  "revenue": { "total": 24800, "today": 1340, "month": 12300 },
  "orders": { "review": 4, "pending": 2, "paid": 96 },
  "referrals": { "total": 18, "credited": 11 },
  "series": [{ "day": "01 Dec", "revenue": 800, "orders": 6 }]
}
```

`series` is always 14 days.

### Orders

- `GET /admin/orders?status=pending_review&limit=100`
- `POST /admin/orders/:id/approve` → activates pass + referral bonus in one transaction
- `POST /admin/orders/:id/reject` body `{ "note": "Payment not received" }` → marks rejected and stores the note for the user

Approving an already-paid order is a no-op and returns `{ "ok": true, "alreadyPaid": true }`.

### Users

- `GET /admin/users?q=vikas&limit=60` — search name, phone, email, referral code
- `GET /admin/users/:id`
- `PATCH /admin/users/:id` body `{ "blocked": true }`
- `POST /admin/users/:id/grant` body `{ "platform": "rapido", "days": 7 }` — manual goodwill pass

### Plans

- `GET /admin/plans`
- `POST /admin/plans` body `{ platform, code, days, price, mrp, label, badge, sort, active }`
- `PATCH /admin/plans/:id` — price, mrp, label, badge, active, sort

### Coupons

- `GET /admin/coupons`
- `POST /admin/coupons` body `{ code, kind: "percent"|"flat", value, max_uses, expiresAt }`
- `PATCH /admin/coupons/:id` body `{ active: false }`

### Support

- `GET /admin/support` — threads with user name, phone, last message, last activity
- `GET /admin/support/:userId` — full thread
- `POST /admin/support/:userId/reply` body `{ "body": "…" }` — appears in the user's Smart Help chat

### Settings

- `GET /admin/settings` → `{ "settings": { "upi": {…}, "app": {…}, "support": {…}, "announcement": "…", "referralBonus": 25 } }`
- `PUT /admin/settings` body `{ "key": "upi", "value": { "id": "…", "name": "…" } }`

Keys used by the product: `upi`, `app`, `support`, `announcement`, `referralBonus`, `currency`.

---

## Rate limiting & security notes

- JWT `HS256`, 30-day expiry by default (`JWT_TTL`).
- Passwords hashed with bcrypt (10 rounds).
- Admin auth is independent from user auth.
- UTR approval and Razorpay verification both call the same atomic activation helper, so a pass can never activate twice for one order.
- All totals are integer rupees; Razorpay conversion (`×100`) happens at the boundary.
- Blocked users cannot place orders or log in.
- Webhooks use the raw request body and constant-time signature comparison.
