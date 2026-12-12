const { pool, waitForDb } = require('./pool');

const LOCK_KEY = 424242;
const SEED_ITEMS = ['First item', 'Second item', 'Third item'];

async function migrate() {
  await waitForDb();

  const client = await pool.connect();
  try {
    await client.query('SELECT pg_advisory_lock($1)', [LOCK_KEY]);

    await client.query(`
      CREATE TABLE IF NOT EXISTS items (
        id BIGSERIAL PRIMARY KEY,
        name VARCHAR(120) NOT NULL,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )
    `);

    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_items_created_at
      ON items (created_at DESC)
    `);

    const { rows } = await client.query('SELECT COUNT(*)::int AS count FROM items');
    if (rows[0].count === 0) {
      for (const name of SEED_ITEMS) {
        await client.query('INSERT INTO items (name) VALUES ($1)', [name]);
      }
      console.log(`Seeded ${SEED_ITEMS.length} items`);
    }

    console.log('Database migration complete');
  } finally {
    await client.query('SELECT pg_advisory_unlock($1)', [LOCK_KEY]).catch(() => {});
    client.release();
  }
}

migrate()
  .then(() => pool.end())
  .catch(async (err) => {
    console.error('Migration failed:', err.message);
    await pool.end().catch(() => {});
    process.exit(1);
  });
