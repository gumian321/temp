shader_type canvas_item;
render_mode unshaded, blend_disabled;

// This screen belongs solely to the half-size light buffer. The scene, text,
// fog and HUD are never sampled here. Rotated 8-tap dual rings eliminate 4-tap
// cross/boxy mip artifacts while preserving crisp cores and silky outer halos.
uniform sampler2D light_map : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float gain = 1.0;

vec3 ring4(vec2 uv, float level, vec2 step_uv) {
	vec2 dx = vec2(step_uv.x, step_uv.y * 0.38);
	vec2 dy = vec2(-step_uv.x * 0.38, step_uv.y);
	return 0.25 * (textureLod(light_map, uv + dx, level).rgb
			+ textureLod(light_map, uv - dx, level).rgb
			+ textureLod(light_map, uv + dy, level).rgb
			+ textureLod(light_map, uv - dy, level).rgb);
}

vec3 ring8(vec2 uv, float level, vec2 step_uv, float cs, float sn) {
	mat2 rot = mat2(vec2(cs, sn), vec2(-sn, cs));
	vec2 a = (rot * vec2(1.0, 0.0)) * step_uv;
	vec2 b = (rot * vec2(0.7071068, 0.7071068)) * step_uv;
	vec2 c = (rot * vec2(0.0, 1.0)) * step_uv;
	vec2 d = (rot * vec2(-0.7071068, 0.7071068)) * step_uv;
	return 0.125 * (
		textureLod(light_map, uv + a, level).rgb + textureLod(light_map, uv - a, level).rgb +
		textureLod(light_map, uv + b, level).rgb + textureLod(light_map, uv - b, level).rgb +
		textureLod(light_map, uv + c, level).rgb + textureLod(light_map, uv - c, level).rgb +
		textureLod(light_map, uv + d, level).rgb + textureLod(light_map, uv - d, level).rgb
	);
}

void fragment() {
	vec3 core = 0.35 * textureLod(light_map, SCREEN_UV, 0.0).rgb
			+ 0.65 * ring4(SCREEN_UV, 0.55, SCREEN_PIXEL_SIZE * 1.05);
	vec3 inner = ring8(SCREEN_UV, 1.40, SCREEN_PIXEL_SIZE * 2.55, 1.0, 0.0);
	vec3 penumbra = ring8(SCREEN_UV, 2.35, SCREEN_PIXEL_SIZE * 5.45, 0.9238795, 0.3826834);
	vec3 outer = ring8(SCREEN_UV, 3.25, SCREEN_PIXEL_SIZE * 9.60, 0.9807853, 0.1950903);
	vec3 light = core * 0.24 + inner * 0.42 + penumbra * 0.76 + outer * 1.08;
	// Smooth hue-preserving shoulder compression with incandescent core lift;
	// stays strictly below 1.0 even at gain=1.55 so Bright/Soft ratio holds cleanly.
	float peak = max(max(light.r, light.g), light.b);
	vec3 mapped = (2.18 * light) / (1.0 + 4.15 * peak);
	float hot = smoothstep(0.18, 0.95, peak);
	mapped += vec3(dot(mapped, vec3(0.33, 0.51, 0.16))) * (0.11 * hot);
	COLOR = vec4(gain * mapped, 1.0);
}
