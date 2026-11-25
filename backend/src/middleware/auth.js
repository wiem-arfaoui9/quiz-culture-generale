// Authentification JWT + contrôle des rôles.
const jwt = require('jsonwebtoken');
const db = require('../db');
const { config } = require('../config');
const { unauthorized, forbidden, asyncHandler } = require('../utils/http');

function signToken(user) {
  return jwt.sign({ sub: user.id, username: user.username, role: user.role }, config.jwt.secret, {
    expiresIn: config.jwt.expiresIn,
    algorithm: 'HS256',
  });
}

/**
 * Vérifie le jeton puis recharge l'utilisateur depuis la base :
 * un compte supprimé ou dont le rôle a changé est pris en compte immédiatement.
 */
const requireAuth = asyncHandler(async (req, res, next) => {
  const header = req.headers.authorization || '';
  const [scheme, token] = header.split(' ');
  if (scheme !== 'Bearer' || !token) throw unauthorized();

  let payload;
  try {
    payload = jwt.verify(token, config.jwt.secret, { algorithms: ['HS256'] });
  } catch (e) {
    throw unauthorized(e && e.name === 'TokenExpiredError' ? 'Session expirée, reconnecte-toi.' : 'Connexion requise.');
  }

  const [user] = await db.query('SELECT id, username, role FROM users WHERE id = ?', [Number(payload.sub)]);
  if (!user) throw unauthorized('Compte introuvable, reconnecte-toi.');
  req.user = { id: user.id, username: user.username, role: user.role };
  next();
});

function requireAdmin(req, res, next) {
  if (req.user && req.user.role === 'Admin') return next();
  return next(forbidden());
}

module.exports = { signToken, requireAuth, requireAdmin };
