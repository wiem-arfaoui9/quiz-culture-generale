const categories = require('../services/category.service');
const questions = require('../services/question.service');
const v = require('../utils/validate');

async function list(req, res) {
  res.json(await categories.list(req.user.id));
}

async function get(req, res) {
  res.json(await categories.get(v.id(req.params.id), req.user.id));
}

/** Détails d'un quiz : /categories/:id/quiz?level=1|2|3 (sans level = défi complet). */
async function quizDetails(req, res) {
  const level = v.integer(req.query.level, 'niveau', { min: 1, max: 3, required: false });
  res.json(await categories.quizDetails(v.id(req.params.id), level, req.user.id));
}

async function create(req, res) {
  res.status(201).json(await categories.create(v.category(req.body)));
}

async function update(req, res) {
  res.json(await categories.update(v.id(req.params.id), v.category(req.body)));
}

async function remove(req, res) {
  await categories.remove(v.id(req.params.id));
  res.json({ message: 'Catégorie supprimée.' });
}

async function listQuestions(req, res) {
  res.json(await questions.listByCategory(v.id(req.params.id)));
}

module.exports = { list, get, quizDetails, create, update, remove, listQuestions };
