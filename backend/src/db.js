import 'dotenv/config';
import pg from 'pg';

const { Pool } = pg;

const connectionString = process.env.DATABASE_URL || '';
const isLocal = /localhost|127\.0\.0\.1/.test(connectionString);

export const pool = new Pool({
  connectionString,
  max: Number(process.env.PG_POOL_MAX || 10),
  ssl: isLocal || process.env.PG_NO_SSL === '1' ? false : { rejectUnauthorized: false },
  connectionTimeoutMillis: 15000,
});

pool.on('error', (err) => {
  console.error('[db] idle client error', err.message);
});

export function q(text, params = []) {
  return pool.query(text, params);
}

export async function tx(fn) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const out = await fn(client);
    await client.query('COMMIT');
    return out;
  } catch (err) {
    try {
      await client.query('ROLLBACK');
    } catch (_) {}
    throw err;
  } finally {
    client.release();
  }
}

const SCHEMA = `
create extension if not exists pgcrypto;

create table if not exists users (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  email text unique,
  phone text unique not null,
  password_hash text not null,
  language text not null default 'en',
  referral_code text unique not null,
  referred_by uuid references users(id) on delete set null,
  blocked boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists otps (
  id serial primary key,
  phone text not null,
  code text not null,
  expires_at timestamptz not null,
  used boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists plans (
  id serial primary key,
  platform text not null,
  code text unique not null,
  days integer not null,
  label text not null,
  price integer not null,
  mrp integer,
  badge text,
  active boolean not null default true,
  sort integer not null default 0
);

create table if not exists coupons (
  id serial primary key,
  code text unique not null,
  kind text not null default 'percent',
  value integer not null,
  max_uses integer not null default 0,
  uses integer not null default 0,
  expires_at timestamptz,
  platforms text[],
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users(id) on delete cascade,
  plan_code text not null,
  platform text not null,
  days integer not null,
  amount integer not null,
  discount integer not null default 0,
  total integer not null,
  coupon_code text,
  method text not null default 'upi',
  status text not null default 'pending',
  utr text,
  razorpay_order_id text,
  razorpay_payment_id text,
  admin_note text,
  created_at timestamptz not null default now(),
  paid_at timestamptz
);
create index if not exists orders_user_idx on orders(user_id, created_at desc);
create index if not exists orders_status_idx on orders(status);
create index if not exists orders_rzp_idx on orders(razorpay_order_id);

create table if not exists subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users(id) on delete cascade,
  platform text not null,
  order_id uuid references orders(id) on delete set null,
  starts_at timestamptz not null default now(),
  ends_at timestamptz not null,
  created_at timestamptz not null default now()
);
create index if not exists subs_user_platform_idx on subscriptions(user_id, platform, ends_at desc);

create table if not exists history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users(id) on delete cascade,
  platform text not null,
  outcome text not null default 'accepted',
  fare numeric(10,2),
  pickup text,
  dropoff text,
  pickup_km numeric(8,2),
  drop_km numeric(8,2),
  external_id text,
  created_at timestamptz not null default now()
);
create index if not exists history_user_idx on history(user_id, created_at desc);
create unique index if not exists history_external_uidx on history(user_id, external_id) where external_id is not null;

create table if not exists earnings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users(id) on delete cascade,
  kind text not null default 'referral',
  amount numeric(10,2) not null,
  status text not null default 'credited',
  note text,
  created_at timestamptz not null default now()
);

create table if not exists referrals (
  id uuid primary key default gen_random_uuid(),
  referrer_id uuid not null references users(id) on delete cascade,
  referred_id uuid not null unique references users(id) on delete cascade,
  bonus numeric(10,2) not null default 25,
  status text not null default 'pending',
  created_at timestamptz not null default now()
);

create table if not exists support_messages (
  id bigserial primary key,
  user_id uuid not null references users(id) on delete cascade,
  role text not null default 'user',
  body text not null,
  created_at timestamptz not null default now()
);
create index if not exists support_user_idx on support_messages(user_id, created_at);

create table if not exists devices (
  id text primary key,
  user_id uuid references users(id) on delete cascade,
  model text,
  os text,
  app_version text,
  last_seen timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create table if not exists settings (
  key text primary key,
  value jsonb not null,
  updated_at timestamptz not null default now()
);
`;

const DEFAULT_PLANS = [
  // platform, code, days, label, price, mrp, badge, sort
  ['rapido', 'rp_1d', 1, 'Day Pass', 20, 20, null, 1],
  ['rapido', 'rp_7d', 7, 'Weekly Pass', 149, 199, 'Save ₹50', 2],
  ['rapido', 'rp_15d', 15, 'Popular Pass', 179, 260, 'Save ₹81', 3],
  ['rapido', 'rp_30d', 30, 'Mega Pass', 299, 360, 'Save ₹61', 4],
  ['uber', 'ub_1d', 1, 'Day Pass', 30, 30, null, 1],
  ['uber', 'ub_7d', 7, 'Weekly Pass', 210, 260, 'Save ₹50', 2],
  ['uber', 'ub_15d', 15, 'Popular Pass', 260, 320, 'Save ₹60', 3],
  ['uber', 'ub_30d', 30, 'Mega Pass', 399, 480, 'Save ₹81', 4],
  ['porter', 'pt_1d', 1, 'Day Pass', 30, 30, null, 1],
  ['porter', 'pt_7d', 7, 'Weekly Pass', 190, 240, 'Save ₹50', 2],
  ['porter', 'pt_15d', 15, 'Popular Pass', 240, 300, 'Save ₹60', 3],
  ['porter', 'pt_30d', 30, 'Mega Pass', 349, 420, 'Save ₹71', 4],
];

const DEFAULT_COUPONS = [
  ['ZUPICK10', 'percent', 10, 0],
  ['FIRST20', 'flat', 20, 500],
];

const DEFAULT_SETTINGS = {
  upi: { id: process.env.UPI_ID || 'zupick@ybl', name: process.env.UPI_NAME || 'ZUPICK' },
  support: {
    telegram: process.env.SUPPORT_TELEGRAM || 'https://t.me/zupick_official',
    email: process.env.SUPPORT_EMAIL || 'support@zupick.app',
    whatsapp: process.env.SUPPORT_WHATSAPP || '',
  },
  app: {
    version: process.env.APP_VERSION || '1.3.1',
    apkUrl:
      process.env.APK_URL ||
      'https://github.com/zu-techT/zupick/releases/download/v1.3.1/app-release.apk',
    forceUpdate: false,
    whatsNew: 'New premium UI, language support and faster auto-accept.',
  },
  announcement: null,
  referralBonus: 25,
  currency: 'INR',
};

export async function migrate() {
  await pool.query(SCHEMA);

  for (const p of DEFAULT_PLANS) {
    await q(
      `insert into plans (platform, code, days, label, price, mrp, badge, sort)
       values ($1,$2,$3,$4,$5,$6,$7,$8)
       on conflict (code) do nothing`,
      p,
    );
  }
  for (const c of DEFAULT_COUPONS) {
    await q(
      `insert into coupons (code, kind, value, max_uses)
       values ($1,$2,$3,$4) on conflict (code) do nothing`,
      c,
    );
  }
  for (const [key, value] of Object.entries(DEFAULT_SETTINGS)) {
    await q(
      `insert into settings (key, value) values ($1,$2)
       on conflict (key) do nothing`,
      [key, JSON.stringify(value)],
    );
  }
  console.log('[db] schema ready');
}

export async function getSetting(key, fallback = null) {
  const { rows } = await q('select value from settings where key = $1', [key]);
  return rows[0] ? rows[0].value : fallback;
}

export async function setSetting(key, value) {
  await q(
    `insert into settings (key, value, updated_at) values ($1,$2,now())
     on conflict (key) do update set value = excluded.value, updated_at = now()`,
    [key, JSON.stringify(value)],
  );
}
