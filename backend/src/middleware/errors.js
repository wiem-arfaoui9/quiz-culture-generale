const { HttpError } = require('../utils/http');

function notFoundHandler(req, res) {
  res.status(404).json({ message: `Route introuvable : ${req.method} ${req.path}` });
}

// eslint-disable-next-line no-unused-vars
function errorHandler(err, req, res, next) {
  if (err instanceof HttpError) {
    const body = { message: err.message };
    if (err.details) body.details = err.details;
    return res.status(err.status).json(body);
  }
  // erreurs du parseur JSON d'Express
  if (err && err.type === 'entity.parse.failed') return res.status(400).json({ message: 'Corps de requête JSON invalide.' });
  if (err && err.type === 'entity.too.large') return res.status(413).json({ message: 'Requête trop volumineuse.' });
  if (err && err.code === 'ER_DUP_ENTRY') return res.status(409).json({ message: 'Cet élément existe déjà.' });

  console.error('[erreur]', err);
  return res.status(500).json({ message: 'Erreur serveur.' });
}

module.exports = { notFoundHandler, errorHandler };
