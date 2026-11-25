// Historique, correction, statistiques du profil et classement. Uniquement des données réelles.
const db = require('../db');
const { notFound, toIso, num } = require('../utils/http');

const PERIOD_DAYS = { week: 7, month: 30 };

function since(period) {
  const days = PERIOD_DAYS[period];
  return days ? new Date(Date.now() - days * 24 * 3600 * 1000) : null;
}

const accuracy = (correct, total) => (num(total) > 0 ? Math.round((num(correct) / num(total)) * 100) : null);

function toGame(r) {
  return {
    id: r.id,
    category: { id: r.category_id, name: r.category_name, icon: r.category_icon },
    mode: r.mode,
    levelReached: Number(r.level_reached),
    points: num(r.points),
    correct: r.correct_count == null ? null : num(r.correct_count),
    total: r.total_questions == null ? null : num(r.total_questions),
    accuracy: accuracy(r.correct_count, r.total_questions),
    durationSec: r.duration_sec == null ? null : num(r.duration_sec),
    hasCorrection: num(r.answer_count) > 0,
    playedAt: toIso(r.created_at),
  };
}

const GAME_SELECT = `
  SELECT s.id, s.category_id, c.name AS category_name, c.icon AS category_icon, s.mode, s.level_reached,
         s.points, s.correct_count, s.total_questions, s.duration_sec, s.created_at,
         (SELECT COUNT(*) FROM score_answers a WHERE a.score_id = s.id) AS answer_count
    FROM scores s JOIN categories c ON c.id = s.category_id`;

async function history(userId, { limit, offset, categoryId }) {
  const where = categoryId ? 'WHERE s.user_id = ? AND s.category_id = ?' : 'WHERE s.user_id = ?';
  const params = categoryId ? [userId, categoryId] : [userId];
  const [rows, [count]] = await Promise.all([
    db.query(`${GAME_SELECT} ${where} ORDER BY s.created_at DESC, s.id DESC LIMIT ? OFFSET ?`, [...params, limit, offset]),
    db.query(`SELECT COUNT(*) AS n FROM scores s ${where}`, params),
  ]);
  return { items: rows.map(toGame), total: num(count.n), limit, offset };
}

/** Une partie et la correction de chaque réponse. Un joueur ne voit que ses parties (l'admin voit tout). */
async function historyDetail(user, scoreId) {
  const [row] = await db.query(`${GAME_SELECT} WHERE s.id = ?`, [scoreId]);
  if (!row) throw notFound('Partie introuvable.');
  const owner = await db.query('SELECT user_id FROM scores WHERE id = ?', [scoreId]);
  if (owner[0].user_id !== user.id && user.role !== 'Admin') throw notFound('Partie introuvable.');

  const answers = await db.query(
    `SELECT a.position, a.level, a.chosen_index, a.is_correct, a.time_ms,
            q.id AS question_id, q.text, q.option1, q.option2, q.option3, q.option4, q.correct_index, q.explanation
       FROM score_answers a JOIN questions q ON q.id = a.question_id
      WHERE a.score_id = ? ORDER BY a.position`,
    [scoreId],
  );
  return {
    ...toGame(row),
    answers: answers.map((a) => ({
      position: Number(a.position),
      level: Number(a.level),
      questionId: a.question_id,
      text: a.text,
      options: [a.option1, a.option2, a.option3, a.option4],
      chosenIndex: a.chosen_index == null ? null : Number(a.chosen_index),
      correctIndex: Number(a.correct_index),
      isCorrect: Boolean(Number(a.is_correct)),
      timedOut: a.chosen_index == null,
      timeMs: num(a.time_ms),
      explanation: a.explanation || '',
    })),
  };
}

/** Classement par rang « compétition » : 1, 2, 2, 4… */
function withRanks(rows) {
  let rank = 0;
  let prev = null;
  return rows.map((r, i) => {
    if (prev === null || num(r.total) !== prev) rank = i + 1;
    prev = num(r.total);
    return {
      rank,
      userId: r.id,
      username: r.username,
      points: num(r.total),
      games: num(r.games),
      accuracy: accuracy(r.correct, r.answered),
    };
  });
}

/**
 * Classement global : somme des meilleurs scores de chaque catégorie (rejouer sans progresser ne rapporte rien).
 * Classement d'une catégorie : meilleur score dans cette catégorie.
 */
async function leaderboard({ categoryId, period, limit, userId }) {
  const from = since(period);
  let rows;
  if (categoryId) {
    rows = await db.query(
      `SELECT u.id, u.username, MAX(s.points) AS total, COUNT(*) AS games,
              SUM(s.correct_count) AS correct, SUM(s.total_questions) AS answered
         FROM scores s JOIN users u ON u.id = s.user_id
        WHERE s.category_id = ? ${from ? 'AND s.created_at >= ?' : ''}
        GROUP BY u.id, u.username
        ORDER BY total DESC, games ASC, u.username ASC`,
      from ? [categoryId, from] : [categoryId],
    );
  } else {
    rows = await db.query(
      `SELECT u.id, u.username, SUM(b.best) AS total, SUM(b.games) AS games,
              SUM(b.correct) AS correct, SUM(b.answered) AS answered
         FROM (SELECT user_id, category_id, MAX(points) AS best, COUNT(*) AS games,
                      SUM(correct_count) AS correct, SUM(total_questions) AS answered
                 FROM scores ${from ? 'WHERE created_at >= ?' : ''}
                GROUP BY user_id, category_id) b
         JOIN users u ON u.id = b.user_id
        GROUP BY u.id, u.username
        ORDER BY total DESC, games ASC, u.username ASC`,
      from ? [from] : [],
    );
  }
  const ranked = withRanks(rows);
  return {
    period: from ? period : 'all',
    categoryId: categoryId || null,
    totalPlayers: ranked.length,
    entries: ranked.slice(0, limit),
    me: ranked.find((e) => e.userId === userId) || null,
  };
}

async function profile(userId) {
  const [[totals], perCategory, recent, board] = await Promise.all([
    db.query(
      `SELECT COUNT(*) AS games, SUM(points) AS points, MAX(points) AS best,
              SUM(correct_count) AS correct, SUM(total_questions) AS answered, SUM(duration_sec) AS duration
         FROM scores WHERE user_id = ?`,
      [userId],
    ),
    db.query(
      `SELECT c.id, c.name, c.icon, COUNT(s.id) AS games, MAX(s.points) AS best,
              SUM(s.correct_count) AS correct, SUM(s.total_questions) AS answered
         FROM categories c LEFT JOIN scores s ON s.category_id = c.id AND s.user_id = ?
        GROUP BY c.id, c.name, c.icon
        ORDER BY c.name, c.id`,
      [userId],
    ),
    db.query(
      `SELECT s.id, s.points, s.correct_count, s.total_questions, s.created_at, c.name AS category_name
         FROM scores s JOIN categories c ON c.id = s.category_id
        WHERE s.user_id = ? ORDER BY s.created_at DESC, s.id DESC LIMIT 10`,
      [userId],
    ),
    leaderboard({ period: 'all', limit: 0, userId }),
  ]);

  return {
    games: num(totals.games),
    totalPoints: num(totals.points),
    bestScore: num(totals.best),
    correctAnswers: num(totals.correct),
    answeredQuestions: num(totals.answered),
    accuracy: accuracy(totals.correct, totals.answered),
    playTimeSec: num(totals.duration),
    globalRank: board.me ? board.me.rank : null,
    globalPoints: board.me ? board.me.points : 0,
    totalPlayers: board.totalPlayers,
    categories: perCategory.map((c) => ({
      id: c.id,
      name: c.name,
      icon: c.icon,
      games: num(c.games),
      best: num(c.best),
      accuracy: accuracy(c.correct, c.answered),
    })),
    // de la plus ancienne à la plus récente (pour la courbe de progression)
    recent: recent.reverse().map((r) => ({
      id: r.id,
      points: num(r.points),
      accuracy: accuracy(r.correct_count, r.total_questions),
      category: r.category_name,
      playedAt: toIso(r.created_at),
    })),
  };
}

async function bestScore(userId, categoryId) {
  const [r] = await db.query('SELECT MAX(points) AS best FROM scores WHERE user_id = ? AND category_id = ?', [
    userId,
    categoryId,
  ]);
  return num(r && r.best);
}

module.exports = { history, historyDetail, leaderboard, profile, bestScore };
