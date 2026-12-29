shader_type canvas_item;
render_mode unshaded, blend_mix;

// Each cel has a common nozzle at the left, including the pillar when its
// instance turns upward. Both the core and the shorter burst use drawn frames.
uniform sampler2D cels : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 strips[8];
uniform float seconds;
uniform bool radiance = false;
varying vec4 base_rect;
varying vec4 tongue_rect;
varying vec2 brush;

void vertex() {
	int id = int(round(INSTANCE_CUSTOM.x * 4.0));
	float t = seconds * (id >= 2 ? 21.0 : 17.0) + INSTANCE_CUSTOM.w * 8.0;
	int index = int(floor(t)) % 8;
	base_rect = strips[index];
	tongue_rect = strips[(index + 3) % 8];
	brush = vec2(fract(t / 6.0), float(id % 2));
}

vec4 sample_piece(vec2 p, vec4 region) {
	vec2 loc = clamp(p, vec2(0.001), vec2(0.999));
	vec4 ink = texture(cels, (region.xy + loc * region.zw) / vec2(textureSize(cels, 0)), -0.38);
	ink.a = smoothstep(0.10, 0.93, ink.a);
	vec2 edge = min(p, 1.0 - p);
	ink.a *= smoothstep(0.0, 0.02, min(edge.x, edge.y));
	return ink;
}

void fragment() {
	vec4 base = sample_piece(UV, base_rect);
	float gust = brush.x;
	vec2 wisp = vec2((UV.x - 0.31 * gust) / 0.68, 0.5 - (UV.y - 0.5) * 1.24);
	vec4 ember = sample_piece(wisp, tongue_rect);
	float a = ember.a * sin(gust * PI) * (0.46 + 0.35 * brush.y);
	vec3 raw_rgb = mix(base.rgb, ember.rgb, a);
	float body = clamp(base.a + (1.0 - base.a) * a, 0.0, 1.0);

	// Thermal gradient: white-gold nozzle core -> molten amber -> vermilion -> charred soot contour.
	float lum = dot(raw_rgb, vec3(0.35, 0.48, 0.17));
	float axial = 1.0 - smoothstep(0.02, 0.88, UV.x);
	float spine = 1.0 - smoothstep(0.0, 0.46, abs(UV.y - 0.5));
	float heat = clamp(lum * 0.66 + axial * spine * (0.44 + 0.12 * brush.y) + a * 0.24 - (1.0 - body) * 0.34, 0.0, 1.0);

	vec3 soot = vec3(0.085, 0.045, 0.038);
	vec3 crimson = vec3(0.84, 0.21, 0.075);
	vec3 amber = vec3(1.00, 0.60, 0.13);
	vec3 core_white = vec3(1.00, 0.95, 0.78);

	vec3 pigment = mix(soot, crimson, smoothstep(0.08, 0.35, heat));
	pigment = mix(pigment, amber, smoothstep(0.33, 0.68, heat));
	pigment = mix(pigment, core_white, smoothstep(0.66, 0.94, heat));

	// Crisp drypoint soot-ink rim keeps flame tongues legible over bright stone and overlapping skills.
	float ink_rim = smoothstep(0.04, 0.26, body) * (1.0 - smoothstep(0.26, 0.54, body)) * (1.0 - axial * 0.42);
	pigment = mix(pigment, soot, ink_rim * 0.58);

	float alpha = body * COLOR.a;
	if (radiance) {
		float emit = smoothstep(0.24, 0.90, heat);
		pigment = mix(vec3(0.96, 0.25, 0.06), vec3(1.00, 0.72, 0.26), smoothstep(0.52, 0.94, heat));
		alpha *= emit * 0.58;
	}
	COLOR = vec4(pigment, alpha);
}
