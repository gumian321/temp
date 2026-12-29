uniform sampler2D atlas_tex : filter_linear, repeat_disable;
varying vec2 atlas_uv;
varying float hot_core;

void vertex() {
	vec2 cell = clamp(floor(INSTANCE_CUSTOM.xy * 255.0 + 0.5), vec2(0.0), vec2(3.0, 1.0));
	atlas_uv = (cell * 64.0 + mix(vec2(0.5), vec2(63.5), UV)) / vec2(256.0, 128.0);
	hot_core = INSTANCE_CUSTOM.z;
}

void fragment() {
	vec4 brush = texture(atlas_tex, atlas_uv);
	vec3 tint = mix(COLOR.rgb, vec3(1.0, 0.98, 0.92), clamp(brush.r * hot_core * 0.78, 0.0, 0.8));
	COLOR = vec4(tint, brush.a * COLOR.a);
}
