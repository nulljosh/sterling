# Sterling

A Godot 4 game (`main.gd`, everything built in code), public, live at sterling.jaybulb.com and listed on scold.jaybulb.com.
Original character, art and story only.

- Test: `godot --headless --path . -- --test`. Footage: add `--write-movie out.avi -- --film` (the duck plays itself).
- Menus: `--cards=dir` saves a picture of each card (add `--touch` for the phone ones). The `qa` workflow runs the test and these on every push; look at its `cards` pictures, since this iMac must not render.
- A script error leaves headless Godot running forever with no output, so send the log to a file and stop it yourself.
- Godot takes about a minute to start on the iMac. Wait; it is not hung.
- `site/` is the landing page. The web build goes in `/play/`.

## The loop
See `docs/LOOP-HANDOFF.md`.
