# game/env/ — stage environments

The scenery around the track: one rig script per stage (structure the lights hang on), the scenery/sky shaders,
the laser fixtures and bar batching, the track deck, and the air (haze globals, smoke, dust). Everything here is
driven by `EventDriver` (`game/event_driver.gd/.tscn`), which owns the five light groups.
Read the root `AGENTS.md` first ("Light", "Colour rules", "Pico 4 constraints").

## Entry points and flow

- Scene: `game/event_driver.tscn` (`Level/`): the sky `Sphere`, the five light-group holders (`DiagonalLasers`,
  `SquareLasers`, `Left/RightWavingLasers`, `TrackTurn/TrackLights`), the old `rings`, `ClassicRig`, `NeonGridRig`,
  `NightCityRig`, `MetalFactoryRig`, `PulseVoid`, `HengeRig`, `MonolithRig`, `VeilRig`, `LumiaRig`, `MeridianRig`, `NeonGrid` floor, `TrackDeck`, `StageSmoke`. Every rig is built at load
  (tool scripts, `_ready`) and stays in memory; only visibility changes.
- The track turns with the notes on 90/360 maps (`EventDriver._turn_track`): `Level/TrackTurn` (the edge light strips) and `TrackDeck.turn` (deck and curbs) turn about the player's
  standing point (`Constants.PLAYER_Z`) to `Map.track_rotation(show_beat)`, easing over `TRACK_TURN_TIME` (0.8 s,
  untuned; a cubic ease in and out that keeps its speed when a new turn comes mid-way). The platform, camera and XR origin never turn. `set_background` lays the turning
  parts out unturned (it writes global transforms), then turns them back.
  The turn cue (`TrackDeck.set_cue`, a chevron on the floor) eases the same way to `Map.cue_rotation(show_beat)`, the
  map's rotation events, so it leads the lanes (inner class `Turn` eases both).
- Stage choice: `Settings.ENVIRONMENTS` (`Settings.gd:35`, ids `classic`, `neon_grid`, `pulse_void`, `night_city`,
  `metal_factory`, `henge`, `monolith`, `veil`, plus `auto`). `EventDriver.pick_environment(map)`: a 90/360 difficulty
  (`Map.TURNING_CHARACTERISTICS`) always gets `henge`, the only stage ready for them (owner, 2026-10-29); else the
  player's pick, else `map_environment`:
  `Constants.MAP_ENVIRONMENTS` (map's Beat Saber env name), then `TAG_ENVIRONMENTS` (genre), then a folder-name hash
  into `AUTO_ENVIRONMENTS` (Metal Factory is never auto-picked). Called from `BeepSaber_Game.gd:173` (song start)
  and `:758` (menu).
- "Canyon" is not its own stage: it is Night City's layout (`NightCityRig.build`; the old row-of-buildings layout
  was removed 2026-10-31).
- `set_environment(id)`: lazily builds the stage's sky `ShaderMaterial` (`SKY_SHADERS`,
  `SKY_TEXTURES`; Classic keeps the scene's sky), copies the `bg_<type>_tint/intensity` params over, sets the
  Stinger bus reverb, `_rig.apply(id)` (`LightRig.gd`), `track_deck.set_stage(id)`, visibility, `set_background()`.
- `LightRig.apply(id)` (`LightRig.gd`, made by EventDriver as `_rig`): resets every laser/bar to its Classic transform (`classic_places`),
  then re-places them on the stage's carriers via the rig's static helpers (`ClassicRig.moving_head_spot/
  follow_spot`, `NeonGridRig.floodlight_bases/crane_lights/SURVEY_MASTS`,
  `LightRig._hang_canyon`, `PulseVoid.leg_floodlight/rim_beacon`, `MetalFactoryRig.RAIL_X/RAIL_TOP`). Also sets sky scale
  (`NEON_SKY_SCALE`/`CANYON_SKY_SCALE`), `fog_key` (`FOG_KEYS`), Pulse Void's, Classic's and Night City's quieter beams (`QUIET_BEAMS`), fixture kind per laser.
- Light events: `Playing.gd:73-75` sets `show_beat` and calls `process_event(EventInfo)` (no look-ahead). Types 0-4
  -> `turn_light_on/off`, `flash_*`, `fade_*` set each group's `light_color` on its beam material and the sky's
  `bg_<type>_tint/intensity`; flashes capped at `MAX_FLASHES_PER_SECOND` per group. Types 8/9 rings, 12/13 waving
  laser speed. Light colour reaches scenery only through globals and per-rig materials, never per-object.
- Show intensity: `start_show(events, bpm)` (`BeepSaber_Game.gd:188`) builds `intensity_curve` (event rate over a
  4 s window, normalised to the song's own 20th-90th percentile); `_update_show` smooths it into `_intensity` and the
  never-falling `_built`. `_built` drives Classic's scaffolds (`set_built`), Neon Grid/Pulse Void strip `level`,
  canyon windows. `_drop` is "the drop" for every stage (all strips, Pulse Void's `drop_beam`, Classic's rib sweep, Henge's
  flood, Monolith's slit) and takes `_intensity` to 1 (Metal Factory's hammers): `SongDrops.find` finds it where the
  intensity passes `STRIP_DROP` and moves it onto the song's own bass and level jump (`time_drops(stream)`, on a worker).
  `build_up(drops, beat, bpm)` looks `BUILD_UP_SECONDS` ahead for the next drop; `_update_sweep` turns the moving
  heads (`diagonal_lasers`) toward a point over the player and pans them, per stage in `SWEEPS` (every stage with beams;
  Night City's high heads only). `_encore`: what a stage saves for a song's second drop on (`ENCORE_FROM`, `drop_number`;
  a different thing on each stage): fans (`ENCORE_FANS`, in `_update_sweep`) or light that runs (`_show_encore`,
  `_encore_pass`; Monolith's in `_update_monolith`). `_update_hold`: the big areas (haze, washes, the skies' own lights by
  their `hold`) ease to `HOLD_LEVEL` before a drop, and with the stage's strips go dark for its last `HUSH_SECONDS`
  (`drop_in`), so the drop lands from black; the map's own beams, the lane's edges and Neon Grid's sun stay.
- Result moment: `result_mood(failed)` (from `BeepSaber_Game` at a fail and at a clear): a fail kills the lights and
  fades the danger colour into `result_air`, a clear a warm air and two spark bursts (`CLEAR_SPARK_PLACES`); fades in
  over 1 s, holds `RESULT_HOLD_SECONDS`, eases out (root `AGENTS.md`, Colour rules' exception). `stage_capture --result`.
- Menus: `set_menu_focus(true)`: house-tinted breathing lights, `classic_rig.set_built(1.0)`,
  pistons rest, no smoke and no extra haze (owner: the menus as clear as can be). `false`: smoke dissipates, all groups off until the map turns them on.
- Per frame (`EventDriver._process`): decays combo/mistake pulses, writes `cut_waves`,
  `_update_haze()` (sums the four beam materials' `light_color` + floor -> `env_light`, scaled to at most 1 so
  its hue holds, greyer the weaker (`SPILL_HUE_FROM`); a mostly-grey tint of it ->
  `env_haze`, plus `combo_glow`), track-deck light colour, Metal Factory vents, `_update_show`, canyon windows and
  signs, `_update_strips` / `_update_rib_strips`, `_follow_frames`, ring spin. Then `LaserFixtures._process`
  copies laser poses into fixture MultiMeshes and `LaserBatch._process` (priority 1000, last) copies bar poses.

## File map

Classic (the giant test tunnel)
- `ClassicRig.gd` (tool, `ClassicRig`): 120 m bore to `RIB_FAR` -600, ribs/lining/catwalks/props as MultiMeshes of
  glb models, six hanging scaffolds at `FRAME_Z`. `set_built` flies scaffolds in far-first; `_process` moves them;
  `drop_at`/`standing` let EventDriver (`_follow_frames`) carry the moving heads with their scaffold, beams off until it is
  down; the lamps under a deck ride with it too (LightRoom's `INSTANCE_CUSTOM.y`). On every
  stage a moving head's place is `LaserFixtures.YOKE_FOOT` over what it stands on, or it floats. Rib strips use `ArchStrip.gdshader`, the air
  round them `StripHalo.gdshader` (`rib_halo_material`, `RIB_HALO`).
  `LIGHT_ROOMS`: the key light, blocks of lit fog under every other scaffold; `set_room_light` (from EventDriver
  `_update_rib_strips`, the square bars' colour through `_glide`: eased over `ROOM_EASE_SECONDS` so a large area never flashes, faster to
  dark, and to another hue by way of a dip so red to blue never shows purple).
- `LightRoom.gdshader`: a light room's crisp lamps (their edges are geometry, `_add_lamp`), soft lit fog and floor pool, summed per vertex on `_light_room_mesh`'s
  grids; keep the work out of `fragment()` (per pixel it cost over 3x). `DebugView.LIGHT_ROOMS` hides them. The air breaks
  into vapour per pixel (`vapour.gdshaderinc`, `VAPOUR_*`).
- `FloorPatch.gdshader`: soft patches flat on the floor (`_add_floor_patches`, one MultiMesh): the shade under each prop
  (`SHADES`, move it with the prop in `classic_props.py`), the rooms' light at the near ribs' feet (`POOL_Z`, `POOL`) and
  the dark joints between the floor's plates (`PLATE`, gone past `SEAM_FADE`).
- Rib strips within `RIB_DIM_DEG` of the lane's end keep `LANE_REST` of their light (`ArchStrip`, custom data z).
- `EnvSolidRooms.gdshader`: EnvSolid with `ROOMS` (layer 12), the rooms' light landing on the tunnel.

Neon Grid
- `NeonGridRig.gd` (tool): three megastructure arches (`ARCH_A/B/C`), crane on C, survey masts, site props; arch
  strips (`strip_material`, `ArchStrip.gdshader`) carry the square bars' light, the air round them
  `StripHalo.gdshader` (`halo_material`). The arches don't mirror; the middle
  ground's site gates (`GATE_*`, unfinished half arches either side of the track) do; sun kept clear.
- `NeonGridFloor.gdshader`: static glowing grid (no scroll: vection), `MIN_LINE_PIXELS` prefiltered lines; terrain
  raised per vertex past a flat valley along the track (`flat_spots` from `NeonGridRig.ground_spots`, set by EventDriver);
  on the scene's `NeonGrid` node.
- `NeonGridSky.gdshader`: sunset sky from baked masks `neon_grid_sky_sharp/soft.png` (`tools/bake_neon_grid_sky.py`;
  per-pixel version cost ~4.5 ms GPU). `sun()`: the disc keeps its light's own colour and darkens to near black at its foot (`SUN_RISE`), where
  the notes come out of it (owner, 2026-12-25), as the horizon line does by `lane_air_lit`; never brighter than the light itself (owner, 2026-12-23), never out (`SUN_FLOOR`).
- `EnvSolidFloods.gdshader`: EnvSolid with `FLOODS` (layer 14), the arches, scaffold and crane (`flood_material`), each stone also lit by the strip under it (the
  strips' `light_color`, `level`, `drop`, `run`): the
  diagonal lasers' light up from every footing, the right waving lasers' down arch C from the crane. Their beams start
  540-780 m out, too far to see, so the light is on the structure (`EventDriver._wash`, eased, for all such areas).

Night City (canyon)
- `NightCityRig.gd` (tool): canyon (tower wall on `WALL_SIDE`, low roofs opposite, far city, landmark);
  `wall_*_spot` place lights; `set_windows` feeds layer 9.
- `EnvSolidCanyon.gdshader`: EnvSolid with `CANYON` + `WINDOWS`. `EnvSolidCanyonPlain.gdshader`: `CANYON` only, for
  near pieces that never show windows (saves the per-pixel window cost).
- `EnvSolidCanyonShell.gdshader`: EnvSolid with `CANYON` + `SHELL` (layer 10): a blown-up, see-through copy of the
  towers' bodies and the landmark, drawn from inside, fading out over `SHELL_BLUR_ANGLE` from their outline, so far
  edges melt into the sky with no screen read; nothing nearer than `SHELL_NEAR_FAR.x`. The sky's own skyline gets the
  same softness baked in (`tools/bake_night_city_sky.py` `EDGE_BLUR`). Untuned, not measured on the headset.
- `EnvSolidShell.gdshader`: the same layer 10 without `CANYON`, for Henge's slabs (`HengeRig`, one shell per quadrant,
  drawn flat black through `shell_color` so the haze doesn't ring them in a light line), Neon Grid's arches
  (`NeonGridRig`, the arch boxes) and Pulse Void's rim (`PulseVoid`, its segments' boxes).
- `CitySign.gdshader`: the shop signs sticking out of the tower wall (`WALL_SIGNS`) and the hotel's roof sign (`ROOF_SIGN`), square
  bars' light (`sign_material`). Faces from `city_signs.png` (`tools/bake_city_signs.py`): a new word or picture is a line in
  its `FACES`, then a place in the rig. Words say what a place is, never a brand (owner, 2026-12-23).
- `CloudSea.gdshader`: opaque heaving cloud plane below the roofs (no blending); EnvSolid's canyon fog meets it. The
  street under it shines through it and up the walls in the floor lights' colour (`set_street_light`, EnvSolid layer 16).
- `NightCitySky.gdshader`: tower skyline from `night_city_sky_sharp/soft.png` (`tools/bake_night_city_sky.py`);
  the windows dim round the lane's end with the air; `window_run`: the encore's band up the towers; `window_climb`:
  floor by floor before a drop. `EventDriver._update_city` drives that, the signs' light (they keep `CITY_SIGN_REST`), the
  beams' wait (`LightRig.dim_beams`) and the nearest roof beam's swing from the drop on; `ROOF_BEAM_ASIDE` keeps the roof
  beams' feet off the lane's end; `NEAR_WINDOWS`: the wall beside the lane has dim, neutral windows.

Pulse Void (the giant receiving dish)
- `PulseVoid.gd` (tool, `PulseVoid`): dish panels, feed cabin, four legs, rim girder and masts, props (glb models); seam strips (`seam_material`,
  `ArchStrip.gdshader`) lit rim-inward; `drop_beam` shown on the drop; `leg_floodlight`/`rim_beacon` place lasers.
  `has_seam`: every second ring near the rim has no strip, so the lines close up down the dish; `SEAM_THIN` is the same in
  `PulseVoid.gd` and `EnvSolid.gdshaderinc`.
- `EnvSolidSeams.gdshader`: EnvSolid with `SEAMS` (layer 13), the dish panels (`panel_material`): the seam strips' light on
  the panels either side, given the same `light_color`, `level` and `drop` as the strips (`EventDriver._update_strips`); and `BEACONS`
  (layer 15): the left and right waving lasers' light in from the rim, each on its half of the dish (`EventDriver._wash`).
- `PulseVoidSky.gdshader`: dark space with a low glow along the horizon either side of the track's end, computed from view
  direction (no texture); its two lights behind the notes come eased (`core_light`, `halo_light`: `EventDriver._wash`) and
  thin out round the lane, without an edge. `PulseVoidBeam.gdshader`: the drop's beam, additive, fading in with height.

Henge (24 monoliths round the player, for 90/360 maps; BLOCKOUT 2026-10-29)
- `HengeRig.gd` (tool, `HengeRig`): `SLAB_COUNT` black slabs (unlit, silhouettes) `RING_RADIUS` out, `QUADRANTS`
  MultiMeshes of slabs and of inner-edge strips; a floor disc whose vertex colour draws the gaps' light bands
  (`_floor_mesh`, `_band`); no lights of its own beside the edge strips.
  `slab_top(i)` places the lasers (`LightRig` "henge": diagonal beams straight up, waving lasers between; no square bars).
- `HengeStrip.gdshader`: the edge strips and the slabs they light (`slab_material`, `slab_width` above 0: black, lit beside each strip), left or right lasers' colour by which side of the track's turned line the
  slab stands (`track_turn.gdshaderinc`; `strip_material` params set each frame by EventDriver); `lit` lights the
  slabs one by one from straight ahead out to both sides alike, meeting behind (`EventDriver._update_henge`: `_built` x `HENGE_BUILT_SHARE`,
  all the way over a drop's run-up, `build_up`); no light events, dark.
  The edges have no white core, fade out by `EDGE_TOP`, and the slab behind the lane's end stays black (`NOTE_ZONE`, by
  `lane_air`). On the slabs, `foot_light`: the diagonal lasers' lamp along each slab's foot and its wash up the face (`EventDriver._wash`).
- `HengeFloor.gdshader`: dark ground plus vertex-colour bands of the haze's colour; `flood` (the drop, eased) brightens
  the bands and adds `FLOOD_LEVEL` grey, eased toward `FLOOR_MAX` below the notes; `ring_color`: a soft ring in the floor lights' colour (`RING_*`); `gap_light`: the square bars' light on the bands (`EventDriver._wash`). `HengeSky.gdshader`: dark with a
  neutral horizon glow (no `bg_<type>`; `rise`: it stands high in the encore). Picked only in the menu or for 90/360 maps; never by Follow map.

Light stages (Veil, Lumia, Meridian: no built structure, only moving light on a bare dark plain; owner 2026-12-27
"movement and light play, no detailed Construct"; BLOCKOUT 2026-12-27, untuned, GPU unmeasured, in the picker (Veil only), not in
the Auto pool yet; capture with `--env veil|lumia|meridian`)
- `light_stage.gdshaderinc`: shared uniforms the three stages' materials take (`diag/bar/left/right/floor_color`,
  `level` show intensity, `build` never-falling build-up, `drop` eased drop, `clock` show-paced seconds, `chapter`
  0-2 eased, `beat` the song's beat) and helpers
  (`ls_line`, `ls_ground`, `ls_far_fade`, `ls_hot`); include after `fog_light.gdshaderinc`. Every frame
  `EventDriver._update_light_stage` sets them on the visible rig's `materials` and on the sky (`LIGHT_*` consts there); left and right colours come up
  in `LIGHT_SIDE_RISE_SECONDS` and fade in `LIGHT_SIDE_FALL_SECONDS` so fast swaps read as a sweep.
- `VeilRig.gd` (tool, `VeilRig`): a plain (`VeilFloor.gdshader`: seams at +-`SEAM_X`, pools under the curtains) and
  one mesh of thread quads on both sides from `CURTAIN_NEAR` to `CURTAIN_FAR` (`VeilThread.gdshader`: each thread a
  segment morphing through three chapters by `chapter` (owner 2026-12-27): Veil curtains (height and lean from
  `level`, `build`, `drop`, a beat kick through the run-up), Loom (threads woven into a canopy over the aisle, above
  y 40 over the track), Rise (threads standing on the seams, their tips climbing at staggered phases, lit half their
  climb, dim high above the horizon and straight ahead, a beat pulse); pulses on `clock`, a hot spot at each thread's
  foot, min pixel width).
  Motion (owner 2026-12-28: "movement, the scene shift in objects and playing with space", then "immersion"; SKETCH,
  untuned): the curtains run from behind the player (`CURTAIN_NEAR` +20) so they flank them; in Veil each thread is a
  5 m blade turning on the map's ring spins (`turn`, as a wave down the curtain) and on each good cut's ring
  (`player_light.gdshaderinc`); ring zooms, or a run-up when the map has none, glide the curtains in to `SEAM_IN`
  (`squeeze`, the floor's seams follow); a drop throws them out and splits them into pieces carried past the player; a
  chapter change is a journey (old shape off to the horizon, new one in from behind the player, nearest first); one of
  six line motifs at a time (`motif_*`, changed every `EventDriver.MOTIF_BEATS`). The diagonal lasers stand from
  `BEAM_NEAR`.
  Chapters begin at the song's two longest peak sections and stay to the end; the shape leans `CHAPTER_LEAD` toward
  the next over the `CHAPTER_LEAD_SECONDS` before (`EventDriver.chapter_beats`, `CHAPTER_*` consts; tested in
  `tests/test_show_intensity.gd`). `LightRig` "veil": diagonal beams from
  `beam_foot` meet at `BEAM_MEET`, waving lasers at `far_spot`. `VeilSky.gdshader`: dark with the air's glow; its horizon band keeps
  `NOTCH` straight ahead so notes stand on black (background behind the notes 0.016 luminance).
- `LumiaRig.gd` (tool, `LumiaRig`): a plain to just past the horizon fixtures (`LumiaFloor.gdshader`: three seams a
  side with gliding segments, two raking bands swinging from the hinges, the track's shadow). `LightRig` "lumia":
  diagonal beams in a V from `v_root`, waving lasers lying along the horizon at `hinge_spot`, stretched
  `SKY_LINE_STRETCH`, in thinner air (`LightRig.LUMIA_BEAM_FOG`). `LumiaSky.gdshader`: horizon line and a dawn band
  that swells with `level` and `drop`.
- `MeridianRig.gd` (tool, `MeridianRig`): only a plain (`MeridianFloor.gdshader`: slanted light fronts sweeping in
  from the horizon, a full-width front at a drop, seams with pulses, a pool round the platform). All lasers are
  stowed under the plain (`stowed_spot`). `MeridianSky.gdshader`: horizon line and two meridians lit by the drop.
  Risk to check on the headset: large fronts moving toward the player can cause vection (felt self-motion).

Monolith (one colossal slab down a valley filled by a cloud sea between hills, seen from a tall pillar, abstract; in
the Auto pool; BLOCKOUT 2026-10-31; cloud sea and hills from GPT, owner 2026-11-01)
- `MonolithRig.gd` (tool, `MonolithRig`): one black box `SLAB` (1:4:9) `SLAB_DISTANCE` out, `SLAB_YAW` left of ahead,
  its face to the player (`face_material`), standing on the floor of a valley `VALLEY_Y` below the platform that runs
  the same way; the player's pillar down to it; a flat valley floor out to `VALLEY_RADIUS` (valley and pillar share
  `floor_material`); the cloud sea (`MonolithCloudSea`) round the player; hills (`_hill_ring`): one smooth upright ring
  per `HILL_RINGS` entry (380, 650, 950 m), low along the valley's line and high at its sides, `HILL_TONE` shares of the haze's colour
  (`MonolithHill.gdshader`), each bound to the sea so it sinks in. The cloud sea and hills were picked by the owner on
  the headset over our 3D banks and mountains (2026-11-01): made with GPT in the owner's `stylized-3d-agent` folder on
  the Mac (the hills ported from its review scene `tools/cloud_shading_review.gd`). The sea keeps those swells; its cloud
  heads and light are ours since the owner found it flat (2026-12-23, `tools/bake_cloud_sea.py`,
  `doc/assets/monolith_cloud/spec.md`). Nothing rises
  above y -5 within the notes' 300 m fly-in in any direction (owner's rule, 2026-10-31): the sea's highest point
  inside 320 m is y -10 and the nearest hill ring is 380 m out; keep it so when changing either. `ledge_spot(share)`
  and `up_face(lean)` place the lasers (`LightRig` "monolith": diagonal beams up the face from its ledge
  `LEDGE_HEIGHT` up, above the clouds (owner, 2026-10-31), waving lasers between; no square bars).
- `MonolithCloudSea.gd` (tool, `MonolithCloudSea`): loads `game/models/monolith_cloud/cloud.glb` (one sheet, r 980 m,
  59k triangles, the baked light share in its vertex colours) with `MonolithCloudSea.gdshader` (or `body_shader` at `body_priority`, set
  before it enters the tree: MRSpace's), and its height map `heightfield.bin`
  (512x512 RGBA8, described by `heightfield.json`; listed in the Pico 4 export preset's `include_filter`, since Godot
  doesn't export a `.bin` on its own). `bind_material(material)` gives a material the map and where the sea lies, and
  updates it when the sea moves (translation and yaw only). The map is a data texture, the one exception to the
  stage's vertex-colour-only models (owner's pick, 2026-11-01).
- `monolith_cloud_sea.gdshaderinc`: the sea's tones (from `SHADE_TONE`, near black, to `LIT_TONE`, the air's colour, by
  the baked light share: vertex colour on the sea, the height map's alpha for the rest; paler toward the haze with
  distance, darker toward the lane by `mcloud_lane`: owner, 2026-12-25) and `under_cloud(color, haze, world, dir)`, used by the slab, the valley,
  the pillar and the hills: below the sea's surface (read from the height map) a surface takes the sea's tone, so
  nothing pokes hard through a cloud or shows beneath one (owner, 2026-10-31). Its tones are linear.
  `HOLD_BACK` (`mcloud_level`): the brighter the air, the darker the sea keeps, its crests under a note's face (owner,
  2026-12-25); not in the MR world.
  `mcloud_slab_glow`: the slab's lamps on the clouds round its foot and the encore's band over them
  (`MonolithRig.set_cloud_light`, through `MonolithCloudSea.set_parameter`). `mcloud_output` encodes the tones to sRGB (the sea and the hills; the slab and floor keep the stage's convention).
  `MonolithCloudSea.gdshader`: the sea's body (masked to the portals in mixed reality, `portal_mask.gdshaderinc`). `MonolithHill.gdshader`: the hills.
- `EventDriver._monolith_edge` eases the outline and keeps `MONOLITH_EDGE_REST` of its last light; it steps back in a drop's
  run-up. A red one has no white core (`RED_FROM`), so it doesn't read as a wall.
- `MonolithFace.gdshader`: the slab's lights drawn on its front face (strip meshes would z-fight 500-1000 m out), each
  line at least `MIN_PIXELS` wide: edges in the left/right lasers' colours, `SEAMS` seams in the square bars' lit from
  the foot by `lit`, a slit up the middle open to `slit` in the floor lights' colour (no strip on the ledge: owner, 2026-10-31)
  (`EventDriver._update_monolith`: `_built` x `MONOLITH_BUILT_SHARE`, a drop opens the
  slit, it closes to `MONOLITH_SLIT_REST`); `lamp_sheet`: the diagonal lasers' light as a sheet up the face from lamps
  hidden in the clouds (`LAMP_HEIGHT`; owner, 2026-12-25; `EventDriver._wash`). Soft far edges not on yet: planned for the slab's outline, never its lines.
- `SlabGlow.gdshader`: the air glowing beside the slab's upright edges (`_add_glow`, `GLOW_REACH`), each in its edge's light.
- `MonolithFloor.gdshader`: the valley and pillar: dark ground with a neutral `BASE`, the horizon's glow on the far
  ground toward the slab, steep faces darker than treads (slope from screen derivatives, no normals), the slab's shadow
  falling toward the player as a widening wedge. `MonolithSky.gdshader`:
  black with a horizon glow in the haze's colour behind the slab (`SLAB_DIR` must match `MonolithRig.SLAB_YAW`; no
  `bg_<type>`) and a fainter one all round in its hue (`haze_hue`) so the hills stand as silhouettes.

Mixed reality's portals (the room scan was dropped, Bored 2026-11-19: the portal floats ahead; the code that places
them and sets the mask: `game/scripts/MixedReality.gd`, `MRPortal.gd`)
- `PortalRim.gdshader`: the rim round a portal, on one `QuadMesh` 1 x 1 per portal (centred, facing into the room, +y
  up) that it stretches by the uniform `portal_size_m` (width, height in metres) plus `RIM_REACH`; a white-hot strip on
  the cut edge with a `light_color` glow fading out over the wall, the hole left clear (owner's pick of three, the
  thin strip, 2026-11-02). Desktop check: `tools/capture/portal_capture.tscn`. Untuned, not yet on the headset.
- `MRSpace.tscn` / `MRSpace.gd`: the world seen through the portals (owner's concept C, "the room floats in space",
  2026-11-02). Root at the origin, nothing near it, no track or deck; the room code instances it behind the portals.
  Builds the sky as one window quad per portal (`show_windows`, called by `MixedReality._show_portals`; each the size
  of its portal, corners pushed out from the rendered eye, no discard) with `MRSpaceSky.gdshader`, Monolith's cloud sea (`MonolithCloudSea`, owner's pick,
  drawn with `MRSpaceCloudSea.gdshader` at `RENDER_PRIORITY_MIN`) dropped by `SEA_DROP` so its rim stays under the
  notes' source and dimmed to `SEA_BRIGHTNESS` (the sea's `brightness`, 1 in Monolith), and `DUST_COUNT` points of
  `MRSpaceDust.gdshader` kept out of the notes' path. The sky is geometry because mixed reality draws no
  `WorldEnvironment` sky. `show_parts` hides parts for `DebugView`'s mixed-reality cycle. Blockout, untuned.
  GPU (Bored, 2026-11-03): only the portals' pixels pay for the world behind them. The sky's windows push their corners
  out along the eye's rays to `FAR_DISTANCE` (the same pixels as the hole, at the sky's depth; a sphere round the room
  ran the sky for every pixel of the view); the cloud sea and dust cut themselves to the holes with the portal mask.
  No stencil (2026-11-04): the sky marking the holes for the sea and dust cost about 2 Mcyc a frame whatever the area
  (bench --only mr: flat sky 6.76, without its stencil 4.33, no sky 4.53). The sky's maths cost nothing measurable
  (the sky drawn flat cost the same as the full sky).
- `MRSpaceSky.gdshader`: its fixed layers (band, ring, planets' surfaces, the nebula's two shares) are baked once at
  load into a `BAKE_SIZE` cube map (`MRSpace._bake_sky`: a `SubViewport` draws each face with `bake_face`, stored as
  sqrt(layer x `BAKE_GAIN`) for the faint band's precision); each frame it reads that and adds the live parts (stars,
  source, meteors, the lights' tints, the nebula's colours). Writing `POSITION` in one path means both must set it.
  Desktop check: the baked sky matches the live one in every direction (mean difference under 0.05 of 255). Black space, stars worked out from the view direction (at least `STAR_MIN_PIXELS` wide, dimmed
  to match), a faint neutral dust band with a nebula in the two note colours (`left_saber_color`, `right_saber_color`,
  pulled toward grey), two planets ray-traced as spheres (a moon on `PLANET_BIG`, a ring on `PLANET_RINGED`, rims in
  `env_light`), `METEOR_COUNT` shooting stars, and the notes' source down -z: a white-hot core in an `env_light` glow.
- `MRSpaceCloudSea.gdshader`: Monolith's cloud sea body (`MonolithCloudSea.gdshader`) for the MR world: no depth
  write (drawn first among see-through things).
- `MRSpaceDust.gdshader`: soft points facing the eye, at least `MIN_PIXELS` wide, added as pure light
  (`blend_premul_alpha`, `ALPHA` 0, so no black boxes over the room); they give depth as the player moves.
- `portal_mask.gdshaderinc`: `portal_mask_through_any(eye, world)`, true where the line from the eye crosses a real
  wall through a portal's hole (for what lies only beyond the walls: the MR world, which is also behind and below the
  room, and the deck); `portal_mask_shows`, also true on the room's side of every portal's
  wall (for what comes into the room: notes, the curbs and their light strips, the floor reflection). Globals `mr_portal_count` and `mr_portal_0`..`3` (world to the portal's unit square, +z out of
  the room; `MRPortal.portal_mask_transform`), set by `MixedReality.gd`; with no portals everything shows, so stages
  outside mixed reality are unchanged. `portal_mask_through_any`: the MR sky (right after its derivatives), dust and
  `MonolithCloudSea.gdshader` (first thing), and at the end of their fragment `TrackDeck` (only in `TrackDeckMR`) and `EnvSolid.gdshaderinc` (only
  with `PORTAL_MASK`, the track's pieces' `EnvSolidTrack`: the stages' scenery is hidden in mixed reality, and the
  discard on every stage's solids stopped the GPU's early depth test; its `portal_room_side` switches it to
  `portal_mask_shows`, set only on the curbs' own material in `TrackDeck`) (Bored, 2026-11-03: in the room only the curbs with their light strips and the notes'
  reflection; the deck only in the portal). `portal_mask_shows`, at the end of the fragment: `LightStrip`, `game/FloorReflection.gdshader` and every
  note, chain, arc, bomb and wall shader in `game/notes/`. Mixed reality is a stage of its own: no other stage's lasers
  or rings (`EventDriver.show_scenery_for_mixed_reality` hides them and every light event keeps them off).
  Not masked: saber trails and cut sparks (they stay near the player).

Metal Factory (underground power plant)
- `MetalFactoryRig.gd` (tool): pistons over anvils, gear rings, energy rails, wall kit with vents, vault, drive gears.
  No beams or moving heads: diagonal/waving light goes to vents (`set_vent_colors`); `slam`/`breathe`/`turn_gears`
  follow beat and intensity; `build` holds the hammers up and lights the windows from the far end before a drop; a blow
  lights the seam it lands on and the floor on the nearest `BLOW_PAIRS` (`BlowLight.gdshader`); the far pair throws no
  sparks (`SPARK_FAR_Z`); dark louvers leave `VENT_REST` of their last light on the panels and in the shafts; `CPUParticles3D` sparks in note colours (`set_spark_colors`). `METAL_SHEEN`, `MATCAP`.
- `EnvSolidVents.gdshader`: EnvSolid with `METAL` + `VENTS`, the wall panels only (`_vent_material`): louvers with a white
  line and their light on the panel, from the rows' measures in `tools/models/wall_kit.py` (`VENT_PITCH`, `VENT_HALF`).
- `WindowShaft.gdshader`: the stage's key light, the light falling in through each panel's upper louvers as a block of lit
  haze down to a pool beside the track (`MetalFactoryRig._add_shafts`, `SHAFT_*`): summed per vertex along the view like
  `LightRoom`, front faces only, one MultiMesh, hidden while its light is off; `run` lights the bays one after another
  toward the player in the encore (`run_windows`), `fill` from the far end before a drop (the louvers too: `vent_fill`).
- `VentGlow.gdshader`: the air glowing round the lit louvers (`_add_vent_glow`, `AIR_GLOW_*`): one ribbon a wall turned to the
  eye, both louver rows summed in it. Two ribbons with `exp` falloffs cost about four times as much (estimate): keep it one.
- `BlowLight.gdshader`: the soft patches a hammer's blow lights, one MultiMesh, each instance's light its custom data.
- `EnvSolidMetal.gdshader`: EnvSolid with `METAL` (the matcap sheen, and `hall_shade`: walls darker at the floor and, with
  the vault, down the hall), also the track's edges, curbs and platform pieces outside
  mixed reality. `EnvSolidTrack.gdshader`: the same plus `PORTAL_MASK`, which `TrackDeck.use_portal_mask` swaps onto
  those pieces only while mixed reality is on (the mask's discard stops the GPU's early depth test, 2026-11-19).
- `MetalFactorySky.gdshader`: near-black opening, deliberately ignores `bg_<type>` light params.

Shared scenery
- `EnvSolid.gdshaderinc`: the scenery shader body, layers 1-9 documented in its header (base, form, light spill
  `env_light`, ring edge, haze, vents, vertex-colour AO in red, matcap sheen, canyon shading/fog, windows), switched
  by `#define RING/VENTS/METAL/CANYON/WINDOWS/ROOMS/SEAMS`. `debug_view` bits flatten parts for GPU measurement.
- `EnvSolid.gdshader`: plain variant (Neon Grid, Pulse Void, scene meshes). `EnvSolidRing.gdshader`: `RING`
  lit edge, only on the old `rings` (retired: `rings_enabled = false`).
- `strip_glow.gdshaderinc`: how a light strip on a surface looks: `strip_light` (white line along its middle, colour at its
  sides) and `strip_glow` (its light on the surface beside it). Used by `HengeStrip`, `MonolithFace`, `ArchStrip`,
  `CitySign` and EnvSolid's layers 6 and 13; a new strip light starts from it, not from a flat colour.
- `height_fog.gdshaderinc`: analytic exponential height fog per vertex, coloured by `env_haze`.
- `vapour.gdshaderinc`: fog that breaks into slow wisps (owner, 2026-12-25): two reads of `vapour_noise.tres` at two
  depths, on fog that is drawn anyway, so no see-through layer is added and its average brightness stays. Globals
  `vapour_on` (0 in the menus, `EventDriver.set_menu_focus`) and `vapour_noise`. Each stage has its own kind; the scale,
  drift and share are consts in its shader: Classic's rooms (`LightRoom`), Metal Factory's steam climbing in the window
  light (`WindowShaft`), Night City's street steam (`CloudSea`, and up the walls: `EnvSolid` 16), Monolith's mist up the
  slab in the lamps' light (`MonolithFace.lamp_sheet`), Pulse Void's streaks streaming out from the lane's end
  (`PulseVoidSky`), Henge's banks behind the slabs (`HengeSky`), Neon Grid's ground haze on the hills (`NeonGridFloor`).
  The skies and the plain leave it out where the lane runs (`lane_air_place`). Full contrast read as flames on Monolith
  and as a sunset sky on Henge, so those keep a share. Wisps repeat every 36-70 m, so on something far they shrink to a busy
  pattern: fade the share out with distance (`EnvSolid.WALL_STEAM_FAR`; Night City's far tower dazzled; owner, 2026-12-25).
  Untuned, cost estimated only.
- `fog_light.gdshaderinc`: haze in-scattering toward the stage key light (`fog_key`) plus 8-bit dither
  (`fog_dither_on`), `lane_air_lit` (the air lit from the sides: haze thins toward where notes come from, `lane_air`, so notes
  read against dark without a sheet; only the haze's own light, never the sun, lamps or structure; owner, 2026-12-23), `haze_hue`
  (the haze as bright but purer in hue, for large faces; plain grey with no light on), and `fog_result` (the result moment's air, `result_air`, by distance from the eye); included by every
  scenery, sky and track shader, which pass their colour through `fog_dither(fog_result(colour, VERTEX), FRAGCOORD.xy)`.
- `TrackDeck.gd` (`TrackDeck`): opaque deck (top y 0), curbs housing the thin edge light strips (`STRIP_*`), platform frame, end stops;
  runs to `FAR_Z` -150 (`FAR_Z_BY_STAGE`), fades into haze. `layout(lane_width)` for Wide modifiers; `set_stage` skin.
  Shown in mixed reality too (Bored, 2026-11-03), only beyond the room's walls through the portal (in the room only
  its two light strips); the old see-through sheet (`floor`, `Endpath`) is removed (Bored, 2026-11-03), and
  `EventDriver.floor_material` only carries the floor lights' colour.
  Its deck and curbs sit under a child that `turn(place)` turns with the notes; the platform pieces don't. On 90/360
  maps during a song (`layout(lane_width, true)` from `EventDriver.set_background`) the platform is a black disc
  (`round_radius()`, as far as the square reaches) with a rim, the deck starting where its corners meet the disc
  (`deck_near()`), so it meets it at any angle; Standard keeps the square pad. There, like Glass Desert (the long deck
  turning made players dizzy, owner 2026-10-29; then no lane floor either) there is no deck, curbs or edge strips
  ahead, no floor reflection; the map's track lights light the platform's ring (`Floor.set_round(radius, lights)`), and
  the turn cue chevron (`CUE_*`, `Constants.TURN_CUE_COLOR`) shows.
- `TrackDeck.gdshaderinc`: deck skin per stage (`SKINS`: plates, tread plate, dark glass), lane grooves, `fade_z`;
  `TrackDeck.gdshader` draws it outside mixed reality, `TrackDeckMR.gdshader` with `PORTAL_MASK` in it
  (`TrackDeck.use_portal_mask`, called from `EventDriver.show_scenery_for_mixed_reality`).
- `track_turn.gdshaderinc`: `track_angle` and `track_xz(world)`, a point's place on the unturned track, so the deck's
  grooves and skin and the far fade (`TrackDeck.gdshader`, `EnvSolid.gdshaderinc`'s `fade_z`, `LightStrip.gdshader`) turn
  with the track on 90/360 maps; set on the deck, curb and edge-strip materials by `TrackDeck.turn` and
  `EventDriver._apply_track_turn`.

Light carriers
- `NeonRibbon.gdshader`: the beam/bar ribbon (1 x 32 PlaneMesh) that turns to face the eye, `min_pixels` floor;
  material of every laser group in `event_driver.tscn`. The ribbon tapers (wider far off), so what runs across it is
  passed in metres with the width and divided per pixel; passed as a share it leaves the bar's line.
- `LightRig.gd` (class `LightRig`, `EventDriver._rig`): where each stage hangs the five light groups (`apply(id)`: fixture
  places, square bars, sky scale, `FOG_KEYS`, quieter beams), the lasers' Classic places (`classic_places`), and
  `waving_lasers()`/`square_bars()`/`aim()` the driver uses too. Moved out of `event_driver.gd` (2026-10-27).
- `LaserBatch.gd` (`LaserBatch`): `make(holder, parent)` strips each bar's mesh and redraws the group as one
  MultiMesh, copying bar transforms each frame (hidden bar = no instance). Bars stay the nodes you animate.
- `LaserFixtures.gd` (`LaserFixtures`): a fixture at every laser pivot, MultiMesh per part and kind (`MOVING_HEAD`,
  `FOLLOW_SPOT` via `set_kind`); flare quad in front of the lens; heads rest nose-down after 2 s dark. `set_foot`: a box at its
  foot lit in its light (Night City's housings, a length of Classic's railing). MultiMeshes here need `use_colors` with white:
  with custom data only, Compatibility turns the mesh's vertex colours black.
- `LaserFixture.gdshader`: fixture body/yoke, lens lit by per-instance custom colour. `LaserFlare.gdshader`: additive
  eye-facing glow at the lens, white-hot core.
- `LightStrip.gdshader`: flush strip, white-hot facing the eye (`top_white`: its top too; `far_dim`: the track's dim toward the lane's end), colour on turned faces,
  `min_pixels` floor for thin far strips; materials `floor_lights.tres`
  (track edges) and `platform_lights.tres` (platform border, always right colour).
- `ArchStrip.gdshader`: segmented strips lit by `level` against `INSTANCE_CUSTOM.x` (height/ring), the drop's run by `.y` (its turn; 0 never) up
  to `drop`, a band of full light at `run` (`EventDriver._run_strips`: they climb again before a drop, `STRIP_CLIMB`);
  shared by Neon Grid arches, Pulse Void seams, Classic ribs.
- `StripHalo.gdshader`: the air glowing round those strips, as their material's `next_pass` on the same MultiMesh (Classic, Neon
  Grid; `EventDriver._light_halo` glides its light). Each segment's ribbon fades over its neighbours', so no seams; a
  `reach` wider than a small arch's bend breaks into rays.
- `PlayerLight.gdshader` + `player_light.gdshaderinc`: saber light pools on the floor (`game/floor.gd`,
  `LightSaber.gd`) and the cut-wave ring (`cut_waves`) that other light shaders add.
- `Footprints.gdshader`: two solid footprints on the standing platform (`game/floor.gd`), toes toward the track,
  30 cm apart, `Constants.FOOTPRINT_COLOR`, always shown and never changing (owner, 2026-10-29).

Air
- `StageSmoke.gd` (`StageSmoke`): floor layer (`FloorSmoke.gdshader`) + three fog sheets (`FogSheet.gdshader`,
  MultiMesh quads); `dissipate()` frees it in songs, `refill()` in menus; Eerie keeps a thinner floor layer.
- `Dust.gd/.gdshader` (`Dust`): 260 additive specks in one draw call around the player, seeded RNG (seed 7).

Loading
- `StageWarmup.gd` (`StageWarmup`): draws one stand-in for every shader of the game's meshes, hidden ones too, and every
  sky (`EventDriver.SKY_SHADERS`) behind the black at the first launch after a build changed a shader (`_stamp`), with
  how far it got: the Pico takes about 0.3 s to compile one at its first draw, which froze a stage's first song for up to
  1.6 s (headset log, 2026-12-24). It finds what is in the tree at launch, so a mesh or material made later (in a song)
  still compiles in the song: build it at load, or add it to `_stand_ins`. In the headset only, not in mixed reality.

## Invariants and gotchas

- Unshaded, faked lighting only: no `Light3D`, shadows, volumetric fog, glow/bloom or screen reads (copy per eye on
  Pico). Compatibility renderer: no Vulkan-only shader features. Non-HDR, so brighten toward white, never past 1.
- Brightness order: notes/sabers > walls/bombs > fixtures > beams in haze > scenery > sky. Scenery stays dark and
  desaturated (`LIGHT_SPILL` 0.3 on Night City for this), shadows black, no colour toning. A large face gets its colour
  from the light and the air, not from a grey of its own, or the stage reads grey when the lights are weak (owner,
  2026-12-25: Metal Factory's `HALL_GREY`, Monolith's `LIT_TONE` and `haze_hue`).
- Colours: note colours, danger, neutrals only; scenery takes light colour from `env_light`/group colours, never a
  new hard-coded `Color`. The air in a song is coloured (`EventDriver._update_haze`): brightness per
  stage (`AIR_LIGHT`, a new stage adds its line), dimmer toward the lane by `LANE_AIR` (`_update_lane_air`), hue of the first lit group (`_one_hue_air`), changes through `_glide`.
  Bright at the lamps, dark away from them (owner, 2026-12-25, from Beat Saber's trailer): a stage whose lamps have their own
  glow (`VentGlow`, `StripHalo`, `SlabGlow`) takes a lower `AIR_LIGHT`; a new stage plans the two together.
  Menus, Eerie and mixed reality: mostly neutral haze (`HAZE_NEUTRAL`, `HAZE_LIGHT_WEIGHT`).
- Every light has a carrier that belongs to the stage's world (no light-only poles); nothing floats; beams turn
  around their fixture (animate the pivot node, the ribbon is offset half its length). Structure to the sides and
  below the horizon; signature view clear.
- Note corridor (lanes +-1.2 m, wider with Wide; y 0 to 2.5; player to far spawn): no scenery, particles or bright
  light. Mixed reality: only track, notes, sabers, beams (`show_scenery_for_mixed_reality`).
- Rigs are deterministic: every size/position is a named `const` (blockout values, mostly "untuned"); the only RNG is
  `Dust.gd`'s fixed seed. Static helpers on rigs are shared with `LightRig.apply`; change positions there, not in
  EventDriver.
- One MultiMesh per mesh/material (boxes, each glb model, strips, fixtures, bars); a new repeated piece joins one
  instead of adding nodes. Tool scripts build children without owner: never saved into `event_driver.tscn`.
- Shader globals `env_haze`, `env_light`, `combo_glow`, `cut_waves`, `fog_key`, `lane_air`, `fog_dither_on`, `result_air`, `result_air_most`, `debug_view`,
  `atmosphere_eerie`, `left/right_saber(_color)` must be declared in `project.godot [shader_globals]`; a new
  `global uniform` needs an entry there or the shader fails to compile.
- `LaserFixtures`: yoke basis fixed per place (recomputed when its laser moves, or when its beam leaves the yoke's
  plane by `YOKE_PAN_SLACK`, as in the build-up sweep), head tilts on one axis only. Not updated while hidden.
  Turning the yoke per frame flipped it when a waving laser swept through vertical. Unused kinds draw at zero scale.
- Classic: scaffolds start hoisted (`_lift` 1), `start_show` flies them out (`set_built(0)`) and the show brings them
  down; their moving heads are hidden while `drop_at(z) != 0` (`_follow_frames`) and their light rooms fade in over the
  last fifth of the way. `_follow_frames` skips work once all stand.
- EnvSolid layer 6 vents use vertex colour, not MultiMesh custom data (enabling custom data lost vertex colours in
  Compatibility). AO lives in vertex colour red; meshes without colours read white.
- Canyon fog is per vertex: `NightCityRig` cuts boxes at `FOG_CUTS` heights so faces have vertices where fog changes.
- `LightRig.apply` hides beam meshes (not holders) on Metal Factory: holders' visibility belongs to the light events.
- `PROJECTION_MATRIX[1][1]` is negative in every image the Compatibility renderer draws upside down (desktop captures, the
  glow image; the headset's own image isn't flipped, by Godot's source): use `abs()` when working out a pixel's size.
- Sky sphere scale: 9.5x on Classic/Neon Grid/Pulse Void/canyon so far structure isn't clipped (camera far 1024 m).
- GPU budget 13.9 ms at 72 Hz (`.github/AGENTS.md`); compare `FrmGpu` and its `Mcyc` (the clock drops while there is
  room) before/after any scenery or shader change. Foveation saves nothing on the Pico (root `AGENTS.md`).

## Where to change X

- New stage: id in `Settings.ENVIRONMENTS` (and `Constants.MAP_/TAG_/AUTO_ENVIRONMENTS` if auto-picked), a rig node
  under `Level` in `event_driver.tscn`, sky in `SKY_SHADERS` (+`SKY_TEXTURES`), `STINGER_ROOMS`, `LightRig.FOG_KEYS`, a
  `match` arm in `LightRig.apply`, visibility in `show_scenery_for_mixed_reality`, optional `TrackDeck.SKINS`/
  `FAR_Z_BY_STAGE`, its pictures `thumbs/<id>.png` and `thumbs/<id>_wide.png` (`tools/capture/env_thumbnails.sh`, a `FRAMES` line
  framed on the stage's main unique element; render them again when the stage's look changes, the picker shows them), `stage_capture.gd --env`. Write `doc/world/` entries first.
- Soft far edges (owner, 2026-10-31: every new stage plans them from its design): each far outline against the sky (60 m
  and beyond) softens over `EnvSolid.gdshaderinc` `SHELL_BLUR_ANGLE`. Boxes: an `EnvSolidShell`/`EnvSolidCanyonShell`
  MultiMesh of the same transforms (`NeonGridRig`, `PulseVoid`, `NightCityRig`, `HengeRig`); a model: shell boxes that
  fit its parts; a baked sky: blur the shapes and any light not switched per cell, and keep a light switched per cell
  (windows) soft only inside its own cell (`tools/bake_night_city_sky.py`: blurring across cells showed as squares).
- New light carrier: place lights from a static helper on the rig, hang them in `LightRig.apply`; prefer the cheapest
  option in `doc/world/VISUAL_STYLE.md` "Light carriers" (vertex-mask vent < `LightStrip` < fixture < beam).
- Haze amount/tint: `HAZE_BASE`, `HAZE_LIGHT_WEIGHT`, `HAZE_NEUTRAL` (in a song: `AIR_LIGHT`, `AIR_FILL`, `AIR_NEUTRAL`);
  height fog in `height_fog.gdshaderinc`; key-light scattering `LightRig.FOG_KEYS`; smoke in `StageSmoke.gd` consts.
- A rig's layout: the `const` block at the top of its rig script (e.g. `ClassicRig.FRAME_Z`, `NeonGridRig.ARCH_B`,
  `NightCityRig.LEFT/RIGHT`, `PulseVoid` dish consts); then update `doc/world/SPATIAL_LAYOUT.md`.
- Show build-up timing: `INTENSITY_*`, `STRIP_*`, `RIB_*`, the sweep's `BUILD_UP_SECONDS`/`SWEEPS`/`SWEEP_*` in `event_driver.gd`; `FIRST/LAST_FRAME_AT` in `ClassicRig.gd`.
- A scenery shader layer: the layer list and `#ifdef` blocks in `EnvSolid.gdshaderinc`; a stage-only layer gets a
  new `#define` in a thin variant `.gdshader` rather than a runtime branch.

## How to check a change

- CI (`.github/workflows/build-pico4.yml`) imports, runs tests and exports; it only proves shaders compile/import.
- Desktop look: `godot --path . res://tools/capture/stage_capture.tscn -- --out /tmp/stage.png --env <id>`
  (`--built 0..1`, `--lights on|off|menu`, `--left/--right RRGGBB`, `--eye/--pitch/--yaw/--fov`, `--map <song>`
  `--at <s>` to drive by a real light show, `--classic-city 1`, `--stats 1 --audit 1` for draw calls; full list in
  `tools/capture/stage_capture.gd` header). Not headless: a window opens.
- Headset: `adb logcat -s godot APxrRuntime PxrMetric` (`.github/AGENTS.md`), watch `FrmGpu` vs 13.9 ms.
  `tools/bench.sh [--only fog|total|...]` for per-phase GPU numbers; `game/DebugView.gd` toggles `debug_view` bits.
- `python3 tools/check_agent_docs.py`: every file here must stay named in this doc.
- Skills: `.claude/skills/rhythm-world-design/SKILL.md` (layout/stage design), `.claude/skills/shader-design/SKILL.md`
  (layers, named knobs, before/after GPU), `.claude/skills/game-model-creator/SKILL.md` (glb models, specs in
  `doc/assets/`). Design records: `doc/world/` (GAME_BIBLE, VISUAL_STYLE, SPATIAL_LAYOUT, AUDIO_VISUAL_MAPPING).
