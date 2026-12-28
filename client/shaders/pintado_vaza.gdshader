// Peça que pode tapar quem joga: o pedaço vazado sai em pintado_veu (next_pass). Ver pintado_corpo.gdshaderinc.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#define VAZA
#include "res://shaders/pintado_corpo.gdshaderinc"
