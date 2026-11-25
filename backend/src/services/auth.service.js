const bcrypt = require('bcryptjs');
const db = require('../db');
const { config } = require('../config');
const { signToken } = require('../middleware/auth');
const { badRequest, unauthorized, conflict, notFound, toIso } = require('../utils/http');

// hash factice : la vérification prend le même temps que l'utilisateur existe ou non
const DUMMY_HASH = bcrypt.hashSync('timing-safe-dummy-password', 10);

const publicUser = (u) => ({ id: u.id, username: u.username, role: u.role, createdAt: toIso(u.created_at) });

async function register(username, password) {
  if (username.toLowerCase() === config.admin.username.toLowerCase()) {
    throw badRequest("Ce nom d'utilisateur est réservé.");
  }
  const existing = await db.query('SELECT id FROM users WHERE LOWER(username) = LOWER(?)', [username]);
  if (existing.length) throw conflict("Ce nom d'utilisateur existe déjà.");

  const hash = await bcrypt.hash(password, 10);
  let r;
  try {
    r = await db.query('INSERT INTO users (username, password_hash, role) VALUES (?, ?, ?)', [username, hash, 'User']);
  } catch (e) {
    if (e.code === 'ER_DUP_ENTRY') throw conflict("Ce nom d'utilisateur existe déjà.");
    throw e;
  }
  const [u] = await db.query('SELECT id, username, role, created_at FROM users WHERE id = ?', [r.insertId]);
  return { token: signToken(u), user: publicUser(u) };
}

async function login(username, password) {
  const [u] = await db.query('SELECT * FROM users WHERE username = ?', [username]);
  const ok = await bcrypt.compare(password, u ? u.password_hash : DUMMY_HASH);
  if (!u || !ok) throw unauthorized("Nom d'utilisateur ou mot de passe incorrect.");
  return { token: signToken(u), user: publicUser(u) };
}

async function me(userId) {
  const [u] = await db.query('SELECT id, username, role, created_at FROM users WHERE id = ?', [userId]);
  if (!u) throw notFound('Compte introuvable.');
  return publicUser(u);
}

async function changePassword(userId, current, next) {
  const [u] = await db.query('SELECT password_hash FROM users WHERE id = ?', [userId]);
  if (!u || !(await bcrypt.compare(current, u.password_hash))) throw badRequest('Mot de passe actuel incorrect.');
  if (current === next) throw badRequest("Le nouveau mot de passe doit être différent de l'ancien.");
  await db.query('UPDATE users SET password_hash = ? WHERE id = ?', [await bcrypt.hash(next, 10), userId]);
}

module.exports = { register, login, me, changePassword };
