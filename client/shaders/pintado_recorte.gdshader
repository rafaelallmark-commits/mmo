// pintado.gdshader com recorte pelo alfa (heras).
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#define RECORTE
#include "res://shaders/pintado_corpo.gdshaderinc"
