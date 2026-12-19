// toon.gdshader para as peças assadas (Gear.bake, D192): várias partes numa malha só, com a cor de cada uma na cor
// de vértice (e o gume em COLOR.a); o contorno segue o mesmo (outline.gdshader no next_pass).
shader_type spatial;
#define VERTEX_COLOR
#include "res://shaders/toon_body.gdshaderinc"
