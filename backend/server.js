// Point d'entrée : configuration, base de données, puis démarrage de l'API.
const { config, checkSecrets } = require('./src/config');
const schema = require('./src/db/schema');
const db = require('./src/db');
const { createApp } = require('./src/app');

async function main() {
  checkSecrets();
  await schema.init(config);
  const server = createApp().listen(config.port, config.host, () => {
    console.log(`API QuizMaster prête sur http://localhost:${config.port}`);
  });

  const stop = () => {
    console.log('Arrêt de l\'API…');
    server.close(() => db.close().finally(() => process.exit(0)));
  };
  process.on('SIGINT', stop);
  process.on('SIGTERM', stop);
}

main().catch((e) => {
  console.error('Impossible de démarrer :', e.message);
  if (e.code === 'ECONNREFUSED') console.error('→ MySQL est-il démarré ? (XAMPP / WAMP)');
  if (e.code === 'ER_ACCESS_DENIED_ERROR') console.error('→ Vérifie DB_USER et DB_PASSWORD dans backend/.env');
  process.exit(1);
});
