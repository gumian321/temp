shader_type canvas_item;
render_mode unshaded;

// The animated shoreline is the union of the active combat pools.
// Time is supplied by the run so slow motion, pause and replay stay in sync.
uniform vec4 pools[40];
uniform int count;
uniform vec2 origin;
uniform vec2 extent;
uniform float seconds;

void fragment() {
	vec2 p = origin + UV * extent;
	float t = seconds;
	vec2 ripple = vec2(sin(p.y * 0.075 + 4.0 * t) + 0.42 * cos(p.x * 0.16 - 5.2 * t),
		cos(p.x * 0.064 - 3.7 * t) + 0.45 * sin(p.y * 0.13 + 5.3 * t));
	vec2 sample_pos = p + ripple * 2.6;
	float r = 2.5;
	float venom = 0.0;
	for (int i = 0; i < count; i++) {
		vec2 local = (sample_pos - pools[i].xy) * pools[i].z;
		float d = length(local);
		float h = clamp(0.5 + 0.5 * (d - r) / 0.24, 0.0, 1.0);
		r = mix(d, r, h) - 0.24 * h * (1.0 - h);
		venom = max(venom, pools[i].w * (1.0 - smoothstep(0.95, 1.18, d)));
	}
	float drift = ripple.y * 0.62 + sin(p.x * 0.045 - p.y * 0.052 + t * 3.2) * 0.55;
	float shore = r + 0.048 * drift;
	if (shore > 1.08) {
		COLOR = vec4(0.0);
	} else {
		// Corrosive caustic interference web + etched dark burn rim + bright froth meniscus.
		float w1 = sin(p.x * 0.095 + ripple.x * 1.15 + t * 2.5) * cos(p.y * 0.092 - ripple.y * 1.10 - t * 2.1);
		float w2 = sin((p.x + p.y) * 0.072 - t * 3.1 + drift * 0.9);
		float caustic = pow(clamp(0.52 + 0.36 * w1 + 0.22 * w2, 0.0, 1.0), 2.8);

		vec3 base_col = mix(vec3(0.24, 0.35, 0.12), vec3(0.10, 0.37, 0.27), venom);
		vec3 vein_col = mix(vec3(0.68, 0.90, 0.26), vec3(0.28, 0.94, 0.64), venom);
		vec3 froth_col = mix(vec3(0.84, 0.99, 0.38), vec3(0.46, 1.00, 0.76), venom);
		vec3 char_col = vec3(0.065, 0.072, 0.048);

		float meniscus = smoothstep(0.76, 0.89, shore) * (1.0 - smoothstep(0.90, 0.98, shore));
		float char_rim = smoothstep(0.91, 0.98, shore) * (1.0 - smoothstep(0.99, 1.07, shore));
		float body_mask = 1.0 - smoothstep(0.86, 0.99, shore);

		vec3 pigment = mix(base_col, vein_col, caustic * 0.54);
		pigment = mix(pigment, froth_col, meniscus * 0.86);
		pigment = mix(pigment, char_col, char_rim * 0.88);

		float interior_a = (0.31 + 0.14 * caustic) * body_mask;
		float edge_a = meniscus * 0.62 + char_rim * 0.48;
		float alpha = clamp(max(interior_a, edge_a), 0.0, 0.82) * COLOR.a;
		COLOR = vec4(pigment, alpha);
	}
}
