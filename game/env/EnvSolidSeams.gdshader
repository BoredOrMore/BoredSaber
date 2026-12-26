shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// Pulse Void's dish panels: the plain scenery plus the seam strips' light and the rim masts' beacons on them
// (EnvSolid.gdshaderinc, layers 13 and 15).
#define SEAMS
#define BEACONS
#include "res://game/env/EnvSolid.gdshaderinc"
