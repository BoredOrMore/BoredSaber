shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// Metal Factory's vent panels: EnvSolidMetal's layers plus the glowing louvers and their light on the panel
// (EnvSolid.gdshaderinc, layer 6).
#define METAL
#define VENTS
#include "res://game/env/EnvSolid.gdshaderinc"
