extends RefCounted
## 极简暗黑骨刻墨绘版式（与实战 HUD 统一）：哑光深渊黑曜底板 + 极细骨白发丝边 + 手绘骨枝分隔 + 手撕朱砂/炭黑条带与干笔墨痕。
## 彻底弃用浅米色棉纸（card_ivory_paper / strip_ivory）与一切程序几何倒角、菱形或红方框印章。
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Guide = preload("res://scripts/field_guide.gd")

const BONE_INK = preload("res://assets/reboot/ui/hud_bone_ink.png")
const TORN_STRIPS = preload("res://assets/reboot/ui/torn_strips.png")

const PAPER := Color("f0ebe0")
const MUTED := Color("a4a096")
const GOLD := Color("e8c688")
const CINNABAR := Color("c84632")
const INK := Color("121312")
const KEY_INK := Color("181512")

const BONE_REGIONS := {
	"skull_crest": Rect2(75, 51, 361, 277),
	"bone_bar": Rect2(486, 100, 789, 167),
	"flourish": Rect2(349, 360, 646, 66),
	"icon_dash": Rect2(75, 495, 266, 215),
	"icon_maw": Rect2(402, 496, 224, 213),
	"icon_coil": Rect2(689, 492, 231, 216),
	"keycap_scrap": Rect2(983, 524, 285, 156),
}

const STRIP_REGIONS := {
	"strip_dark": Rect2(79, 114, 865, 160),
	"strip_crimson": Rect2(80, 346, 864, 162),
	"brush_wash": Rect2(82, 797, 866, 141),
}

static func _resolve_strip(id: String) -> String:
	match id:
		"alert", "crimson", "strip_crimson":
			return "strip_crimson"
		_:
			return "strip_dark"

class PlateSkin extends StyleBox:
	var plate_id := "strip_dark"
	var modulate_color := Color.WHITE
	var cast_shadow := true

	func _init(id := "rail", inset := 20) -> void:
		plate_id = id
		var is_key: bool = id == "keycap_scrap"
		var is_card: bool = id in ["obsidian", "card_obsidian", "card_ivory", "card_cinnabar"]
		var h_pad: int = inset if (is_key or is_card) else maxi(20, inset)
		var v_pad: int = 4 if is_key else (maxi(18, inset) if is_card else 8)
		content_margin_left = h_pad
		content_margin_right = h_pad
		content_margin_top = v_pad
		content_margin_bottom = v_pad

	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		PlateSkin.draw_plate(to_canvas_item, plate_id, rect, modulate_color, cast_shadow)

	static func draw_obsidian(rid: RID, rect: Rect2, bg: Color, rim: Color, crown_flourish := false, shadow := true) -> void:
		if rect.size.x <= 2.0 or rect.size.y <= 2.0 or bg.a <= 0.005:
			return
		if shadow and rect.size.x > 24.0 and rect.size.y > 24.0:
			var sh_rect := Rect2(rect.position + Vector2(0.0, 4.0), rect.size)
			RenderingServer.canvas_item_add_rect(rid, sh_rect, Color(0.01, 0.01, 0.01, 0.38 * bg.a))
		RenderingServer.canvas_item_add_rect(rid, rect, bg)
		if rim.a > 0.005:
			var px := 1.0
			RenderingServer.canvas_item_add_rect(rid, Rect2(rect.position, Vector2(rect.size.x, px)), rim)
			RenderingServer.canvas_item_add_rect(rid, Rect2(Vector2(rect.position.x, rect.end.y - px), Vector2(rect.size.x, px)), rim)
			RenderingServer.canvas_item_add_rect(rid, Rect2(Vector2(rect.position.x, rect.position.y + px), Vector2(px, maxf(0.0, rect.size.y - 2.0 * px))), rim)
			RenderingServer.canvas_item_add_rect(rid, Rect2(Vector2(rect.end.x - px, rect.position.y + px), Vector2(px, maxf(0.0, rect.size.y - 2.0 * px))), rim)
		if crown_flourish and rect.size.x >= 180.0 and rect.size.y >= 150.0:
			var src: Rect2 = BONE_REGIONS["flourish"]
			var fw: float = clampf(rect.size.x * 0.44, 120.0, 236.0)
			var fh: float = fw * (src.size.y / src.size.x)
			var fdst := Rect2(Vector2(rect.get_center().x - fw * 0.5, rect.position.y - fh * 0.5), Vector2(fw, fh))
			var ftint := Color(1.0, 0.96, 0.90, clampf(rim.a * 1.15, 0.38, 0.82))
			RenderingServer.canvas_item_add_texture_rect_region(rid, fdst, BONE_INK.get_rid(), src, ftint, false)

	static func draw_nine(rid: RID, tex: Texture2D, src: Rect2, margins: Vector4, rect: Rect2, tint := Color.WHITE, shadow := true, max_scale := 0.25) -> void:
		if rect.size.x <= 2.0 or rect.size.y <= 2.0 or tint.a <= 0.001:
			return
		var sl: float = margins.x
		var sr: float = margins.y
		var st: float = margins.z
		var sb: float = margins.w
		var s: float = clampf(minf(rect.size.y / maxf(1.0, st + sb + 18.0), rect.size.x / maxf(1.0, sl + sr + 18.0)), 0.12, max_scale)
		var dl: float = minf(rect.size.x * 0.46, roundf(sl * s))
		var dr: float = minf(rect.size.x * 0.46, roundf(sr * s))
		var dt: float = minf(rect.size.y * 0.46, roundf(st * s))
		var db: float = minf(rect.size.y * 0.46, roundf(sb * s))
		if shadow and rect.size.x > 16.0 and rect.size.y > 16.0:
			var sh_rect := Rect2(rect.position + Vector2(3.0, 5.0), Vector2(maxf(2.0, rect.size.x - 6.0), maxf(2.0, rect.size.y - 6.0)))
			RenderingServer.canvas_item_add_rect(rid, sh_rect, Color(0.02, 0.02, 0.015, 0.40 * tint.a))
		var tex_rid: RID = tex.get_rid()
		var sx := [0.0, sl, src.size.x - sr, src.size.x]
		var sy := [0.0, st, src.size.y - sb, src.size.y]
		var dx := [0.0, dl, rect.size.x - dr, rect.size.x]
		var dy := [0.0, dt, rect.size.y - db, rect.size.y]
		for iy in 3:
			var dh: float = float(dy[iy + 1]) - float(dy[iy])
			if dh <= 0.05:
				continue
			for ix in 3:
				var dw: float = float(dx[ix + 1]) - float(dx[ix])
				if dw <= 0.05:
					continue
				var dst_cell := Rect2(rect.position + Vector2(float(dx[ix]), float(dy[iy])), Vector2(dw, dh))
				var src_cell := Rect2(src.position + Vector2(float(sx[ix]), float(sy[iy])), Vector2(float(sx[ix + 1]) - float(sx[ix]), float(sy[iy + 1]) - float(sy[iy])))
				RenderingServer.canvas_item_add_texture_rect_region(rid, dst_cell, tex_rid, src_cell, tint, false)

	static func draw_plate(rid: RID, id: String, rect: Rect2, tint := Color.WHITE, shadow := true) -> void:
		if id in ["obsidian", "card_obsidian", "card_ivory"]:
			var alpha: float = clampf(tint.a * 0.94, 0.0, 0.97)
			var rim_a: float = 0.48 if tint.r > 1.03 else 0.16
			PlateSkin.draw_obsidian(rid, rect, Color(0.071, 0.075, 0.071, alpha), Color(0.88, 0.85, 0.78, rim_a * tint.a), false, shadow)
		elif id == "card_cinnabar":
			var alpha_c: float = clampf(tint.a * 0.95, 0.0, 0.98)
			var rim_c := Color("c84632", (0.68 if tint.r > 1.03 else 0.46) * tint.a)
			PlateSkin.draw_obsidian(rid, rect, Color("19100f", alpha_c), rim_c, true, shadow)
		elif id == "keycap_scrap":
			PlateSkin.draw_nine(rid, BONE_INK, BONE_REGIONS["keycap_scrap"], Vector4(34, 34, 28, 28), rect, tint, shadow, 0.28)
		else:
			var key: String = "strip_crimson" if id in ["alert", "crimson", "strip_crimson"] else "strip_dark"
			PlateSkin.draw_nine(rid, TORN_STRIPS, STRIP_REGIONS[key], Vector4(52, 52, 34, 34), rect, tint, shadow, 0.25)

class FolioCard extends StyleBox:
	var bg_color := Color("121312", 0.94)
	var border_color := Color(0.88, 0.85, 0.78, 0.16)
	var accent_color := Color("e8c688")
	var active := false
	var ornate := false
	var draw_fill := true
	var with_flourish := false

	func _init(bg: Color, edge: Color, accent: Color, is_active := false, is_ornate := false, margin := 18) -> void:
		bg_color = bg
		border_color = edge
		accent_color = accent
		active = is_active
		ornate = is_ornate
		with_flourish = is_ornate
		content_margin_left = margin
		content_margin_right = margin
		content_margin_top = margin
		content_margin_bottom = margin

	func _draw(rid: RID, rect: Rect2) -> void:
		if not draw_fill:
			return
		var is_crimson: bool = (ornate and accent_color.r > 0.62 and accent_color.g < 0.48) or (border_color.r > 0.62 and border_color.g < 0.42)
		var alpha: float = clampf(bg_color.a, 0.55, 0.97)
		var fill := Color("121312", alpha)
		if is_crimson:
			fill = Color("19100f", maxf(alpha, 0.92))
		elif bg_color.get_luminance() <= 0.16:
			fill = Color(bg_color.r, bg_color.g, bg_color.b, alpha)

		var rim := Color(0.88, 0.85, 0.78, 0.16)
		if active:
			rim = Color("df5640", 0.82) if is_crimson else Color(0.94, 0.91, 0.85, 0.58)
		elif is_crimson:
			rim = Color("c84632", 0.48)
		elif ornate:
			rim = Color(0.90, 0.84, 0.72, 0.28)
		elif border_color.a < 0.12:
			rim = Color(0.88, 0.85, 0.78, 0.08)

		PlateSkin.draw_obsidian(rid, rect, fill, rim, with_flourish and ornate, rect.size.x > 80.0 and rect.size.y > 80.0)

class CleanTabSkin extends StyleBox:
	var active := false
	var hovered := false

	func _init(is_active := false, is_hovered := false) -> void:
		active = is_active
		hovered = is_hovered
		content_margin_left = 14
		content_margin_right = 14
		content_margin_top = 6
		content_margin_bottom = 8

	func _draw(rid: RID, rect: Rect2) -> void:
		if rect.size.x <= 8.0 or rect.size.y <= 8.0:
			return
		var wash_src: Rect2 = STRIP_REGIONS["brush_wash"]
		if active:
			RenderingServer.canvas_item_add_texture_rect_region(rid, rect.grow(-2.0), TORN_STRIPS.get_rid(), wash_src, Color(0.42, 0.16, 0.13, 0.36), false)
			var fl_src: Rect2 = BONE_REGIONS["flourish"]
			var fw: float = clampf(rect.size.x - 10.0, 56.0, 152.0)
			var fh: float = fw * (fl_src.size.y / fl_src.size.x)
			var fdst := Rect2(Vector2(rect.get_center().x - fw * 0.5, rect.end.y - fh - 1.0), Vector2(fw, fh))
			RenderingServer.canvas_item_add_texture_rect_region(rid, fdst, BONE_INK.get_rid(), fl_src, Color(1.0, 0.96, 0.88, 0.90), false)
		elif hovered:
			RenderingServer.canvas_item_add_texture_rect_region(rid, rect.grow(-2.0), TORN_STRIPS.get_rid(), wash_src, Color(0.25, 0.23, 0.20, 0.32), false)

class IndieButtonFlair extends Control:
	var btn: Button
	var is_plate := false
	var base_left := 14.0
	var base_right := 14.0
	var hover_t := 0.0
	var press_t := 0.0

	func _init(target: Button, plate_mode: bool) -> void:
		name = "IndieFlair"
		btn = target
		is_plate = plate_mode
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		show_behind_parent = true
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		set_meta(&"ui_motion_skip", true)
		target.set_meta(&"ui_interaction", self)
		target.add_child(self)
		var nbox: StyleBox = target.get_theme_stylebox("normal")
		if nbox != null:
			base_left = nbox.content_margin_left
			base_right = nbox.content_margin_right
		target.mouse_entered.connect(_wake)
		target.mouse_exited.connect(_wake)
		target.focus_entered.connect(_wake)
		target.focus_exited.connect(_wake)
		target.button_down.connect(_wake)
		target.button_up.connect(_wake)
		target.resized.connect(func():
			btn.pivot_offset = btn.size * 0.5
			queue_redraw()
		)
		btn.pivot_offset = btn.size * 0.5
		set_process(false)

	func _wake() -> void:
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_instance_valid(btn):
			set_process(false)
			return
		var dt: float = minf(delta, 0.05)
		var want_h: float = 1.0 if (not btn.disabled and (btn.is_hovered() or btn.has_focus())) else 0.0
		var want_p: float = 1.0 if (not btn.disabled and btn.button_pressed) else 0.0
		hover_t = move_toward(hover_t, want_h, dt * 8.0)
		press_t = move_toward(press_t, want_p, dt * 13.0)
		btn.pivot_offset = btn.size * 0.5
		if is_plate:
			var sc: float = 1.0 + 0.020 * hover_t - 0.015 * press_t
			btn.scale = Vector2.ONE * sc
		else:
			var shift: float = roundf(7.0 * hover_t)
			for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				var sb: StyleBox = btn.get_theme_stylebox(st)
				if sb != null:
					sb.content_margin_left = base_left + shift
					sb.content_margin_right = base_right
		queue_redraw()
		if is_equal_approx(hover_t, want_h) and is_equal_approx(press_t, want_p):
			set_process(false)

	func _draw() -> void:
		if not is_instance_valid(btn) or btn.disabled or is_plate or hover_t <= 0.01:
			return
		var cy: float = size.y * 0.5
		var wash_rect := Rect2(Vector2(4.0, cy - size.y * 0.38), Vector2(maxf(12.0, size.x - 8.0), size.y * 0.76))
		draw_texture_rect_region(TORN_STRIPS, wash_rect, STRIP_REGIONS["brush_wash"], Color(0.26, 0.24, 0.21, 0.44 * hover_t))
		if size.x >= 180.0:
			var pin_x: float = lerpf(16.0, 27.0, hover_t)
			Folio.stamp(self, "needle", Vector2(pin_x, cy), Vector2(34.0, 7.5), 0.0, Color(PAPER, 0.86 * hover_t))

static func attach_motion(b: Button, plate_mode: bool, _accent := GOLD) -> void:
	if b.has_node("IndieFlair"):
		return
	IndieButtonFlair.new(b, plate_mode)

static func draw_flourish(c: CanvasItem, center: Vector2, width := 280.0, tint := Color(1.0, 0.98, 0.94, 0.88)) -> void:
	var src: Rect2 = BONE_REGIONS["flourish"]
	var h: float = width * (src.size.y / src.size.x)
	c.draw_texture_rect_region(BONE_INK, Rect2(center - Vector2(width, h) * 0.5, Vector2(width, h)), src, tint)

static func draw_brush_wash(c: CanvasItem, center: Vector2, extent: Vector2, alpha := 0.54, tint := Color(0.08, 0.08, 0.07, 1.0)) -> void:
	c.draw_texture_rect_region(TORN_STRIPS, Rect2(center - extent * 0.5, extent), STRIP_REGIONS["brush_wash"], Color(tint.r, tint.g, tint.b, alpha))

static func draw_obsidian_card(c: CanvasItem, rect: Rect2, active := false, ornate := false, crimson := false, crown_flourish := false) -> void:
	var bg := Color("19100f", 0.95) if crimson else (Color("161715", 0.96) if active else Color("121312", 0.94))
	var rim := Color(0.88, 0.85, 0.78, 0.16)
	if active:
		rim = Color("df5640", 0.82) if crimson else Color(0.94, 0.91, 0.85, 0.58)
	elif crimson:
		rim = Color("c84632", 0.46)
	elif ornate:
		rim = Color(0.90, 0.84, 0.72, 0.28)
	PlateSkin.draw_obsidian(c.get_canvas_item(), rect, bg, rim, crown_flourish, true)

static func obsidian_card_skin(active := false, ornate := false, crimson := false, inset := 20, crown_flourish := false) -> FolioCard:
	var bg := Color("19100f", 0.95) if crimson else Color("121312", 0.94)
	var accent := CINNABAR if crimson else GOLD
	var edge := Color("c84632", 0.46) if crimson else Color(0.88, 0.85, 0.78, 0.16)
	var card := FolioCard.new(bg, edge, accent, active, ornate or crimson, inset)
	card.with_flourish = crown_flourish
	return card

# 兼容旧辅助调用：全部映射至清爽暗黑黑曜底板，彻底禁用浅米色棉纸
static func draw_ivory_card(c: CanvasItem, rect: Rect2, _tint := Color.WHITE) -> void:
	draw_obsidian_card(c, rect, false, false, false, false)

static func draw_cinnabar_card(c: CanvasItem, rect: Rect2, _tint := Color.WHITE) -> void:
	draw_obsidian_card(c, rect, false, true, true, true)

static func draw_strip(c: CanvasItem, kind: String, rect: Rect2, tint := Color.WHITE) -> void:
	PlateSkin.draw_plate(c.get_canvas_item(), _resolve_strip(kind), rect, tint, true)

static func ivory_card_skin(inset := 20) -> FolioCard:
	return obsidian_card_skin(false, false, false, inset, false)

static func cinnabar_card_skin(inset := 20) -> FolioCard:
	return obsidian_card_skin(false, true, true, inset, true)

static func paint(c: CanvasItem, key: String, rect: Rect2) -> void:
	PlateSkin.draw_plate(c.get_canvas_item(), _resolve_strip(key), rect, Color.WHITE, true)

static func keycap(c: CanvasItem, rect: Rect2) -> void:
	PlateSkin.draw_plate(c.get_canvas_item(), "keycap_scrap", rect, Color.WHITE, true)

static func skin(id := "rail", inset := 20) -> PlateSkin:
	var mapped: String = id if id in ["obsidian", "card_obsidian", "card_ivory", "card_cinnabar", "keycap_scrap", "strip_dark", "strip_crimson"] else _resolve_strip(id)
	return PlateSkin.new(mapped, inset)

static func tab_skin(active := false, hovered := false) -> CleanTabSkin:
	return CleanTabSkin.new(active, hovered)

static func folio_card(bg: Color, edge: Color, accent: Color, active := false, ornate := false, margin := 18) -> FolioCard:
	return FolioCard.new(bg, edge, accent, active, ornate, margin)

static func folio_focus(accent := Color("e8c688"), margin := 18) -> StyleBoxEmpty:
	var _unused := accent
	var box := StyleBoxEmpty.new()
	box.content_margin_left = margin
	box.content_margin_right = margin
	box.content_margin_top = margin
	box.content_margin_bottom = margin
	return box

static func concave_points(rect: Rect2, _cut := 9.0, _steps := 4) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])

static func draw_scalloped(c: CanvasItem, rect: Rect2, _bg: Color, _edge: Color, accent: Color, _cut := 9.0, active := false, ornate := false) -> void:
	var is_crimson: bool = ornate and accent.r > 0.62 and accent.g < 0.48
	draw_obsidian_card(c, rect, active, ornate, is_crimson, ornate)

static func chop_seal(_c: CanvasItem, _rect: Rect2, _chars: String, _face: Font, _vermilion := CINNABAR) -> void:
	pass

static func ink_rule(c: CanvasItem, center: Vector2, span: float, _col := GOLD, _ornate := true) -> void:
	draw_flourish(c, center, clampf(span * 0.42, 120.0, 380.0))

static func button(parent: Control, caption: String, rect: Rect2, callback: Callable, primary := false, px := 22) -> Button:
	var node := Guide.button(parent, caption, rect, callback, primary, px)
	node.add_theme_color_override("font_color", PAPER)
	node.add_theme_color_override("font_hover_color", Color("fffaf0"))
	node.add_theme_color_override("font_pressed_color", GOLD)
	node.add_theme_color_override("font_disabled_color", Color("78746c"))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var id: String = "strip_dark" if state == "disabled" else ("strip_crimson" if (primary or state == "hover") else "strip_dark")
		var plate := skin(id, 22)
		if state == "hover":
			plate.modulate_color = Color(1.14, 1.10, 1.06)
		elif state in ["pressed", "hover_pressed", "disabled"]:
			plate.modulate_color = Color(0.74, 0.72, 0.70)
		node.add_theme_stylebox_override(state, plate)
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	attach_motion(node, true)
	return node
