const path = require('path');
const express = require('express');
const helmet = require('helmet');
const config = require('./config');
const { pool, query } = require('./db/pool');

const app = express();

app.set('trust proxy', true);
app.set('view engine', 'ejs');
app.set('views', path.join(__dirname, 'views'));

// CSP is disabled only because this small page is plain HTML/CSS/JS.
app.use(helmet({ contentSecurityPolicy: false }));
app.use(express.urlencoded({ extended: false, limit: '16kb' }));
app.use(express.json({ limit: '16kb' }));
app.use('/static', express.static(path.join(__dirname, 'public'), { maxAge: '1d' }));

app.get('/health', (req, res) => {
  res.json({ status: 'ok', version: config.version, uptime: process.uptime() });
});

app.get('/ready', async (req, res) => {
  try {
    await query('SELECT 1');
    res.json({ status: 'ready' });
  } catch (err) {
    res.status(503).json({ status: 'not-ready', error: err.message });
  }
});

app.get('/', async (req, res, next) => {
  try {
    const { rows } = await query(
      'SELECT id, name, created_at FROM items ORDER BY created_at DESC, id DESC LIMIT 100',
    );
    res.render('index', { items: rows, version: config.version });
  } catch (err) {
    next(err);
  }
});

app.post('/items', async (req, res, next) => {
  const name = typeof req.body.name === 'string' ? req.body.name.trim() : '';

  if (!name || name.length > 120) {
    return res.status(400).render('error', {
      message: 'A name is required and must be 120 characters or fewer.',
      version: config.version,
    });
  }

  try {
    await query('INSERT INTO items (name) VALUES ($1)', [name]);
    return res.redirect(303, '/');
  } catch (err) {
    return next(err);
  }
});

app.get('/api/items', async (req, res, next) => {
  try {
    const { rows } = await query(
      'SELECT id, name, created_at FROM items ORDER BY id DESC LIMIT 100',
    );
    res.json(rows);
  } catch (err) {
    next(err);
  }
});

app.use((req, res) => {
  if (req.path.startsWith('/api/')) {
    return res.status(404).json({ error: 'Not found' });
  }
  return res.status(404).render('error', { message: 'Page not found.', version: config.version });
});

// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  console.error(err);
  if (req.path.startsWith('/api/')) {
    return res.status(500).json({ error: 'Internal server error' });
  }
  return res.status(500).render('error', {
    message: 'Internal server error.',
    version: config.version,
  });
});

const server = app.listen(config.port, () => {
  console.log(`App v${config.version} listening on port ${config.port}`);
});

function shutdown(signal) {
  console.log(`${signal} received, shutting down`);
  server.close(async () => {
    await pool.end().catch(() => {});
    process.exit(0);
  });
  setTimeout(() => process.exit(1), 10000).unref();
}

['SIGTERM', 'SIGINT'].forEach((signal) => {
  process.on(signal, () => shutdown(signal));
});
