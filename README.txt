OpenPole web folder
===================

What is here:
- index.html         browser page with js-dos
- serve-local.ps1    local static server without Node.js dependency
- serve-local.bat    starts the local server on http://localhost:8080
- server.mjs         optional Node.js static server
- sync-from-win11.*  copies the current DOS game files from ../openpole-win11
- game/              browser-loaded DOS files

First start:
1. Run sync-from-win11.bat
2. Run serve-local.bat
3. Open http://localhost:8080

Notes:
- Do not open index.html with file://
- To use another port, run: serve-local.bat 8090
- After updating POLE.OVL in openpole-win11, run sync-from-win11.bat again
- In the game window use EN keyboard layout
