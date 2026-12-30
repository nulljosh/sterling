# Florin loop handoff (2026-12-29, night)

## What the loop is
Make the game fun, then QA it with video and screenshots until it earns an A+.

## Where things stand
Basic play works: swimming, coins that part and settle, leaps, splashes, gems, score and combo.
`?test` passes and one exported frame looks right. Not tried by hand yet: keyboard, touch, frame rate.
No sound, no story, no money bags. The gameplay research was not run.

## Next, in order
1. Play it by hand and fix how it feels.
2. Run one research subagent: gameplay ideas for movement games plus a short original story.
3. Build the story as 5 or 6 chapters with captions, one goal each.
4. Record video and screenshots, grade, fix, repeat until A+.

## Update: now 3D
Godot 4 project, main.gd. 90 second rounds, gems add 2s, hoops add 6s. Duck is Sterling (original).
Run: `godot --path .`  Test: `godot --headless --path . -- --test`  Frames: `-- --shot=/some/dir`
Without Homebrew, unzip Godot from godotengine.org into ~/Applications.
The older notes above about index.html are out of date. Not done: sound, story, video QA, playing by hand.

## Restart prompt
```
/loop Florin: read docs/LOOP-HANDOFF.md. Spawn one subagent to research gameplay and an original story, build it in, then QA with video and screenshots and fix until A+.
```
