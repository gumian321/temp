shader_type canvas_item;
render_mode unshaded, blend_add;

// Only explicitly luminous pieces reach this buffer. Neutral paper and the
// coloured tips both contribute, the gaps and carbon outlines stay dark.
varying vec4 emission;
uniform bool drop_atlas = false;
void vertex() {
	emission = COLOR;
	if (drop_atlas) {
		UV = INSTANCE_CUSTOM.xy + UV * INSTANCE_CUSTOM.zw;
	}
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	float peak = max(max(ink.r, ink.g), ink.b);
	float lum = dot(ink.rgb, vec3(0.30, 0.52, 0.18));
	float exposed = smoothstep(0.18, 0.83, max(peak, lum * 1.06));
	float energy = sqrt(ink.a) * emission.a * exposed;
	vec3 chroma_ink = mix(vec3(1.0), clamp(ink.rgb / max(peak, 0.08), 0.58, 1.14), 0.32);
	COLOR = vec4(emission.rgb * chroma_ink * energy, 1.0);
}
