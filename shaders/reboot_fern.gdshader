shader_type canvas_item;
render_mode unshaded, blend_mix;

// One instance is a clump with three fronds. Each has four stem bones. The root
// stays pinned to the floor, while the last joint reacts after the lower ones.
uniform vec4 tiles[5];
uniform sampler2D herbs : source_color, filter_linear_mipmap, repeat_disable;
varying flat float use_herb;
varying vec4 shade_tint;
varying vec3 botanical;
uniform float seconds;
uniform bool ground_cover = false;

vec2 swivel(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c,s),vec2(-s,c)) * v;
}

void vertex() {
	int leaf = int(round(VERTEX.x));
	int row = int(round(VERTEX.y));
	// Centre line measured on the printed fern, from the root to the tip.
	vec2 stem[5] = vec2[5](vec2(0.425, 1.0), vec2(0.421, 0.76), vec2(0.47, 0.52), vec2(0.62, 0.26), vec2(0.936, 0.0));
	float seed = INSTANCE_CUSTOM.z * 6.2831853;
	float side = leaf == 0 ? -1.0 : (leaf == 1 ? 1.0 : 0.0);
	float flip = leaf == 2 ? (seed > 3.14 ? -1.0 : 1.0) : side;
	float length_scale = leaf == 2 ? 1.0 : (0.58 + 0.16 * sin(seed + side * 2.0));
	float push = (INSTANCE_CUSTOM.x - 0.5) * 3.4;
	float down = INSTANCE_CUSTOM.y;
	bool damp = INSTANCE_CUSTOM.w >= 0.5;
	float travel = fract(INSTANCE_CUSTOM.w * 2.0) * 6.2831853;
	// The center stalk normally keeps the original feather-like fern. Ground
	// cover and the occasional taller shoots share the same contact and wind.
	float variant = fract(INSTANCE_CUSTOM.z * 5.23 + side * 0.42);
	int kind = 0;
	if (leaf == 2 && variant < 0.19) {
		kind = damp ? 2 : 4;
		length_scale *= ground_cover ? 0.96 : 1.23;
	} else if (leaf != 2 && variant < 0.49) {
		kind = variant < (damp ? 0.19 : 0.33) ? 1 : 3;
		length_scale *= kind == 1 ? (ground_cover ? 1.12 : 1.49) : 1.02;
	}
	vec4 tile = tiles[kind];
	use_herb = kind == 0 ? 0.0 : 1.0;
	if (kind == 1) {
		stem = vec2[5](vec2(0.14, 1.0), vec2(0.14, .76), vec2(.24, .52), vec2(.44, .26), vec2(.89, 0.0));
	} else if (kind == 2) {
		stem = vec2[5](vec2(.43, 1.0), vec2(.5, .76), vec2(.41, .52), vec2(.13, .26), vec2(.48, 0.0));
	} else if (kind == 3) {
		stem = vec2[5](vec2(.30, 1.0), vec2(.29, .76), vec2(.4, .52), vec2(.57, .26), vec2(.98, 0.0));
	} else if (kind == 4) {
		stem = vec2[5](vec2(.26, 1.0), vec2(.18, .76), vec2(.21, .52), vec2(.31, .26), vec2(.82, 0.0));
	}
	float air = seconds * 2.03 + travel + 0.29 * seed;
	float draft = 0.78 + 0.34 * sin(seconds * 0.94 - travel * 1.8 + seed * 0.35);
	float lean = 0.63 * side - 0.19 * flip + 0.27 * sin(seed * 2.0 + side) + 0.09 * cos(travel * 2.0);
	if (ground_cover) {
		// Fan the outer leaves out from the joint. Contact still drives the whole stem.
		draft *= 0.55;
		lean += 0.18 * side;
	}
	float row_norm = float(row) * 0.25;
	float torsion = 1.0 + 0.055 * row_norm * sin(air * 1.45 + side * 1.3);
	float width = (kind == 0 ? 0.74 + 0.12 * sin(seed * 3.0) : tile.z / tile.w) * torsion;
	vec2 scale = vec2(width * flip, 1.0);
	vec2 joint = vec2(0.04 * side, 0.0);
	float rot = 0.0;
	for (int bone = 0; bone < 5; bone++) {
		if (bone <= row) {
			float joint_id = min(float(bone), (kind == 2 || kind == 4) ? 2.0 : 4.0);
			float k = joint_id * 0.25;
			float tip = (sin(air - 0.44 * joint_id) * 0.098 + sin(seconds * 3.85 + seed + side - 0.3 * joint_id) * 0.040) * draft;
			rot = lean + push * (0.48 + k * 0.63) + (0.32 + 1.45 * k) * tip;
			if (bone < row && bone < 4) {
				vec2 link = (stem[bone+1] - stem[bone]) * scale;
				joint += swivel(link, rot);
			}
		}
	}
	vec2 local = joint + swivel((UV - stem[row]) * scale, rot);
	local.y *= 1.0 - down * 0.63;
	VERTEX = local * length_scale;
	UV = tile.xy + UV * tile.zw;
	float shade = (leaf == 2 ? 0.80 : 0.58) + 0.11 * sin(seed + side);
	shade *= (1.0 - down * 0.34) * mix(0.46, 1.04, row_norm);
	vec3 leaf_hue = damp
		? mix(vec3(0.56, 0.82, 0.80), vec3(0.76, 1.03, 0.98), row_norm)
		: mix(vec3(0.72, 0.83, 0.66), vec3(0.94, 1.03, 0.82), row_norm);
	shade_tint = COLOR * vec4(leaf_hue * shade, 1.0);
	botanical = vec3(row_norm, clamp(down, 0.0, 1.0), damp ? 1.0 : 0.0);
}

void fragment() {
	vec4 pigment = use_herb > 0.5 ? texture(herbs, UV) : texture(TEXTURE, UV);
	vec2 dx = dFdx(UV) * 0.82;
	vec2 dy = dFdy(UV) * 0.82;
	vec4 tp = use_herb > 0.5 ? texture(herbs, UV - dy) : texture(TEXTURE, UV - dy);
	vec4 lf = use_herb > 0.5 ? texture(herbs, UV - dx) : texture(TEXTURE, UV - dx);
	float v = dot(pigment.rgb, vec3(0.34, 0.49, 0.17));
	float v_tp = dot(tp.rgb, vec3(0.34, 0.49, 0.17));
	float v_lf = dot(lf.rgb, vec3(0.34, 0.49, 0.17));
	// Etched rachis & pinnae vein contrast + top-left drypoint dew/rim catchlight.
	float vein = (v - 0.5 * (v_tp + v_lf)) * 0.62;
	float edge_ink = max(0.0, pigment.a - 0.5 * (tp.a + lf.a));
	float tone = clamp(0.10 + 0.88 * smoothstep(0.14, 0.86, v + vein - edge_ink * 0.28), 0.0, 1.15);
	float dew_sheen = max(0.0, v - v_tp) * (0.14 + 0.20 * botanical.z + 0.24 * botanical.y) * (0.35 + 0.65 * botanical.x);
	vec3 inked = mix(vec3(tone), pigment.rgb * (0.55 + 0.60 * tone), 0.35) * shade_tint.rgb;
	inked += vec3(0.86, 0.98, 0.92) * dew_sheen * pigment.a;
	if (ground_cover) {
		// Keep a cool slate cast on wet leaves and a little olive on dry ones.
		// Reserve the white strokes and saturated paint for moving carapaces.
		vec3 hue = mix(vec3(0.97, 1.0, 0.79), vec3(0.77, 0.97, 1.0), botanical.z);
		float gray = dot(inked, vec3(0.34, 0.49, 0.17));
		inked = mix(gray * hue, inked, 0.18) * 0.54 + vec3(0.048);
	}
	COLOR = vec4(clamp(inked, 0.0, 1.0), pigment.a * shade_tint.a);
}
