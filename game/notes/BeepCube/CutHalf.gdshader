shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// The halves of a cut note in the Softly lit look (BeepCube.gdshaderinc; CutPiece picks it).
#define CUT_HALF
#include "res://game/notes/BeepCube/BeepCube.gdshaderinc"
