# Audio-to-visual mapping

How the music drives the lights (`game/event_driver.gd`). Template from the rhythm-world suite. Gameplay timing
never depends on any of this.

## Timing source
- Authored: each map's light events (Beat Saber map format), per light group: diagonal lasers, square bars,
  left and right waving lasers, track lights. Each event turns a group on, off, flashes or fades it in a colour.
- No live audio analysis.
- Fallback when a map has no light events: the stage stays dark (owner, 2026-10-24); notes, sabers and the
  platform light themselves (`BeepSaber_Game.start_map`).

## Mapping
| Event | Visual response | Duration | Limits | Safety |
|---|---|---|---|---|
| Light on / colour | the group's beams, fixture lenses and glows, `env_light` on the scenery | colour changes fade | note colours only | — |
| Light on / colour (Metal Factory) | no beams or heads: diagonal → upper vent louvers on both walls and the shafts of light falling in through them (`WindowShaft`, eased), left/right waving → lower louvers on that wall (`EnvSolid` layer 6, `MetalFactoryRig.set_vent_colors` each frame); square bars → rail strips; centre/floor unchanged | follows the group's fades and flashes | note colours only | same flash limits |
| Light on / colour (the air, every stage in a song) | every lit group → the air's brightness (`AIR_LIGHT` per stage), in the first lit group's hue, square bars first | glides over 0.3 s (`ROOM_EASE_SECONDS`), 0.15 s to dark when all lights go off; another hue by way of a dip | one note colour at a time, never mixed | large area, so it never flashes (WCAG 2.3.1) |
| Light on / colour (the air's glow round the lamps: Classic, Neon Grid, Metal Factory, Monolith) | the lamps' own group → the glow beside them (`StripHalo`, `VentGlow`, `SlabGlow`) | glides like the air above | the lamps' colour | wide area, so it never flashes |
| Light on / colour (groups whose beams start too far off to be seen) | an area of the structure in view: Neon Grid diagonal → every arch up from its footings, right waving → arch C down from the crane; Pulse Void left/right waving → that half of the dish in from the rim; Henge diagonal → the slabs' faces up from a lamp at their feet, square bars → the floor through the gaps; Monolith diagonal → a sheet up the face out of the clouds and a glow on the clouds round its foot; Night City floor lights → the street under the clouds, up through them and the walls' feet | glides (`EventDriver._wash`): 0.3 s, 0.15 s to dark, another hue by way of a dip | one group's colour per area; black when the group is off | large area, so it never flashes (WCAG 2.3.1) |
| Light on / colour (Classic) | square bars → the light rooms and the tunnel round them, no bars | glides over 0.3 s (`ROOM_EASE_SECONDS`), 0.15 s to dark when all lights go off; another hue by way of a dip; rooms dim but never dark | note colours only | large area, so it never flashes (WCAG 2.3.1) |
| Flash | overshoot of the base colour (`FLASH_BOOST` 1.6) | short | fewer than 3 a second, no large red flashes (Light rule 8) | WCAG 2.3.1 |
| Laser speed event | the left or right waving lasers sweep at the new speed from where they are; dark, from a new place (`_set_laser_speed`) | speed eases (`LASER_SPEED_EASE`) | a lit beam never jumps | Light rule 7 |
| Light off | beams and glows go dark; fixtures stay | instant | — | fixtures are objects, not light |
| Good cut | a ring of the saber's colour runs out along the lights (`cut_waves`) | 30 m/s, to 80 m | — | — |
| Combo multiplier | air and laser bars brighter, up to +30% / +20% at x8 | rises 1 s, falls 0.3 s | never flashing | — |
| Combo milestone | short haze pulse (`COMBO_PULSE`) | 0.6 s | below map flashes | — |
| Mistake | scene dips (`MISTAKE_DIP` 0.5) | 0.6 s | — | — |
| Quiet stretch (Eerie) | lights dim after 1.5 s without events | fade | — | — |
| Song builds (intensity) | Classic: tunnel frames rise far to near and stay; a scaffold's light room lights as it comes into place | 1.5 s per frame | built = highest smoothed intensity so far | outside the note corridor |
| The song's drop (its bass and level step up near where the light events get dense: `SongDrops`) | every stage's drop: Classic's ribs, Neon Grid's and Pulse Void's strips, Pulse Void's beam, Henge's flood, Monolith's slit, Metal Factory's hammers at full stroke | intensity to 1 in 0.25 s (`DROP_RISE_SECONDS`) | held at least 4 s, until intensity is under 0.6 | in view ahead |
| The song's second drop on | one thing the first drop didn't have (`EventDriver.ENCORE_FROM`): Classic's and Pulse Void's heads open as a mirrored fan; light runs down Neon Grid's floor from the sun, up Night City's towers, bay by bay through Metal Factory's windows toward the player, and from Monolith's foot over the clouds; Henge's horizon stands high | eases in and out over 1.5 s | a run takes whole bars, at least 2 s, 4 s over the ground (`ENCORE_PASS_SECONDS`, `ENCORE_GROUND_SECONDS`) | in view ahead or toward the player; dimmed at the lane's end; a still grid with a slow band on it, against vection |
| Song's beat (BPM) while intensity is high | Metal Factory: the hammers slam onto their anvils on the beat in a fixed ripple, each 0-70 ms after it (`SLAM_LAG_SECONDS`), (every beat, or every 2 when a beat is under 0.5 s); rests 0.06 s, rises easing, falls the last 0.15 s like a weight; stroke grows from intensity 0.6 to full at 0.9 (`MetalFactoryRig.slam`) | one beat cycle | rests raised in menus | beside the track (x ±8), outside the note corridor |
| Hammer lands with at least half the stroke | Metal Factory: sparks burst out all round that anvil as its hammer lands (24 even directions off the die's top edge) and fall, hot white cooling to that row's note colour (left row left, right row right), brightness with the stroke (`MetalFactoryRig.SPARK_*`) | 0.7 s | once a slam cycle per anvil, at most 2 bursts a second from each; out to ~3.5 m from the die | Light rule 8; stay beyond the energy rails (x ±4) |
| The run-up to a drop (`EventDriver.build_up`, up to 8 s) | Metal Factory: the windows and their shafts light bay by bay from the far end toward the player, to 0.6 of their light; the hammers hang raised over its last quarter, so the first blow lands with the drop (`MetalFactoryRig.build`) | eases in over 1 s, out over 0.25 s on the drop | — | in view ahead |
| The run-up to a drop, its last moment | every stage: the haze and the other big areas of light ease to half, then they and the stage's strips go dark; the map's beams, the lane's edges and Neon Grid's sun stay (`EventDriver._update_hold`) | to half over 3 s; dark for the last 0.4 s, back in 0.25 s on the drop | once a drop | one dip, no flash (Light rule 8); the notes stay as bright |
| The run-up to a drop | Night City: the far towers' windows light floor by floor to 45 degrees up, signs and beams wait at 0.4; from the drop on the nearest roof's beam swings outward and back (`EventDriver._update_city`, `CITY_*`) | in over 1 s, out over 0.25 s on the drop; 6 s a swing | — | in view ahead and right |
| The run-up to a drop | Monolith: the outline steps back while the seams climb, and comes back with the drop | — | — | in view ahead left |
| The run-up to a drop, then the drop | Neon Grid: the arches' strips go back to their feet and climb to 0.7 of the way, the drop runs along them from the far arch to the near one, then a band of full light runs the same way once a bar; Pulse Void: the outer rings up to 0.3, then ring after ring in from the rim (`EventDriver._run_strips`) | climb with the run-up; the run 0.8 s, 0.5 s | — | in view ahead |
| Hammer lands | Metal Factory: the seam where hammer meets anvil and the floor round it light in that row's note colour, on the nearest two pairs (`MetalFactoryRig.BLOW_*`) | 0.3 s | as the sparks | small areas |
| Quiet part, on the way, drop | Metal Factory: the rails' strips at 0.3, up to 0.6, and full (`EventDriver.FACTORY_STRIP_*`) | 0.4 s | — | beside the track |
| Song builds (intensity) | Metal Factory: the drive gears turn, still at 0.1, full at 0.9: large 0.35 rad/s (~20°/s), small the other way ×24/18, right pair mirrored (`MetalFactoryRig.turn_gears`) | continuous | moderate speed | far end only; floor and track never move |
| Song's beat while intensity is high | Metal Factory: the wall panels breathe, pushing up to 0.12 m toward the track and settling back, once every 2/4/8 beats, depth growing from intensity 0.5 to full at 0.9 (`MetalFactoryRig.breathe`) | 1.4-3 s a breath | never near 0.2 Hz | side walls only, a small movement |
| Ring-spin event | Metal Factory: the gear rings turn at half Classic's ring speed (3 rad/s easing to 0 over 2 s), neighbours in opposite directions (`MetalFactoryRig.spin_rings`) | 2 s | — | counter-turning, so the view round the track never all flows one way |
| Light off for 2 s | its fixture head rests nose-down; wakes in ~0.1 s when the light returns | — | strobes don't trigger it | beam never shown off its lens for long |
| Menu | dim house light that slowly breathes (12 s) | — | nothing near 0.2 Hz | comfort |

## Test sections
Record the songs and timestamps used for quiet, dense, transition and ending checks here.
