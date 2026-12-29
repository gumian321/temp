shader_type canvas_item;
render_mode unshaded;

// 大图集上画的刻线只有几像素。降采样晚一级，保留刀口，同时抑制小链节转动时的闪点。
// 字体、排线、HUD 与普通甲节沿用引擎采样。图集由 build_tools/hunt_atlas.cjs 生成。
varying vec4 tint;
void vertex() {
	tint = COLOR;
}

void fragment() {
	if (max(TEXTURE_PIXEL_SIZE.x, TEXTURE_PIXEL_SIZE.y) < 1.0 / 2200.0) {
		COLOR = texture(TEXTURE, UV, -0.94) * tint;
	}
}
