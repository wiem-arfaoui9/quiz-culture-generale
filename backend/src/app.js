// Construction de l'application Express (sans démarrer le serveur : utile pour les tests).
const express = require('express');
const cors = require('cors');
const { config } = require('./config');
const routes = require('./routes');
const { securityHeaders } = require('./middleware/security');
const { notFoundHandler, errorHandler } = require('./middleware/errors');

function createApp() {
  const app = express();
  app.disable('x-powered-by');
  if (config.trustProxy) app.set('trust proxy', 1);

  const anyOrigin = config.corsOrigins.includes('*');
  app.use(cors({ origin: anyOrigin ? true : config.corsOrigins }));
  app.use(securityHeaders);
  app.use(express.json({ limit: '100kb' }));
  app.use((req, res, next) => {
    if (!req.body || typeof req.body !== 'object' || Array.isArray(req.body)) req.body = {};
    next();
  });

  app.use('/api', routes);
  app.use(notFoundHandler);
  app.use(errorHandler);
  return app;
}

module.exports = { createApp };
