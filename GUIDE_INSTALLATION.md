# QuizMaster : guide d'installation (version 2)

Application de quiz de culture générale (QCM) :
**Flutter** (application) + **Node.js / Express** (API) + **MySQL** (base de données).

```
QuizMaster/
├── backend/            → l'API (Node.js + MySQL)
│   ├── server.js       → point d'entrée
│   ├── src/
│   │   ├── config/     → lecture du fichier .env
│   │   ├── db/         → connexion MySQL, schéma, questions de départ
│   │   ├── middleware/ → authentification, sécurité, erreurs
│   │   ├── routes/     → liste des routes
│   │   ├── controllers/→ lecture et validation des requêtes
│   │   ├── services/   → logique métier (jeu, scores, classement…)
│   │   └── utils/      → validation, erreurs HTTP
│   └── tests/          → tests automatiques de l'API
├── app/                → l'application Flutter (lib/, test/, pubspec.yaml)
└── GUIDE_INSTALLATION.md
```

## 1. Ce qu'il faut installer (une seule fois)

| Outil | Pourquoi | Où le trouver |
|---|---|---|
| **MySQL** (ou MariaDB) | La base de données | XAMPP, WAMP ou MySQL Installer |
| **Node.js** 18 ou plus récent (LTS conseillée) | Lance l'API | https://nodejs.org |
| **Flutter SDK 3.24 ou plus récent** | Construit l'application | https://docs.flutter.dev/get-started/install |
| **Chrome** | Le plus simple pour tester | https://www.google.com/chrome |

Vérifie Flutter avec `flutter doctor`, et sa version avec `flutter --version` (3.24 minimum).
Si ta version est plus ancienne : `flutter upgrade`.

## 2. Démarrer MySQL

Ouvre XAMPP ou WAMP et démarre **MySQL**.

Le fichier `backend/.env` contient les réglages (il est prêt pour XAMPP / WAMP : `root` sans mot de passe).
Si ton MySQL a un mot de passe, modifie `DB_PASSWORD`. Le fichier `backend/.env.example` décrit chaque réglage.

La base `quizmaster`, ses tables, le compte admin et 42 questions sont créés **automatiquement** au premier démarrage.

**Tu as déjà une base de la version 1 ?** Rien à faire : au démarrage, l'API ajoute seulement ce qui manque
(une table `score_answers`, 4 colonnes dans `scores`, des index). Les comptes, questions et scores existants sont conservés.

## 3. Lancer l'API (backend)

**Windows** : double-clique sur `backend/start-backend.bat`.

**Ou dans un terminal :**
```
cd backend
npm install
npm start
```

Tu dois voir `API QuizMaster prête sur http://localhost:3000`. **Laisse cette fenêtre ouverte.**

Test rapide : ouvre http://localhost:3000/api/health → `{"status":"ok", …}`.

Le message `[sécurité] JWT_SECRET faible` est normal en local (voir la section 8 avant toute mise en ligne).

## 4. Lancer l'application Flutter

Dans un **deuxième** terminal :
```
cd app
flutter create . --project-name quizmaster
flutter pub get
flutter run -d chrome
```

- `flutter create .` génère les dossiers Android, Windows, web… (une seule fois). Il ne touche pas à `lib/` ni à `test/`.
- Windows : `flutter run -d windows`. Émulateur Android : `flutter run`.

## 5. Se connecter

| Compte | Identifiant | Mot de passe | Droits |
|---|---|---|---|
| Administrateur | `admin` | `Admin123` | Joue, et gère catégories et questions (Profil → « Gérer les catégories et les questions ») |
| Joueur | créé avec « Créer un compte » | 8 caractères min., avec une lettre et un chiffre | Joue |

La session est mémorisée : l'application reste connectée au prochain lancement (7 jours).

## 6. Vérifier que tout fonctionne (tests automatiques)

**API** (MySQL doit être démarré ; une base séparée `quizmaster_test` est créée puis supprimée) :
```
cd backend
npm test
```
29 tests : inscription, connexion, droits admin, validation, déroulement des parties, chronomètre, 50/50,
anti-triche, calcul des scores, historique, correction, profil, classement, anti force brute.

**Application** :
```
cd app
flutter analyze
flutter test
```

## 7. Android : réglages obligatoires

Dans `app/android/app/src/main/AndroidManifest.xml` :

1. Juste avant la balise `<application`, ajoute :
```xml
<uses-permission android:name="android.permission.INTERNET"/>
```
2. Dans la balise `<application ...>`, ajoute (uniquement pour une API en `http`, en local) :
```xml
android:usesCleartextTraffic="true"
```

**Émulateur Android** : rien d'autre à faire (adresse `10.0.2.2` déjà prévue).

**Vrai téléphone** : PC et téléphone sur le même Wi-Fi, puis lance avec l'IP du PC (`ipconfig`, ligne « Adresse IPv4 ») :
```
flutter run --dart-define=API_URL=http://192.168.1.20:3000/api
```
Autorise le port 3000 dans le pare-feu Windows si la connexion échoue.

## 8. Avant une mise en ligne

Dans le fichier `.env` du serveur :

| Réglage | Valeur |
|---|---|
| `NODE_ENV` | `production` (l'API refuse alors de démarrer avec un `JWT_SECRET` faible) |
| `JWT_SECRET` | 32 caractères aléatoires minimum : `node -e "console.log(require('crypto').randomBytes(48).toString('hex'))"` |
| `ADMIN_PASSWORD` | un vrai mot de passe, **avant** le premier démarrage |
| `CORS_ORIGIN` | l'adresse du site Flutter web, ex. `https://quiz.mon-site.com` |
| `TRUST_PROXY` | `true` si l'API est derrière Nginx, Render, Railway… |
| `SEED_DEMO` | `false` si tu ne veux pas les questions de départ |

Application : `flutter build web --dart-define=API_URL=https://api.mon-site.com/api`
(même option pour `flutter build apk`). Utilise **https** en production.

Limites connues pour la suite : les parties **en cours** et le compteur anti force brute sont gardés en mémoire.
C'est parfait pour un serveur unique ; pour plusieurs instances derrière un répartiteur, il faudra un stockage partagé (Redis).

## 9. Problèmes fréquents

| Message | Cause et solution |
|---|---|
| `Serveur injoignable` (dans l'application) | L'API n'est pas lancée (étape 3), ou mauvaise adresse (`API_URL`). |
| `connect ECONNREFUSED` au démarrage de l'API | MySQL n'est pas démarré (étape 2). |
| `Access denied for user 'root'` | Corrige `DB_PASSWORD` dans `backend/.env`. |
| `EADDRINUSE` / port 3000 occupé | Change `PORT` dans `backend/.env` et lance l'app avec `--dart-define=API_URL=http://localhost:NOUVEAU_PORT/api`. |
| `Trop de tentatives` | 20 tentatives de connexion en 15 min depuis la même adresse : attends ou redémarre l'API. |
| Erreur sur `onPopInvokedWithResult` ou `sdk` | Flutter trop ancien : `flutter upgrade` (3.24 minimum). |
| `flutter` n'est pas reconnu | Ajoute `flutter\bin` au PATH de Windows, puis rouvre le terminal. |

## 10. Données

- **Voir les données** : phpMyAdmin (`http://localhost/phpmyadmin`), base `quizmaster`.
  Tables : `users`, `categories`, `questions`, `scores` (une ligne par partie terminée), `score_answers` (chaque réponse, pour la correction).
- **Remettre à zéro** : supprime la base `quizmaster` puis relance l'API.

## 11. Règles du jeu

- Chaque question : 4 réponses, une seule juste. L'ordre des réponses est mélangé à chaque partie.
- Temps par question : 20 s (niveau 1), 25 s (niveau 2), 30 s (niveau 3). Temps écoulé = 0 point.
- Bonne réponse : 10 points × niveau. Jusqu'à 10 questions tirées au hasard par niveau.
- **Quiz par niveau** : réussi avec 60 % de bonnes réponses.
- **Défi complet** : niveaux 1 → 3 à la suite ; 60 % requis pour passer au niveau suivant, +1 aide 50/50 par niveau réussi.
- Aide 50/50 : 3 au départ, retire 2 mauvaises réponses.
- **Classement général** : somme des meilleurs scores de chaque catégorie. **Par catégorie** : meilleur score.
- Tout est réglable dans `.env` (`TIME_LIMIT_LEVEL1`…, `QUESTIONS_PER_LEVEL`).

## 12. Les routes de l'API

Toutes les routes commencent par `/api`. « Connecté » = en-tête `Authorization: Bearer <jeton>`.

| Méthode et route | Accès | Rôle |
|---|---|---|
| `GET /health` | public | État de l'API |
| `POST /auth/register`, `POST /auth/login` | public | Renvoie `{ token, user }` |
| `GET /auth/me`, `PUT /auth/password` | connecté | Compte, changement de mot de passe |
| `GET /categories`, `GET /categories/:id` | connecté | Catégories, questions par niveau, meilleurs scores |
| `GET /categories/:id/quiz?level=1` | connecté | Détails d'un quiz (sans `level` : défi complet) |
| `POST /games` | connecté | Démarre une partie `{ categoryId, mode: "level"|"challenge", level }` |
| `GET /games/:id` | connecté | État de la partie en cours |
| `POST /games/:id/answer` | connecté | `{ questionId, choice }` (choice = 0 à 3, ou `null` si temps écoulé) |
| `POST /games/:id/next`, `POST /games/:id/fifty`, `DELETE /games/:id` | connecté | Question suivante, 50/50, abandon |
| `GET /me/history`, `GET /me/history/:id` | connecté | Historique, correction d'une partie |
| `GET /me/stats` | connecté | Statistiques du profil |
| `GET /leaderboard?period=all|month|week&categoryId=` | connecté | Classement |
| `GET /scores/best/:categoryId` | connecté | Meilleur score (route de la v1, conservée) |
| `POST / PUT / DELETE /categories` | **admin** | Gestion des catégories |
| `GET /categories/:id/questions`, `POST / PUT / DELETE /questions` | **admin** | Gestion des questions |

Routes de la v1 **supprimées pour raison de sécurité** : `GET /quiz/:categorie/:niveau` (envoyait les bonnes réponses
au téléphone) et `POST /scores` (le téléphone choisissait son score). Le serveur gère désormais toute la partie.

Cloned and tested by Ela
