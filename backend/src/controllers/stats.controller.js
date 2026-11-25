const stats = require('../services/stats.service');
const v = require('../utils/validate');

async function profile(req, res) {
  res.json(await stats.profile(req.user.id));
}

async function history(req, res) {
  const limit = v.integer(req.query.limit, 'limit', { min: 1, max: 100, required: false }) || 20;
  const offset = v.integer(req.query.offset, 'offset', { min: 0, required: false }) || 0;
  const categoryId = req.query.categoryId ? v.id(req.query.categoryId, 'catégorie') : null;
  res.json(await stats.history(req.user.id, { limit, offset, categoryId }));
}

async function historyDetail(req, res) {
  res.json(await stats.historyDetail(req.user, v.id(req.params.id)));
}

async function leaderboard(req, res) {
  const period = v.oneOf(req.query.period, 'période', ['all', 'week', 'month'], 'all');
  const limit = v.integer(req.query.limit, 'limit', { min: 1, max: 100, required: false }) || 50;
  const categoryId = req.query.categoryId ? v.id(req.query.categoryId, 'catégorie') : null;
  res.json(await stats.leaderboard({ categoryId, period, limit, userId: req.user.id }));
}

async function bestScore(req, res) {
  res.json({ best: await stats.bestScore(req.user.id, v.id(req.params.categoryId, 'catégorie')) });
}

module.exports = { profile, history, historyDetail, leaderboard, bestScore };
