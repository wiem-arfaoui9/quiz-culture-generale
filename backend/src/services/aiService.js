
const SYSTEM_PROMPT =
  "Tu es l'assistant d'un quiz de culture générale. " +
  "Tu réponds en français, de façon claire et courte (5 phrases maximum). " +
  "Tu aides le joueur à comprendre : explications, contexte, indices. " +
  "Si le joueur te demande la réponse d'une question du quiz, " +
  "donne seulement un indice et ne donne pas la réponse directement.";


// Fonction utilisée par le chatbot existant

async function askChatbot(history) {
  const res = await fetch(
    'https://api.groq.com/openai/v1/chat/completions',
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${process.env.AI_API_KEY}`,
      },
      body: JSON.stringify({
        model: 'openai/gpt-oss-120b',
        max_completion_tokens: 1000,
        messages: [
          { role: 'system', content: SYSTEM_PROMPT },
          ...history,
        ],
      }),
    }
  );

  if (!res.ok) {
    const error = await res.text();
    console.error('Groq Chat error:', error);
    throw new Error(`Erreur IA (${res.status})`);
  }

  const data = await res.json();

  const reply = data.choices?.[0]?.message?.content?.trim();

  if (!reply) {
    console.error('Empty chatbot response:', JSON.stringify(data, null, 2));
    throw new Error('Réponse vide de l’IA');
  }

  return reply;
}


// Nouvelle fonction pour générer un indice
async function generateHint(questionText) {
  const res = await fetch(
    'https://api.groq.com/openai/v1/chat/completions',
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${process.env.AI_API_KEY}`,
      },
      body: JSON.stringify({
        model: 'openai/gpt-oss-120b',
        max_completion_tokens: 400,
        messages: [
          {
            role: 'system',
            content:
              "Tu es un assistant de quiz. " +
              "Donne un indice utile et concret pour aider le joueur. " +
              "Ne révèle jamais directement la réponse. " +
              "Réponds en français avec une ou deux phrases courtes."
          },
          {
            role: 'user',
            content: `Donne-moi un indice pour cette question : ${questionText}`
          }
        ],
      }),
    }
  );

  if (!res.ok) {
    const error = await res.text();
    console.error('Groq Hint error:', error);
    throw new Error('Erreur lors de la génération de l’indice.');
  }

  const data = await res.json();

  const hint = data.choices?.[0]?.message?.content?.trim();

  if (!hint) {
    console.error('Groq returned an empty hint:', data);
    throw new Error('L’IA a retourné un indice vide.');
  }

  return hint;
}


// Exporter les deux fonctions
module.exports = { askChatbot, generateHint };
