import { Router } from 'express';
import { q, tx, getSetting } from '../db.js';
import {
  asyncHandler,
  bad,
  notFound,
  parse,
  schemas,
  razorpayConfigured,
  razorpayRequest,
  verifyRazorpaySignature,
  verifyWebhookSignature,
  couponDiscount,
  upiIntent,
  WEB_URL,
  PAYMENT_MODE,
} from '../lib.js';
import { requireUser } from '../auth.js';
import { activateOrder, getUserSubscriptions } from '../subscriptions.js';

const router = Router();

async function loadCoupon(code, plan) {
  if (!code) return null;
  const { rows } = await q(
    `select * from coupons where upper(code) = upper($1) and active = true
     and (expires_at is null or expires_at > now())`,
    [code],
  );
  const coupon = rows[0];
  if (!coupon) throw bad('Invalid or expired coupon', 'coupon_invalid');
  if (coupon.max_uses > 0 && coupon.uses >= coupon.max_uses) {
    throw bad('Coupon usage limit reached', 'coupon_exhausted');
  }
  if (coupon.platforms && coupon.platforms.length && !coupon.platforms.includes(plan.platform)) {
    throw bad('Coupon not valid for this platform', 'coupon_platform');
  }
  return coupon;
}

router.get(
  '/orders',
  requireUser,
  asyncHandler(async (req, res) => {
    const { rows } = await q(
      `select id, platform, plan_code, days, amount, discount, total, coupon_code,
              method, status, utr, admin_note, created_at, paid_at
       from orders where user_id = $1 order by created_at desc limit 50`,
      [req.user.id],
    );
    res.json({ orders: rows });
  }),
);

router.get(
  '/orders/:id',
  requireUser,
  asyncHandler(async (req, res) => {
    const { rows } = await q('select * from orders where id = $1 and user_id = $2', [
      req.params.id,
      req.user.id,
    ]);
    if (!rows[0]) throw notFound('Order not found');
    const order = rows[0];
    res.json({
      order: {
        id: order.id,
        platform: order.platform,
        planCode: order.plan_code,
        days: order.days,
        amount: order.amount,
        discount: order.discount,
        total: order.total,
        couponCode: order.coupon_code,
        method: order.method,
        status: order.status,
        utr: order.utr,
        createdAt: order.created_at,
        paidAt: order.paid_at,
        paymentRef: order.razorpay_payment_id,
      },
      checkout: {
        url: `${WEB_URL}/checkout?order=${order.id}`,
        upiIntent: upiIntent({
          upiId: (await getSetting('upi', {})).id || 'zupick@ybl',
          name: (await getSetting('upi', {})).name || 'ZUPICK',
          amount: order.total,
          note: `ZUPICK ${order.platform} ${order.days}d ${order.id.slice(0, 8)}`,
        }),
        razorpayOrderId: order.razorpay_order_id,
        razorpayKeyId: razorpayConfigured() ? process.env.RAZORPAY_KEY_ID : null,
      },
    });
  }),
);

router.post(
  '/orders',
  requireUser,
  asyncHandler(async (req, res) => {
    const data = parse(schemas.order, req.body);
    const { rows: plans } = await q(
      'select * from plans where code = $1 and platform = $2 and active = true',
      [data.planCode, data.platform],
    );
    const plan = plans[0];
    if (!plan) throw bad('Selected plan is not available', 'plan_missing');

    const coupon = await loadCoupon(data.couponCode, plan);
    const discount = couponDiscount(plan.price, coupon);
    const total = Math.max(0, plan.price - discount);

    let razorpayOrderId = null;
    if (data.method === 'razorpay' && total > 0) {
      if (!razorpayConfigured()) {
        throw bad('Online payment is not configured yet. Choose UPI / QR.', 'razorpay_missing');
      }
      const rzp = await razorpayRequest('/orders', {
        method: 'POST',
        body: {
          amount: total * 100,
          currency: 'INR',
          receipt: `zp_${Date.now()}`,
          notes: { userId: req.user.id, platform: plan.platform, plan: plan.code },
        },
      });
      razorpayOrderId = rzp.id;
    }

    const { rows } = await q(
      `insert into orders (user_id, plan_code, platform, days, amount, discount, total,
        coupon_code, method, status, razorpay_order_id)
       values ($1,$2,$3,$4,$5,$6,$7,$8,$9,'pending',$10) returning *`,
      [
        req.user.id,
        plan.code,
        plan.platform,
        plan.days,
        plan.price,
        discount,
        total,
        coupon ? coupon.code : null,
        data.method,
        razorpayOrderId,
      ],
    );
    const order = rows[0];
    const upi = await getSetting('upi', {});

    res.status(201).json({
      order: {
        id: order.id,
        platform: order.platform,
        planCode: order.plan_code,
        days: order.days,
        amount: order.amount,
        discount: order.discount,
        total: order.total,
        couponCode: order.coupon_code,
        method: order.method,
        status: order.status,
        createdAt: order.created_at,
      },
      checkout: {
        url: `${WEB_URL}/checkout?order=${order.id}`,
        upiIntent: upiIntent({
          upiId: upi.id || 'zupick@ybl',
          name: upi.name || 'ZUPICK',
          amount: order.total,
          note: `ZUPICK ${order.platform} ${order.days}d ${order.id.slice(0, 8)}`,
        }),
        razorpayOrderId,
        razorpayKeyId: razorpayConfigured() ? process.env.RAZORPAY_KEY_ID : null,
      },
    });
  }),
);

router.post(
  '/orders/:id/utr',
  requireUser,
  asyncHandler(async (req, res) => {
    const data = parse(schemas.utr, req.body);
    const { rows } = await q(
      `update orders set utr = $1, status = 'pending_review'
       where id = $2 and user_id = $3 and status in ('pending','pending_review')
       returning *`,
      [data.utr.toUpperCase(), req.params.id, req.user.id],
    );
    if (!rows[0]) throw bad('Order is not awaiting payment', 'order_state');
    res.json({ ok: true, order: { id: rows[0].id, status: rows[0].status, utr: rows[0].utr } });
  }),
);

router.post(
  '/orders/:id/verify',
  requireUser,
  asyncHandler(async (req, res) => {
    const data = parse(schemas.verify, req.body);
    const { rows } = await q('select * from orders where id = $1 and user_id = $2', [
      req.params.id,
      req.user.id,
    ]);
    const order = rows[0];
    if (!order) throw notFound('Order not found');
    if (order.status === 'paid') return res.json({ ok: true, alreadyPaid: true });
    if (!order.razorpay_order_id) throw bad('Online payment not started for this order');

    if (!verifyRazorpaySignature(order.razorpay_order_id, data.razorpay_payment_id, data.razorpay_signature)) {
      throw bad('Payment signature verification failed', 'signature_invalid');
    }
    await tx(async (client) => {
      await activateOrder(client, order, data.razorpay_payment_id);
    });
    const subscriptions = await getUserSubscriptions(req.user.id);
    res.json({ ok: true, subscriptions });
  }),
);

router.post(
  '/orders/:id/mock-pay',
  requireUser,
  asyncHandler(async (req, res) => {
    if (PAYMENT_MODE !== 'mock' && process.env.ALLOW_MOCK_PAY !== 'true') {
      throw bad('Mock payments are disabled', 'mock_disabled');
    }
    const { rows } = await q('select * from orders where id = $1 and user_id = $2', [
      req.params.id,
      req.user.id,
    ]);
    const order = rows[0];
    if (!order) throw notFound('Order not found');
    if (order.status === 'paid') return res.json({ ok: true, alreadyPaid: true });
    await tx(async (client) => {
      await activateOrder(client, order, `mock_${Date.now()}`);
    });
    const subscriptions = await getUserSubscriptions(req.user.id);
    res.json({ ok: true, mock: true, subscriptions });
  }),
);

export default router;

/** Razorpay webhook is mounted separately (needs the raw body). */
export async function razorpayWebhook(req, res) {
  const signature = req.headers['x-razorpay-signature'];
  if (!verifyWebhookSignature(req.body, signature)) {
    return res.status(400).json({ error: 'invalid signature' });
  }
  let event;
  try {
    event = JSON.parse(req.body.toString('utf8'));
  } catch (_) {
    return res.status(400).json({ error: 'invalid payload' });
  }
  const entity = event?.payload?.payment?.entity;
  const orderId = entity?.order_id;
  if (!orderId) return res.json({ ok: true, ignored: true });

  const { rows } = await q('select * from orders where razorpay_order_id = $1', [orderId]);
  const order = rows[0];
  if (!order) return res.json({ ok: true, ignored: true });

  if (['payment.captured', 'order.paid'].includes(event.event) && order.status !== 'paid') {
    await tx(async (client) => {
      await activateOrder(client, order, entity?.id || null);
    });
  }
  if (event.event === 'payment.failed' && order.status === 'pending') {
    await q(`update orders set status = 'rejected', admin_note = 'Payment failed' where id = $1`, [
      order.id,
    ]);
  }
  return res.json({ ok: true });
}
