shader_type canvas_item;
uniform int route_chapter = 0;
render_mode unshaded, blend_premul_alpha;
#include "res://appearance_trial/dessert_light_field.gdshaderinc"

uniform sampler2D shadow_map : filter_linear, repeat_enable;
uniform float shadow_range = 480.0;
uniform float half_ray_texel;
uniform vec2 head;
uniform vec2 shadow_head;
uniform vec2 head_world;
uniform vec2 facing = vec2(1.0, 0.0);
uniform float zoom = 1.0;
uniform float elapsed;
uniform bool vein_active = false;
uniform vec2 vein_offset;
uniform sampler2D organ_shadow_map : filter_linear, repeat_enable;
uniform float organ_light_ranges[25];
uniform int organ_count = 0;
uniform vec4 organ_bounds;
// Matches the expedition's maximum number of equipped segments.
uniform vec4 organ_lights[25];
uniform sampler2D projectile_light_mask : filter_linear, repeat_disable;
uniform bool projectile_lights_active = false;
uniform bool dessert_lighting = false;
uniform float mine_sight_radius = 0.0;
uniform int mine_lamp_count = 0;
uniform float mine_lamp_ranges[4];
uniform vec2 mine_lamps[4];
uniform sampler2D mine_lamp_shadow : hint_default_white, filter_nearest, repeat_enable;
uniform sampler2D mine_survey : hint_default_black, filter_linear, repeat_disable;
uniform vec4 mine_survey_bounds = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool mine_atmosphere = false;
uniform bool mine_rich_fog = false;
uniform vec3 mine_fog_deep;
uniform vec3 mine_fog_mist;
uniform vec3 mine_head_tint;
uniform vec3 mine_lamp_tints[4];
uniform float mine_low_stamina = 0.0;

varying vec2 pixel;

void vertex() {
	pixel = VERTEX;
}

float hash_corner(vec2 point) {
	vec3 p = fract(vec3(point.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float mist_at(vec2 point) {
	vec2 cell = floor(point);
	vec2 f = fract(point);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_corner(cell), hash_corner(cell + vec2(1.0, 0.0)), f.x),
		mix(hash_corner(cell + vec2(0.0, 1.0)), hash_corner(cell + 1.0), f.x), f.y);
}

float dessert_block_light(vec2 world_position) {
	float span = dessert_block_size;
	vec2 center = (floor(world_position / span) + 0.5) * span;
	float nearby = 1.0 - smoothstep(260.0, 580.0, distance(center, head_world));
	if (nearby <= 0.0) return 0.0;
	vec2 ray = center - head_world + (head - shadow_head) / zoom;
	float reach = length(ray);
	float angle = atan(ray.y, ray.x) / TAU;
	float wall = texture(shadow_map, vec2(angle + half_ray_texel, 0.5)).r * shadow_range;
	float front = 1.0 - smoothstep(span * 0.46, span * 1.65, reach - wall);
	return (0.20 + 0.69 * front) * nearby;
}

void fragment() {
	vec2 offset = (pixel - head) / zoom;
	float distance_to_head = length(offset);
	float forward = dot(offset, facing);
	float cone = smoothstep(0.66, 0.90, forward / max(0.001, distance_to_head));
	float beam = cone * smoothstep(12.0, 56.0, forward) * (1.0 - smoothstep(232.0, 452.0, distance_to_head));
	float spill = 1.0 - smoothstep(106.0, 228.0, distance_to_head);
	float exposure = max(spill, beam);
	if (mine_sight_radius > 0.0) {
		float lamp = 1.0 - smoothstep(mine_sight_radius * 0.68, mine_sight_radius, distance_to_head);
		exposure = lamp * (1.0 - 0.12 * (1.0 - cone) * smoothstep(120.0, 260.0, distance_to_head));
	}
	if (dessert_lighting || route_chapter > 0) {
		float fill = 0.64 * (1.0 - smoothstep(230.0, 472.0, distance_to_head));
		exposure = max(exposure, fill);
	}
	float warmth = 0.0;
	bool color_mine = mine_atmosphere && mine_sight_radius > 0.0;
	float head_rim = 0.0;
	vec3 lamp_scatter = vec3(0.0);
	vec2 world_position = offset + head_world;
	float mist = mist_at(world_position * 0.008 + vec2(0.025, -0.014) * elapsed);
	if (exposure > 0.001) {
		vec2 sample_offset = (pixel - shadow_head) / zoom;
		float angle = atan(sample_offset.y, sample_offset.x) / TAU;
		float wall = texture(shadow_map, vec2(angle + half_ray_texel, 0.5)).r * shadow_range;
		// Keep a narrow illuminated lip on the rock where the light stops.
		float clear = 1.0 - smoothstep(wall + 1.0, wall + 15.0, length(sample_offset));
		exposure *= clear;
		if (color_mine) {
			float wall_lip = 1.0 - smoothstep(3.0, 13.0, abs(length(sample_offset) - wall));
			head_rim = wall_lip * exposure * (0.28 + 0.72 * cone) * 0.092;
		}
		warmth = beam * clear * (0.058 + 0.046 * mist);
	}
	if (exposure < 0.995 && organ_count > 0
			&& all(greaterThanEqual(pixel, organ_bounds.xy)) && all(lessThanEqual(pixel, organ_bounds.zw))) {
		for (int i = 0; i < organ_count; i++) {
			vec4 light = organ_lights[i];
			float organ_reach = organ_light_ranges[i];
			vec2 local = (pixel - light.xy) / zoom;
			float distance_to_organ = length(local);
			if (distance_to_organ >= organ_reach) continue;
			vec2 cast_ray = local + light.zw;
			float angle = atan(cast_ray.y, cast_ray.x) / TAU;
			float wall = texture(organ_shadow_map, vec2(angle + half_ray_texel, (float(i) + 0.5) / 25.0)).r * organ_reach;
			float clear = 1.0 - smoothstep(wall + 0.5, wall + 9.0, length(cast_ray));
			float organ_glow = (1.0 - smoothstep(54.0, organ_reach, distance_to_organ)) * clear;
			exposure = max(exposure, organ_glow);
			if (exposure >= 0.995) break;
		}
	}
	if (vein_active) {
		float vein_light = 1.0 - smoothstep(26.0, 146.0, distance(offset, vein_offset));
		exposure = max(exposure, vein_light * 0.73);
		warmth = max(warmth, vein_light * 0.06);
	}
	if (projectile_lights_active && exposure < 0.995) {
		exposure = max(exposure, texture(projectile_light_mask, UV).a);
	}
	if (dessert_lighting) {
		bool on_block = dessert_wall_at(dessert_cell_center(world_position)) > 0.5;
		if (on_block) {
			// Light the whole block uniformly across the beam boundary.
			exposure = sqrt(dessert_block_light(world_position));
			warmth = exposure * 0.056;
		}
		if (route_chapter > 0) {
			float ambient = on_block ? 0.57 : 0.42;
			float spill_light = 0.23 * (1.0 - smoothstep(230.0, 790.0, distance_to_head));
			exposure = max(exposure, ambient + spill_light);
		} else {
			float bounce = 0.18 * (1.0 - smoothstep(210.0, 760.0, distance_to_head));
			exposure = max(exposure, (on_block ? 0.62 : 0.54) + bounce);
		}
	}
	for (int i = 0; i < mine_lamp_count; i++) {
		vec2 ray = world_position - mine_lamps[i];
		float reach = length(ray);
		float radius = mine_lamp_ranges[i];
		if (reach >= radius) continue;
		float u = reach < .001 ? 0.0 : atan(ray.y, ray.x) / TAU;
		float step_u = 1.0 / float(textureSize(mine_lamp_shadow, 0).x);
		vec2 coords = vec2(u, (float(i) + 0.5) / 4.0);
		// At a corner the nearer wall wins. Interpolating to an open ray leaks light.
		float wall = min(texture(mine_lamp_shadow, coords).r,
				texture(mine_lamp_shadow, coords + vec2(step_u,0)).r) * radius;
		float light = (1.0 - smoothstep(radius * (84.0/184.0),radius,reach))
			* (1.0 - smoothstep(wall,wall+4.0,reach));
		exposure = max(exposure,light*0.90);
		warmth = max(warmth,light*0.085);
		if (color_mine) {
			float rim = 1.0 - smoothstep(1.0, 9.0, abs(reach - wall));
			lamp_scatter += mine_lamp_tints[i] * light * (.071 * light + .030 * mist + .046 * rim);
		}
	}
	float shade = mix(mine_sight_radius > 0.0 ? 1.0 : 0.988, 0.0, exposure);
	vec3 vapor = mix(vec3(0.014, 0.020, 0.029), vec3(0.042, 0.050, 0.064), mist * mist);
	if (color_mine) {
		float mist_tone = mist;
		if (mine_rich_fog) {
			mist_tone = mist * 0.68 + mist_at(world_position * 0.0175 + vec2(-0.031, 0.019) * elapsed) * 0.32;
		}
		vapor = mix(mine_fog_deep, mine_fog_mist, mist_tone * mist_tone);
	}
	if (mine_sight_radius > 0.0) {
		vec2 chart_uv = (world_position - mine_survey_bounds.xy) / mine_survey_bounds.zw;
		if (all(greaterThanEqual(chart_uv, vec2(0.0))) && all(lessThan(chart_uv, vec2(1.0)))) {
			// Draw the remembered rock and tunnels in the fog, without revealing live actors.
			float remembered = texture(mine_survey, chart_uv).r;
			if (color_mine) {
				vapor += mix(vec3(0.070, 0.086, 0.079), mine_head_tint * 0.100, 0.34) * (0.92 * remembered);
			} else {
				vapor += vec3(0.084, 0.106, 0.092) * remembered;
			}
		}
	}
	if (route_chapter > 0) {
		vec3 dusk = route_chapter == 1 ? vec3(.24,.30,.18) : (route_chapter == 2 ? vec3(.16,.28,.35) : vec3(.30,.24,.19));
		vapor = mix(dusk * .72, dusk, 1.0 - smoothstep(100.0, 660.0, distance_to_head));
	} else if (dessert_lighting) {
		vapor = mix(vec3(0.116, 0.164, 0.237), vec3(0.218, 0.162, 0.178), 1.0 - smoothstep(84.0, 510.0, distance_to_head));
	}
	float light_haze = (1.0 - shade) * warmth * smoothstep(54.0, 155.0, distance_to_head);
	COLOR = vec4(vapor * shade + vec3(0.83, 0.67, 0.43) * light_haze, shade + light_haze);
	if (color_mine) {
		vec3 lamp = mix(mine_head_tint, vec3(0.68, 0.81, 0.90), mine_low_stamina * 0.38);
		float breath = 1.0 + 0.018 * sin(elapsed * 2.3);
		vec3 scatter = lamp * (light_haze * breath * (1.0 - mine_low_stamina * 0.24) + head_rim);
		COLOR.rgb = vapor * shade + min(scatter + lamp_scatter, vec3(0.22));
	}
}
