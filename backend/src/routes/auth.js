import { Router } from 'express';
import bcrypt from 'bcryptjs';
import { q, tx } from '../db.js';
import {
  asyncHandler,
  bad,
  notFound,
  parse,
  randomCode,
  referralCode,
  sanitizeUser,
  schemas,
  signToken,
  normalizePhone,
} from '../lib.js';

const router = Router();

router.post(
  '/register',
  asyncHandler(async (req, res) => {
    const data = parse(schemas.register, req.body);
    const phone = normalizePhone(data.phone);
    if (phone.length !== 10) throw bad('Enter a valid 10 digit mobile number', 'phone_invalid');
    const email = data.email ? data.email.toLowerCase() : null;
    const passwordHash = await bcrypt.hash(data.password, 10);

    const dup = await q('select id from users where phone = $1 or (email is not null and email = $2)', [
      phone,
      email,
    ]);
    if (dup.rows.length) throw bad('Account already exists with this phone/email. Please login.', 'exists');

    let referrer = null;
    if (data.referralCode) {
      const ref = await q('select * from users where upper(referral_code) = upper($1)', [
        data.referralCode.trim(),
      ]);
      referrer = ref.rows[0] || null;
      if (!referrer) throw bad('Invalid referral code', 'referral_invalid');
    }

    const user = await tx(async (client) => {
      const { rows } = await client.query(
        `insert into users (name, email, phone, password_hash, language, referral_code, referred_by)
         values ($1,$2,$3,$4,$5,$6,$7) returning *`,
        [
          data.name,
          email,
          phone,
          passwordHash,
          data.language || 'en',
          referralCode(data.name),
          referrer ? referrer.id : null,
        ],
      );
      const created = rows[0];
      if (referrer) {
        await client.query(
          `insert into referrals (referrer_id, referred_id, bonus) values ($1,$2,$3)
           on conflict (referred_id) do nothing`,
          [referrer.id, created.id, 25],
        );
      }
      return created;
    });

    if (data.deviceId) {
      await q(
        `insert into devices (id, user_id, last_seen) values ($1,$2,now())
         on conflict (id) do update set user_id = excluded.user_id, last_seen = now()`,
        [data.deviceId, user.id],
      );
    }

    res.status(201).json({
      token: signToken({ sub: user.id, role: 'user' }),
      user: sanitizeUser(user),
    });
  }),
);

router.post(
  '/login',
  asyncHandler(async (req, res) => {
    const data = parse(schemas.login, req.body);
    const identifier = data.identifier.trim().toLowerCase();
    const isEmail = identifier.includes('@');
    const { rows } = await q(
      `select * from users where ${isEmail ? 'lower(email)' : 'phone'} = $1 limit 1`,
      [isEmail ? identifier : normalizePhone(identifier)],
    );
    const user = rows[0];
    if (!user) throw bad('Invalid login details', 'login_failed');
    if (user.blocked) throw bad('Account blocked. Please contact support.', 'blocked');
    const ok = await bcrypt.compare(data.password, user.password_hash);
    if (!ok) throw bad('Invalid login details', 'login_failed');
    res.json({ token: signToken({ sub: user.id, role: 'user' }), user: sanitizeUser(user) });
  }),
);

router.post(
  '/forgot',
  asyncHandler(async (req, res) => {
    const phone = normalizePhone(req.body?.phone);
    if (phone.length !== 10) throw bad('Enter a valid mobile number');
    const { rows } = await q('select id from users where phone = $1', [phone]);
    if (!rows[0]) throw notFound('No account found with this number');
    const code = String(100000 + Math.floor(Math.random() * 900000));
    await q(
      `insert into otps (phone, code, expires_at) values ($1,$2, now() + interval '10 minutes')`,
      [phone, code],
    );
    // Plug an SMS provider here. Until then, mock mode logs the code for ops
    // and only exposes it to API callers outside production.
    const mock = (process.env.MOCK_OTP || 'true') === 'true';
    if (mock) console.log(`[otp] ${phone} -> ${code}`);
    const devCode = mock && process.env.NODE_ENV !== 'production' ? code : undefined;
    res.json({ sent: true, devCode });
  }),
);

router.post(
  '/reset',
  asyncHandler(async (req, res) => {
    const phone = normalizePhone(req.body?.phone);
    const code = String(req.body?.code || '').trim();
    const password = String(req.body?.password || '');
    if (password.length < 6) throw bad('Password must be at least 6 characters');
    const { rows } = await q(
      `select * from otps where phone = $1 and code = $2 and used = false and expires_at > now()
       order by id desc limit 1`,
      [phone, code],
    );
    if (!rows[0]) throw bad('Invalid or expired OTP', 'otp_invalid');
    const hash = await bcrypt.hash(password, 10);
    await tx(async (client) => {
      await client.query('update users set password_hash = $1 where phone = $2', [hash, phone]);
      await client.query('update otps set used = true where id = $1', [rows[0].id]);
    });
    res.json({ ok: true });
  }),
);

export default router;
