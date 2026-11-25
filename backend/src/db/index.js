// Accès MySQL : pool de connexions, requêtes paramétrées et transactions.
const mysql = require('mysql2/promise');

let pool = null;

function connectionOptions(db) {
  return { host: db.host, port: db.port, user: db.user, password: db.password };
}

/** Crée la base si besoin puis ouvre le pool. */
async function connect(db) {
  const boot = await mysql.createConnection(connectionOptions(db));
  await boot.query(
    `CREATE DATABASE IF NOT EXISTS \`${db.name.replace(/`/g, '')}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`,
  );
  await boot.end();

  pool = mysql.createPool({
    ...connectionOptions(db),
    database: db.name,
    charset: 'utf8mb4',
    timezone: 'Z', // toutes les dates en UTC
    decimalNumbers: true, // SUM() / AVG() renvoyés en nombres et non en texte
    waitForConnections: true,
    connectionLimit: db.connectionLimit,
  });
  // la session MySQL travaille aussi en UTC, pour que les TIMESTAMP soient cohérents
  pool.on('connection', (conn) => conn.query("SET time_zone = '+00:00'"));
}

/** Exécute une requête et renvoie les lignes (ou le résultat d'un INSERT/UPDATE). */
async function query(sql, params = []) {
  if (!pool) throw new Error('Base de données non initialisée.');
  const [rows] = await pool.query(sql, params);
  return rows;
}

/** Exécute fn(q) dans une transaction ; q a la même signature que query(). */
async function transaction(fn) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const q = async (sql, params = []) => (await conn.query(sql, params))[0];
    const result = await fn(q);
    await conn.commit();
    return result;
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
}

async function close() {
  if (pool) await pool.end();
  pool = null;
}

/** Utilisé par les tests uniquement : supprime la base de test. */
async function dropDatabase(db) {
  const conn = await mysql.createConnection(connectionOptions(db));
  await conn.query(`DROP DATABASE IF EXISTS \`${db.name.replace(/`/g, '')}\``);
  await conn.end();
}

module.exports = { connect, query, transaction, close, dropDatabase };
