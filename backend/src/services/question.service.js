const db = require('../db');
const categories = require('./category.service');
const { notFound } = require('../utils/http');

const toQuestion = (r) => ({
  id: r.id,
  categoryId: r.category_id,
  level: Number(r.level),
  text: r.text,
  option1: r.option1,
  option2: r.option2,
  option3: r.option3,
  option4: r.option4,
  correctIndex: Number(r.correct_index),
  explanation: r.explanation || '',
});

async function listByCategory(categoryId) {
  if (!(await categories.exists(categoryId))) throw notFound('Catégorie introuvable.');
  const rows = await db.query('SELECT * FROM questions WHERE category_id = ? ORDER BY level, id', [categoryId]);
  return rows.map(toQuestion);
}

async function create(q) {
  if (!(await categories.exists(q.categoryId))) throw notFound('Catégorie introuvable.');
  const r = await db.query(
    `INSERT INTO questions (category_id, level, text, option1, option2, option3, option4, correct_index, explanation)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [q.categoryId, q.level, q.text, ...q.options, q.correctIndex, q.explanation || null],
  );
  const [row] = await db.query('SELECT * FROM questions WHERE id = ?', [r.insertId]);
  return toQuestion(row);
}

async function update(questionId, q) {
  const r = await db.query(
    `UPDATE questions SET level = ?, text = ?, option1 = ?, option2 = ?, option3 = ?, option4 = ?,
            correct_index = ?, explanation = ? WHERE id = ?`,
    [q.level, q.text, ...q.options, q.correctIndex, q.explanation || null, questionId],
  );
  if (r.affectedRows === 0) throw notFound('Question introuvable.');
  const [row] = await db.query('SELECT * FROM questions WHERE id = ?', [questionId]);
  return toQuestion(row);
}

async function remove(questionId) {
  const r = await db.query('DELETE FROM questions WHERE id = ?', [questionId]);
  if (r.affectedRows === 0) throw notFound('Question introuvable.');
}

module.exports = { listByCategory, create, update, remove };
