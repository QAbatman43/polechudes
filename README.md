# Pole Chudes

This repo contains a private playable setup of the DOS game plus a browser wrapper.

## Folders

- `openpole-win11` - local Windows 11 DOSBox setup with the current `POLE.OVL`
- `openpole-web` - browser wrapper powered by `js-dos`

## Local DOS run

Open `openpole-win11/run.bat`.

## Local web run

1. Run `openpole-web/sync-from-win11.bat`
2. Run `openpole-web/serve-local.bat`
3. Open `http://localhost:8080`

## Notes

- `openpole-web/game` is synced from `openpole-win11`
- `openpole-win11/RGG-WORDS.txt` stores the current custom word list
- `openpole-win11/build-rgg-ovl.ps1` rebuilds `POLE.OVL`
