shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// The dark solid scenery with the metal sheen: Metal Factory (its vent panels: EnvSolidVents) (EnvSolid.gdshaderinc;
// the track's edges use EnvSolidTrack, the same with the portal mask).
#define METAL
#include "res://game/env/EnvSolid.gdshaderinc"
