/** Erreur HTTP « attendue » : son message est renvoyé tel quel au client. */
class HttpError extends Error {
  constructor(status, message, details) {
    super(message);
    this.status = status;
    if (details) this.details = details;
  }
}

const badRequest = (msg, details) => new HttpError(400, msg, details);
const unauthorized = (msg = 'Connexion requise.') => new HttpError(401, msg);
const forbidden = (msg = "Action réservée à l'administrateur.") => new HttpError(403, msg);
const notFound = (msg = 'Ressource introuvable.') => new HttpError(404, msg);
const conflict = (msg) => new HttpError(409, msg);

/** Transmet les erreurs des handlers async au middleware d'erreurs. */
const asyncHandler = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

/** Convertit une date MySQL/SQLite en ISO 8601 (UTC). */
function toIso(value) {
  if (value == null) return null;
  if (value instanceof Date) return value.toISOString();
  const s = String(value);
  // format 'YYYY-MM-DD HH:MM:SS' sans fuseau : c'est de l'UTC
  return new Date(/[zZ]|[+-]\d\d:?\d\d$/.test(s) ? s : `${s.replace(' ', 'T')}Z`).toISOString();
}

const num = (v) => (v == null ? 0 : Number(v));

module.exports = { HttpError, badRequest, unauthorized, forbidden, notFound, conflict, asyncHandler, toIso, num };
