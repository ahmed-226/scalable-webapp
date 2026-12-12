const fs = require('fs');

// RDS PostgreSQL 15+ forces TLS by default (rds.force_ssl=1). Verification is
// on by default; DB_SSL_CA points at a CA bundle when the server certificate
// is not issued by a CA in Node's built-in trust store (Amazon RDS).
function databaseSsl() {
  if (process.env.DB_SSL !== 'true') return false;

  const options = { rejectUnauthorized: true };
  if (process.env.DB_SSL_CA) {
    options.ca = fs.readFileSync(process.env.DB_SSL_CA);
  }
  return options;
}

const config = {
  port: Number(process.env.PORT || 3000),
  version: process.env.APP_VERSION || 'dev',
  db: {
    host: process.env.DB_HOST || 'localhost',
    port: Number(process.env.DB_PORT || 5432),
    database: process.env.DB_NAME || 'appdb',
    user: process.env.DB_USER || 'appuser',
    password: process.env.DB_PASSWORD || '',
    max: Number(process.env.DB_POOL_SIZE || 10),
    idleTimeoutMillis: 30000,
    connectionTimeoutMillis: 5000,
    ssl: databaseSsl(),
  },
};

module.exports = config;
