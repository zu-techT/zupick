import { Router } from 'express';
import { q, getSetting } from '../db.js';
import { asyncHandler, parse, schemas, razorpayConfigured, bad } from '../lib.js';
import { requireUser } from '../auth.js';
import { couponDiscount } from '../lib.js';

const router = Router();

export const PLATFORM_META = [
  { id: 'rapido', name: 'Rapido', tagline: 'Bike taxi & auto', accent: '#FFCC00' },
  { id: 'uber', name: 'Uber', tagline: 'Cabs & moto', accent: '#4DA3FF' },
  { id: 'porter', name: 'Porter', tagline: 'Goods & parcels', accent: '#FF7A45' },
];

export const DURATION_DAYS = [1, 7, 15, 30];

router.get(
  '/config',
  asyncHandler(async (req, res) => {
    const [upi, support, app, announcement] = await Promise.all([
      getSetting('upi', {}),
      getSetting('support', {}),
      getSetting('app', {}),
      getSetting('announcement', null),
    ]);
    const { rows: plans } = await q(
      'select platform, code, days, label, price, mrp, badge from plans where active = true order by platform, sort',
    );
    res.json({
      brand: 'zupick',
      tagline: 'Auto-accept smarter. Earn more.',
      platforms: PLATFORM_META,
      durations: DURATION_DAYS,
      plans,
      upi,
      support,
      app,
      announcement,
      payments: {
        mode: razorpayConfigured() ? 'razorpay' : (process.env.PAYMENT_MODE || 'mock'),
        razorpayKeyId: razorpayConfigured() ? process.env.RAZORPAY_KEY_ID : null,
      },
      serverTime: new Date().toISOString(),
    });
  }),
);

router.get(
  '/plans',
  asyncHandler(async (req, res) => {
    const { rows } = await q(
      'select platform, code, days, label, price, mrp, badge from plans where active = true order by platform, sort',
    );
    res.json({ platforms: PLATFORM_META, plans: rows });
  }),
);

router.post(
  '/coupons/validate',
  asyncHandler(async (req, res) => {
    const code = String(req.body?.code || '').trim().toUpperCase();
    const planCode = String(req.body?.planCode || '').trim();
    if (!code) throw bad('Enter a coupon code');
    const { rows: plans } = await q('select * from plans where code = $1 and active = true', [planCode]);
    if (!plans[0]) throw bad('Plan not found');
    const { rows: coupons } = await q(
      `select * from coupons where upper(code) = $1 and active = true
       and (expires_at is null or expires_at > now())`,
      [code],
    );
    const coupon = coupons[0];
    if (!coupon) throw bad('Invalid or expired coupon', 'coupon_invalid');
    if (coupon.max_uses > 0 && coupon.uses >= coupon.max_uses) {
      throw bad('Coupon usage limit reached', 'coupon_exhausted');
    }
    if (coupon.platforms && coupon.platforms.length && !coupon.platforms.includes(plans[0].platform)) {
      throw bad('Coupon is not valid for this platform', 'coupon_platform');
    }
    const discount = couponDiscount(plans[0].price, coupon);
    res.json({
      code: coupon.code,
      kind: coupon.kind,
      value: coupon.value,
      discount,
      total: Math.max(0, plans[0].price - discount),
    });
  }),
);

router.get(
  '/me',
  requireUser,
  asyncHandler(async (req, res) => {
    const { getUserSubscriptions } = await import('../subscriptions.js');
    const subscriptions = await getUserSubscriptions(req.user.id);
    const { rows: earnings } = await q(
      `select coalesce(sum(amount),0)::int as total from earnings where user_id = $1 and status = 'credited'`,
      [req.user.id],
    );
    res.json({
      user: {
        id: req.user.id,
        name: req.user.name,
        email: req.user.email,
        phone: req.user.phone,
        language: req.user.language,
        referralCode: req.user.referral_code,
        createdAt: req.user.created_at,
      },
      subscriptions,
      activePasses: subscriptions.filter((s) => s.active).length,
      earnings: earnings[0]?.total || 0,
    });
  }),
);

router.patch(
  '/me',
  requireUser,
  asyncHandler(async (req, res) => {
    const data = parse(schemas.profilePatch, req.body);
    const fields = [];
    const values = [];
    let i = 1;
    if (data.name !== undefined) {
      fields.push(`name = $${i++}`);
      values.push(data.name);
    }
    if (data.email !== undefined) {
      fields.push(`email = $${i++}`);
      values.push(data.email ? data.email.toLowerCase() : null);
    }
    if (data.language !== undefined) {
      fields.push(`language = $${i++}`);
      values.push(data.language);
    }
    if (!fields.length) return res.json({ ok: true });
    values.push(req.user.id);
    const { rows } = await q(
      `update users set ${fields.join(', ')} where id = $${i} returning *`,
      values,
    );
    res.json({
      user: {
        id: rows[0].id,
        name: rows[0].name,
        email: rows[0].email,
        phone: rows[0].phone,
        language: rows[0].language,
        referralCode: rows[0].referral_code,
      },
    });
  }),
);

export default router;
