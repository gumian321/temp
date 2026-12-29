shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform bool rich_atmosphere = true;
uniform float elapsed;
uniform float danger;
uniform float low_stamina;
uniform float low_health;
uniform float hit;
uniform vec2 hit_direction;
uniform float counter;

vec4 lay(vec4 base, vec3 ink, float alpha) {
	return vec4(base.rgb * (1.0 - alpha) + ink * alpha, base.a * (1.0 - alpha) + alpha);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p * vec2(1.05, 1.0));
	float edge = smoothstep(0.61, 1.24, radius);
	float damping = mix(1.0, 0.57, danger);
	vec4 tone = vec4(0.0);
	if (rich_atmosphere) {
		tone = lay(tone, vec3(0.026, 0.031, 0.035), edge * 0.22 * damping);
		vec3 paper = fract(floor(FRAGCOORD.xy).xyx * 0.1031);
		paper += dot(paper, paper.yzx + 33.33);
		tone.rgb += vec3(0.60, 0.55, 0.47) * fract((paper.x + paper.y) * paper.z) * 0.015;
	}
	tone = lay(tone, vec3(0.04, 0.073, 0.095), edge * low_stamina * 0.22 * damping);
	float pulse = pow(0.5 + 0.5 * sin(elapsed * 5.2), 2.0);
	tone = lay(tone, vec3(0.52, 0.057, 0.090), edge * low_health * (0.13 + 0.11 * pulse));
	float facing = max(0.0, dot(p / max(0.001, length(p)), hit_direction));
	float arc = smoothstep(0.22, 0.86, facing) * 0.31;
	tone = lay(tone, vec3(0.76, 0.11, 0.14), edge * hit * (0.18 + arc));
	if (tone.a > 0.54) {
		tone.rgb *= 0.54 / tone.a;
		tone.a = 0.54;
	}
	tone.rgb += vec3(0.29, 0.86, 0.69) * edge * counter * 0.21;
	COLOR = tone;
}
