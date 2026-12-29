shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/rogue_weapon_shapes.gdshaderinc"
varying vec4 parameters;
varying vec4 ink;

void vertex() {
	parameters = INSTANCE_CUSTOM;
	ink = COLOR;
}

void fragment() {
	COLOR = weapon_fx_ink(UV, parameters, ink);
}
