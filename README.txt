OpenPole web folder
===================

What is here:
- index.html         browser page with js-dos
- server.mjs         tiny local static server
- serve-local.bat    starts the local server on http://localhost:8080
- sync-from-win11.*  copies the current DOS game files from ../openpole-win11
- game/              browser-loaded DOS files

First start:
1. Run sync-from-win11.bat
2. Run serve-local.bat
3. Open http://localhost:8080

Notes:
- Do not open index.html with file://
- After updating POLE.OVL in openpole-win11, run sync-from-win11.bat again
- In the game window use EN keyboard layout
