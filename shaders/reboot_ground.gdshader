shader_type canvas_item;
render_mode unshaded;

uniform sampler2D ground_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D shale : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 camera_world;
uniform vec2 viewport_size;
uniform float camera_zoom = 1.0;

vec3 seamless_plate(sampler2D tex, vec2 uv) {
	vec2 tile = fract(uv);
	vec2 alt = fract(tile + 0.5);
	vec2 seam = smoothstep(vec2(0.0), vec2(0.085), min(tile, 1.0 - tile));
	vec3 a = mix(texture(tex, vec2(alt.x, tile.y)).rgb, texture(tex, tile).rgb, seam.x);
	vec3 b = mix(texture(tex, alt).rgb, texture(tex, vec2(tile.x, alt.y)).rgb, seam.x);
	return mix(b, a, seam.y);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * viewport_size / camera_zoom + camera_world;
	vec3 clay = seamless_plate(ground_texture, p / 1760.0 + vec2(0.32, 0.37));
	// Dual-scale crossfaded shale plates oriented along diagonal cleavage so open
	// stone reads as engraved slate without high-frequency speckle under insect legs.
	vec2 p_rot = mat2(vec2(0.961, 0.276), vec2(-0.276, 0.961)) * p;
	vec3 macro_shale = seamless_plate(shale, p_rot / 2320.0 + vec2(0.19, 0.43));
	vec3 fine_shale = seamless_plate(shale, p / 1290.0 + vec2(0.64, 0.75));
	vec3 grain = mix(macro_shale, fine_shale, 0.46);
	vec3 marked = (grain - vec3(0.201, 0.169, 0.152)) * 0.54;
	// Subtle world-anchored sedimentary bedding seams and warm copper-slate mineral bands.
	float bed_phase = p.y * 0.0115 + p.x * 0.0036 + sin(p.x * 0.0021) * 2.2 + sin(p.y * 0.0068) * 0.55;
	float stratum = 0.5 + 0.5 * sin(bed_phase);
	float seam_groove = smoothstep(0.84, 0.995, sin(bed_phase * 1.65)) * (0.45 + 0.55 * sin(p.x * 0.0085 - p.y * 0.0042));
	vec3 mineral_tint = mix(vec3(0.95, 0.97, 1.02), vec3(1.06, 0.99, 0.90), stratum);
	// Calmed value budget (~16% deeper recessed floor) so ivory carapaces, enemy swarms,
	// and elevated bedrock walls pop in crisp figure-ground relief.
	vec3 stone = (clay * 0.56 + vec3(0.036) + marked) * mineral_tint;
	stone -= vec3(0.020, 0.019, 0.017) * seam_groove;
	float lamp_pool = 1.0 - smoothstep(95.0, 540.0, length(p - camera_world));
	stone = stone * (0.86 + 0.17 * lamp_pool) + vec3(0.019, 0.014, 0.009) * lamp_pool;
	COLOR = vec4(max(stone, vec3(0.018, 0.017, 0.019)), 1.0);
}
