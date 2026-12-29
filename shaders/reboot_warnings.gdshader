shader_type canvas_item;
render_mode unshaded;

// 两层都从 painted_telegraphs 的同一块红色原画取色。尺寸随判定变，边线保持清晰。
uniform bool rim_only = false;
uniform float seconds = 0.0;
varying vec4 zone;
varying vec2 point;
varying float opacity;
const vec2 DISK_CENTER = vec2(937.0, 305.0);

void vertex() {
	zone = INSTANCE_CUSTOM; // radius, half length / half angle / inner radius, progress, shape
	opacity = COLOR.a;
	vec2 half_size = vec2(zone.x + 5.0);
	if (zone.w == 1.0) {
		half_size.x += zone.y;
	}
	point = VERTEX.xy * (2.0 * half_size);
}

void fragment() {
	float radius = zone.x;
	vec2 delta = point;
	vec2 scale = vec2(max(radius, 1.0));
	if (zone.w == 1.0) {
		// 线段距离包含两端的圆头，冲锋和裁断线的安全边界一致。
		delta.x -= clamp(point.x, -zone.y, zone.y);
		scale.x += zone.y;
	}
	float d = length(delta) - radius;
	if (zone.w == 2.0) {
		d = max(d, abs(point.y) * cos(zone.y) - point.x * sin(zone.y));
	} else if (zone.w == 3.0) {
		d = max(d, zone.y - length(delta));
	}

	if (d > 2.8 || (rim_only && d < -6.4)) {
		discard;
	}
	float charge = smoothstep(0.0, 1.0, zone.z);
	if (rim_only) {
		// 双线铜版刻线：暗炭黑底衬 + 朱砂至暖金白高光细边 + 内侧标尺刻度，彻底消除生硬纯红矢量圈。
		float cuff = 1.0 - smoothstep(0.6, 2.35, abs(d + 0.4));
		float stroke = 1.0 - smoothstep(0.45, 1.55, abs(d + 1.35));
		float inner_rule = 1.0 - smoothstep(0.30, 1.05, abs(d + 4.35));
		float arc_coord = zone.w == 1.0 ? point.x * 0.24 : atan(delta.y, delta.x) * max(radius * 0.26, 6.0);
		float ticks = smoothstep(0.15, 0.55, sin(arc_coord));

		vec2 uv = (DISK_CENTER + vec2(point.x / scale.x * 45.0, 231.0 + stroke * 4.0)) * TEXTURE_PIXEL_SIZE;
		vec3 grain = texture(TEXTURE, uv).rgb;
		float tex_mod = clamp(0.76 + 0.34 * grain.r, 0.68, 1.08);

		vec3 charcoal = vec3(0.09, 0.045, 0.042);
		vec3 cinnabar = vec3(0.84, 0.26, 0.17) * tex_mod;
		vec3 hot_brass = vec3(1.00, 0.80, 0.52);
		vec3 rim_ink = mix(cinnabar, hot_brass, smoothstep(0.48, 0.98, charge));

		float tick_mask = inner_rule * ticks * (0.48 + 0.36 * charge);
		vec3 col = mix(charcoal, rim_ink, clamp(stroke + tick_mask * 0.78, 0.0, 1.0));
		float alpha = max(cuff * 0.66, max(stroke * (0.84 + 0.16 * charge), tick_mask * 0.68));
		COLOR = vec4(col, opacity * alpha);
	} else {
		// 半透明标本版画斜线底纹 + 随蓄力推进的锋面，既标明危险范围又不糊住地面与虫群。
		float source_radius = zone.w == 1.0 ? 164.0 : 223.0;
		vec2 uv = (DISK_CENTER + point / scale * source_radius) * TEXTURE_PIXEL_SIZE;
		vec4 paint = texture(TEXTURE, uv);

		float hatch_a = smoothstep(0.48, 0.86, sin((point.x - point.y) * 0.44));
		float hatch_b = smoothstep(0.66, 0.94, sin((point.x + point.y) * 0.22));
		float fringe = smoothstep(-22.0, -0.5, d);

		float front_span = zone.w == 3.0 ? max(radius - zone.y, 1.0) : max(radius, 1.0);
		float depth_in = clamp(1.0 + d / front_span, 0.0, 1.0);
		float crest = 1.0 - smoothstep(0.0, 0.11, abs(depth_in - charge));
		float swept = smoothstep(depth_in - 0.08, depth_in + 0.03, charge);
		float has_charge = step(0.015, zone.z);

		vec3 wash = mix(vec3(0.48, 0.14, 0.11), vec3(0.80, 0.26, 0.17), charge * 0.7 + fringe * 0.3);
		wash *= 0.80 + 0.32 * paint.r;
		vec3 etch_ink = vec3(0.94, 0.42, 0.27);
		vec3 front_ink = vec3(1.00, 0.74, 0.46);

		vec3 col = mix(wash, etch_ink, (hatch_a * 0.46 + hatch_b * 0.22) * (0.58 + 0.42 * fringe));
		col = mix(col, front_ink, crest * has_charge * 0.72);

		float base_a = mix(0.17, 0.31, charge) + 0.11 * swept * has_charge;
		float hatch_alpha = (hatch_a * 0.125 + hatch_b * 0.058) * (0.62 + 0.38 * fringe);
		float rim_dark = smoothstep(-6.0, 0.0, d) * 0.13;
		float crest_a = crest * has_charge * 0.27;
		float clip_edge = 1.0 - smoothstep(-1.2, 0.2, d);
		COLOR = vec4(col, opacity * paint.a * (base_a + hatch_alpha + rim_dark + crest_a) * clip_edge);
	}
}
