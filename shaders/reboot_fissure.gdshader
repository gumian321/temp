shader_type canvas_item;
render_mode unshaded, blend_mix;

// The two faults occupy separate strips. Keep the molten opening under the
// nozzle even though the lips on the two sides have different widths.
uniform float seconds;
varying vec2 local;
varying vec4 state;
varying float opacity;

void vertex() {
	bool evolved = COLOR.r > 0.5;
	vec2 vent = evolved ? vec2(0.46, 0.59) : vec2(0.49, 0.63);
	vec2 band = evolved ? vec2(510.0, 390.0) : vec2(96.0, 320.0);
	// QuadMesh has its V origin at the bottom in canvas coordinates.
	UV.y = 1.0 - UV.y;
	local = UV - vent;
	VERTEX += vec2(0.5) - vent;
	UV.y = (band.x + UV.y * band.y) * TEXTURE_PIXEL_SIZE.y;
	state = INSTANCE_CUSTOM;
	opacity = COLOR.a;
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV, -0.35);
	float lava = smoothstep(0.06, 0.42, ink.r - ink.b);
	float slab = smoothstep(0.10, 0.36, ink.g) * (1.0 - lava);
	// The black seam travels first. Heavy plates break loose just behind it.
	float reach = abs(local.x) * 1.81 + abs(local.y) * 0.28;
	float edge = reach + slab * 0.10 - 0.11 * lava;
	float visible = smoothstep(edge - 0.07, edge + 0.04, state.x);
	float aperture = smoothstep(abs(local.y) - 0.19, abs(local.y) + 0.15, state.y * 0.80);
	float heat = state.z * (0.95 + 0.05 * sin(seconds * 37.0 + local.x * 24.0));
	vec3 stone = ink.rgb * (0.46 + 0.28 * state.y);
	stone += vec3(0.13, 0.048, 0.012) * slab * heat;
	vec3 magma = ink.rgb * vec3(1.31, 1.42, 1.0) + vec3(0.09, 0.035, 0.0);
	vec3 pigment = mix(stone, magma * (0.17 + heat), lava);
	COLOR = vec4(pigment, ink.a * visible * aperture * opacity * state.w);
}
