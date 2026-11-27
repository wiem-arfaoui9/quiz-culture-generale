// Moteur de jeu côté serveur.
//
// Le client ne reçoit JAMAIS la bonne réponse avant d'avoir répondu, et ne choisit pas son score :
// le serveur tire les questions, mélange l'ordre des réponses, chronomètre chaque question,
// calcule les points puis enregistre la partie (scores + score_answers).
//
// Les parties en cours sont gardées en mémoire (elles durent quelques minutes). Pour faire tourner
// plusieurs instances de l'API derrière un répartiteur de charge, remplacer `games` par Redis.
const crypto = require('crypto');
const db = require('../db');
const { config } = require('../config');
const { badRequest, notFound, conflict, num } = require('../utils/http');

const games = new Map(); // gameId -> état de la partie

const purgeTimer = setInterval(() => {
  const limit = Date.now() - config.game.idleTimeoutMs;
  for (const [gid, g] of games) if (g.lastActivity < limit) games.delete(gid);
}, 60 * 1000);
purgeTimer.unref();

function shuffle(arr) {
  for (let i = arr.length - 1; i > 0; i--) {
    const j = crypto.randomInt(i + 1);
    [arr[i], arr[j]] = [arr[j], arr[i]];
  }
  return arr;
}

const timeLimitMs = (level) => config.game.timeLimits[level] * 1000;
const passThreshold = (count) => Math.ceil(count * config.game.passRatio);

async function loadLevel(categoryId, level) {
  const rows = await db.query('SELECT * FROM questions WHERE category_id = ? AND level = ?', [categoryId, level]);
  return shuffle(rows)
    .slice(0, config.game.questionsPerLevel)
    .map((r) => ({
      id: r.id,
      level: Number(r.level),
      text: r.text,
      options: [r.option1, r.option2, r.option3, r.option4],
      correctIndex: Number(r.correct_index),
      explanation: r.explanation || '',
      perm: shuffle([0, 1, 2, 3]), // perm[indexAffiché] = indexOriginal
    }));
}

function publicState(g) {
  const cur = g.queue[g.index];
  const asking = !g.finished && g.phase === 'question';
  return {
    id: g.id,
    category: g.category,
    mode: g.mode,
    level: g.level,
    maxLevel: g.mode === 'challenge' ? config.game.maxLevel : g.level,
    status: g.finished ? 'finished' : g.phase, // question | feedback | level_end | finished
    score: g.score,
    hints: g.hints,
    questionNumber: g.index + 1,
    questionsInLevel: g.queue.length,
    levelCorrect: g.levelCorrect,
    passThreshold: passThreshold(g.queue.length),
    answeredTotal: g.answers.length,
    timeLimit: config.game.timeLimits[g.level],
    remainingMs: asking ? Math.max(0, timeLimitMs(g.level) - (Date.now() - g.questionStartedAt)) : null,
    hidden: asking ? g.hidden : [],
    question: asking
      ? { id: cur.id, level: cur.level, text: cur.text, options: cur.perm.map((i) => cur.options[i]) }
      : null,
  };
}

function getOwned(userId, gameId) {
  const g = games.get(gameId);
  if (!g || g.userId !== userId) throw notFound('Partie introuvable ou expirée.');
  g.lastActivity = Date.now();
  return g;
}

async function start(userId, { categoryId, mode, level }) {
  const [cat] = await db.query('SELECT id, name, icon FROM categories WHERE id = ?', [categoryId]);
  if (!cat) throw notFound('Catégorie introuvable.');
  const startLevel = mode === 'challenge' ? 1 : level;
  const queue = await loadLevel(categoryId, startLevel);
  if (queue.length === 0) throw badRequest(`Le niveau ${startLevel} de cette catégorie n'a pas encore de questions.`);

  // une seule partie en cours par joueur
  for (const [gid, other] of games) if (other.userId === userId) games.delete(gid);

  const now = Date.now();
  const g = {
    id: crypto.randomUUID(),
    userId,
    category: { id: cat.id, name: cat.name, icon: cat.icon },
    mode,
    level: startLevel,
    hints: config.game.startHints,
    score: 0,
    queue,
    index: 0,
    levelCorrect: 0,
    levelResults: [],
    pendingQueue: null,
    phase: 'question',
    hidden: [],
    answers: [],
    startedAt: now,
    questionStartedAt: now,
    lastActivity: now,
    finished: false,
    result: null,
  };
  games.set(g.id, g);
  return publicState(g);
}

function current(userId, gameId) {
  return publicState(getOwned(userId, gameId));
}

async function answer(userId, gameId, { questionId, choice }) {
  const g = getOwned(userId, gameId);
  if (g.finished) throw conflict('Cette partie est terminée.');
  if (g.phase !== 'question') throw conflict('Cette question a déjà reçu une réponse.');
  const cur = g.queue[g.index];
  if (questionId !== cur.id) throw conflict("Cette question n'est pas la question en cours.");
  if (choice !== null && g.hidden.includes(choice)) throw badRequest('Cette réponse a été éliminée par le 50/50.');

  const now = Date.now();
  const elapsed = now - g.questionStartedAt;
  const limit = timeLimitMs(g.level);
  const timedOut = choice === null || elapsed > limit + config.game.graceMs;
  const chosenOriginal = timedOut ? null : cur.perm[choice];
  const correct = chosenOriginal === cur.correctIndex;
  const points = correct ? config.game.pointsPerLevel * g.level : 0;

  // l'état change avant toute attente : une 2e réponse simultanée est refusée
  g.phase = 'feedback';
  g.score += points;
  if (correct) g.levelCorrect += 1;
  g.answers.push({
    questionId: cur.id,
    position: g.answers.length + 1,
    level: g.level,
    chosenIndex: chosenOriginal,
    isCorrect: correct,
    timeMs: Math.min(elapsed, limit),
  });

  const response = {
    correct,
    timedOut,
    chosenIndex: timedOut ? null : choice,
    correctIndex: cur.perm.indexOf(cur.correctIndex),
    explanation: cur.explanation,
    points,
    score: g.score,
    levelResult: null,
    finished: false,
    result: null,
  };

  if (g.index + 1 < g.queue.length) {
    response.game = publicState(g);
    return response;
  }

  // ---- fin du niveau ----
  const levelResult = {
    level: g.level,
    correct: g.levelCorrect,
    total: g.queue.length,
    threshold: passThreshold(g.queue.length),
    passed: g.levelCorrect >= passThreshold(g.queue.length),
    nextLevel: null,
    bonusHint: false,
  };
  g.levelResults.push(levelResult);
  response.levelResult = levelResult;

  let won = null;
  if (g.mode === 'level') won = levelResult.passed;
  else if (!levelResult.passed) won = false;
  else if (g.level >= config.game.maxLevel) won = true;
  else {
    const next = await loadLevel(g.category.id, g.level + 1);
    if (next.length === 0) won = true; // pas de questions au niveau suivant : défi gagné
    else {
      g.pendingQueue = next;
      g.hints += 1;
      g.phase = 'level_end';
      levelResult.nextLevel = g.level + 1;
      levelResult.bonusHint = true;
    }
  }

  if (won !== null) {
    response.finished = true;
    response.result = await finish(g, won);
  }
  response.game = publicState(g);
  return response;
}

function next(userId, gameId) {
  const g = getOwned(userId, gameId);
  if (g.finished) throw conflict('Cette partie est terminée.');
  if (g.phase === 'feedback') {
    g.index += 1;
  } else if (g.phase === 'level_end') {
    g.level += 1;
    g.queue = g.pendingQueue;
    g.pendingQueue = null;
    g.index = 0;
    g.levelCorrect = 0;
  } else {
    return publicState(g); // déjà sur une question : rien à faire
  }
  g.phase = 'question';
  g.hidden = [];
  g.questionStartedAt = Date.now();
  return publicState(g);
}

function fifty(userId, gameId) {
  const g = getOwned(userId, gameId);
  if (g.finished || g.phase !== 'question') throw conflict("Le 50/50 n'est pas disponible maintenant.");
  if (g.hints <= 0) throw badRequest("Tu n'as plus d'aide 50/50.");
  if (g.hidden.length) throw badRequest('50/50 déjà utilisé sur cette question.');
  const cur = g.queue[g.index];
  const wrong = [0, 1, 2, 3].filter((i) => cur.perm[i] !== cur.correctIndex);
  g.hidden = shuffle(wrong).slice(0, 2).sort((a, b) => a - b);
  g.hints -= 1;
  return { hidden: g.hidden, hints: g.hints };
}
  function getHintQuestion(userId, gameId, questionId) {
    const g = getOwned(userId, gameId);

    if (g.finished || g.phase !== 'question') {
      throw conflict("Aucune question en cours.");
    }

    const cur = g.queue[g.index];

    if (questionId !== cur.id) {
      throw conflict("Cette question n'est pas la question en cours.");
    }

    // Send only the question text to the AI
    return {
      text: cur.text,
      level: cur.level,
    };
  }

function abandon(userId, gameId) {
  getOwned(userId, gameId);
  games.delete(gameId);
}

/** Enregistre la partie terminée dans MySQL et renvoie le résumé. */
async function finish(g, won) {
  g.finished = true;
  const correct = g.answers.filter((a) => a.isCorrect).length;
  const total = g.answers.length;
  const durationSec = Math.max(1, Math.round((Date.now() - g.startedAt) / 1000));

  const bestFilter = g.mode === 'level' ? 'AND mode = ? AND level_reached = ?' : 'AND mode = ?';
  const bestParams = g.mode === 'level' ? [g.mode, g.level] : [g.mode];

  let scoreId;
  let previousBest;
  try {
    const [prev] = await db.query(
      `SELECT MAX(points) AS best FROM scores WHERE user_id = ? AND category_id = ? ${bestFilter}`,
      [g.userId, g.category.id, ...bestParams],
    );
    previousBest = num(prev && prev.best);

    scoreId = await db.transaction(async (q) => {
      const r = await q(
        `INSERT INTO scores (user_id, category_id, points, level_reached, mode, correct_count, total_questions, duration_sec)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
        [g.userId, g.category.id, g.score, g.level, g.mode, correct, total, durationSec],
      );
      const placeholders = g.answers.map(() => '(?, ?, ?, ?, ?, ?, ?)').join(', ');
      const values = g.answers.flatMap((a) => [
        r.insertId, a.questionId, a.position, a.level, a.chosenIndex, a.isCorrect ? 1 : 0, a.timeMs,
      ]);
      await q(
        `INSERT INTO score_answers (score_id, question_id, position, level, chosen_index, is_correct, time_ms)
         VALUES ${placeholders}`,
        values,
      );
      return r.insertId;
    });
  } catch (e) {
    games.delete(g.id);
    if (e.code === 'ER_NO_REFERENCED_ROW_2' || e.code === 'ER_NO_REFERENCED_ROW') {
      throw conflict('La catégorie ou une question a été supprimée pendant la partie : score non enregistré.');
    }
    throw e;
  }

  g.result = {
    scoreId,
    won,
    mode: g.mode,
    levelReached: g.level,
    points: g.score,
    correct,
    total,
    accuracy: total ? Math.round((correct / total) * 100) : 0,
    durationSec,
    previousBest,
    isNewBest: g.score > previousBest && g.score > 0,
    levels: g.levelResults,
  };
  games.delete(g.id);
  return g.result;
}

module.exports = { start, current, answer, next, fifty, abandon, getHintQuestion, _games: games };
