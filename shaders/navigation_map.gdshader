shader_type canvas_item;
render_mode unshaded;

uniform bool hide_unexplored = false;

// Smooth the same cell field used for collision, without outlining cache tiles.
void fragment() {
	vec3 field = texture(TEXTURE, UV).rgb;
	float passage = smoothstep(0.43, 0.57, field.r);
	float explored = smoothstep(0.0, 1.0, field.g);
	float chasm = smoothstep(0.43, 0.57, field.b);
	vec3 rock = mix(vec3(0.090, 0.102, 0.090), vec3(0.169, 0.180, 0.161), explored);
	vec3 floor_color = mix(vec3(0.286, 0.306, 0.263), vec3(0.725, 0.725, 0.675), explored);
	vec3 color = mix(rock, floor_color, passage);
	float lip = 1.0 - smoothstep(0.04, 0.17, abs(field.r - 0.5));
	color = mix(color, mix(vec3(0.340, 0.368, 0.310), vec3(0.84, 0.84, 0.76), explored), lip * 0.5);
	color = mix(color, mix(vec3(0.060, 0.068, 0.060), vec3(0.035, 0.043, 0.035), explored), chasm);
	if (hide_unexplored) {
		color = mix(vec3(0.071, 0.086, 0.106), color, explored);
	}
	COLOR = vec4(color, 1.0);
}
