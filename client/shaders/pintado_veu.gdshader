// O véu liso (sem pontilhado) da parede ou do telhado que tapa quem joga: ver pintado_corpo.gdshaderinc.
shader_type spatial;
render_mode cull_disabled, specular_disabled, alpha_to_coverage_and_one, depth_draw_always, shadows_disabled;
#define VEU_PASSE
#include "res://shaders/pintado_corpo.gdshaderinc"
