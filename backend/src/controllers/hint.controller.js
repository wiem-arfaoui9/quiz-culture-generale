const games = require('../services/game.service');
const { generateHint } = require('../services/aiService');
const v = require('../utils/validate');

async function hint(req, res) {
  const questionId = v.id(req.body.questionId, 'question');

  const question = games.getHintQuestion(
    req.user.id,
    req.params.id,
    questionId
  );

  try {
    const result = await generateHint(question.text);
    res.json({ hint: result });
  } catch (e) {
    console.error('AI Hint error:', e);
    res.status(502).json({
      message: "L'IA est indisponible pour le moment."
    });
  }
}

module.exports = { hint };