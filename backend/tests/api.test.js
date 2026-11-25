// Tests d'intégration de l'API QuizMaster.
// Ils utilisent une base séparée (quizmaster_test), créée puis supprimée automatiquement.
// Lancer :  npm test   (MySQL doit être démarré)
process.env.NODE_ENV = 'test';
process.env.DB_NAME = process.env.TEST_DB_NAME || 'quizmaster_test';
process.env.JWT_SECRET = 'test-secret-for-automated-tests-only-0123456789';
process.env.ADMIN_USER = 'admin';
process.env.ADMIN_PASSWORD = 'Admin123';
process.env.SEED_DEMO = 'true';
process.env.QUESTIONS_PER_LEVEL = '10';
process.env.TIME_LIMIT_LEVEL1 = '2'; // 2 s au niveau 1 pour tester le chronomètre rapidement
process.env.TIME_LIMIT_LEVEL2 = '25';
process.env.TIME_LIMIT_LEVEL3 = '30';
process.env.TIME_GRACE_MS = '0';
process.env.AUTH_RATE_MAX = '40';

const test = require('node:test');
const assert = require('node:assert/strict');
const { config } = require('../src/config');
const db = require('../src/db');
const schema = require('../src/db/schema');
const { createApp } = require('../src/app');

let server;
let base;
const tokens = {};
const ids = {};

async function api(method, path, body, token) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const res = await fetch(`${base}${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : typeof body === 'string' ? body : JSON.stringify(body),
  });
  const text = await res.text();
  return { status: res.status, body: text ? JSON.parse(text) : null, raw: text, headers: res.headers };
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

/** Trouve l'index affiché de la bonne réponse en lisant la base (le client, lui, ne la connaît pas). */
async function correctDisplayIndex(question) {
  const [row] = await db.query('SELECT * FROM questions WHERE id = ?', [question.id]);
  const correctText = [row.option1, row.option2, row.option3, row.option4][Number(row.correct_index)];
  return question.options.indexOf(correctText);
}

/** Joue une partie entière ; strategy(question) renvoie l'index à jouer. */
async function playGame(token, startBody, strategy) {
  let r = await api('POST', '/games', startBody, token);
  assert.equal(r.status, 201, r.raw);
  let game = r.body;
  const transitions = [];
  for (let guard = 0; guard < 100; guard++) {
    const choice = await strategy(game.question);
    const a = await api('POST', `/games/${game.id}/answer`, { questionId: game.question.id, choice }, token);
    assert.equal(a.status, 200, a.raw);
    if (a.body.finished) return { result: a.body.result, last: a.body, transitions };
    if (a.body.levelResult) transitions.push(a.body.levelResult);
    r = await api('POST', `/games/${game.id}/next`, undefined, token);
    assert.equal(r.status, 200, r.raw);
    game = r.body;
  }
  throw new Error('partie sans fin');
}

const alwaysRight = (q) => correctDisplayIndex(q);
const alwaysWrong = async (q) => ((await correctDisplayIndex(q)) + 1) % 4;

test.before(async () => {
  await db.dropDatabase(config.db).catch(() => {});
  await schema.init(config);
  server = createApp().listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://127.0.0.1:${server.address().port}/api`;
  const cats = await db.query('SELECT id, name FROM categories');
  ids.culture = cats.find((c) => c.name === 'Culture générale').id;
  ids.sport = cats.find((c) => c.name === 'Sport').id;
});

test.after(async () => {
  server.close();
  await db.close();
  await db.dropDatabase(config.db).catch(() => {});
});

// ---------------------------------------------------------------- base
test('santé de l\'API et en-têtes de sécurité', async () => {
  const r = await api('GET', '/health');
  assert.equal(r.status, 200);
  assert.equal(r.body.status, 'ok');
  assert.equal(r.headers.get('x-content-type-options'), 'nosniff');
  assert.equal(r.headers.get('x-powered-by'), null);
});

test('schéma : tables d\'origine conservées + ajouts', async () => {
  const counts = await db.query('SELECT COUNT(*) AS n FROM questions');
  assert.equal(Number(counts[0].n), 42);
  const [admin] = await db.query("SELECT role FROM users WHERE username = 'admin'");
  assert.equal(admin.role, 'Admin');
  // relancer l'initialisation ne casse rien et ne duplique rien
  await schema.init(config);
  const again = await db.query('SELECT COUNT(*) AS n FROM questions');
  assert.equal(Number(again[0].n), 42);
});

// ---------------------------------------------------------------- authentification
test('inscription : validation des données', async () => {
  const cases = [
    [{ username: 'ab', password: 'Secret123' }, 400],
    [{ username: 'bad name!', password: 'Secret123' }, 400],
    [{ username: 'alice', password: 'short1' }, 400],
    [{ username: 'alice', password: 'onlyletters' }, 400],
    [{ username: 'ADMIN', password: 'Secret123' }, 400],
    [{ username: 42, password: 'Secret123' }, 400],
    [{}, 400],
  ];
  for (const [body, status] of cases) {
    const r = await api('POST', '/auth/register', body);
    assert.equal(r.status, status, `${JSON.stringify(body)} -> ${r.raw}`);
    assert.ok(r.body.message);
  }
});

test('inscription puis connexion automatique', async () => {
  for (const name of ['alice', 'bob', 'carol']) {
    const r = await api('POST', '/auth/register', { username: name, password: 'Secret123' });
    assert.equal(r.status, 201, r.raw);
    assert.ok(r.body.token);
    assert.equal(r.body.user.username, name);
    assert.equal(r.body.user.role, 'User');
    assert.equal(r.body.user.password_hash, undefined);
    tokens[name] = r.body.token;
  }
  const dup = await api('POST', '/auth/register', { username: 'Alice', password: 'Secret123' });
  assert.equal(dup.status, 409);
});

test('connexion', async () => {
  assert.equal((await api('POST', '/auth/login', { username: 'alice', password: 'wrong-pass1' })).status, 401);
  assert.equal((await api('POST', '/auth/login', { username: 'nobody', password: 'Secret123' })).status, 401);
  assert.equal((await api('POST', '/auth/login', { username: 'alice' })).status, 400);
  const r = await api('POST', '/auth/login', { username: 'admin', password: 'Admin123' });
  assert.equal(r.status, 200, r.raw);
  assert.equal(r.body.user.role, 'Admin');
  tokens.admin = r.body.token;
  const me = await api('GET', '/auth/me', undefined, tokens.alice);
  assert.equal(me.status, 200);
  assert.equal(me.body.user.username, 'alice');
});

test('protection des routes', async () => {
  assert.equal((await api('GET', '/categories')).status, 401);
  assert.equal((await api('GET', '/categories', undefined, 'not.a.token')).status, 401);
  const forged = tokens.alice.slice(0, -3) + 'abc';
  assert.equal((await api('GET', '/categories', undefined, forged)).status, 401);
  const bad = await api('POST', '/auth/login', '{"username": oops', undefined);
  assert.equal(bad.status, 400);
  assert.match(bad.body.message, /JSON/);
});

// ---------------------------------------------------------------- catégories et questions
test('liste des catégories avec niveaux réels', async () => {
  const r = await api('GET', '/categories', undefined, tokens.alice);
  assert.equal(r.status, 200);
  assert.equal(r.body.length, 4);
  const culture = r.body.find((c) => c.id === ids.culture);
  assert.deepEqual(culture.levels.map((l) => l.questionCount), [3, 3, 3]);
  assert.deepEqual(culture.levels.map((l) => l.pointsPerQuestion), [10, 20, 30]);
  assert.equal(culture.best, 0);
  const d = await api('GET', `/categories/${ids.culture}`, undefined, tokens.alice);
  assert.equal(d.body.name, 'Culture générale');
  assert.equal((await api('GET', '/categories/99999', undefined, tokens.alice)).status, 404);
  assert.equal((await api('GET', '/categories/abc', undefined, tokens.alice)).status, 400);
});

test('permissions administrateur', async () => {
  assert.equal((await api('POST', '/categories', { name: 'Hack' }, tokens.alice)).status, 403);
  assert.equal((await api('GET', `/categories/${ids.culture}/questions`, undefined, tokens.alice)).status, 403);
  assert.equal((await api('DELETE', `/categories/${ids.culture}`, undefined, tokens.alice)).status, 403);
  assert.equal((await api('POST', '/questions', {}, tokens.alice)).status, 403);
});

test('CRUD catégories et questions (admin)', async () => {
  assert.equal((await api('POST', '/categories', { name: '   ' }, tokens.admin)).status, 400);
  const c = await api('POST', '/categories', { name: 'Sciences', icon: '🔬' }, tokens.admin);
  assert.equal(c.status, 201, c.raw);
  ids.sciences = c.body.id;

  const u = await api('PUT', `/categories/${ids.sciences}`, { name: 'Sciences & nature', icon: '🔬' }, tokens.admin);
  assert.equal(u.status, 200);
  assert.equal((await api('PUT', '/categories/99999', { name: 'X' }, tokens.admin)).status, 404);

  // une catégorie sans question ne peut pas être jouée
  const empty = await api('POST', '/games', { categoryId: ids.sciences, mode: 'level', level: 1 }, tokens.alice);
  assert.equal(empty.status, 400);

  const q = {
    categoryId: ids.sciences, level: 1, text: 'Quelle est la formule chimique de l\'eau ?',
    option1: 'H2O', option2: 'CO2', option3: 'O2', option4: 'NaCl', correctIndex: 0, explanation: 'Deux hydrogènes, un oxygène.',
  };
  assert.equal((await api('POST', '/questions', { ...q, option2: 'h2o' }, tokens.admin)).status, 400, 'réponses en double');
  assert.equal((await api('POST', '/questions', { ...q, correctIndex: 4 }, tokens.admin)).status, 400);
  assert.equal((await api('POST', '/questions', { ...q, level: 0 }, tokens.admin)).status, 400);
  assert.equal((await api('POST', '/questions', { ...q, categoryId: 99999 }, tokens.admin)).status, 404);
  const created = await api('POST', '/questions', q, tokens.admin);
  assert.equal(created.status, 201, created.raw);
  ids.question = created.body.id;

  const upd = await api('PUT', `/questions/${ids.question}`, { ...q, text: 'Formule chimique de l\'eau ?' }, tokens.admin);
  assert.equal(upd.status, 200, upd.raw);
  assert.equal(upd.body.text, 'Formule chimique de l\'eau ?');
  assert.equal((await api('PUT', '/questions/99999', q, tokens.admin)).status, 404);

  const list = await api('GET', `/categories/${ids.sciences}/questions`, undefined, tokens.admin);
  assert.equal(list.body.length, 1);
  assert.equal(list.body[0].correctIndex, 0);
});

// ---------------------------------------------------------------- jeu
test('une partie ne révèle jamais la bonne réponse avant la réponse', async () => {
  const r = await api('POST', '/games', { categoryId: ids.sport, mode: 'level', level: 2 }, tokens.alice);
  assert.equal(r.status, 201, r.raw);
  assert.equal(r.body.question.options.length, 4);
  assert.ok(!/correct/i.test(JSON.stringify(r.body.question)), 'aucun champ « correct » dans la question');
  assert.equal(r.body.timeLimit, 25);
  assert.equal(r.body.questionsInLevel, 4);
  await api('DELETE', `/games/${r.body.id}`, undefined, tokens.alice);
});

test('les réponses sont mélangées d\'une partie à l\'autre', async () => {
  const seen = new Set();
  for (let i = 0; i < 12; i++) {
    const r = await api('POST', '/games', { categoryId: ids.sciences, mode: 'level', level: 1 }, tokens.carol);
    seen.add(r.body.question.options.join('|'));
  }
  assert.ok(seen.size > 1, 'l\'ordre des réponses varie');
});

test('partie par niveau : score exact, enregistrement et correction', async () => {
  const { result, last } = await playGame(tokens.alice, { categoryId: ids.culture, mode: 'level', level: 2 }, alwaysRight);
  assert.equal(last.correct, true);
  assert.equal(result.won, true);
  assert.equal(result.points, 3 * 20);
  assert.equal(result.correct, 3);
  assert.equal(result.total, 3);
  assert.equal(result.accuracy, 100);
  assert.equal(result.levelReached, 2);
  assert.equal(result.isNewBest, true);
  ids.aliceGame = result.scoreId;

  const [row] = await db.query('SELECT * FROM scores WHERE id = ?', [result.scoreId]);
  assert.equal(Number(row.points), 60);
  assert.equal(row.mode, 'level');
  const answers = await db.query('SELECT * FROM score_answers WHERE score_id = ?', [result.scoreId]);
  assert.equal(answers.length, 3);
  assert.ok(answers.every((a) => Number(a.is_correct) === 1));
});

test('partie perdue : mauvaises réponses = 0 point', async () => {
  const { result, last } = await playGame(tokens.bob, { categoryId: ids.culture, mode: 'level', level: 1 }, alwaysWrong);
  assert.equal(last.correct, false);
  assert.ok(last.correctIndex >= 0 && last.correctIndex <= 3);
  assert.equal(result.points, 0);
  assert.equal(result.won, false);
  assert.equal(result.isNewBest, false);
});

test('score mixte : 2 bonnes réponses sur 3 au niveau 1 = 20 points, niveau réussi', async () => {
  let n = 0;
  const { result } = await playGame(
    tokens.carol, { categoryId: ids.culture, mode: 'level', level: 1 },
    async (q) => (n++ === 1 ? alwaysWrong(q) : alwaysRight(q)),
  );
  assert.equal(result.points, 20);
  assert.equal(result.correct, 2);
  assert.equal(result.accuracy, 67);
  assert.equal(result.won, true); // 2/3 >= 60 %
});

test('anti-triche : double réponse, mauvaise question, partie d\'un autre', async () => {
  const s = await api('POST', '/games', { categoryId: ids.sport, mode: 'level', level: 1 }, tokens.bob);
  const g = s.body;
  assert.equal((await api('POST', `/games/${g.id}/answer`, { questionId: 99999, choice: 0 }, tokens.bob)).status, 409);
  assert.equal((await api('GET', `/games/${g.id}`, undefined, tokens.alice)).status, 404);
  assert.equal((await api('POST', `/games/${g.id}/answer`, { questionId: g.question.id, choice: 0 }, tokens.alice)).status, 404);
  assert.equal((await api('POST', `/games/${g.id}/answer`, { questionId: g.question.id, choice: 7 }, tokens.bob)).status, 400);
  const first = await api('POST', `/games/${g.id}/answer`, { questionId: g.question.id, choice: 0 }, tokens.bob);
  assert.equal(first.status, 200);
  const second = await api('POST', `/games/${g.id}/answer`, { questionId: g.question.id, choice: 1 }, tokens.bob);
  assert.equal(second.status, 409);
  assert.equal((await api('POST', '/games/not-a-uuid/next', undefined, tokens.bob)).status, 400);
  // POST /api/scores (score choisi par le client) n'existe plus
  assert.notEqual((await api('POST', '/scores', { categoryId: ids.sport, points: 99999, levelReached: 3 }, tokens.bob)).status, 201);
  await api('DELETE', `/games/${g.id}`, undefined, tokens.bob);
});

test('aide 50/50 : retire 2 mauvaises réponses, une fois par question', async () => {
  const s = await api('POST', '/games', { categoryId: ids.sport, mode: 'level', level: 2 }, tokens.bob);
  const g = s.body;
  assert.equal(g.hints, 3);
  const f = await api('POST', `/games/${g.id}/fifty`, undefined, tokens.bob);
  assert.equal(f.status, 200, f.raw);
  assert.equal(f.body.hidden.length, 2);
  assert.equal(f.body.hints, 2);
  const correct = await correctDisplayIndex(g.question);
  assert.ok(!f.body.hidden.includes(correct), 'la bonne réponse reste visible');
  assert.equal((await api('POST', `/games/${g.id}/fifty`, undefined, tokens.bob)).status, 400);
  const state = await api('GET', `/games/${g.id}`, undefined, tokens.bob);
  assert.deepEqual(state.body.hidden, f.body.hidden);
  const hiddenAnswer = await api('POST', `/games/${g.id}/answer`, { questionId: g.question.id, choice: f.body.hidden[0] }, tokens.bob);
  assert.equal(hiddenAnswer.status, 400);
  await api('DELETE', `/games/${g.id}`, undefined, tokens.bob);
});

test('chronomètre : réponse hors délai = 0 point', async () => {
  const s = await api('POST', '/games', { categoryId: ids.sport, mode: 'level', level: 1 }, tokens.carol);
  const g = s.body;
  assert.equal(g.timeLimit, 2);
  assert.ok(g.remainingMs > 0 && g.remainingMs <= 2000);
  await sleep(2200);
  const correct = await correctDisplayIndex(g.question);
  const a = await api('POST', `/games/${g.id}/answer`, { questionId: g.question.id, choice: correct }, tokens.carol);
  assert.equal(a.status, 200);
  assert.equal(a.body.timedOut, true);
  assert.equal(a.body.correct, false);
  assert.equal(a.body.points, 0);

  // temps écoulé côté application : choice = null
  const n = await api('POST', `/games/${g.id}/next`, undefined, tokens.carol);
  const b = await api('POST', `/games/${g.id}/answer`, { questionId: n.body.question.id, choice: null }, tokens.carol);
  assert.equal(b.body.timedOut, true);
  assert.equal(b.body.chosenIndex, null);
  await api('DELETE', `/games/${g.id}`, undefined, tokens.carol);
});

test('défi complet : passage des 3 niveaux, aide bonus, score cumulé', async () => {
  const { result, transitions } = await playGame(tokens.carol, { categoryId: ids.culture, mode: 'challenge' }, alwaysRight);
  assert.equal(transitions.length, 2);
  assert.deepEqual(transitions.map((t) => t.nextLevel), [2, 3]);
  assert.ok(transitions.every((t) => t.passed && t.bonusHint));
  assert.equal(result.won, true);
  assert.equal(result.mode, 'challenge');
  assert.equal(result.levelReached, 3);
  assert.equal(result.points, 3 * 10 + 3 * 20 + 3 * 30);
  assert.equal(result.total, 9);
});

test('défi complet : échec au niveau 1 (moins de 60 %)', async () => {
  const { result, last } = await playGame(tokens.bob, { categoryId: ids.culture, mode: 'challenge' }, alwaysWrong);
  assert.equal(last.levelResult.passed, false);
  assert.equal(result.won, false);
  assert.equal(result.levelReached, 1);
  assert.equal(result.total, 3);
});

test('statut level_end entre deux niveaux du défi', async () => {
  const s = await api('POST', '/games', { categoryId: ids.culture, mode: 'challenge' }, tokens.alice);
  let g = s.body;
  for (let i = 0; i < 3; i++) {
    const a = await api('POST', `/games/${g.id}/answer`, { questionId: g.question.id, choice: await correctDisplayIndex(g.question) }, tokens.alice);
    if (i === 2) {
      assert.equal(a.body.game.status, 'level_end');
      assert.equal(a.body.game.hints, 4);
    }
    g = (await api('POST', `/games/${g.id}/next`, undefined, tokens.alice)).body;
  }
  assert.equal(g.level, 2);
  assert.equal(g.questionNumber, 1);
  assert.equal(g.status, 'question');
  await api('DELETE', `/games/${g.id}`, undefined, tokens.alice);
  assert.equal((await api('GET', `/games/${g.id}`, undefined, tokens.alice)).status, 404);
});

// ---------------------------------------------------------------- historique, profil, classement
test('historique et correction', async () => {
  const h = await api('GET', '/me/history?limit=10', undefined, tokens.alice);
  assert.equal(h.status, 200);
  assert.equal(h.body.total, 1);
  assert.equal(h.body.items[0].points, 60);
  assert.equal(h.body.items[0].hasCorrection, true);
  assert.ok(!Number.isNaN(Date.parse(h.body.items[0].playedAt)));

  const d = await api('GET', `/me/history/${ids.aliceGame}`, undefined, tokens.alice);
  assert.equal(d.status, 200);
  assert.equal(d.body.answers.length, 3);
  for (const a of d.body.answers) {
    assert.equal(a.isCorrect, true);
    assert.equal(a.chosenIndex, a.correctIndex);
    assert.equal(a.options.length, 4);
  }
  // un autre joueur ne voit pas cette partie, l'admin si
  assert.equal((await api('GET', `/me/history/${ids.aliceGame}`, undefined, tokens.bob)).status, 404);
  assert.equal((await api('GET', `/me/history/${ids.aliceGame}`, undefined, tokens.admin)).status, 200);

  const bobHist = await api('GET', '/me/history', undefined, tokens.bob);
  const lost = bobHist.body.items.find((i) => i.points === 0);
  const detail = await api('GET', `/me/history/${lost.id}`, undefined, tokens.bob);
  assert.ok(detail.body.answers.every((a) => !a.isCorrect && a.chosenIndex !== a.correctIndex));
});

test('statistiques du profil calculées sur les vraies parties', async () => {
  const s = await api('GET', '/me/stats', undefined, tokens.carol);
  assert.equal(s.status, 200, s.raw);
  // carol : 20 pts (niveau 1) + 180 pts (défi) ; parties abandonnées non comptées
  assert.equal(s.body.games, 2);
  assert.equal(s.body.totalPoints, 200);
  assert.equal(s.body.bestScore, 180);
  assert.equal(s.body.correctAnswers, 11);
  assert.equal(s.body.answeredQuestions, 12);
  assert.equal(s.body.accuracy, 92);
  assert.equal(s.body.recent.length, 2);
  assert.equal(s.body.recent[1].points, 180, 'du plus ancien au plus récent');
  assert.equal(s.body.globalRank, 1);
  const culture = s.body.categories.find((c) => c.id === ids.culture);
  assert.equal(culture.best, 180);
  assert.equal(culture.games, 2);
});

test('classement global, par catégorie et par période', async () => {
  const g = await api('GET', '/leaderboard', undefined, tokens.bob);
  assert.equal(g.status, 200);
  assert.deepEqual(g.body.entries.map((e) => [e.username, e.points]), [['carol', 180], ['alice', 60], ['bob', 0]]);
  assert.deepEqual(g.body.entries.map((e) => e.rank), [1, 2, 3]);
  assert.equal(g.body.me.username, 'bob');
  assert.equal(g.body.me.rank, 3);

  const week = await api('GET', '/leaderboard?period=week', undefined, tokens.bob);
  assert.equal(week.body.entries.length, 3);
  assert.equal(week.body.period, 'week');

  const sport = await api('GET', `/leaderboard?categoryId=${ids.sport}`, undefined, tokens.bob);
  assert.equal(sport.body.entries.length, 0, 'aucune partie terminée en sport');
  assert.equal((await api('GET', '/leaderboard?period=year', undefined, tokens.bob)).status, 400);

  // le meilleur score par catégorie est exposé
  const cats = await api('GET', '/categories', undefined, tokens.carol);
  const culture = cats.body.find((c) => c.id === ids.culture);
  assert.equal(culture.best, 180);
  assert.equal(culture.challengeBest, 180);
  assert.equal(culture.levels[0].best, 20);
  assert.equal((await api('GET', `/scores/best/${ids.culture}`, undefined, tokens.carol)).body.best, 180);
});

test('égalité au classement : même rang', async () => {
  await playGame(tokens.bob, { categoryId: ids.culture, mode: 'level', level: 2 }, alwaysRight); // bob : 60 comme alice
  const g = await api('GET', '/leaderboard', undefined, tokens.bob);
  const ranks = Object.fromEntries(g.body.entries.map((e) => [e.username, e.rank]));
  assert.equal(ranks.carol, 1);
  assert.equal(ranks.alice, 2);
  assert.equal(ranks.bob, 2);
});

test('détails d\'un quiz', async () => {
  const d = await api('GET', `/categories/${ids.culture}/quiz?level=2`, undefined, tokens.alice);
  assert.equal(d.status, 200, d.raw);
  assert.equal(d.body.mode, 'level');
  assert.equal(d.body.playable, true);
  assert.equal(d.body.me.best, 60);
  assert.equal(d.body.me.games, 1);
  assert.equal(d.body.top.length, 2);
  const ch = await api('GET', `/categories/${ids.culture}/quiz`, undefined, tokens.alice);
  assert.equal(ch.body.mode, 'challenge');
  assert.equal(ch.body.levels.length, 3);
  assert.equal(ch.body.top[0].username, 'carol');
  assert.equal((await api('GET', `/categories/${ids.culture}/quiz?level=5`, undefined, tokens.alice)).status, 400);
});

test('changement de mot de passe', async () => {
  const wrong = await api('PUT', '/auth/password', { currentPassword: 'nope', newPassword: 'NewSecret456' }, tokens.alice);
  assert.equal(wrong.status, 400);
  const weak = await api('PUT', '/auth/password', { currentPassword: 'Secret123', newPassword: 'abc' }, tokens.alice);
  assert.equal(weak.status, 400);
  const ok = await api('PUT', '/auth/password', { currentPassword: 'Secret123', newPassword: 'NewSecret456' }, tokens.alice);
  assert.equal(ok.status, 200, ok.raw);
  assert.equal((await api('POST', '/auth/login', { username: 'alice', password: 'Secret123' })).status, 401);
  assert.equal((await api('POST', '/auth/login', { username: 'alice', password: 'NewSecret456' })).status, 200);
});

test('suppression d\'une question et d\'une catégorie (cascade)', async () => {
  assert.equal((await api('DELETE', `/questions/${ids.question}`, undefined, tokens.admin)).status, 200);
  assert.equal((await api('DELETE', `/questions/${ids.question}`, undefined, tokens.admin)).status, 404);
  assert.equal((await api('DELETE', `/categories/${ids.sciences}`, undefined, tokens.admin)).status, 200);
  assert.equal((await api('DELETE', `/categories/${ids.sciences}`, undefined, tokens.admin)).status, 404);
});

test('un compte supprimé perd immédiatement l\'accès', async () => {
  const r = await api('POST', '/auth/register', { username: 'temp_user', password: 'Secret123' });
  await db.query("DELETE FROM users WHERE username = 'temp_user'");
  assert.equal((await api('GET', '/categories', undefined, r.body.token)).status, 401);
});

test('limitation des tentatives de connexion (anti force brute)', async () => {
  let last;
  for (let i = 0; i < 45; i++) last = await api('POST', '/auth/login', { username: 'alice', password: 'bad-pass-1' });
  assert.equal(last.status, 429);
  assert.ok(last.headers.get('retry-after'));
});
