@echo off
rem Double-clique sur ce fichier pour installer (1re fois) et lancer l'API.
cd /d %~dp0
if not exist node_modules (call npm install)
npm start
pause
