shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// Pulse Void's dish panels: the plain scenery plus the seam strips' light on them (EnvSolid.gdshaderinc, layer 13).
#define SEAMS
#include "res://game/env/EnvSolid.gdshaderinc"
