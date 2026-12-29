shader_type canvas_item;
render_mode unshaded, blend_add;

varying float sharpness;

void vertex() {
	sharpness = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius_sq = dot(p, p);
	float soft_halo = exp(-radius_sq * mix(2.6, 4.2, sharpness));
	float hot_core = exp(-radius_sq * mix(9.0, 22.0, sharpness));
	float edge = 1.0 - smoothstep(0.42, 1.0, radius_sq);
	COLOR.a *= (soft_halo * 0.58 + hot_core * mix(0.28, 0.64, sharpness)) * edge;
}
