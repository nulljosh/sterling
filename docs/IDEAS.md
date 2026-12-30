# Sterling ideas (2026-12-30)

Keep the swimming as it is. These add goals, weight and shine. Sizes are rough lines of GDScript. Nothing here has been tried or measured on a phone.

## What similar games do
- [Tiny Wings](https://en.wikipedia.org/wiki/Tiny_Wings): one extra input (dive harder) turns momentum into skill. Small missions raise your multiplier.
- [Jetpack Joyride](https://en.wikipedia.org/wiki/Jetpack_Joyride): three live missions at all times.
- [Alto's Adventure](https://www.hardcoregaming101.net/altos-adventure/): tricks and combos feed speed.
- [Dolphin Up](https://apps.apple.com/ca/app/dolphin-up/id512064780): flips and spins in the air build higher jumps.

## Ranked by fun per effort

1. **Clean dive or belly flop** (physics, 25). On re-entry take `steep = -vel.y / vel.length()`. Over 0.6: keep speed, combo +1, "CLEAN". Under 0.25: `vel *= 0.4`, big splash, joke caption. In air, DIVE adds `vel.y -= 20.0 * dt`, so players can aim the landing and chain leaps. This replaces the current `speed > 8` combo rule.
2. **Gold Rush** (gameplay, 35). At combo 5, for 8 s: double score, gems drift to the duck (`g.position.move_toward(p, 12*dt)` within 8 m), warmer light, faster wake, rising music-box tones.
3. **Juice** (fun, 30). `pitch_scale = 1.0 + combo * 0.08` on pickup sounds. Camera shake on big splashes (`cam.h_offset`, `v_offset`). Squash and stretch the duck with a Tween. Flap the wings (keep references to them). A dark flat disc under the duck while airborne helps aim at hoops. `Input.vibrate_handheld(30)` on phones that support it.
4. **Make the gold shine** (graphics, 15). Metal needs something to reflect, and the background is flat colour. Give `env` a `Sky` with a warm `ProceduralSkyMaterial`, keep `BG_COLOR`, and set `reflected_light_source = REFLECTION_SOURCE_SKY`. Then raise coin metallic to about 0.7.
5. **Cheaper coins** (phones, 30). There are about 16,500 coins at 72 triangles each, roughly 1.2 million. Use `radial_segments = 8` (about 0.5 million) and split the MultiMesh into a 4x4 grid so off-screen chunks are culled. This pays for the other graphics work.
6. **Three missions per round** (gameplay, 60). "3 hoops without touching a wall", "2 big airs", "5 clean dives". Each done raises a permanent multiplier saved in `user://`. Gives a reason to replay.
7. **Waves and wake in the gold** (physics and graphics, 40). In `coin.gdshader` add a slow sine swell to surface coins, and pass the last 8 duck positions as a `vec3[8]` to leave a fading furrow. Keep the hoop and dive checks at y = 0.
8. **Air spins** (gameplay, 40). Steering hard in the air spins the duck. Each full turn pays 500 x combo, but only on a clean landing.
9. **Duck and vault polish** (graphics, 50). A rim-light shader on the duck so he reads against gold. Light shafts as a few additive quads. Arches and lanterns on the walls.
10. **Story** (below, 60).

## Story: The Long Swim
Sterling got rich, then bought everyone he knew. Now nobody will swim with him. Each red gem holds a promise someone signed over to him. Grab it and he tears it up.

Five short chapters, unlocked by total gems over all rounds, shown with the existing `_card`:
1. Pip, a nervous newt intern, gets his weekends back. He starts holding hoops.
2. Mabel, a hedgehog manager with notes, gets hers. Her notes become the missions.
3. Otto, a mole who polishes coins, gets his name back. The gold shines brighter.
4. The whole town is freed. Heads bob in the gold and cheer big airs.
5. Sterling signs back the last paper: his own, "be rich before anything else". Ending card: "Room for everyone. Bring a towel."

It grows out of the current captions, so keep those and add the chapters after. Each helper is a few primitives, built like the duck.

## Cautions
- Compatibility renderer [supports glow, fog, decals and MSAA](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html), but skip real-time shadows on phones.
- On a slow phone, turn off MSAA and glow first.
- `tools/pack.gd` lists files by name. Add any new shader or script there or the web build will miss it.
- Extend `--test` for the dive rule and Gold Rush, and watch a `--film` run after each change.

## Suggested order
5, 4, 1, 3, 2, then missions and story.
