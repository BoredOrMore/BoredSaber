# game/notes/ — what flies at the player

Notes (`BeepCube`), chain links, arcs, bombs and walls, and the `Cuttable` base they share. Read the root
`AGENTS.md` first (notes are the brightest thing in view: "Light", "Colour rules") and `game/AGENTS.md` for the
spawn, cut and miss flow, pooling rules and "Add a note type".

Mixed reality: every shader here includes `game/env/portal_mask.gdshaderinc` and discards, last in its fragment, where
a note still beyond the room's walls isn't seen through the portal, so notes come in through the hole. A new note
shader does the same.

## Entry points and flow

- Spawned from `GameStatePlaying` (`game/scripts/GameState/Playing.gd`) out of `ScenePool`s in `BeepSaber_Game.tscn`
  (`GlobalReferences.*_pool`); every instance lives under `track` and is reused (`spawn()` resets it).
- `Cuttable.gd` (class `Cuttable`, a `PooledNode3D`): base of `BeepCube`, `ChainLink`, `Bomb`: lane movement,
  rotation, miss past `Constants.MISS_Z`, cut-piece release. Walls (`Wall.gd`) and arcs (`Arc.gd`) move themselves.
- Cuts: the saber's swing cast calls `Cuttable.cut(saber, speed, plane, controller)`; scoring goes to `Scoreboard`
  (`game/Scoreboard.gd`), swing angles come from `game/LightSaber.gd`.

## File map

- `Cuttable.gd` (class `Cuttable`): base for `BeepCube`, `ChainLink`, `Bomb`: lane movement, rotation, miss,
  piece release. A 90/360 lane turns about the player's standing point (`Constants.LANE_PIVOT_Z`, as Beat Saber), so a
  90° note is cut 0.65 m to the player's side; `lane_z()` is its place along its lane as if unturned (jump and miss go
  by it). `Wall.gd` and `Arc.gd` turn about the same point in their own `spawn`. Also Beat Saber's note jump (`start_jump`/`_apply_jump`): the visual (mesh) is full size at its row
  from the start and turns to its cut direction in the first 30% of the jump, by jump progress; it faces the head
  only on 90/360 maps. Before that it flies in like Beat Saber's: spawned `FLY_SECONDS` (0.975) early, its visual
  rushes from `FLY_DISTANCE` (300 m) beyond the jump start (`fly_offset`; arcs use it by their head, walls fly only in mixed reality, by their near face, so they come through the portal: `Wall._fly`, Bored 2026-11-03).
  The place and hitbox stay on the track.
- `BeepCube/` — `BeepCube.gd` (note; `cutted` signal, scoring, rumble), `BeepCube_CutPiece.gd`
  (`CutPiece` RigidBody halves, `MAX_LIFETIME` 0.3 s), `BeepCube_SliceParticles.gd/.tscn` (GPU particles freed
  on Android/Web), `BeepCube.gdshader` (body in `BeepCube.gdshaderinc`: `color`, `is_dot`, `arrows_enabled`,
  `is_chain_head`, cut uniforms; the arrow is drawn from its shape, `arrow_distance`, and `BeepCubeEmission.png` only
  gives its halo), `CutHalf.gdshader` (the same body with `CUT_HALF`: a Plain note's halves, shaded at the mesh's
  corners because they fill much of the view; `CutPiece._pick_shader`, Reflective halves keep `BeepCube.gdshader`),
  `note_gloss.gdshaderinc` (the polished note look, shared with `ChainLink.gdshader`).
  `BeepCubeTest.tscn` is a standalone test scene.
- `Chain/` — `ChainLink.gd` (bezier link placement, lenient hitbox, link scoring), shader, mesh.
- `Arc/` — `Arc.gd` (mesh from `ArcInfo.mesh_arrays`, magnet material on head cut), `Arc.gdshader`
  (reads `left_saber`/`right_saber`). Static `left_material`/`right_material(_magnet)` are shared.
- `Bomb/` — `Bomb.gd`, `BombGlow.gdshader` + `bomb_glow.tres` (`danger_color`); `BombMerged.gdshader` draws body and
  glow hull in one call (`Bomb.merged_mesh`, the default; body in `BombMerged.gdshaderinc`, `BombMergedMR.gdshader`
  adds the portal mask, swapped in by `Bomb.use_portal_mask` only in mixed reality); `BombMesh.tscn` + `BombBody.gdshader` are the two-mesh
  bomb `Bomb.classic` brings back to compare.
- `Wall/` — `Wall.gd` (resizes box mesh/shape per wall), `FramedWall.gdshader` + `framed_wall.tres` (the wall: box plus
  edge bars, one draw call; the frame is an unstable animated laser wave (eye-facing ribbons, width and shape jitter by noise, no straight line), telling it apart from red stage light; each wall gets its own `wall_seed`
  instance uniform in `Wall.spawn` and one of six line motions, so walls out together never move alike).

## Invariants and gotchas

- Pooled instances are reused: `spawn()` resets every per-instance state; `release()` exactly once (`game/AGENTS.md`).
- Notes, chains and arcs keep their own colour: `fog_disabled`, no stage light or env reflection on them.
- The `.material` files here are binary (`RSCC`) and embed their shader's path: moving a shader means re-saving the
  material (load it, set `shader` to the new path, `ResourceSaver.save`), a text edit can't fix it.
  `BeepCube/BeepCube.material` points at a texture that no longer exists and nothing uses it.
- Danger colour (`framed_wall.tres`, `bomb_glow.tres`) and the arc materials are shared; set from `BeepSaber_Game.gd`.

## Where to change X

- Note look: `BeepCube.gdshaderinc` + `note_gloss.gdshaderinc` (shared with `ChainLink.gdshader`); mesh `note_round.glb`
  from `tools/models/note_round.py -- game/notes/BeepCube`.
  The player picks the look in Settings > Visuals > Look, "Note style" (`Settings.note_style`, the global
  `note_plain` set by `BeepSaber_Game._apply_note_style`): Plain (`note_plastic`, glossy plastic, the look from before 2026-12-25 that the owner brought back on 2026-12-27, the default) or
  Reflective (`note_polished`). Check a change on both.
  The Reflective face mirrors a small room of its own (`note_studio`), never the stage. Its thin lines are the mirrored
  spots squeezed at the rounded edge; the owner wants them (2026-12-25). A refracting glass note cost 62-69 FPS on the
  headset.
- Cut accuracy and points: `BeepCube.cut`, `ChainLink.cut`; the score rules: `game/Scoreboard.gd`, `game/Constants.gd`.
- Wall or bomb look: `FramedWall.gdshader` / `BombMerged.gdshader` (the bomb's classic one beside it).
- A new note type: "Add a note type" in `game/AGENTS.md`.

## Checking a change

- `godot --headless --path . --import`, then `tests/` (`test_swing_rating` covers scoring).
- Look on the Mac: `tools/capture/stage_capture.tscn` with `--note left`, `--bomb 1`, `--wall 1`, or `--map <song> --notes 1`.
- Then on the headset; anything touching cutting, spawning or rumble needs a play there.
