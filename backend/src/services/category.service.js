const db = require('../db');
const { config } = require('../config');
const { notFound, num } = require('../utils/http');

const LEVELS = [1, 2, 3];

function levelInfo(level) {
  return {
    level,
    timeLimit: config.game.timeLimits[level],
    pointsPerQuestion: config.game.pointsPerLevel * level,
  };
}

/** Catégories avec le nombre de questions par niveau et les meilleurs scores de l'utilisateur. */
async function list(userId) {
  const [cats, counts, bests] = await Promise.all([
    db.query('SELECT id, name, icon FROM categories ORDER BY name, id'),
    db.query('SELECT category_id, level, COUNT(*) AS n FROM questions GROUP BY category_id, level'),
    db.query(
      `SELECT category_id, mode, level_reached, MAX(points) AS best, COUNT(*) AS games
         FROM scores WHERE user_id = ? GROUP BY category_id, mode, level_reached`,
      [userId],
    ),
  ]);

  return cats.map((c) => {
    const levels = LEVELS.map((level) => {
      const count = counts.find((r) => r.category_id === c.id && Number(r.level) === level);
      const mine = bests.find((r) => r.category_id === c.id && r.mode === 'level' && Number(r.level_reached) === level);
      return {
        ...levelInfo(level),
        questionCount: Math.min(num(count && count.n), config.game.questionsPerLevel),
        totalQuestions: num(count && count.n),
        best: num(mine && mine.best),
        games: num(mine && mine.games),
      };
    });
    const mineAll = bests.filter((r) => r.category_id === c.id);
    const challenge = mineAll.filter((r) => r.mode === 'challenge');
    return {
      id: c.id,
      name: c.name,
      icon: c.icon,
      questionCount: levels.reduce((s, l) => s + l.totalQuestions, 0),
      best: mineAll.reduce((m, r) => Math.max(m, num(r.best)), 0),
      games: mineAll.reduce((s, r) => s + num(r.games), 0),
      challengeBest: challenge.reduce((m, r) => Math.max(m, num(r.best)), 0),
      levels,
    };
  });
}

async function get(categoryId, userId) {
  const all = await list(userId);
  const cat = all.find((c) => c.id === categoryId);
  if (!cat) throw notFound('Catégorie introuvable.');
  return cat;
}

/** Détails d'un quiz : une catégorie, un niveau (ou le défi complet si level = null). */
async function quizDetails(categoryId, level, userId) {
  const cat = await get(categoryId, userId);
  const filter = level ? "s.mode = 'level' AND s.level_reached = ?" : "s.mode = 'challenge'";
  const params = level ? [categoryId, level] : [categoryId];
  const top = await db.query(
    `SELECT u.id, u.username, MAX(s.points) AS best
       FROM scores s JOIN users u ON u.id = s.user_id
      WHERE s.category_id = ? AND ${filter}
      GROUP BY u.id, u.username
      ORDER BY best DESC, u.username
      LIMIT 5`,
    params,
  );
  const [mine] = await db.query(
    `SELECT COUNT(*) AS games, MAX(s.points) AS best,
            SUM(s.correct_count) AS correct, SUM(s.total_questions) AS total
       FROM scores s WHERE s.category_id = ? AND ${filter} AND s.user_id = ?`,
    [...params, userId],
  );

  const playable = level
    ? cat.levels[level - 1].questionCount > 0
    : cat.levels[0].questionCount > 0;

  return {
    category: { id: cat.id, name: cat.name, icon: cat.icon },
    mode: level ? 'level' : 'challenge',
    level: level || null,
    levels: level ? [cat.levels[level - 1]] : cat.levels,
    passPercent: Math.round(config.game.passRatio * 100),
    hints: config.game.startHints,
    playable,
    me: {
      games: num(mine && mine.games),
      best: num(mine && mine.best),
      accuracy: mine && num(mine.total) > 0 ? Math.round((num(mine.correct) / num(mine.total)) * 100) : null,
    },
    top: top.map((r, i) => ({ rank: i + 1, userId: r.id, username: r.username, best: num(r.best) })),
  };
}

async function exists(categoryId) {
  const rows = await db.query('SELECT id FROM categories WHERE id = ?', [categoryId]);
  return rows.length > 0;
}

async function create({ name, icon }) {
  const r = await db.query('INSERT INTO categories (name, icon) VALUES (?, ?)', [name, icon]);
  return { id: r.insertId, name, icon };
}

async function update(categoryId, { name, icon }) {
  const r = await db.query('UPDATE categories SET name = ?, icon = ? WHERE id = ?', [name, icon, categoryId]);
  if (r.affectedRows === 0) throw notFound('Catégorie introuvable.');
  return { id: categoryId, name, icon };
}

async function remove(categoryId) {
  // supprime aussi ses questions et les scores associés (ON DELETE CASCADE)
  const r = await db.query('DELETE FROM categories WHERE id = ?', [categoryId]);
  if (r.affectedRows === 0) throw notFound('Catégorie introuvable.');
}

module.exports = { list, get, quizDetails, exists, create, update, remove };
