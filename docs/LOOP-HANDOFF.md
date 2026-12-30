# Sterling handoff (2026-12-30)

## State
- Live at sterling.jaybulb.com (`sh tools/site.sh deploy`), listed on scold.jaybulb.com with a clip (`scold/tools/games.py`).
- Repo nulljosh/sterling, release 1.3.0 (ad-hoc signed Mac app, not notarized).
- Mac app at ~/Applications/Sterling.app (release engine plus `dist/play/sterling.pck`).
- All of `docs/IDEAS.md` is in except light shafts, arches, and the helpers as characters.
- 1.3.0 added Settings (sound, steering, shake, vibration or full screen, fresh start) and What's new. Each new version adds a line to `NEWS` in `main.gd`; its top entry must match `config/version` (the test checks).
- Privacy link now lives in Settings.
- Clips come from a `--film` run: the duck plays itself.

## Left
1. Play it by hand on a real phone and listen to the sounds. Check the frame rate.
2. iOS: `docs/IOS.md`. Code fixes first (Quit button, in-app privacy link, notch, screenshot mode), then the workflow.
3. Before submitting: owner decides duck or magpie (App Review may read a top-hatted duck in coins as Scrooge McDuck).
4. Nice to have: light shafts, arches, Pip and friends in the vault.
5. /save.

Godot takes about a minute to start on the iMac. Wait; it is not hung.
