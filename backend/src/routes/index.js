
// Toutes les routes de l'API, regroupées par domaine.
const express = require('express');
const { asyncHandler: h } = require('../utils/http');
const { requireAuth, requireAdmin } = require('../middleware/auth');
const { rateLimit } = require('../middleware/security');
const { config } = require('../config');

const authC = require('../controllers/auth.controller');
const catC = require('../controllers/category.controller');
const qC = require('../controllers/question.controller');
const gameC = require('../controllers/game.controller');
const statsC = require('../controllers/stats.controller');
const chatController = require('../controllers/chatController');
const hintController = require('../controllers/hint.controller');
const router = express.Router();

const authLimiter = rateLimit({
  windowMs: config.rateLimit.authWindowMs,
  max: config.rateLimit.authMax,
  message: 'Trop de tentatives. Réessaie dans quelques minutes.',
});

// ---- Routes publiques ----
router.get('/health', (req, res) =>
  res.json({ status: 'ok', time: new Date().toISOString() })
);

router.post('/auth/register', authLimiter, h(authC.register));
router.post('/auth/login', authLimiter, h(authC.login));

// ---- Routes pour les utilisateurs connectés ----
router.use(requireAuth);
router.post('/games/:id/hint', h(hintController.hint));


router.get('/auth/me', h(authC.me));
router.put('/auth/password', h(authC.changePassword));

// Chatbot IA
router.post('/chat', h(chatController.chat));
router.post('/hints', h(hintController.hint));

router.get('/categories', h(catC.list));
router.get('/categories/:id', h(catC.get));
router.get('/categories/:id/quiz', h(catC.quizDetails));

router.post('/games', h(gameC.start));
router.get('/games/:id', h(gameC.current));
router.post('/games/:id/answer', h(gameC.answer));
router.post('/games/:id/next', h(gameC.next));
router.post('/games/:id/fifty', h(gameC.fifty));
router.delete('/games/:id', h(gameC.abandon));
router.get('/me/stats', h(statsC.profile));
router.get('/me/history', h(statsC.history));
router.get('/me/history/:id', h(statsC.historyDetail));
router.get('/leaderboard', h(statsC.leaderboard));
router.get('/scores/best/:categoryId', h(statsC.bestScore)); // conservée (ancienne API)

// ---- Routes administrateur ----
router.post('/categories', requireAdmin, h(catC.create));
router.put('/categories/:id', requireAdmin, h(catC.update));
router.delete('/categories/:id', requireAdmin, h(catC.remove));
router.get('/categories/:id/questions', requireAdmin, h(catC.listQuestions));
router.post('/questions', requireAdmin, h(qC.create));
router.put('/questions/:id', requireAdmin, h(qC.update));
router.delete('/questions/:id', requireAdmin, h(qC.remove));

module.exports = router;

