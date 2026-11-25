// Validation des données entrantes. Chaque fonction renvoie une valeur propre
// ou lève une erreur 400 avec un message compréhensible.
const { badRequest } = require('./http');

function text(value, field, { min = 1, max = 255, required = true } = {}) {
  if (value === undefined || value === null || value === '') {
    if (!required) return '';
    throw badRequest(`Le champ « ${field} » est obligatoire.`);
  }
  if (typeof value !== 'string') throw badRequest(`Le champ « ${field} » doit être un texte.`);
  const v = value.trim();
  if (v.length < min) {
    throw badRequest(min <= 1 ? `Le champ « ${field} » est obligatoire.` : `« ${field} » : ${min} caractères minimum.`);
  }
  if (v.length > max) throw badRequest(`« ${field} » : ${max} caractères maximum.`);
  return v;
}

function integer(value, field, { min = -Infinity, max = Infinity, required = true } = {}) {
  if (value === undefined || value === null || value === '') {
    if (!required) return null;
    throw badRequest(`Le champ « ${field} » est obligatoire.`);
  }
  const n = typeof value === 'string' && /^-?\d+$/.test(value.trim()) ? Number(value) : value;
  if (!Number.isInteger(n) || n < min || n > max) {
    throw badRequest(`Le champ « ${field} » est invalide.`);
  }
  return n;
}

/** Identifiant dans l'URL (/:id). */
const id = (value, field = 'id') => integer(value, field, { min: 1, max: 2147483647 });

function oneOf(value, field, allowed, def) {
  if ((value === undefined || value === null || value === '') && def !== undefined) return def;
  if (!allowed.includes(value)) throw badRequest(`Le champ « ${field} » doit valoir : ${allowed.join(', ')}.`);
  return value;
}

// ---- règles métier ----

const USERNAME_RE = /^[A-Za-z0-9_.-]+$/;

function username(value) {
  const v = text(value, "nom d'utilisateur", { min: 3, max: 30 });
  if (!USERNAME_RE.test(v)) {
    throw badRequest("Le nom d'utilisateur ne peut contenir que des lettres, chiffres, « _ », « . » et « - ».");
  }
  return v;
}

/** Mot de passe saisi (connexion) : jamais tronqué ni modifié. */
function password(value, field = 'mot de passe') {
  if (typeof value !== 'string' || value.length === 0) throw badRequest(`Le champ « ${field} » est obligatoire.`);
  if (value.length > 200) throw badRequest(`« ${field} » : 200 caractères maximum.`);
  return value;
}

function newPassword(value, field = 'mot de passe') {
  if (typeof value !== 'string' || value.length < 8) throw badRequest(`Le ${field} doit contenir au moins 8 caractères.`);
  if (value.length > 72) throw badRequest(`Le ${field} doit contenir au plus 72 caractères.`);
  if (!/[A-Za-z]/.test(value) || !/\d/.test(value)) {
    throw badRequest(`Le ${field} doit contenir au moins une lettre et un chiffre.`);
  }
  return value;
}

function category(body = {}) {
  return {
    name: text(body.name, 'nom', { max: 100 }),
    icon: text(body.icon, 'icône', { max: 16, required: false }) || '📚',
  };
}

function question(body = {}, { requireCategory = false } = {}) {
  const options = [1, 2, 3, 4].map((i) => text(body[`option${i}`], `réponse ${'ABCD'[i - 1]}`, { max: 200 }));
  const lower = options.map((o) => o.toLowerCase());
  if (new Set(lower).size !== 4) throw badRequest('Les 4 réponses doivent être différentes.');
  return {
    categoryId: requireCategory ? id(body.categoryId, 'catégorie') : undefined,
    level: integer(body.level, 'niveau', { min: 1, max: 3 }),
    text: text(body.text, 'question', { min: 5, max: 500 }),
    options,
    correctIndex: integer(body.correctIndex, 'bonne réponse', { min: 0, max: 3 }),
    explanation: text(body.explanation, 'explication', { max: 500, required: false }),
  };
}

module.exports = { text, integer, id, oneOf, username, password, newPassword, category, question };
