shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// Neon Grid's arches and crane: the plain scenery plus the site's floodlights on them (EnvSolid.gdshaderinc, layer 14).
#define FLOODS
#include "res://game/env/EnvSolid.gdshaderinc"
