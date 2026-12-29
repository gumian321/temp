uniform sampler2D dessert_wall_cells : filter_linear, repeat_disable;
uniform vec4 dessert_wall_bounds;
uniform float dessert_cell_size = 24.0;
uniform float dessert_block_size = 72.0;

float dessert_wall_at(vec2 point) {
	vec2 uv = (point - dessert_wall_bounds.xy) / max(dessert_wall_bounds.zw, vec2(1.0));
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThanEqual(uv, vec2(1.0)))) {
		return 0.0;
	}
	return texture(dessert_wall_cells, uv).r;
}

vec2 dessert_cell_center(vec2 point) {
	return (floor(point / dessert_cell_size) + 0.5) * dessert_cell_size;
}
