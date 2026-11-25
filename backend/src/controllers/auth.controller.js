const auth = require('../services/auth.service');
const v = require('../utils/validate');

async function register(req, res) {
  const username = v.username(req.body.username);
  const password = v.newPassword(req.body.password);
  res.status(201).json(await auth.register(username, password));
}

async function login(req, res) {
  const username = v.text(req.body.username, "nom d'utilisateur", { max: 50 });
  const password = v.password(req.body.password);
  res.json(await auth.login(username, password));
}

async function me(req, res) {
  res.json({ user: await auth.me(req.user.id) });
}

async function changePassword(req, res) {
  const current = v.password(req.body.currentPassword, 'mot de passe actuel');
  const next = v.newPassword(req.body.newPassword, 'nouveau mot de passe');
  await auth.changePassword(req.user.id, current, next);
  res.json({ message: 'Mot de passe modifié.' });
}

module.exports = { register, login, me, changePassword };
