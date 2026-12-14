import 'dotenv/config';
import { migrate, pool } from './db.js';

const run = async () => {
  await migrate();
  console.log('[seed] done');
  await pool.end();
};

run().catch((err) => {
  console.error('[seed] failed', err);
  process.exit(1);
});
