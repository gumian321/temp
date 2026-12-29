uniform bool mine_strata = false;
uniform bool mine_discrete_strata = false;
uniform sampler2D mine_hardness : filter_linear, repeat_disable;
uniform vec4 mine_bounds;
uniform vec2 mine_grid_origin;
uniform float mine_cell_size = 24.0;
uniform int mine_ecology = 0;
uniform bool mine_crystal = false;
uniform int mine_depth_palette = 0;

vec3 mine_rock_color(float value, vec2 point) {
	if (!mine_strata) { return vec3(value); }
	float layer = point.y * 0.032 + point.x * 0.009 + sin(point.x * 0.0031) * 2.4 + sin(point.y * 0.014) * 0.4;
	float seam = smoothstep(0.81, 0.99, sin(layer)) * (0.45 + 0.55 * sin(point.x * 0.011 + point.y * 0.004));
	vec3 shale = mine_crystal ? vec3(0.31, 0.40, 0.42) : vec3(0.45, 0.337, 0.262);
	vec3 chalk = mine_crystal ? vec3(0.51, 0.64, 0.65) : vec3(0.72, 0.655, 0.53);
	if (mine_depth_palette == 1) {
		shale = vec3(0.29, 0.34, 0.207);
		chalk = vec3(0.49, 0.54, 0.33);
	}
	if (mine_depth_palette == 2) {
		shale = vec3(0.365, 0.245, 0.208);
		chalk = vec3(0.57, 0.36, 0.265);
	}
	if (mine_depth_palette == 3) {
		// Reboot copper pit: smoked shale with a faint warm cut edge.
		shale = vec3(0.346, 0.324, 0.304);
		chalk = vec3(0.594, 0.558, 0.508);
	}
	if (mine_discrete_strata) {
		ivec2 cell = ivec2(floor(point / mine_cell_size) - mine_grid_origin);
		cell = clamp(cell, ivec2(0), textureSize(mine_hardness, 0) - 1);
		int tier = int(round(3.0 * texelFetch(mine_hardness, cell, 0).r));
		if (mine_ecology == 1) {
			shale = vec3(0.32, 0.37, 0.24);
			chalk = vec3(0.63, 0.65, 0.43);
		}
		vec3 rock = shale + seam * 0.022;
		if (tier == 1) {
			float band = smoothstep(0.38, 0.94, sin(layer * 1.72));
			rock = chalk + band * vec3(0.10, 0.088, 0.066);
		} else if (tier == 2) {
			float facet = smoothstep(0.73, 0.99, sin(dot(point, vec2(0.068, 0.095)) + sin(point.y * 0.021) * 1.8));
			rock = vec3(0.22, 0.29, 0.37) + facet * vec3(0.16, 0.25, 0.33);
		} else if (tier == 3) {
			float plate = abs(sin(point.x * 0.051 + sin(point.y * 0.044) * 1.5));
			float split = abs(sin(point.y * 0.042 + point.x * 0.021));
			float fissure = (1.0 - smoothstep(0.03, 0.24, plate)) * smoothstep(0.30, 0.78, split);
			rock = mix(vec3(0.165, 0.143, 0.145), vec3(0.54, 0.234, 0.14), fissure * 0.62);
		}
		return clamp(rock * (0.62 + value * 0.76) + (value - 0.5) * 0.20, 0.0, 1.0);
	}
	float hard = smoothstep(0.32, 0.68, texture(mine_hardness, (point - mine_bounds.xy) / mine_bounds.zw).r);
	vec3 wall = mix(shale, chalk, hard);
	return clamp(wall * (0.6 + value * 0.85) + (value - 0.5) * 0.32 + seam * mix(0.019, 0.08, hard), 0.0, 1.0);
}
