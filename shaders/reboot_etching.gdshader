shader_type canvas_item;
render_mode unshaded;

// Keep full pigment on paper, sink the pen strokes and pick out the silhouette.
// Sample distances follow the footprint on the screen, not the atlas resolution.
uniform float midpoint = 0.45;
uniform float paper = 0.93;
uniform float line_weight = 0.62;
uniform float ground_wash : hint_range(0.0, 1.0) = 0.0;
uniform bool drop_atlas = false;
varying vec4 tint;
void vertex() {
	tint = COLOR;
	if (drop_atlas) {
		UV = INSTANCE_CUSTOM.xy + UV * INSTANCE_CUSTOM.zw;
		// The pulse belongs to the reflected light. Keep the ink opaque.
		tint.a = 1.0;
	}
}

float value(vec3 rgb) {
	return dot(rgb, vec3(0.355, 0.47, 0.175));
}

void fragment() {
	vec4 pigment = texture(TEXTURE, UV);
	vec2 dx = dFdx(UV) * 0.86;
	vec2 dy = dFdy(UV) * 0.86;
	vec4 lf = texture(TEXTURE, UV - dx);
	vec4 rt = texture(TEXTURE, UV + dx);
	vec4 tp = texture(TEXTURE, UV - dy);
	vec4 bt = texture(TEXTURE, UV + dy);
	vec4 neighborhood = (lf + rt + tp + bt) * 0.25;
	float v = value(pigment.rgb);
	float contour = (v - value(neighborhood.rgb)) * 1.34;
	float margin = max(0.0, (pigment.a - neighborhood.a) * 1.56);
	// Screen-space top-left drypoint bevel gives tactile specimen relief inside opaque
	// plates while keeping the outer charcoal silhouette stroke crisp and unbroken.
	float interior = smoothstep(0.45, 0.96, min(min(lf.a, rt.a), min(tp.a, bt.a)));
	float bevel = ((value(bt.rgb) - value(tp.rgb)) * 0.64 + (value(rt.rgb) - value(lf.rgb)) * 0.42) * interior;
	float x = v + (contour + bevel * 0.36 - margin) * line_weight - midpoint;
	// Broken charcoal shadows, a graphite half-tone and a reserved warm ivory paper white.
	float base = 0.011 + 0.225 * smoothstep(-0.31, -0.08, x);
	base += 0.235 * smoothstep(-0.10, 0.04, x);
	base += 0.22 * smoothstep(0.02, 0.24, x) + 0.31 * v;
	float ridge = max(0.0, bevel) * line_weight * 0.16;
	float exposed = clamp((base + ridge) * paper * value(tint.rgb), 0.0, 1.0);
	float spot = max(pigment.r, max(pigment.g,pigment.b)) - min(pigment.r,min(pigment.g,pigment.b));
	float coverage = smoothstep(0.075,0.28,spot);
	vec3 original = pigment.rgb * tint.rgb;
	// Preserve warnings, poison and hit colors even on a white plate, with subtle warm-rag paper tooth.
	vec3 stain = tint.rgb - vec3(value(tint.rgb));
	vec3 ivory = mix(vec3(0.985, 0.990, 1.010), vec3(1.014, 1.002, 0.976), smoothstep(0.28, 0.82, exposed));
	vec3 paper_color = ivory * exposed + stain * clamp(base * 0.92, 0.0, 1.0);
	vec3 print_color = mix(paper_color, original, coverage * 0.96);
	// Apply after the coloured portions of the atlas have been restored.
	// A black contact shadow stays black, even on worn, pale paper.
	if (ground_wash > 0.0) {
		vec3 graphite = mix(vec3(value(print_color)), print_color, 0.24);
		graphite = graphite * 0.44 + vec3(0.05 * min(value(tint.rgb), 1.0));
		print_color = mix(print_color, graphite, ground_wash);
	}
	COLOR = vec4(clamp(print_color, 0.0, 1.0), pigment.a * tint.a);
}
