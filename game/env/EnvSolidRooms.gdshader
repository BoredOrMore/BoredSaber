shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// The dark solid scenery lit by rooms of light: Classic's tunnel (EnvSolid.gdshaderinc, layer 12).
#define ROOMS
#include "res://game/env/EnvSolid.gdshaderinc"
