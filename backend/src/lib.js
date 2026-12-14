import crypto from 'node:crypto';
import jwt from 'jsonwebtoken';
import { z } from 'zod';

export const JWT_SECRET = process.env.JWT_SECRET || 'dev-only-change-me';
export const JWT_TTL = process.env.JWT_TTL || '30d';
export const PAYMENT_MODE = (process.env.PAYMENT_MODE || 'mock').toLowerCase();
export const WEB_URL =
  process.env.APP_BASE_URL || process.env.PUBLIC_URL || 'http://localhost:8080';

export class HttpError extends Error {
  constructor(status, message, code) {
    super(message);
    this.status = status;
    this.code = code || 'error';
  }
}

export const bad = (msg, code = 'bad_request') => new HttpError(400, msg, code);
export const unauthorized = (msg = 'Login required') => new HttpError(401, msg, 'unauthorized');
export const forbidden = (msg = 'Not allowed') => new HttpError(403, msg, 'forbidden');
export const notFound = (msg = 'Not found') => new HttpError(404, msg, 'not_found');

export function signToken(payload, opts = {}) {
  return jwt.sign(payload, JWT_SECRET, { expiresIn: opts.expiresIn || JWT_TTL });
}

export function verifyToken(token) {
  try {
    return jwt.verify(token, JWT_SECRET);
  } catch (_) {
    return null;
  }
}

export function randomCode(len = 6) {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let out = '';
  for (let i = 0; i < len; i += 1) out += alphabet[crypto.randomInt(alphabet.length)];
  return out;
}

export function referralCode(name = 'ZUPICK') {
  const base = name.replace(/[^a-zA-Z]/g, '').slice(0, 5).toUpperCase() || 'ZUPICK';
  return `${base}${randomCode(4)}`;
}

export function normalizePhone(input) {
  const digits = String(input || '').replace(/\D/g, '');
  if (digits.length === 10) return digits;
  if (digits.length > 10) return digits.slice(-10);
  return digits;
}

export function nowIso() {
  return new Date().toISOString();
}

export function num(v, fallback = 0) {
  const n = Number(v);
  return Number.isFinite(n) ? n : fallback;
}

export function sanitizeUser(row) {
  if (!row) return null;
  return {
    id: row.id,
    name: row.name,
    email: row.email,
    phone: row.phone,
    language: row.language,
    referralCode: row.referral_code,
    referredBy: row.referred_by,
    blocked: row.blocked,
    createdAt: row.created_at,
  };
}

export function asyncHandler(fn) {
  return (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);
}

export function parse(schema, data) {
  const result = schema.safeParse(data);
  if (!result.success) {
    const first = result.error.issues[0];
    throw bad(first ? `${first.path.join('.') || 'body'}: ${first.message}` : 'Invalid request');
  }
  return result.data;
}

export const schemas = {
  register: z.object({
    name: z.string().trim().min(2).max(60),
    email: z.string().trim().email().optional().or(z.literal('')),
    phone: z.string().trim().min(10).max(15),
    password: z.string().min(6).max(72),
    language: z.string().max(8).default('en'),
    referralCode: z.string().trim().max(16).optional().or(z.literal('')),
    deviceId: z.string().max(80).optional(),
  }),
  login: z.object({
    identifier: z.string().trim().min(3),
    password: z.string().min(1),
  }),
  profilePatch: z.object({
    name: z.string().trim().min(2).max(60).optional(),
    email: z.string().trim().email().optional().or(z.literal('')),
    language: z.string().max(8).optional(),
  }),
  order: z.object({
    platform: z.enum(['rapido', 'uber', 'porter']),
    planCode: z.string().min(2).max(40),
    method: z.enum(['razorpay', 'upi']).default('upi'),
    couponCode: z.string().trim().max(24).optional().or(z.literal('')),
  }),
  verify: z.object({
    razorpay_payment_id: z.string().min(3),
    razorpay_signature: z.string().min(3),
  }),
  utr: z.object({
    utr: z.string().trim().regex(/^[A-Za-z0-9]{6,24}$/, 'Enter a valid 12 digit UTR / reference id'),
  }),
  historyItems: z.object({
    items: z
      .array(
        z.object({
          platform: z.string().max(20),
          outcome: z.enum(['accepted', 'rejected', 'auto_reject']).default('accepted'),
          fare: z.number().optional().nullable(),
          pickup: z.string().max(160).optional().nullable(),
          dropoff: z.string().max(160).optional().nullable(),
          pickupKm: z.number().optional().nullable(),
          dropKm: z.number().optional().nullable(),
          externalId: z.string().max(120).optional().nullable(),
          createdAt: z.string().datetime().optional(),
        }),
      )
      .max(100),
  }),
  supportMessage: z.object({
    body: z.string().trim().min(1).max(1200),
  }),
  device: z.object({
    deviceId: z.string().min(4).max(80),
    model: z.string().max(80).optional(),
    os: z.string().max(40).optional(),
    appVersion: z.string().max(30).optional(),
  }),
};

export function razorpayConfigured() {
  return Boolean(process.env.RAZORPAY_KEY_ID && process.env.RAZORPAY_KEY_SECRET);
}

export async function razorpayRequest(path, { method = 'GET', body } = {}) {
  const key = process.env.RAZORPAY_KEY_ID;
  const secret = process.env.RAZORPAY_KEY_SECRET;
  if (!key || !secret) throw new HttpError(503, 'Razorpay is not configured', 'razorpay_missing');
  const res = await fetch(`https://api.razorpay.com/v1${path}`, {
    method,
    headers: {
      Authorization: `Basic ${Buffer.from(`${key}:${secret}`).toString('base64')}`,
      'Content-Type': 'application/json',
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new HttpError(502, data?.error?.description || 'Razorpay request failed', 'razorpay_error');
  }
  return data;
}

export function verifyRazorpaySignature(orderId, paymentId, signature) {
  const secret = process.env.RAZORPAY_KEY_SECRET || '';
  const expected = crypto
    .createHmac('sha256', secret)
    .update(`${orderId}|${paymentId}`)
    .digest('hex');
  try {
    return crypto.timingSafeEqual(Buffer.from(expected), Buffer.from(signature));
  } catch (_) {
    return false;
  }
}

export function verifyWebhookSignature(rawBody, signature) {
  const secret = process.env.RAZORPAY_WEBHOOK_SECRET || '';
  if (!secret || !signature) return false;
  const expected = crypto.createHmac('sha256', secret).update(rawBody).digest('hex');
  try {
    return crypto.timingSafeEqual(Buffer.from(expected), Buffer.from(signature));
  } catch (_) {
    return false;
  }
}

export function couponDiscount(price, coupon) {
  if (!coupon) return 0;
  if (coupon.kind === 'percent') {
    return Math.min(price, Math.round((price * coupon.value) / 100));
  }
  return Math.min(price, coupon.value);
}

export function upiIntent({ upiId, name, amount, note }) {
  const params = new URLSearchParams({
    pa: upiId,
    pn: name,
    am: String(amount),
    cu: 'INR',
    tn: note,
  });
  return `upi://pay?${params.toString()}`;
}
