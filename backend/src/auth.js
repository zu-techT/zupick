import { q } from './db.js';
import { verifyToken, unauthorized, forbidden } from './lib.js';

function bearer(req) {
  const header = req.headers.authorization || '';
  return header.startsWith('Bearer ') ? header.slice(7).trim() : '';
}

export async function requireUser(req, res, next) {
  const payload = verifyToken(bearer(req));
  if (!payload || payload.role !== 'user') return next(unauthorized());
  const { rows } = await q('select * from users where id = $1', [payload.sub]);
  const user = rows[0];
  if (!user) return next(unauthorized('Account not found'));
  if (user.blocked) return next(forbidden('Account blocked. Please contact support.'));
  req.user = user;
  return next();
}

export async function requireAdmin(req, res, next) {
  const payload = verifyToken(bearer(req));
  if (!payload || payload.role !== 'admin') return next(unauthorized('Admin login required'));
  req.admin = { email: payload.email || 'admin' };
  return next();
}
