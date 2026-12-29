shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Final print on the reboot canvas only. Keep UI lettering sharp at native pixels.
uniform sampler2D page : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	vec3 rgb = textureLod(page, SCREEN_UV, 0.0).rgb;
	float y = dot(rgb, vec3(0.33, 0.51, 0.16));
	// Velvety charcoal soft-toe preserves deep cave mist & wall-foot AO gradation
	// without hard-clipping outer shadows to dead black, while lifting ivory highlights.
	float toe = (y * y) / (y + 0.026);
	float v = clamp(mix(toe * 1.035, smoothstep(0.003, 0.984, y), 0.32), 0.0, 1.0);
	// Retain warm lamp falloff, copper strata, and soft outer bloom penumbras so glows
	// keep rich mineral/amber/cyan hue instead of desaturating into grey smog.
	float chroma = max(rgb.r, max(rgb.g, rgb.b)) - min(rgb.r, min(rgb.g, rgb.b));
	float warm_bias = max(0.0, rgb.r - rgb.b);
	float accent = mix(0.34, 0.99, smoothstep(0.018, 0.175, chroma + warm_bias * 0.35));
	vec3 split_tone = mix(vec3(-0.0025, -0.0008, 0.0035), vec3(0.0070, 0.0035, -0.0050), smoothstep(0.14, 0.78, v));
	vec3 inked = vec3(v) + split_tone * (v * (1.0 - v) * 2.1) + (rgb - vec3(y)) * accent;
	COLOR = vec4(clamp(inked, 0.0, 1.0), 1.0);
}
