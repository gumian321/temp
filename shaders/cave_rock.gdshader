shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/open_mine_strata.gdshaderinc"
uniform sampler2D rock_texture : source_color, filter_linear_mipmap, repeat_enable;
varying vec2 rock_position;
void vertex() {
	rock_position = VERTEX;
}
void fragment() {
	float ink = dot(texture(rock_texture, UV).rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mine_rock_color(0.44 + ink * 0.24, rock_position), COLOR.a);
}
