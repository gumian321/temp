uniform bool mineral_sheen = false;
uniform float mineral_seconds = 0.0;
uniform bool mine_mineral_sheen = false;
uniform vec3 mine_mineral_light = vec3(1.0, 0.91, 0.70);
uniform float mine_mineral_chroma : hint_range(0.0, 1.0) = 1.0;

vec4 shade_mineral(vec4 sample_color, vec3 tint, vec2 world_position) {
	const vec3 luminance = vec3(0.299, 0.587, 0.114);
	float value = dot(sample_color.rgb, luminance);
	// Only the mineral facets in the atlas carry this blue-green mask.
	float exposed = smoothstep(0.015, 0.065, min(sample_color.g, sample_color.b) - sample_color.r);
	float tint_value = max(dot(tint, luminance), 0.01);
	vec3 mineral = clamp(vec3(value) * tint / tint_value, vec3(0.0), vec3(1.0));
	if (mine_mineral_sheen) {
		float facet = smoothstep(0.26, 0.83, value);
		float phase = fract(dot(world_position, vec2(1.0, -0.61)) / 495.0 - mineral_seconds * 0.39);
		float stripe = 1.0 - smoothstep(0.016, 0.14, abs(phase - 0.5));
		vec3 glint = mix(clamp(tint * 1.27, 0.0, 1.0), mine_mineral_light, 0.30);
		mineral = mix(mineral, glint, (0.11 + 0.25 * stripe) * facet);
	} else if (mineral_sheen) {
		float facet = smoothstep(0.14, 0.72, value);
		vec3 body = mix(vec3(0.49, 0.26, 0.085), vec3(1.0, 0.71, 0.30), facet);
		vec3 rim = vec3(1.0, 0.94, 0.70);
		mineral = mix(mineral, body, 0.74);
		mineral = mix(mineral, rim, 0.70 * smoothstep(0.58, 0.91, value));
		float phase = fract(dot(world_position, vec2(1.0, -0.61)) / 495.0 - mineral_seconds * 0.39);
		float stripe = 1.0 - smoothstep(0.017, 0.145, abs(phase - 0.5));
		float core = 1.0 - smoothstep(0.006, 0.033, abs(phase - 0.5));
		float gleam = stripe * (0.25 + 0.43 * facet) + core * (0.23 + 0.18 * facet);
		mineral = mix(mineral, rim, clamp(gleam, 0.0, 1.0));
	}
	return vec4(mix(vec3(value), mineral, exposed * mine_mineral_chroma), sample_color.a);
}
