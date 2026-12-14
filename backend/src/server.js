import 'dotenv/config';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import express from 'express';
import cors from 'cors';
import { migrate, pool, q } from './db.js';
import { HttpError } from './lib.js';
import authRoutes from './routes/auth.js';
import catalogRoutes from './routes/catalog.js';
import orderRoutes, { razorpayWebhook } from './routes/orders.js';
import userRoutes from './routes/user.js';
import adminRoutes from './routes/admin.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const WEB_DIR = process.env.WEB_DIR || path.resolve(__dirname, '../../web');
const PORT = Number(process.env.PORT || 8080);

const app = express();
app.set('trust proxy', 1);
app.disable('x-powered-by');

app.use(cors({ origin: true, credentials: true }));

// Razorpay webhook needs the untouched raw body for signature verification.
app.post('/api/v1/payments/razorpay/webhook', express.raw({ type: '*/*', limit: '1mb' }), razorpayWebhook);

app.use(express.json({ limit: '1mb' }));
app.use((req, res, next) => {
  const start = Date.now();
  res.on('finish', () => {
    if (req.path.startsWith('/api')) {
      console.log(`${req.method} ${req.originalUrl} ${res.statusCode} ${Date.now() - start}ms`);
    }
  });
  next();
});

app.get('/api/health', async (req, res) => {
  try {
    await q('select 1');
    res.json({ ok: true, service: 'zupick-api', time: new Date().toISOString() });
  } catch (err) {
    res.status(503).json({ ok: false, error: err.message });
  }
});

app.use('/api/v1/auth', authRoutes);
app.use('/api/v1', catalogRoutes);
app.use('/api/v1', userRoutes);
app.use('/api/v1', orderRoutes);
app.use('/api/v1/admin', adminRoutes);

app.use(
  express.static(WEB_DIR, {
    extensions: ['html'],
    setHeaders(res, filePath) {
      if (filePath.endsWith('.html')) res.setHeader('Cache-Control', 'no-cache');
    },
  }),
);

app.get('/', (req, res) => res.sendFile(path.join(WEB_DIR, 'index.html')));
app.use((req, res) => {
  if (req.path.startsWith('/api')) {
    return res.status(404).json({ error: 'Route not found', code: 'not_found' });
  }
  return res.status(404).sendFile(path.join(WEB_DIR, '404.html'), (err) => {
    if (err) res.status(404).send('Not found');
  });
});

// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  if (err instanceof HttpError) {
    return res.status(err.status).json({ error: err.message, code: err.code });
  }
  console.error('[api] unhandled', err);
  return res.status(500).json({ error: 'Something went wrong. Please try again.', code: 'server_error' });
});

async function start() {
  try {
    await migrate();
  } catch (err) {
    console.error('[db] migration failed:', err.message);
  }
  app.listen(PORT, '0.0.0.0', () => {
    console.log(`[zupick] listening on http://0.0.0.0:${PORT}`);
    console.log(`[zupick] web root: ${WEB_DIR}`);
    if (!process.env.RAZORPAY_KEY_ID) {
      console.log('[zupick] Razorpay keys missing — running in UPI/manual mode');
    }
  });
}

start();

const shutdown = async () => {
  console.log('[zupick] shutting down');
  await pool.end().catch(() => {});
  process.exit(0);
};
process.on('SIGTERM', shutdown);
process.on('SIGINT', shutdown);
