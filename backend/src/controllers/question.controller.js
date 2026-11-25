const questions = require('../services/question.service');
const v = require('../utils/validate');

async function create(req, res) {
  res.status(201).json(await questions.create(v.question(req.body, { requireCategory: true })));
}

async function update(req, res) {
  res.json(await questions.update(v.id(req.params.id), v.question(req.body)));
}

async function remove(req, res) {
  await questions.remove(v.id(req.params.id));
  res.json({ message: 'Question supprimée.' });
}

module.exports = { create, update, remove };
