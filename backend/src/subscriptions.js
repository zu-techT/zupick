import { getSetting } from './db.js';
import { q } from './db.js';

export async function getUserSubscriptions(userId) {
  const { rows } = await q(
    `select distinct on (platform) platform, starts_at, ends_at, order_id
     from subscriptions
     where user_id = $1
     order by platform, ends_at desc`,
    [userId],
  );
  const now = Date.now();
  return ['rapido', 'uber', 'porter'].map((platform) => {
    const row = rows.find((r) => r.platform === platform);
    const endsAt = row ? new Date(row.ends_at) : null;
    const active = Boolean(endsAt && endsAt.getTime() > now);
    return {
      platform,
      active,
      startsAt: row ? row.starts_at : null,
      endsAt: row ? row.ends_at : null,
      msLeft: active ? endsAt.getTime() - now : 0,
      orderId: row ? row.order_id : null,
    };
  });
}

/**
 * Activate a paid order: extends an existing pass for that platform, or starts a new one.
 * Must be called inside a transaction (client is a pg client).
 */
export async function activateOrder(client, order, paymentRef = null) {
  const { rows: existing } = await client.query(
    `select ends_at from subscriptions
     where user_id = $1 and platform = $2 and ends_at > now()
     order by ends_at desc limit 1`,
    [order.user_id, order.platform],
  );

  const base = existing[0] ? new Date(existing[0].ends_at) : new Date();
  const endsAt = new Date(base.getTime() + Number(order.days) * 24 * 60 * 60 * 1000);

  await client.query(
    `update orders set status = 'paid', paid_at = now(),
       razorpay_payment_id = coalesce($2, razorpay_payment_id)
     where id = $1 and status <> 'paid'`,
    [order.id, paymentRef],
  );

  const { rows: subs } = await client.query(
    `insert into subscriptions (user_id, platform, order_id, starts_at, ends_at)
     values ($1,$2,$3,$4,$5) returning *`,
    [order.user_id, order.platform, order.id, base, endsAt],
  );

  if (order.coupon_code) {
    await client.query('update coupons set uses = uses + 1 where code = $1', [order.coupon_code]);
  }

  // First successful purchase from a referred user credits the referrer once.
  const { rows: refs } = await client.query(
    `select * from referrals where referred_id = $1 and status = 'pending' limit 1`,
    [order.user_id],
  );
  if (refs[0]) {
    const bonus = Number(refs[0].bonus) || (await getSetting('referralBonus', 25));
    await client.query(`update referrals set status = 'credited' where id = $1`, [refs[0].id]);
    await client.query(
      `insert into earnings (user_id, kind, amount, status, note)
       values ($1, 'referral', $2, 'credited', $3)`,
      [refs[0].referrer_id, bonus, `Referral bonus for user ${order.user_id.slice(0, 8)}`],
    );
  }

  return subs[0];
}
