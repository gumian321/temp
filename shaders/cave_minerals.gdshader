shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/cave_mineral_lighting.gdshaderinc"

varying vec3 mineral_tint;
varying vec2 mineral_position;

void vertex() {
	mineral_tint = COLOR.rgb;
	mineral_position = VERTEX;
}

void fragment() {
	COLOR = shade_mineral(texture(TEXTURE, UV), mineral_tint, mineral_position);
}
