import { Router } from 'express';
import { q, tx, getSetting, setSetting } from '../db.js';
import {
  asyncHandler,
  bad,
  notFound,
  parse,
  signToken,
  sanitizeUser,
} from '../lib.js';
import { requireAdmin } from '../auth.js';
import { activateOrder } from '../subscriptions.js';

const router = Router();

router.post(
  '/login',
  asyncHandler(async (req, res) => {
    const email = String(req.body?.email || '').trim().toLowerCase();
    const password = String(req.body?.password || '');
    const expectedEmail = (process.env.ADMIN_EMAIL || 'admin@zupick.app').toLowerCase();
    const expectedPassword = process.env.ADMIN_PASSWORD || 'zupick@2026';
    if (email !== expectedEmail || password !== expectedPassword) {
      throw bad('Invalid admin credentials', 'admin_login_failed');
    }
    res.json({ token: signToken({ role: 'admin', email }, { expiresIn: '12h' }), email });
  }),
);

router.use(requireAdmin);

router.get(
  '/stats',
  asyncHandler(async (req, res) => {
    const [users, subs, revenue, orders, referrals, series] = await Promise.all([
      q(`select count(*)::int as total,
                count(*) filter (where created_at > now() - interval '7 days')::int as week,
                count(*) filter (where blocked)::int as blocked from users`),
      q(`select count(*)::int as active_passes, count(distinct user_id)::int as active_users
         from subscriptions where ends_at > now()`),
      q(`select coalesce(sum(total),0)::int as total,
                coalesce(sum(total) filter (where paid_at > now() - interval '1 day'),0)::int as today,
                coalesce(sum(total) filter (where paid_at > now() - interval '30 days'),0)::int as month
         from orders where status = 'paid'`),
      q(`select
           count(*) filter (where status = 'pending_review')::int as review,
           count(*) filter (where status = 'pending')::int as pending,
           count(*) filter (where status = 'paid')::int as paid
         from orders`),
      q(`select count(*)::int as total,
                count(*) filter (where status = 'credited')::int as credited
         from referrals`),
      q(`select to_char(d::date, 'DD Mon') as day,
                coalesce(sum(o.total) filter (where o.status = 'paid'), 0)::int as revenue,
                count(o.id) filter (where o.status = 'paid')::int as orders
         from generate_series(now() - interval '13 days', now(), interval '1 day') d
         left join orders o on o.paid_at::date = d::date
         group by d order by d`),
    ]);
    res.json({
      users: users.rows[0],
      subscriptions: subs.rows[0],
      revenue: revenue.rows[0],
      orders: orders.rows[0],
      referrals: referrals.rows[0],
      series: series.rows,
    });
  }),
);

router.get(
  '/users',
  asyncHandler(async (req, res) => {
    const search = String(req.query.q || '').trim();
    const limit = Math.min(100, Math.max(1, Number(req.query.limit) || 40));
    const params = [];
    let where = '';
    if (search) {
      params.push(`%${search}%`);
      where = `where u.name ilike $1 or u.phone ilike $1 or coalesce(u.email,'') ilike $1 or u.referral_code ilike $1`;
    }
    params.push(limit);
    const { rows } = await q(
      `select u.*, (select count(*)::int from subscriptions s where s.user_id = u.id and s.ends_at > now()) as active_passes,
              (select coalesce(sum(total),0)::int from orders o where o.user_id = u.id and o.status = 'paid') as spent
       from users u ${where} order by u.created_at desc limit $${params.length}`,
      params,
    );
    res.json({ users: rows.map((r) => ({ ...sanitizeUser(r), activePasses: r.active_passes, spent: r.spent })) });
  }),
);

router.get(
  '/users/:id',
  asyncHandler(async (req, res) => {
    const { rows } = await q('select * from users where id = $1', [req.params.id]);
    if (!rows[0]) throw notFound('User not found');
    const [subs, orders, history] = await Promise.all([
      q('select platform, starts_at, ends_at from subscriptions where user_id = $1 order by ends_at desc', [req.params.id]),
      q('select * from orders where user_id = $1 order by created_at desc limit 20', [req.params.id]),
      q('select id, platform, outcome, fare, pickup, dropoff, created_at from history where user_id = $1 order by created_at desc limit 20', [req.params.id]),
    ]);
    res.json({
      user: sanitizeUser(rows[0]),
      subscriptions: subs.rows,
      orders: orders.rows,
      history: history.rows,
    });
  }),
);

router.patch(
  '/users/:id',
  asyncHandler(async (req, res) => {
    const allowed = ['name', 'language', 'blocked'];
    const fields = [];
    const values = [];
    let i = 1;
    for (const key of allowed) {
      if (req.body[key] !== undefined) {
        fields.push(`${key} = $${i++}`);
        values.push(req.body[key]);
      }
    }
    if (!fields.length) return res.json({ ok: true });
    values.push(req.params.id);
    const { rows } = await q(
      `update users set ${fields.join(', ')} where id = $${i} returning *`,
      values,
    );
    if (!rows[0]) throw notFound('User not found');
    res.json({ user: sanitizeUser(rows[0]) });
  }),
);

router.post(
  '/users/:id/grant',
  asyncHandler(async (req, res) => {
    const platform = String(req.body?.platform || '');
    const days = Math.max(1, Math.min(365, Number(req.body?.days) || 0));
    if (!['rapido', 'uber', 'porter'].includes(platform) || !days) {
      throw bad('platform and days are required');
    }
    const { rows: users } = await q('select * from users where id = $1', [req.params.id]);
    if (!users[0]) throw notFound('User not found');
    const { rows: existing } = await q(
      `select ends_at from subscriptions where user_id = $1 and platform = $2 and ends_at > now()
       order by ends_at desc limit 1`,
      [req.params.id, platform],
    );
    const base = existing[0] ? new Date(existing[0].ends_at) : new Date();
    const endsAt = new Date(base.getTime() + days * 86400000);
    const { rows } = await q(
      `insert into subscriptions (user_id, platform, starts_at, ends_at)
       values ($1,$2,$3,$4) returning *`,
      [req.params.id, platform, base, endsAt],
    );
    res.json({ subscription: rows[0] });
  }),
);

router.get(
  '/orders',
  asyncHandler(async (req, res) => {
    const status = String(req.query.status || '').trim();
    const params = [];
    let where = '';
    if (status) {
      params.push(status);
      where = 'where o.status = $1';
    }
    params.push(Math.min(100, Number(req.query.limit) || 50));
    const { rows } = await q(
      `select o.*, u.name as user_name, u.phone as user_phone
       from orders o join users u on u.id = o.user_id
       ${where} order by o.created_at desc limit $${params.length}`,
      params,
    );
    res.json({ orders: rows });
  }),
);

router.post(
  '/orders/:id/approve',
  asyncHandler(async (req, res) => {
    const { rows } = await q('select * from orders where id = $1', [req.params.id]);
    const order = rows[0];
    if (!order) throw notFound('Order not found');
    if (order.status === 'paid') return res.json({ ok: true, alreadyPaid: true });
    await tx(async (client) => {
      await activateOrder(client, order, order.razorpay_payment_id || `manual_${order.utr || Date.now()}`);
    });
    const updated = await q('select * from orders where id = $1', [order.id]);
    res.json({ ok: true, order: updated.rows[0] });
  }),
);

router.post(
  '/orders/:id/reject',
  asyncHandler(async (req, res) => {
    const note = String(req.body?.note || 'Payment not received').slice(0, 300);
    const { rows } = await q(
      `update orders set status = 'rejected', admin_note = $1
       where id = $2 and status <> 'paid' returning *`,
      [note, req.params.id],
    );
    if (!rows[0]) throw bad('Order cannot be rejected');
    res.json({ ok: true, order: rows[0] });
  }),
);

router.get(
  '/plans',
  asyncHandler(async (req, res) => {
    const { rows } = await q('select * from plans order by platform, sort');
    res.json({ plans: rows });
  }),
);

router.post(
  '/plans',
  asyncHandler(async (req, res) => {
    const b = req.body || {};
    if (!b.platform || !b.code || !b.days || !b.price) throw bad('platform, code, days, price required');
    const { rows } = await q(
      `insert into plans (platform, code, days, label, price, mrp, badge, active, sort)
       values ($1,$2,$3,$4,$5,$6,$7,$8,$9) returning *`,
      [
        b.platform,
        b.code,
        b.days,
        b.label || `${b.days} Day Pass`,
        b.price,
        b.mrp || b.price,
        b.badge || null,
        b.active !== false,
        b.sort || 0,
      ],
    );
    res.status(201).json({ plan: rows[0] });
  }),
);

router.patch(
  '/plans/:id',
  asyncHandler(async (req, res) => {
    const allowed = ['label', 'price', 'mrp', 'badge', 'active', 'sort', 'days'];
    const fields = [];
    const values = [];
    let i = 1;
    for (const key of allowed) {
      if (req.body[key] !== undefined) {
        fields.push(`${key} = $${i++}`);
        values.push(req.body[key]);
      }
    }
    if (!fields.length) return res.json({ ok: true });
    values.push(req.params.id);
    const { rows } = await q(
      `update plans set ${fields.join(', ')} where id = $${i} returning *`,
      values,
    );
    res.json({ plan: rows[0] });
  }),
);

router.get(
  '/coupons',
  asyncHandler(async (req, res) => {
    const { rows } = await q('select * from coupons order by created_at desc');
    res.json({ coupons: rows });
  }),
);

router.post(
  '/coupons',
  asyncHandler(async (req, res) => {
    const b = req.body || {};
    if (!b.code || !b.value) throw bad('code and value required');
    const { rows } = await q(
      `insert into coupons (code, kind, value, max_uses, expires_at, platforms, active)
       values (upper($1),$2,$3,$4,$5,$6,$7)
       on conflict (code) do update set kind = excluded.kind, value = excluded.value,
         max_uses = excluded.max_uses, expires_at = excluded.expires_at,
         platforms = excluded.platforms, active = excluded.active
       returning *`,
      [
        b.code,
        b.kind === 'flat' ? 'flat' : 'percent',
        Number(b.value),
        Number(b.max_uses) || 0,
        b.expiresAt || null,
        Array.isArray(b.platforms) && b.platforms.length ? b.platforms : null,
        b.active !== false,
      ],
    );
    res.status(201).json({ coupon: rows[0] });
  }),
);

router.patch(
  '/coupons/:id',
  asyncHandler(async (req, res) => {
    const allowed = ['active', 'value', 'max_uses', 'expires_at'];
    const fields = [];
    const values = [];
    let i = 1;
    for (const key of allowed) {
      if (req.body[key] !== undefined) {
        fields.push(`${key} = $${i++}`);
        values.push(req.body[key]);
      }
    }
    if (!fields.length) return res.json({ ok: true });
    values.push(req.params.id);
    const { rows } = await q(
      `update coupons set ${fields.join(', ')} where id = $${i} returning *`,
      values,
    );
    res.json({ coupon: rows[0] });
  }),
);

router.get(
  '/settings',
  asyncHandler(async (req, res) => {
    const { rows } = await q('select key, value, updated_at from settings order by key');
    res.json({ settings: Object.fromEntries(rows.map((r) => [r.key, r.value])) });
  }),
);

router.put(
  '/settings',
  asyncHandler(async (req, res) => {
    const key = String(req.body?.key || '').trim();
    if (!key) throw bad('key required');
    await setSetting(key, req.body?.value ?? null);
    res.json({ ok: true });
  }),
);

router.get(
  '/support',
  asyncHandler(async (req, res) => {
    const { rows } = await q(
      `select u.id as user_id, u.name, u.phone,
              max(m.created_at) as last_at,
              count(m.id)::int as messages,
              (array_agg(m.body order by m.id desc))[1] as last_message
       from support_messages m join users u on u.id = m.user_id
       group by u.id order by last_at desc limit 60`,
    );
    res.json({ threads: rows });
  }),
);

router.get(
  '/support/:userId',
  asyncHandler(async (req, res) => {
    const { rows } = await q(
      `select id, role, body, created_at from support_messages
       where user_id = $1 order by id asc limit 300`,
      [req.params.userId],
    );
    res.json({ messages: rows });
  }),
);

router.post(
  '/support/:userId/reply',
  asyncHandler(async (req, res) => {
    const body = String(req.body?.body || '').trim();
    if (!body) throw bad('body required');
    const { rows } = await q(
      `insert into support_messages (user_id, role, body) values ($1,'admin',$2) returning *`,
      [req.params.userId, body.slice(0, 1200)],
    );
    res.status(201).json({ message: rows[0] });
  }),
);

export default router;
