shader_type canvas_item;
render_mode unshaded;
uniform sampler2D ground_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 camera_world;
uniform vec2 viewport_size = vec2(1440.0, 900.0);
uniform float camera_zoom = 1.0;
uniform vec2 screen_offset;
uniform float terrain_strength = 1.0;
uniform vec3 biome_ground_a;
uniform vec3 biome_ground_b;
uniform float biome_blend = 0.0;

float ground_hash(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ground_noise(vec2 point) {
	vec2 p = floor(point);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(mix(ground_hash(p), ground_hash(p + vec2(1.0, 0.0)), f.x),
		mix(ground_hash(p + vec2(0.0, 1.0)), ground_hash(p + 1.0), f.x), f.y);
}
void fragment() {
	vec2 pixels = UV * viewport_size;
	vec2 world = (pixels - viewport_size * 0.5 - screen_offset) / max(camera_zoom, 0.01) + camera_world;
	// Blend opposite borders through an interior sample, avoiding mirrored motifs.
	vec2 tile = fract(world / 1700.0 + vec2(0.32,0.37));
	vec2 alternate = fract(tile + 0.5);
	vec2 blend = smoothstep(vec2(0.0),vec2(0.07),min(tile,1.0-tile));
	vec3 first = mix(texture(ground_texture,vec2(alternate.x,tile.y)).rgb,texture(ground_texture,tile).rgb,blend.x);
	vec3 second = mix(texture(ground_texture,alternate).rgb,texture(ground_texture,vec2(tile.x,alternate.y)).rgb,blend.x);
	vec3 ground = mix(second,first,blend.y);
	ground = mix(vec3(0.25),ground,0.80);
	if (biome_blend > 0.0) {
		float patches = ground_noise(world / 420.0) * 0.72 + ground_noise(world / 135.0 + vec2(19.4, -7.2)) * 0.28;
		vec3 earth = mix(biome_ground_b, biome_ground_a, smoothstep(0.22, 0.78, patches));
		vec3 tinted = ground * mix(vec3(1.0), earth * 3.1, 0.65) + earth * 0.16;
		ground = mix(ground, clamp(tinted, 0.0, 1.0), biome_blend);
	}
	COLOR = vec4(mix(vec3(0.055), ground, terrain_strength), 1.0);
}
