shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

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
uniform float organ_reach = 128.0;
uniform int organ_count = 0;
uniform vec4 organ_bounds;
// Matches the expedition's maximum number of equipped segments.
uniform vec4 organ_lights[25];
uniform sampler2D projectile_light_mask : filter_linear, repeat_disable;
uniform bool projectile_lights_active = false;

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

void fragment() {
	vec2 offset = (pixel - head) / zoom;
	float distance_to_head = length(offset);
	float forward = dot(offset, facing);
	float cone = smoothstep(0.66, 0.90, forward / max(0.001, distance_to_head));
	float beam = cone * smoothstep(12.0, 56.0, forward) * (1.0 - smoothstep(232.0, 452.0, distance_to_head));
	float spill = 1.0 - smoothstep(106.0, 228.0, distance_to_head);
	float exposure = max(spill, beam);
	float warmth = 0.0;
	vec2 world_position = offset + head_world;
	float mist = mist_at(world_position * 0.008 + vec2(0.025, -0.014) * elapsed);
	if (exposure > 0.001) {
		vec2 sample_offset = (pixel - shadow_head) / zoom;
		float angle = atan(sample_offset.y, sample_offset.x) / TAU;
		float wall = texture(shadow_map, vec2(angle + half_ray_texel, 0.5)).r * shadow_range;
		// Keep a narrow illuminated lip on the rock where the light stops.
		float clear = 1.0 - smoothstep(wall + 1.0, wall + 15.0, length(sample_offset));
		exposure *= clear;
		warmth = beam * clear * (0.058 + 0.046 * mist);
	}
	if (exposure < 0.995 && organ_count > 0
			&& all(greaterThanEqual(pixel, organ_bounds.xy)) && all(lessThanEqual(pixel, organ_bounds.zw))) {
		for (int i = 0; i < organ_count; i++) {
			vec4 light = organ_lights[i];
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
	float shade = mix(0.988, 0.0, exposure);
	vec3 vapor = mix(vec3(0.014, 0.020, 0.029), vec3(0.042, 0.050, 0.064), mist * mist);
	float light_haze = (1.0 - shade) * warmth * smoothstep(54.0, 155.0, distance_to_head);
	COLOR = vec4(vapor * shade + vec3(0.83, 0.67, 0.43) * light_haze, shade + light_haze);
}
