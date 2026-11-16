shader_type canvas_item;
render_mode unshaded;

uniform highp sampler2DArray sprites : source_color, filter_linear, repeat_disable;
varying flat vec3 glyph_parameters;

void vertex() {
	glyph_parameters = CUSTOM0.xyz;
}

void fragment() {
	vec4 sample_color = texture(sprites, vec3(fract(UV.x), UV.y, floor(UV.x)));
	if (glyph_parameters.z > 0.0) {
		// Match the native canvas MSDF coverage, including its stroke clamp.
		vec2 atlas_size = vec2(textureSize(sprites, 0).xy);
		vec2 pixel_size = vec2(1.0) / max(fwidth(UV), vec2(0.000001));
		float range = glyph_parameters.x;
		float scale = max(0.5 * dot(vec2(range) / atlas_size, pixel_size), 1.0);
		float distance = max(min(sample_color.r, sample_color.g), min(max(sample_color.r, sample_color.g), sample_color.b));
		if (glyph_parameters.y > 0.0) {
			float stroke = clamp(glyph_parameters.y, 0.0, range * 0.5 - 1.0) / range;
			distance = min(distance, sample_color.a);
			COLOR.a *= clamp((distance - 0.5 + stroke) * scale, 0.0, 1.0);
		} else {
			COLOR.a *= clamp((distance - 0.5) * scale + 0.5, 0.0, 1.0);
		}
	} else {
		COLOR *= sample_color;
	}
}
