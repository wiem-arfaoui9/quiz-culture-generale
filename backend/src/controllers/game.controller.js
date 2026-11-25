const games = require('../services/game.service');
const v = require('../utils/validate');
const { badRequest } = require('../utils/http');

const gameId = (value) => {
  if (typeof value !== 'string' || !/^[0-9a-f-]{36}$/i.test(value)) throw badRequest('Identifiant de partie invalide.');
  return value;
};

async function start(req, res) {
  const mode = v.oneOf(req.body.mode, 'mode', ['level', 'challenge'], 'level');
  const categoryId = v.id(req.body.categoryId, 'catégorie');
  const level = mode === 'level' ? v.integer(req.body.level, 'niveau', { min: 1, max: 3 }) : 1;
  res.status(201).json(await games.start(req.user.id, { categoryId, mode, level }));
}

async function current(req, res) {
  res.json(games.current(req.user.id, gameId(req.params.id)));
}

async function answer(req, res) {
  const questionId = v.id(req.body.questionId, 'question');
  // choice = index affiché (0 à 3), ou null quand le temps est écoulé
  const choice = req.body.choice === null || req.body.choice === undefined
    ? null
    : v.integer(req.body.choice, 'réponse', { min: 0, max: 3 });
  res.json(await games.answer(req.user.id, gameId(req.params.id), { questionId, choice }));
}

async function next(req, res) {
  res.json(games.next(req.user.id, gameId(req.params.id)));
}

async function fifty(req, res) {
  res.json(games.fifty(req.user.id, gameId(req.params.id)));
}

async function abandon(req, res) {
  games.abandon(req.user.id, gameId(req.params.id));
  res.json({ message: 'Partie abandonnée.' });
}

module.exports = { start, current, answer, next, fifty, abandon };
