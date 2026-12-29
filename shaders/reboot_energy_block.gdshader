shader_type canvas_item;
render_mode unshaded;

// Preserve the bolt, ivory bevels and charcoal outline. Faceted mineral planes
// catch directional top-left bevel light while the core pulses gently.
varying vec3 dye;
varying float glint;
varying float pulse_clock;

void vertex() {
	dye = COLOR.rgb;
	glint = INSTANCE_CUSTOM.x * 1.95 - 0.25;
	pulse_clock = INSTANCE_CUSTOM.y;
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	float face = smoothstep(0.035, 0.30, ink.g - ink.r);
	vec2 centered = UV - vec2(0.5);

	// Directional crystal facet beveling: lit upper-left cut vs deeper lower-right mineral absorption.
	float facet = clamp(0.52 + dot(centered, vec2(-0.78, -0.86)), 0.0, 1.0);
	float facet_step = mix(0.64, 1.20, smoothstep(0.18, 0.82, facet));
	float core_glow = (1.0 - smoothstep(0.05, 0.38, length(centered))) * (0.86 + 0.14 * sin(pulse_clock * 1.7));
	float bevel_rim = face * (1.0 - face) * 3.8 * smoothstep(0.32, 0.85, facet);

	vec3 crystal = dye * ink.g * facet_step;
	crystal += (dye * 0.42 + vec3(0.20, 0.22, 0.19)) * core_glow * ink.g;
	vec3 charcoal_framed = ink.rgb * mix(0.80, 1.04, smoothstep(0.16, 0.62, ink.r));
	vec3 paint = mix(charcoal_framed, crystal, face * 0.94);
	paint += (dye * 0.28 + vec3(0.34, 0.32, 0.25)) * bevel_rim;

	float sweep = UV.x + UV.y * 0.41 - glint;
	float sheen = 1.0 - smoothstep(0.022, 0.115, abs(sweep));
	float trail_sheen = (1.0 - smoothstep(0.015, 0.065, abs(sweep + 0.14))) * 0.42;
	paint += vec3(0.40, 0.41, 0.33) * (sheen + trail_sheen) * face * ink.g;
	COLOR = vec4(paint, ink.a);
}
