# game/ — gameplay core

Main scene, global state autoloads, beatmap playback, the cuttable entities (notes, bombs, chains,
arcs, walls), sabers, scoring/health and the in-world HUD. Root `AGENTS.md` rules and Pico 4
constraints apply here unchanged.

## Entry points and runtime flow

- Main scene: `res://game/BeepSaber_Game.tscn` (`run/main_scene` in `project.godot`), script
  `BeepSaber_Game.gd` (`class_name BeepSaber_Game`).
- Autoloads living in `game/`: `Constants` (`Constants.gd`), `Scoreboard` (`Scoreboard.gd`),
  `Settings` (`Settings.gd`). Others are under `game/scripts/` and `game/ui/` (`Utils`,
  `MixedReality`, `Highscores`, `PlayCount`, `UI_AudioEngine`, `GlobalReferences`).
- `Map` (`Map.gd`) is **not** an autoload: a `RefCounted` with only `static` state (stacks,
  `current_info`, `beat_distance`, `half_jump_beats`, colours).
- Game states are `GameState` objects in `game/scripts/GameState/`. `_transition_game_state()`
  sets `gamestate` and calls its `_ready(game)`; `BeepSaber_Game._physics_process` calls
  `gamestate._physics_process(self)` each tick. Each state's `_ready` shows/hides every HUD node.
- Startup (`_ready`): fills `GlobalReferences.*_pool` from `$BeepCubePool` etc. and presizes them
  (cubes 100, links 100, bombs 30, walls 15, arcs 15), inits `vr`, then enters `gamestate_mapselection`.
- Preload: the menu's `difficulty_changed` -> `_preload` reads the picked difficulty's map file and song on a
  `WorkerThreadPool` task (`_read_song`) once it stayed picked `PRELOAD_DELAY_SECONDS`; `_start_map` takes them
  (`_take_preload`, waiting if still reading). Nothing on the main thread waits for the read of a song scrolled past:
  each step through the list froze for the last song's read (owner, 2026-10-29). What an earlier read left is emptied by
  the next read's worker (`_stale_songs`): freeing a big map on the main thread held up the pick.
- Stage shaders: at the first launch after a build changed them, `_warm_up_stages` draws them all behind the black
  (`env/StageWarmup.gd`), so none is compiled in a song.
- Start: menu signal `start_map` -> `start_map(info, difficulty)` (from the menu or a restart behind a black fade, `START_*`,
  which stays until the frames run smoothly, `_until_smooth`) ->
  `_start_map` -> `Map.load_beatmap()` (threaded
  parsers fill `note_stack`, `bomb_stack`, `obstacle_stack`, `arc_stack`, `chain_stack`,
  `event_stack`, reversed so `pop_back()` is the next item) -> colours, song stream, `lead_in`,
  `Scoreboard.restart()`, `_clear_track()` -> `gamestate_playing`.
- Spawning: `GameStatePlaying._process_map()` (`scripts/GameState/Playing.gd:60`) pops every item
  with `beat <= current_beat + Map.half_jump_beats` (plus `Cuttable.FLY_SECONDS` for all but walls, to fly in), `acquire()`s from the pool and calls
  `spawn(info, current_beat)`. Arcs mark head/tail cubes spawned this tick (`set_arc_head/tail`);
  chains go through `ChainLink.construct_chain()`, which flags the head cube with `make_chain_head()`.
  Events go to `event_driver.process_event()` at `current_beat` (no look-ahead).
- Movement: `Cuttable._physics_process` (cubes, links, bombs) and `Wall._physics_process` move
  along the lane at `Map.beat_distance * Map.beats_per_second()`; `Arc._process` moves per render
  frame. All stop while `Scoreboard.paused`.
- Cutting: `SwingableRayCast.area_collided` -> `LightSaber._handle_area_collided()` (wired in
  `LightSaber.tscn`; a ray that started inside a box counts only on the saber's own notes and chain links) -> `Cuttable.cut(saber, speed, plane, controller)`. `BeepCube.cut` scores via
  `Scoreboard.note_cut` or `bad_cut("wrong saber")` and emits `cutted(correct_saber)` (arcs listen);
  `ChainLink.cut` -> `Scoreboard.chain_link_cut`; `Bomb.cut` -> `bad_cut("bomb")`. `cut` returns the cut's
  quality (`Scoreboard.cut_quality`: approach and centre, known at once), which picks its sound (`DefaultSaber.hit`)
  and, for notes, its vibration (`BeepCube.*_RUMBLE*`); a mistake (0) plays only its own sound.
- Miss: `Cuttable._physics_process` calls `on_miss()` past `Constants.MISS_Z`; cubes/links report
  `bad_cut("miss")` at `miss_place()` (back up their own lane, so 90/360 lanes and links show it ahead), bombs just release.
- Walls: `PlayerHead` `area_entered/exited` (group `wall`) -> `_in_wall`, `Scoreboard.enter_wall()`
  / `exit_wall()`; `_check_and_update_saber()` keeps calling `enter_wall()` while walled.
- Stage switch: a pick in the song menu (`Settings.environment`) goes through `_switch_stage_in_black` (fade down
  `STAGE_FADE_SECONDS`, `_apply_environment`, hold `STAGE_HOLD_SECONDS` and `_until_smooth`, fade up; the fade is
  `ResultMoment`'s quad);
  elsewhere `_apply_environment` at once, and `start_map` sets the song's stage.
- Practice (owner, 2026-10-30, redesigned the same day): `start_practice(info, difficulty, start, speed)` sets
  `Map.practice`, `practice_start` (song seconds) and `practice_speed` (percent, 50-200; `Map.speed_percent()`
  replaces the Speed modifier everywhere the song's pace is read: `beats_per_second`, the song's pitch, the Music bus,
  the lead-in), then `start_map`, which keeps the map as loaded (`Map.snapshot`, `_practice_stacks`), places the
  practice panel (`PRACTICE_PANEL_*`: 60 degrees right, 11 below the eye, 1.3 m; turned with the track on 90/360
  maps) and waits there (`_practice_hold` -> `GameStatePracticeHold`: song stopped, track empty, pointers on).
  Play (`_practice_play`) restores the map, drops what comes before the point (`Map.skip_before`: notes, bombs, arcs
  and chains before it, walls ended by then; the passed light events replayed at once), counts down while the first
  notes fly in and plays the song from `song_start`, the point less `PRACTICE_PRE_ROLL_SECONDS` and the fly-in.
  Grabbing the playhead (pointer, or the left thumbstick: `_practice_stick`, `PRACTICE_STICK_*`) while
  playing stops the song and empties the track; letting go plays from there. The start point
  (`_practice_start_point`) stays where it was set: Restart plays from it, setting it jumps there, and the song's end
  waits there. With Repeat on, reaching the end point (`_practice_end_point`, `_practice_check_end`) plays from the
  start point again after the countdown. Pause (panel, B/Y/menu, focus lost) holds where it is (no score screen, owner's choice 2A); Exit goes to the menu (`_stop_practice`). Health never
  changes, no record or play count is saved, the HUD shows only the accuracy (`Hud._set_practice`). After a fail, the
  score screen's "Practice this part" (`EndScore.practice_part`) waits `PRACTICE_BEFORE_FAIL_SECONDS` before the fail
  at `Settings.practice_speed`. The Music bus's pitch fix runs at higher quality (`Utils.PITCH_SHIFT_*`).
- End: `SongPlayer.finished` -> `_on_song_ended()` -> highscore/playcount -> `EndScore.show_score()`
  -> `gamestate_newhighscore` or `gamestate_mapcomplete`.

## File map (root)

- `BeepSaber_Game.gd/.tscn` — main scene: states, pools, health/fail, colours, rumble, recenter; makes the `Hud` (`hud/`).
- `Health.gd` (class `Health`) — the health rules per fail mode (`start_value`, `next_value`); `BeepSaber_Game` keeps
  the value, the rails and the fail. Tested by `tests/test_health.gd`.
- `Map.gd` — beatmap v2/v3/v4 parsing into stacks, note jump (`set_note_jump`), `beats_per_second()`
  (includes `Settings.music_speed`), map/custom colours with handedness overrides.
- `Constants.gd` — layout, scoring, health, fail modes, modifier bitmasks, UI/danger colours.
- `Settings.gd` — persisted `config.ini` options; every setter calls `set_and_emit()` -> `changed(name)`.
- `Scoreboard.gd` — points, combo/multiplier, accuracy, wall/miss/bomb penalties; signals
  `score_changed`, `points_awarded`.
- `LightSaber.gd/.tscn/.gdshader` — saber collision, show/hide anims, swing history for swing
  scoring, floor burn raycast, `left_saber`/`right_saber` shader globals.
- `SlashBlock.gd` — a note (the game's cube model, in the selected song's colours per the Map colors chip, with a
  small note of the other colour on a top corner) 75 degrees to the dominant hand's side, where no saber reaches
  while using the song menu: cutting it down with that hand's saber (tip >= 2 m/s, untuned) or pointer + trigger
  breaks it in two (`CutPiece`) and plays the selected song (`MainMenu.play_selected`); a wrong cut buzzes. The
  game shows it only while a song is picked and nothing covers the menu (`BeepSaber_Game._update_slash_block`).
- `BodyTest.gd` — body test prototype (More tab > Body Test): guard and low-stance holds, punch, squat and side-step drills that speed up
  until the player misses 3 of 8, then charged moves (power punch from guard, squat + uppercut, squat + stand up)
  held 1-8 s before GO, to measure move timings and stance holds for the planned Workout mode. Logs every rep as
  `BODYTEST,` lines and a CSV in `<APPDATA_PATH>bodytest/` (the `reach` row puts reach and eye height in the
  last two columns, `guard` the left and right fist-to-eye distance in `time_ms`/`peak_speed`, `low_stance` the eye
  drop in the eye-drop column; charged rows put the hold in `interval_ms` and ok / no_stance / broke_at_<ms> / missed
  in the last `outcome` column). Thresholds are untuned starting values.
- `CutFlash.gd` (class `CutFlash`) + `CutSpark.gdshader` — a cut's sparks, as Beat Saber's (measured in
  doc/research/cut-dust-plan.md section 7): small white-hot streaks with a note-coloured rim, born on the note mesh's
  faces where the cut crosses them (`flash` takes the cut plane's normal and the mesh's transform and box), out from
  those faces and along the swing, a strong smooth drag, slight gravity, gone in under a second. The shader moves them
  in closed form from a `now` clock; the blades (`sabers`, set by `BeepSaber_Game._ready`, plus `test_blade` for the
  bench) push a burst's sparks only when they pass near it, never into the note lanes ahead (`SPARK_*`, `WAKE_*`,
  `LANE_*`). The same sparks for everything a saber does (owner, 2026-10-28): `spray` sends a few, rate-capped per
  source, where the blades touch (`BeepSaber_Game._rumble_on_clash`) and where a blade sinks into the floor or
  platform (`LightSaber`, with the burn mark). `SparkStreak.gdshader` + the static `spark_mesh()`: Metal Factory's
  trailed sparks.
- `FloorReflection.gd` (class `FloorReflection`) + `FloorReflection.gdshader` (body in `FloorReflection.gdshaderinc`;
  `FloorReflectionMR.gdshader` adds the portal mask, used only in mixed reality) — the notes and blades faintly mirrored in
  the deck: two MultiMeshes refilled each frame, drawn at the deck's depth in a depth-only pass then colour, so a lower
  note's reflection hides an upper one's (no second render, no screen read); fades by depth and distance; off with
  the deck (round 90/360 platform); in mixed reality shown in the room too, at `MIXED_REALITY_STRENGTH` 0.3 (Bored, 2026-11-03), and through the portal. Made in `BeepSaber_Game._ready`; `stage_capture --notes 1` shows it too.
- `LowResGlow.gd` (class `LowResGlow`) — glow without Godot's glow pass (that pass costs ~5 ms on the Pico 4).
  Its image sees only the light bars plus black occluders (`tag_sources`: the sky, Night City's towers); structure
  farther than `glow_depth` that beams can go behind or into needs one, or their glow shows on it.
- `Benchmark.gd` (class `Benchmark`) — hands-off GPU benchmark (Settings > Advanced, or `tools/bench.sh`).
- `DebugView.gd` (class `DebugView`) — Settings > Advanced switches that leave parts of the scene out to measure
  their GPU cost; bits of the `debug_view` shader global, never saved. In mixed reality the cycle (flag file
  `debug_cycle`) runs `MR_CYCLE_STEPS` instead: the world behind the portals' sky, cloud sea and dust one by one
  (`MR_NO_*`, `MRSpace.show_parts`), then the reflection, notes, walls and sabers, 100 s in all.
- `event_driver.gd/.tscn` — lighting events and background; `floor.gd/.tscn` — floor and burn marks; on 90/360 maps
  `set_round` swaps its square border bars for a ring of lights on the round platform (`TrackDeck`).
- `SpectatorWindow.gd/.tscn` — desktop spectator camera/HUD.
- Menus and panels (song menu, settings, end score, highscores, pause, `vr_slider`) live in `ui/`.
- `vr_goggles.gdshader` + `.glb` (the headset model in `BeepSaber_Game.tscn`), `GodotSplash.tscn`, `BlackWhiteThem.tres`, `background*.tres` — visuals.

## Entity folders

- `notes/` — notes, chain links, arcs, bombs, walls and their `Cuttable` base; see `notes/AGENTS.md`.
- `sabers/` — saber visuals listed in `Settings.SABER_VISUALS`: `default/` (`DefaultSaber`,
  `SaberTail`), `particles/` (`particles_saber.gd` extends `DefaultSaber`, clash sounds).
- `data/` — static assets: `background/` panoramas and backdrop meshes, `maps/` bundled `Songs/` and
  `Playlists.json`, UI theme, logo, button texture, cut/click/saber sounds, miss/health/clear/menu
  sounds (`tools/make_feedback_sounds.py`), the fail sound (`tools/make_fail_sound.py`), shared shaders/meshes.

## Invariants and gotchas

- Moving the playspace (where notes reach the player, `Constants.HIT_PLANE_Z`, the `Track` node, `XROrigin3D`,
  lane or row positions, player height handling) moves everything the player cuts or dodges together. After such
  a change check each kind on the headset, not only notes: notes and chains arrive on the beat at the hit plane;
  bombs and walls pass where the notes do and still hit the head (`PlayerHead`) and sabers; each arc's head and
  tail sit on its two notes and the arc stays attached while it flies in; anything that measures distance in
  world space instead of track space (`global_transform`, `MISS_Z`, despawn checks, beat accuracy) is updated.

- Light comes from a source. Every beam, laser and glow in the scenery starts at a place a real fixture
  could sit (floor, rig, ring, sky edge), and moves the way a real light does: a beam turns around the
  fixture it comes out of, never around its middle. In `event_driver.tscn` a laser's pivot node is the
  fixture; its ribbon mesh is offset by half its length so it starts at the pivot (`ribbon` is 32 m long,
  centred; a `Bar7` scaled 3 on z sits at z -48). Animate the pivot, not the mesh.

- Pooling: every spawned entity must `release()` exactly once (`PooledNode3D.release` warns on
  repeats). Cube/link with `cube_cuts_falloff` release only after both `CutPiece`s die
  (`Cuttable._on_cut_piece_died`). `clear_from_track()` must hide and release if not yet released;
  `_clear_track()` calls it on every `track` child. Hidden entities set `PROCESS_MODE_DISABLED`;
  cubes/links re-enable in `spawn()` before starting their jump (`Cuttable.start_jump`).
- New pooled scenes go through `_on_ScenePool_new_scene_instanced()` (`BeepSaber_Game.gd:624`):
  added to `track` forever, shown one frame at presize to warm shaders, then hidden via
  `hide_cube()` or `hide_pooled()`. A new entity type needs one of those.
- Pooled instances are reused, so `spawn()` must reset every per-instance state (see the chain-head
  reset in `BeepCube.gd:74-79`). The cube `ShaderMaterial` is `resource_local_to_scene`
  (`BeepCube.tscn:76`); its collision `BoxShape3D`s are not, yet `BeepCube.gd:55-58` and
  `ChainLink.gd:95-99` resize them per spawn (shared across instances). Report, don't silently "fix".
- Danger colour (`framed_wall.tres`, `bomb_glow.tres`) and `Arc` materials are shared; set via
  `_update_danger_color()` and `update_left/right_color()` in `BeepSaber_Game.gd`.
- Colours: always read `Map.color_left/right` (handedness-aware getters), not `Settings.color_*`, at spawn.
- Health: all damage goes through `update_health(delta, mistake)` (`BeepSaber_Game.gd:156`);
  `FAIL_MODE_LIVES`/`INSTANT` only react to `mistake`. Fail is `_fail_song()` (sets `failing`, pauses
  Scoreboard, fades rumble, closes a low-pass on the song and fades it, empties the track (`_empty_track`: notes
  fall onto the deck, bounce, settle and dissolve, walls and arcs sink into it, then `_clear_track`), shows FAILED after `FAIL_WORD_DELAY`, fades to black, then `_on_song_ended()`;
  `start_map` takes the filter off); guard new logic with `not failing`.
- Rumble: `_check_and_update_saber()` only sets rumble when `not controller.is_simple_rumbling()`,
  so cut rumble in `BeepCube.cut` wins for its duration.
- Timing: song time comes from `get_current_time()` (negative during `lead_in`). After restart,
  Playing waits for `_audio_synced_after_restart` before processing the map.
- Arcs move in `_process`, everything else in `_physics_process`; keep new movement in physics so it
  lines up with saber collisions.
- Physics rate: `project.godot` doesn't set `physics/common/physics_ticks_per_second`, so it is Godot's 60 until
  `vr.apply_refresh_rate()` sets it to the display rate (72, or 90) once XR starts; desktop runs and headless
  tests stay at 60 (checked with Godot 4.6.2, 2026-10-31). Physics is GodotPhysics3D. `physics/common/physics_jitter_fix` stays at Godot's
  default 0.5 (one tick per frame when the rates match): at 0.0 frames ran 0 or 2 ticks, and the second repeats the
  controller pose (2026-11-18).
- `LightSaber._physics_process` writes `left_saber`/`right_saber` globals (declared in
  `project.godot` `[shader_globals]`); renaming them breaks `Arc.gdshader`.
- Compatibility renderer only (root `AGENTS.md`): no Vulkan-only shader features; GPU particles are
  already disabled on Android.
- Known oddities, report don't fix unasked: `BeepSaber_Game.tscn:344` connects to a missing
  `_on_right_controller_button_pressed`; `Map.gd:150` `continue` skips `i += 1`;
  `Constants.gd:79-80` `DIFFICULTY_HANDEDNESS_IGNORE` equals `FORCE_RIGHT`.

## Where to change X

- Add a setting: property with setter calling `set_and_emit()` and a `default_values` entry in
  `Settings.gd`, control + handler in `ui/settings_Panel.gd/.tscn`, react in an
  `on_settings_changed(key)` (`BeepSaber_Game.gd:365` or `LightSaber.gd:79`).
- Add a note type: info class in `game/BeatmapInfo/`, parser + stack in `Map.gd` (`load_beatmap`),
  scene extending `Cuttable` with `spawn/cut/on_miss/clear_from_track/hide_*`, a `ScenePool` node in
  `BeepSaber_Game.tscn` wired to `_on_ScenePool_new_scene_instanced`, presize in `_ready`, a
  `GlobalReferences` slot, and a spawn loop in `Playing._process_map`.
- Tune scoring/health: constants in `Constants.gd` (`OPENSABER_*`, `SWING_*`, `HEALTH_*`); logic in
  `Scoreboard.gd`, cut accuracy in `BeepCube.cut`, swing angles in `LightSaber.gd`.
- Note colours/presets: `Settings.COLOR_PRESETS`/`color_left/right`; map overrides in
  `Map.set_colors_from_custom_data()`; propagation in `update_left/right_color()`.
- HUD element: see `hud/AGENTS.md`; mirror in `SpectatorWindow` if it should show there.
- Test: `godot --headless --path . res://tests/test_map_info.tscn` for parsing changes; anything
  touching spawning, cutting, rendering, rumble or XR needs a headset run with `adb logcat`.

## Subfolders with their own docs

- `notes/` — the things that fly at the player; see `notes/AGENTS.md`.
- `hud/` — in-song HUD (score, combo, accuracy, time, health, cut numbers); see `hud/AGENTS.md`.
- `scripts/` — game states, scene pools, controller, UI raycast, highscores, utils; see `scripts/AGENTS.md`.
- `ui/` — map download/BeatSaver/name-selector panels, UI audio, menu theme; see `ui/AGENTS.md`.
- `BeatmapInfo/` — parsed map/difficulty/note info classes; see `BeatmapInfo/AGENTS.md`.
