const { askChatbot } = require('../services/aiService');

async function chat(req, res) {
  const { messages } = req.body;
  if (!Array.isArray(messages) || messages.length === 0) {
    return res.status(400).json({ message: 'Message manquant' });
  }

  // keep only the last 6 messages, valid roles, and short texts
  const clean = messages
    .slice(-6)
    .filter((m) => (m.role === 'user' || m.role === 'assistant') && typeof m.content === 'string')
    .map((m) => ({ role: m.role, content: m.content.slice(0, 500) }));

  try {
    const reply = await askChatbot(clean);
    res.json({ reply });
  } catch (e) {
    res.status(502).json({ message: "L'IA est indisponible pour le moment." });
  }
}

module.exports = { chat };