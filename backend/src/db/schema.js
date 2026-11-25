// Création et mise à jour du schéma. Les 4 tables d'origine sont inchangées ;
// les évolutions sont uniquement des AJOUTS (nouvelle table, nouvelles colonnes, index),
// appliqués automatiquement et sans perte de données.
const bcrypt = require('bcryptjs');
const db = require('./index');
const seedData = require('./seed-data');

const TABLES = [
  `CREATE TABLE IF NOT EXISTS users (
     id INT AUTO_INCREMENT PRIMARY KEY,
     username VARCHAR(50) NOT NULL UNIQUE,
     password_hash VARCHAR(100) NOT NULL,
     role ENUM('User','Admin') NOT NULL DEFAULT 'User',
     created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
   )`,
  `CREATE TABLE IF NOT EXISTS categories (
     id INT AUTO_INCREMENT PRIMARY KEY,
     name VARCHAR(100) NOT NULL,
     icon VARCHAR(16) NOT NULL DEFAULT '📚'
   )`,
  `CREATE TABLE IF NOT EXISTS questions (
     id INT AUTO_INCREMENT PRIMARY KEY,
     category_id INT NOT NULL,
     level TINYINT NOT NULL,
     text VARCHAR(500) NOT NULL,
     option1 VARCHAR(200) NOT NULL,
     option2 VARCHAR(200) NOT NULL,
     option3 VARCHAR(200) NOT NULL,
     option4 VARCHAR(200) NOT NULL,
     correct_index TINYINT NOT NULL,
     explanation VARCHAR(500) NULL,
     FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE CASCADE
   )`,
  `CREATE TABLE IF NOT EXISTS scores (
     id INT AUTO_INCREMENT PRIMARY KEY,
     user_id INT NOT NULL,
     category_id INT NOT NULL,
     points INT NOT NULL,
     level_reached TINYINT NOT NULL,
     created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
     FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
     FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE CASCADE
   )`,
  // NOUVEAU : détail des réponses de chaque partie (pour la correction)
  `CREATE TABLE IF NOT EXISTS score_answers (
     id INT AUTO_INCREMENT PRIMARY KEY,
     score_id INT NOT NULL,
     question_id INT NOT NULL,
     position SMALLINT NOT NULL,
     level TINYINT NOT NULL,
     chosen_index TINYINT NULL,
     is_correct TINYINT NOT NULL,
     time_ms INT NOT NULL,
     FOREIGN KEY (score_id) REFERENCES scores(id) ON DELETE CASCADE,
     FOREIGN KEY (question_id) REFERENCES questions(id) ON DELETE CASCADE
   )`,
];

// NOUVEAU : colonnes ajoutées à `scores`. Les anciennes parties gardent NULL (inconnu)
// et sont marquées 'challenge', le seul mode qui existait avant.
const SCORE_COLUMNS = [
  ['mode', "VARCHAR(16) NOT NULL DEFAULT 'challenge'"],
  ['correct_count', 'INT NULL'],
  ['total_questions', 'INT NULL'],
  ['duration_sec', 'INT NULL'],
];

const INDEXES = [
  ['scores', 'idx_scores_user_date', '(user_id, created_at)'],
  ['scores', 'idx_scores_cat_points', '(category_id, points)'],
  ['questions', 'idx_questions_cat_level', '(category_id, level)'],
];

async function columnExists(table, column) {
  const [r] = await db.query(
    `SELECT COUNT(*) AS n FROM information_schema.COLUMNS
      WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?`,
    [table, column],
  );
  return Number(r.n) > 0;
}

async function indexExists(table, index) {
  const [r] = await db.query(
    `SELECT COUNT(*) AS n FROM information_schema.STATISTICS
      WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND INDEX_NAME = ?`,
    [table, index],
  );
  return Number(r.n) > 0;
}

async function migrate() {
  for (const sql of TABLES) await db.query(sql);
  for (const [name, def] of SCORE_COLUMNS) {
    if (!(await columnExists('scores', name))) await db.query(`ALTER TABLE scores ADD COLUMN ${name} ${def}`);
  }
  for (const [table, name, cols] of INDEXES) {
    if (!(await indexExists(table, name))) await db.query(`ALTER TABLE ${table} ADD INDEX ${name} ${cols}`);
  }
}

async function ensureAdmin({ username, password }) {
  const rows = await db.query('SELECT id FROM users WHERE username = ?', [username]);
  if (rows.length === 0) {
    const hash = await bcrypt.hash(password, 10);
    await db.query('INSERT INTO users (username, password_hash, role) VALUES (?, ?, ?)', [username, hash, 'Admin']);
  }
}

async function seedIfEmpty() {
  const [{ n }] = await db.query('SELECT COUNT(*) AS n FROM categories');
  if (Number(n) > 0) return;
  await db.transaction(async (q) => {
    for (const cat of seedData) {
      const r = await q('INSERT INTO categories (name, icon) VALUES (?, ?)', [cat.name, cat.icon]);
      for (const row of cat.questions) {
        await q(
          `INSERT INTO questions (category_id, level, text, option1, option2, option3, option4, correct_index, explanation)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
          [r.insertId, ...row],
        );
      }
    }
  });
}

async function init(config) {
  await db.connect(config.db);
  await migrate();
  await ensureAdmin(config.admin);
  if (config.seedDemo) await seedIfEmpty();
}

module.exports = { init };
