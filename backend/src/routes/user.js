import { Router } from 'express';
import { q, getSetting } from '../db.js';
import { asyncHandler, bad, parse, schemas, notFound } from '../lib.js';
import { requireUser } from '../auth.js';

const router = Router();

router.get(
  '/history',
  requireUser,
  asyncHandler(async (req, res) => {
    const limit = Math.min(200, Math.max(1, Number(req.query.limit) || 60));
    const platform = String(req.query.platform || '').trim();
    const outcome = String(req.query.outcome || '').trim();
    const clauses = ['user_id = $1'];
    const values = [req.user.id];
    if (platform) {
      values.push(platform);
      clauses.push(`platform = $${values.length}`);
    }
    if (outcome) {
      values.push(outcome);
      clauses.push(`outcome = $${values.length}`);
    }
    values.push(limit);
    const { rows } = await q(
      `select id, platform, outcome, fare, pickup, dropoff, pickup_km, drop_km, created_at
       from history where ${clauses.join(' and ')}
       order by created_at desc limit $${values.length}`,
      values,
    );
    res.json({
      history: rows.map((r) => ({
        id: r.id,
        platform: r.platform,
        outcome: r.outcome,
        fare: r.fare === null ? null : Number(r.fare),
        pickup: r.pickup,
        dropoff: r.dropoff,
        pickupKm: r.pickup_km === null ? null : Number(r.pickup_km),
        dropKm: r.drop_km === null ? null : Number(r.drop_km),
        createdAt: r.created_at,
      })),
    });
  }),
);

router.post(
  '/history',
  requireUser,
  asyncHandler(async (req, res) => {
    const data = parse(schemas.historyItems, req.body);
    let stored = 0;
    for (const item of data.items) {
      const { rowCount } = await q(
        `insert into history (user_id, platform, outcome, fare, pickup, dropoff, pickup_km, drop_km, external_id, created_at)
         values ($1,$2,$3,$4,$5,$6,$7,$8,$9, coalesce($10, now()))
         on conflict do nothing`,
        [
          req.user.id,
          item.platform,
          item.outcome,
          item.fare ?? null,
          item.pickup ?? null,
          item.dropoff ?? null,
          item.pickupKm ?? null,
          item.dropKm ?? null,
          item.externalId ?? null,
          item.createdAt ?? null,
        ],
      );
      stored += rowCount || 0;
    }
    res.json({ ok: true, stored });
  }),
);

router.delete(
  '/history/:id',
  requireUser,
  asyncHandler(async (req, res) => {
    const { rowCount } = await q('delete from history where id = $1 and user_id = $2', [
      req.params.id,
      req.user.id,
    ]);
    if (!rowCount) throw notFound('Record not found');
    res.json({ ok: true });
  }),
);

router.get(
  '/earnings',
  requireUser,
  asyncHandler(async (req, res) => {
    const { rows: sums } = await q(
      `select
         coalesce(sum(amount) filter (where status = 'credited'), 0)::int as credited,
         coalesce(sum(amount) filter (where status = 'pending'), 0)::int as pending,
         count(*)::int as items
       from earnings where user_id = $1`,
      [req.user.id],
    );
    const { rows: referrals } = await q(
      `select r.id, r.status, r.bonus, r.created_at, u.name, u.phone
       from referrals r join users u on u.id = r.referred_id
       where r.referrer_id = $1 order by r.created_at desc limit 50`,
      [req.user.id],
    );
    const { rows: items } = await q(
      `select id, kind, amount, status, note, created_at from earnings
       where user_id = $1 order by created_at desc limit 50`,
      [req.user.id],
    );
    const { rows: counts } = await q(
      `select count(*)::int as total, count(*) filter (where status = 'credited')::int as joined
       from referrals where referrer_id = $1`,
      [req.user.id],
    );
    const bonus = await getSetting('referralBonus', 25);
    res.json({
      referralCode: req.user.referral_code,
      referralBonus: bonus,
      totalEarned: sums[0]?.credited || 0,
      pending: sums[0]?.pending || 0,
      referralCount: counts[0]?.total || 0,
      joinedCount: counts[0]?.joined || 0,
      referrals: referrals.map((r) => ({
        id: r.id,
        name: r.name,
        phone: `${r.phone.slice(0, 2)}••••${r.phone.slice(-4)}`,
        status: r.status,
        bonus: Number(r.bonus),
        createdAt: r.created_at,
      })),
      items: items.map((i) => ({ ...i, amount: Number(i.amount) })),
    });
  }),
);

const FAQS = [
  {
    q: 'My payment was successful, but the pass is not active',
    a: 'Payment activation is usually instant. Open Subscription → refresh. If you paid by UPI/QR, submit your UTR in the order screen and our team verifies it within 10 minutes.',
  },
  {
    q: 'My Rapido or Uber rides are not being accepted automatically',
    a: 'Check that Accessibility Service is ON for zupick, master Auto Accept is ON, and the platform toggle is ON. Battery saver can stop the service — allow background running in Settings.',
  },
  {
    q: 'How can I accept ricks by my preferred fare and pickup distance?',
    a: 'Open the platform card settings on Home. Set minimum fare and max pickup range, then Save. Rides outside your filters are skipped or auto-rejected.',
  },
  {
    q: 'Does Auto Reject work and how can I turn it ON?',
    a: 'Auto Reject taps the reject action for rides outside your filters. Turn it on from Home → Auto Reject. It works only while the accessibility service is active.',
  },
  {
    q: 'Which plans are available?',
    a: 'Per platform passes: 1 day ₹20, 7 days ₹149, 15 days ₹179 and 30 days ₹299 for Rapido. Uber and Porter have their own passes — see Subscription.',
  },
];

const BOT_RULES = [
  { keys: ['payment', 'paid', 'success', 'activate', 'activ'], topic: 'payment' },
  { keys: ['refund', 'cancel', 'money back'], topic: 'refund' },
  { keys: ['accessibility', 'permission', 'not working', 'kaam', 'band'], topic: 'accessibility' },
  { keys: ['plan', 'price', 'pass', 'subscription', 'kitna'], topic: 'plans' },
  { keys: ['refer', 'earning', 'invite', 'friend'], topic: 'referral' },
  { keys: ['reject', 'filter', 'fare', 'pickup', 'range'], topic: 'filters' },
];

async function botReply(user, body) {
  const text = body.toLowerCase();
  const support = await getSetting('support', {});
  const topic = BOT_RULES.find((r) => r.keys.some((k) => text.includes(k)))?.topic;
  const name = user.name.split(' ')[0];
  const replies = {
    payment: `Hi ${name}, if money was debited but the pass is not active, open Subscription → Orders and submit the UTR (12 digit reference). Verification is usually done within 10 minutes. Need a human? Tap “Talk to support”.`,
    refund: 'Passes are digital and start instantly. If something failed on our side, raise it here with your order id and our team will help you.',
    accessibility: 'Please enable zupick in Settings → Accessibility, then keep Auto Accept ON. Also allow background running and disable battery optimisation for zupick.',
    plans: 'Rapido: 1 day ₹20 · 7 days ₹149 · 15 days ₹179 · 30 days ₹299. Uber and Porter passes are listed in the Subscription tab. Use coupon ZUPICK10 for 10% off.',
    referral: `Share your referral code from My Earning. You get ₹25 credited when your friend buys their first pass.`,
    filters: 'Set minimum fare and max pickup km from the platform card on Home. Rides outside the range are skipped, or rejected if Auto Reject is ON.',
  };
  const reply =
    replies[topic] ||
    `I'm ${'ZUPICK'} Assistant. I can help with payments, passes, auto-accept setup and referrals. For account specific issues, our team replies in the same chat. ${support.telegram ? `Updates: ${support.telegram}` : ''}`;
  return reply.trim();
}

router.get(
  '/support/faqs',
  asyncHandler(async (req, res) => {
    const support = await getSetting('support', {});
    res.json({ faqs: FAQS, support });
  }),
);

router.get(
  '/support/messages',
  requireUser,
  asyncHandler(async (req, res) => {
    const { rows } = await q(
      `select id, role, body, created_at from support_messages
       where user_id = $1 order by id asc limit 200`,
      [req.user.id],
    );
    res.json({ messages: rows });
  }),
);

router.post(
  '/support/messages',
  requireUser,
  asyncHandler(async (req, res) => {
    const data = parse(schemas.supportMessage, req.body);
    const { rows } = await q(
      `insert into support_messages (user_id, role, body) values ($1,'user',$2) returning *`,
      [req.user.id, data.body],
    );
    const replyText = await botReply(req.user, data.body);
    const { rows: bot } = await q(
      `insert into support_messages (user_id, role, body) values ($1,'bot',$2) returning *`,
      [req.user.id, replyText],
    );
    res.status(201).json({ messages: [rows[0], bot[0]] });
  }),
);

router.post(
  '/devices',
  requireUser,
  asyncHandler(async (req, res) => {
    const data = parse(schemas.device, req.body);
    await q(
      `insert into devices (id, user_id, model, os, app_version, last_seen)
       values ($1,$2,$3,$4,$5,now())
       on conflict (id) do update set user_id = excluded.user_id, model = excluded.model,
         os = excluded.os, app_version = excluded.app_version, last_seen = now()`,
      [data.deviceId, req.user.id, data.model || null, data.os || null, data.appVersion || null],
    );
    res.json({ ok: true });
  }),
);

export default router;
