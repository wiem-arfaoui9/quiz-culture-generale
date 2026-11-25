// Configuration centralisée, lue depuis les variables d'environnement (fichier .env).
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '..', '..', '.env') });

const env = process.env;
const int = (v, def) => {
  const n = Number.parseInt(v, 10);
  return Number.isFinite(n) ? n : def;
};
const bool = (v, def) => (v === undefined || v === '' ? def : ['1', 'true', 'yes', 'on'].includes(String(v).toLowerCase()));

const DEFAULT_SECRETS = new Set(['', 'change-me-please', 'dev-secret', 'secret']);

const config = {
  env: env.NODE_ENV || 'development',
  isProduction: env.NODE_ENV === 'production',
  port: int(env.PORT, 3000),
  host: env.HOST || '0.0.0.0',
  trustProxy: bool(env.TRUST_PROXY, false),
  corsOrigins: (env.CORS_ORIGIN || '*').split(',').map((s) => s.trim()).filter(Boolean),

  db: {
    host: env.DB_HOST || 'localhost',
    port: int(env.DB_PORT, 3306),
    user: env.DB_USER || 'root',
    password: env.DB_PASSWORD || '',
    name: env.DB_NAME || 'quizmaster',
    connectionLimit: int(env.DB_CONNECTION_LIMIT, 10),
  },

  jwt: {
    secret: env.JWT_SECRET || '',
    expiresIn: env.JWT_EXPIRES_IN || '7d',
  },

  admin: {
    username: env.ADMIN_USER || 'admin',
    password: env.ADMIN_PASSWORD || 'Admin123',
  },

  seedDemo: bool(env.SEED_DEMO, true),

  game: {
    questionsPerLevel: int(env.QUESTIONS_PER_LEVEL, 10),
    // secondes accordées par question, selon le niveau
    timeLimits: { 1: int(env.TIME_LIMIT_LEVEL1, 20), 2: int(env.TIME_LIMIT_LEVEL2, 25), 3: int(env.TIME_LIMIT_LEVEL3, 30) },
    graceMs: int(env.TIME_GRACE_MS, 2000), // tolérance réseau
    pointsPerLevel: 10, // une bonne réponse rapporte 10 x niveau
    passRatio: 0.6, // 60 % de bonnes réponses pour réussir un niveau
    startHints: 3,
    maxLevel: 3,
    idleTimeoutMs: int(env.GAME_IDLE_TIMEOUT_MIN, 30) * 60 * 1000,
  },

  rateLimit: {
    authWindowMs: int(env.AUTH_RATE_WINDOW_MIN, 15) * 60 * 1000,
    authMax: int(env.AUTH_RATE_MAX, 20),
  },
};

/** Refuse un secret JWT faible en production, avertit en développement. */
function checkSecrets() {
  const weak = DEFAULT_SECRETS.has(config.jwt.secret) || config.jwt.secret.length < 32;
  if (weak && config.isProduction) {
    throw new Error('JWT_SECRET doit contenir au moins 32 caractères aléatoires en production.');
  }
  if (weak) {
    if (!config.jwt.secret) config.jwt.secret = 'dev-only-secret-not-for-production-use';
    console.warn('[sécurité] JWT_SECRET faible : acceptable en local, à changer avant la mise en ligne.');
  }
}

module.exports = { config, checkSecrets };
