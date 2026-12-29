shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform sampler2D ray_distances : filter_linear, repeat_enable;
uniform float half_ray_texel;
uniform float shadow_rows = 1.0;

void fragment() {
	float row = UV.y * shadow_rows;
	vec2 offset = vec2(UV.x, fract(row)) * 2.0 - 1.0;
	float radial = length(offset);
	float angle = atan(offset.y, offset.x + 0.00001) / TAU;
	// Wrap explicitly because the same atlas supplies the quad's UV rectangle.
	float wall = texture(ray_distances, vec2(fract(angle + half_ray_texel), (floor(row) + 0.5) / shadow_rows)).r;
	float clear = 1.0 - smoothstep(wall, wall + 0.065, radial);
	float light = (1.0 - smoothstep(0.36, 1.0, radial)) * clear;
	COLOR = vec4(vec3(1.0), light);
}
