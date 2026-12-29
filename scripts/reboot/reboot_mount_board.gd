@abstract
extends Control
## 战役和试验场共用同一套肢体预览、拖拽、缩放、实体命中检测与清爽暗黑骨墨原语（零浅色纸卡、零几何多边形线框）。
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Icons = preload("res://scripts/reboot/reboot_skill_icons.gd")
const BodyArt = preload("res://scripts/reboot/reboot_shell.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Flagella = preload("res://scripts/flagella.gd")
const Print = preload("res://scripts/reboot/reboot_press.gd")
const Guide = preload("res://scripts/field_guide.gd")
const UI = preload("res://scripts/game_ui.gd")

const TEX_BONE_INK = preload("res://assets/reboot/ui/hud_bone_ink.png")
const TEX_TORN_STRIPS = preload("res://assets/reboot/ui/torn_strips.png")

const RECT_FLOURISH := Rect2(349, 360, 646, 66)
const RECT_KEYCAP := Rect2(983, 524, 285, 156)
const RECT_STRIP_DARK := Rect2(79, 114, 865, 160)
const RECT_STRIP_CRIMSON := Rect2(80, 346, 864, 162)
const RECT_BRUSH_WASH := Rect2(82, 797, 866, 141)

const PAPER = Guide.PAPER
const MUTED = Guide.MUTED
const GOLD := Color("e4bc73")
const GREEN := Color("95d6b1")

const OBSIDIAN_DEEP := Color("0d0e0d")
const OBSIDIAN_PANEL := Color("121312")
const OBSIDIAN_CELL := Color("141514")
const OBSIDIAN_INSET := Color("0a0b0a")
const CHARRED_CRIMSON := Color("1b100f")
const CRIMSON_RIM := Color("c84632")
const IVORY_TEXT := Color("f0ebe0")
const STONE_MUTED := Color("aba79d")
const BONE_HAIRLINE := Color(0.88, 0.85, 0.78, 0.16)
const BONE_ACTIVE := Color(0.94, 0.91, 0.85, 0.66)

const STEP := 58.0

class BoneInkStyleBox extends StyleBox:
	var variant := "strip_dark"
	var modulate_col := Color.WHITE
	var fill_col := OBSIDIAN_CELL
	var rim_col := BONE_HAIRLINE
	var shadow_a := 0.30
	var active_bar := false

	func _init(kind := "strip_dark", tint := Color.WHITE, sh_alpha := 0.30, mx := 18, my := 7) -> void:
		variant = kind
		modulate_col = tint
		shadow_a = sh_alpha
		content_margin_left = mx
		content_margin_right = mx
		content_margin_top = my
		content_margin_bottom = my

	static func _stroke_hairline(rid: RID, r: Rect2, col: Color, w := 1.0) -> void:
		if col.a <= 0.001 or r.size.x <= 2.0 or r.size.y <= 2.0:
			return
		RenderingServer.canvas_item_add_rect(rid, Rect2(r.position, Vector2(r.size.x, w)), col)
		RenderingServer.canvas_item_add_rect(rid, Rect2(Vector2(r.position.x, r.end.y - w), Vector2(r.size.x, w)), col)
		RenderingServer.canvas_item_add_rect(rid, Rect2(r.position + Vector2(0.0, w), Vector2(w, maxf(0.0, r.size.y - w * 2.0))), col)
		RenderingServer.canvas_item_add_rect(rid, Rect2(Vector2(r.end.x - w, r.position.y + w), Vector2(w, maxf(0.0, r.size.y - w * 2.0))), col)

	func _draw(rid: RID, rect: Rect2) -> void:
		if rect.size.x <= 2.0 or rect.size.y <= 2.0 or variant == "empty":
			return
		if variant == "brush":
			RenderingServer.canvas_item_add_texture_rect_region(rid, rect.grow_individual(4.0, 1.0, 4.0, 1.0),
				TEX_TORN_STRIPS.get_rid(), RECT_BRUSH_WASH, modulate_col, false)
			return
		if variant == "focus_rim":
			BoneInkStyleBox._stroke_hairline(rid, rect.grow(-1.0), BONE_ACTIVE, 1.0)
			return
		if variant == "obsidian":
			if shadow_a > 0.001:
				RenderingServer.canvas_item_add_rect(rid, Rect2(rect.position + Vector2(1.5, 2.5), rect.size), Color(0, 0, 0, shadow_a))
			RenderingServer.canvas_item_add_rect(rid, rect, fill_col)
			BoneInkStyleBox._stroke_hairline(rid, rect, rim_col, 1.0)
			if active_bar:
				RenderingServer.canvas_item_add_rect(rid, Rect2(rect.position.x, rect.position.y + 3.0, 2.0, maxf(2.0, rect.size.y - 6.0)), rim_col)
			return
		if variant == "tab_active":
			RenderingServer.canvas_item_add_texture_rect_region(rid, rect,
				TEX_TORN_STRIPS.get_rid(), RECT_BRUSH_WASH, Color(1, 1, 1, 0.55), false)
			var fw := minf(rect.size.x * 0.82, 136.0)
			var fh := maxf(7.0, fw * (RECT_FLOURISH.size.y / RECT_FLOURISH.size.x))
			var f_rect := Rect2(Vector2(rect.get_center().x - fw * 0.5, rect.end.y - fh * 0.65), Vector2(fw, fh))
			RenderingServer.canvas_item_add_texture_rect_region(rid, f_rect, TEX_BONE_INK.get_rid(), RECT_FLOURISH, modulate_col, false)
			return
		var src := RECT_STRIP_CRIMSON if variant == "strip_crimson" else RECT_STRIP_DARK
		var max_s := clampf(rect.size.y / 170.0, 0.13, 0.36)
		BoneInkStyleBox.draw_nine_slice_rid(rid, TEX_TORN_STRIPS, src, 52.0, 52.0, 34.0, 34.0, rect, max_s, modulate_col, shadow_a)

	static func draw_nine_slice_rid(rid: RID, tex: Texture2D, src: Rect2, ml: float, mr: float, mt: float, mb: float,
			rect: Rect2, max_scale := 0.34, tint := Color.WHITE, sh_alpha := 0.32) -> void:
		if rect.size.x <= 2.0 or rect.size.y <= 2.0 or tint.a <= 0.001:
			return
		var s_x := rect.size.x / maxf(1.0, ml + mr + 24.0)
		var s_y := rect.size.y / maxf(1.0, mt + mb + 24.0)
		var s := clampf(minf(max_scale, minf(s_x, s_y)), 0.08, max_scale)
		var dl := minf(rect.size.x * 0.44, roundf(ml * s))
		var dr := minf(rect.size.x * 0.44, roundf(mr * s))
		var dt := minf(rect.size.y * 0.44, roundf(mt * s))
		var db := minf(rect.size.y * 0.44, roundf(mb * s))
		if sh_alpha > 0.001:
			var pad_x := minf(rect.size.x * 0.20, 14.0 * s + 2.0)
			var pad_y := minf(rect.size.y * 0.20, 14.0 * s + 2.0)
			var sh_rect := Rect2(rect.position + Vector2(pad_x + 1.5, pad_y + 3.0),
				Vector2(maxf(2.0, rect.size.x - pad_x * 2.0), maxf(2.0, rect.size.y - pad_y * 2.0)))
			RenderingServer.canvas_item_add_rect(rid, sh_rect, Color(0.01, 0.01, 0.01, sh_alpha * tint.a))
		var tex_rid := tex.get_rid()
		var sx := [0.0, ml, src.size.x - mr, src.size.x]
		var sy := [0.0, mt, src.size.y - mb, src.size.y]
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
				var src_cell := Rect2(src.position + Vector2(float(sx[ix]), float(sy[iy])),
					Vector2(float(sx[ix + 1]) - float(sx[ix]), float(sy[iy + 1]) - float(sy[iy])))
				RenderingServer.canvas_item_add_texture_rect_region(rid, dst_cell, tex_rid, src_cell, tint, false)

static func draw_obsidian_panel(c: CanvasItem, rect: Rect2, fill := Color(OBSIDIAN_PANEL, 0.94),
		rim := BONE_HAIRLINE, shadow_alpha := 0.34) -> void:
	if rect.size.x <= 2.0 or rect.size.y <= 2.0:
		return
	if shadow_alpha > 0.001:
		c.draw_rect(Rect2(rect.position + Vector2(2.0, 4.0), rect.size), Color(0.0, 0.0, 0.0, shadow_alpha * fill.a))
	c.draw_rect(rect, fill)
	if rim.a > 0.001:
		c.draw_rect(rect, rim, false, 1.0)

static func draw_flourish(c: CanvasItem, center_pt: Vector2, width: float, tint := Color(1, 1, 1, 0.58)) -> void:
	if width <= 4.0 or tint.a <= 0.001:
		return
	var h := maxf(8.0, width * (RECT_FLOURISH.size.y / RECT_FLOURISH.size.x))
	var dst := Rect2(center_pt - Vector2(width * 0.5, h * 0.5), Vector2(width, h))
	c.draw_texture_rect_region(TEX_BONE_INK, dst, RECT_FLOURISH, tint)

static func draw_brush_wash(c: CanvasItem, rect: Rect2, tint := Color(1, 1, 1, 0.72)) -> void:
	if rect.size.x <= 2.0 or rect.size.y <= 2.0 or tint.a <= 0.001:
		return
	c.draw_texture_rect_region(TEX_TORN_STRIPS, rect, RECT_BRUSH_WASH, tint)

static func draw_keycap_scrap(c: CanvasItem, rect: Rect2, tint := Color.WHITE) -> void:
	if rect.size.x <= 2.0 or rect.size.y <= 2.0:
		return
	c.draw_texture_rect_region(TEX_BONE_INK, Rect2(rect.position + Vector2(1.5, 2.5), rect.size), RECT_KEYCAP, Color(0, 0, 0, 0.44 * tint.a))
	c.draw_texture_rect_region(TEX_BONE_INK, rect, RECT_KEYCAP, tint)

static func _make_obsidian_box(fill: Color, rim: Color, mx: int, my: int, sh := 0.24, left_bar := false) -> BoneInkStyleBox:
	var box := BoneInkStyleBox.new("obsidian", Color.WHITE, sh, mx, my)
	box.fill_col = fill
	box.rim_col = rim
	box.active_bar = left_bar
	return box

static func style_bone_button(b: Button, variant := "strip_dark", active := false, mx := 20, my := 8, accent := IVORY_TEXT) -> void:
	# 自适应边距：宽按钮保持 >=20/8 充裕呼吸感，紧凑小按钮自动收窄防止文字被裁切
	var is_compact_row: bool = variant in ["brush_row", "brush_row_crimson"] and b.size.y < 38.0
	var pad_x: int = 5 if is_compact_row else (mini(mx, maxi(5, int(b.size.x * 0.13))) if b.size.x > 0.0 else mx)
	var pad_y: int = 2 if is_compact_row else (mini(my, maxi(2, int(b.size.y * 0.15))) if b.size.y > 0.0 else my)
	var normal_box: BoneInkStyleBox
	var hover_box: BoneInkStyleBox
	var down_box: BoneInkStyleBox
	var dis_box := _make_obsidian_box(Color("111211", 0.52), Color(1, 1, 1, 0.06), pad_x, pad_y, 0.0)
	var focus_box := BoneInkStyleBox.new("focus_rim", Color.WHITE, 0.0, pad_x, pad_y)

	if variant == "strip_crimson":
		normal_box = BoneInkStyleBox.new("strip_crimson", Color(1.04, 1.0, 0.98) if active else Color(0.94, 0.90, 0.88), 0.36, pad_x, pad_y)
		hover_box = BoneInkStyleBox.new("strip_crimson", Color(1.18, 1.12, 1.06), 0.42, pad_x, pad_y)
		down_box = BoneInkStyleBox.new("strip_crimson", Color(0.82, 0.78, 0.76), 0.22, pad_x, pad_y)
		dis_box = BoneInkStyleBox.new("strip_dark", Color(0.55, 0.54, 0.52, 0.48), 0.0, pad_x, pad_y)
		b.add_theme_color_override("font_color", Color("f6f1e6"))
	elif variant == "strip_dark":
		if active:
			normal_box = BoneInkStyleBox.new("strip_crimson", Color(0.96, 0.92, 0.90), 0.34, pad_x, pad_y)
			hover_box = BoneInkStyleBox.new("strip_crimson", Color(1.14, 1.08, 1.04), 0.40, pad_x, pad_y)
			down_box = BoneInkStyleBox.new("strip_crimson", Color(0.82, 0.78, 0.76), 0.22, pad_x, pad_y)
			b.add_theme_color_override("font_color", Color("f6f1e6"))
		else:
			normal_box = BoneInkStyleBox.new("strip_dark", Color(0.96, 0.95, 0.93), 0.32, pad_x, pad_y)
			hover_box = BoneInkStyleBox.new("strip_dark", Color(1.22, 1.19, 1.14), 0.38, pad_x, pad_y)
			down_box = BoneInkStyleBox.new("strip_dark", Color(0.80, 0.78, 0.76), 0.20, pad_x, pad_y)
			dis_box = BoneInkStyleBox.new("strip_dark", Color(0.55, 0.54, 0.52, 0.48), 0.0, pad_x, pad_y)
			b.add_theme_color_override("font_color", IVORY_TEXT)
	elif variant == "bare_tab":
		if active:
			normal_box = BoneInkStyleBox.new("tab_active", Color(0.95, 0.91, 0.84, 0.90), 0.0, pad_x, pad_y)
			hover_box = BoneInkStyleBox.new("tab_active", Color.WHITE, 0.0, pad_x, pad_y)
			down_box = BoneInkStyleBox.new("tab_active", GOLD, 0.0, pad_x, pad_y)
			b.add_theme_color_override("font_color", IVORY_TEXT)
		else:
			normal_box = BoneInkStyleBox.new("empty", Color.TRANSPARENT, 0.0, pad_x, pad_y)
			hover_box = BoneInkStyleBox.new("brush", Color(1, 1, 1, 0.65), 0.0, pad_x, pad_y)
			down_box = BoneInkStyleBox.new("brush", Color(1, 1, 1, 0.85), 0.0, pad_x, pad_y)
			b.add_theme_color_override("font_color", STONE_MUTED)
	elif variant == "brush_row" or variant == "brush_row_crimson":
		var is_crimson := variant == "brush_row_crimson"
		if active:
			var act_fill := Color("1f1210", 0.95) if is_crimson else Color("1a1c19", 0.95)
			var act_rim := Color(CRIMSON_RIM, 0.75) if is_crimson else Color(accent.lerp(IVORY_TEXT, 0.45), 0.58)
			normal_box = _make_obsidian_box(act_fill, act_rim, pad_x, pad_y, 0.22, true)
			hover_box = _make_obsidian_box(act_fill.lightened(0.06), act_rim.lightened(0.15), pad_x, pad_y, 0.26, true)
			down_box = _make_obsidian_box(act_fill.darkened(0.08), act_rim, pad_x, pad_y, 0.14, true)
			b.add_theme_color_override("font_color", GOLD if is_crimson else IVORY_TEXT)
		else:
			normal_box = BoneInkStyleBox.new("empty", Color.TRANSPARENT, 0.0, pad_x, pad_y)
			hover_box = BoneInkStyleBox.new("brush", Color(1, 1, 1, 0.72), 0.0, pad_x, pad_y)
			down_box = BoneInkStyleBox.new("brush", Color(1, 1, 1, 0.90), 0.0, pad_x, pad_y)
			dis_box = BoneInkStyleBox.new("empty", Color.TRANSPARENT, 0.0, pad_x, pad_y)
			b.add_theme_color_override("font_color", Color("e4c585") if is_crimson else IVORY_TEXT)
	else:
		# "obsidian_pill": 清爽哑光黑曜石微边按钮（紧凑等级、靶阵、体节槽位）
		var is_crim := variant == "obsidian_crimson"
		var fill := (Color("211210", 0.96) if is_crim else Color("1b1d1a", 0.96)) if active else Color(OBSIDIAN_CELL, 0.90)
		var rim := (Color(CRIMSON_RIM, 0.80) if is_crim else Color(accent.lerp(IVORY_TEXT, 0.5), 0.64)) if active else BONE_HAIRLINE
		normal_box = _make_obsidian_box(fill, rim, pad_x, pad_y, 0.22, false)
		hover_box = _make_obsidian_box(fill.lightened(0.08), BONE_ACTIVE if not is_crim else Color(CRIMSON_RIM, 0.92), pad_x, pad_y, 0.28, false)
		down_box = _make_obsidian_box(fill.darkened(0.08), BONE_ACTIVE, pad_x, pad_y, 0.14, false)
		b.add_theme_color_override("font_color", (GOLD if is_crim else accent.lerp(IVORY_TEXT, 0.35)) if active else IVORY_TEXT)

	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(STONE_MUTED, 0.42))
	b.add_theme_stylebox_override("normal", normal_box)
	b.add_theme_stylebox_override("hover", hover_box)
	b.add_theme_stylebox_override("pressed", down_box)
	b.add_theme_stylebox_override("hover_pressed", down_box)
	b.add_theme_stylebox_override("disabled", dis_box)
	b.add_theme_stylebox_override("focus", focus_box)

var ui
var cent
var field: Control
var overlay: Control
var capacity: Label
var use_button: Button
var details: Label
var title: Label
var hint: Label
var selected := {}
var pressed := {}
var target := {}
var pointer := Vector2.ZERO
var start := Vector2.ZERO
var dragging := false
var panning := false
var pan := Vector2.ZERO
var zoom := 1.0
var display_clock := 0.0

@abstract func _select(kind: String, index: int)
@abstract func _place(src: Dictionary, dest: Dictionary)
@abstract func _drag_hint() -> String
@abstract func _click_item(src: Dictionary)

func _layer(rect: Rect2, paint: Callable) -> Control:
	var c := Control.new()
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	c.position = rect.position
	c.size = rect.size
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(paint)
	add_child(c)
	return c

func _fit_zoom() -> float:
	return minf(2.2, (field.size.x - 78.0) / ((cent.segments.size() + 2.8) * STEP))

func _fit():
	zoom = _fit_zoom()
	pan = Vector2.ZERO
	_redraw()

func _redraw():
	field.queue_redraw()
	overlay.queue_redraw()

func _center() -> Vector2:
	return field.size * 0.5

func _slot(i: float) -> Vector2:
	return _center() + pan + Vector2((i - (cent.segments.size() - 1) * 0.5 + 0.95) * STEP * zoom, 0)

func gap_at(i: int) -> Vector2:
	return _slot(i - 0.5 if i < cent.segments.size() else i - 0.10)

func _item(data: Dictionary) -> Dictionary:
	if data.is_empty():
		return {}
	var items: Array = cent.segments if data.kind == "body" else cent.reserve
	return items[data.index] if data.kind != "gap" and data.index >= 0 and data.index < items.size() else {}

func _can(src: Dictionary, dest: Dictionary) -> bool:
	return not src.is_empty() and not dest.is_empty() and cent.can_place(src.kind, src.index, dest.kind, dest.index)

func _hit(at: Vector2, source: Dictionary = {}) -> Dictionary:
	if field.get_rect().has_point(at):
		var p := at - field.position
		if absf(p.y - _slot(0).y) > clampf(41.0 * zoom, 42.0, 100.0):
			return {}
		var n: int = cent.segments.size()
		var step := STEP * zoom
		var x := (p.x - _slot(0).x) / step
		if x < -0.83 or x > n + 0.28:
			return {}
		var i := roundi(x)
		if i >= 0 and i < n and absf(x - i) < 0.32:
			var body := {"kind": "body", "index": i}
			if source.is_empty() or source.kind == "bag" or _can(source, body):
				return body
			if absf(x - i) <= 0.18:
				return {"kind": "gap", "index": i + int(source.index < i)}
		return {"kind": "gap", "index": clampi(ceili(x), 0, n)}
	return {}

func _gui_input(event: InputEvent):
	if not event is InputEventMouse:
		return
	pointer = event.position
	if event is InputEventMouseMotion:
		if panning:
			pan += event.relative
			_redraw()
		elif not pressed.is_empty():
			if not dragging and pointer.distance_to(start) >= 6.0:
				dragging = true
				_select(pressed.kind, pressed.index)
			if dragging:
				target = _hit(pointer, pressed)
				hint.text = _drag_hint()
				_redraw()
		else:
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if not _hit(pointer).is_empty() else CURSOR_ARROW
		return
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_reset_gesture()
		_select("", -1)
	elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed and field.get_rect().has_point(pointer):
		var old := zoom
		zoom = clampf(zoom * (1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), 0.75, 3.2)
		var pivot := pointer - field.position - _center()
		pan = pivot - (pivot - pan) * (zoom / old)
		_redraw()
	elif event.button_index == MOUSE_BUTTON_MIDDLE:
		panning = event.pressed and field.get_rect().has_point(pointer)
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			start = pointer
			pressed = _hit(pointer)
			if _item(pressed).is_empty():
				pressed = {}
				var dest := _hit(pointer, selected)
				if dest.get("kind") == "gap" and _can(selected, dest):
					_place(selected, dest)
				else:
					panning = field.get_rect().has_point(pointer)
		else:
			var src := pressed
			var moved := dragging
			var drop := _hit(pointer, src) if moved else {}
			_reset_gesture()
			if src.is_empty():
				return
			if moved:
				_place(src, drop)
			else:
				_click_item(src)
	accept_event()

func _reset_gesture():
	pressed = {}
	target = {}
	dragging = false
	panning = false
	_redraw()

func _text(c: Control, at: Vector2, value: String, px: int, col: Color, width: float):
	c.draw_string(UI.font(), at - Vector2(width * 0.5, 0), value, HORIZONTAL_ALIGNMENT_CENTER, width, px, col)

func _process(delta: float):
	var last := int(display_clock * 24.0)
	display_clock += delta
	if is_visible_in_tree() and int(display_clock * 24.0) != last and is_instance_valid(field):
		field.queue_redraw()
		overlay.queue_redraw()

func _icon(c: Control, at: Vector2, extent: float, seg: Dictionary):
	var clk: float = display_clock + at.x * 0.042
	Icons.draw_mount(c, at, extent, seg, clk)

@abstract func _draw_caption(body: Dictionary, pos: Vector2, i: int, seg: Dictionary, spacing: float)
@abstract func _draw_mount_point(pos: Vector2, hot: bool)

func _draw_tray(c: Control, n: int, _spacing: float) -> void:
	# 无框暗穴标本展台：仅在标本背后投射柔和暖光，零矩形大外框、零铆钉、零浅色纸底
	var spotlight_mid := _center() + pan
	for r_step: float in [300.0, 200.0, 118.0]:
		c.draw_circle(spotlight_mid, r_step, Color("e6be7e", 0.015))
	if n > 0:
		for k in range(-1, n):
			c.draw_circle(_slot(float(k)), 52.0 * zoom, Color("f0e0c4", 0.019))

func _draw_zone_apron(c: Control, n: int, spacing: float) -> void:
	# 武器等级标签下方的无框清爽分区字标，与蜈蚣步足零交叠且无任何几何线框
	var apron_y := c.size.y - 15.5
	var face: Font = UI.font()
	var z_start := 0
	while z_start < n:
		var z_key: String = cent.segment_zone(z_start)
		var z_end := z_start
		while z_end + 1 < n and cent.segment_zone(z_end + 1) == z_key:
			z_end += 1
		var zinfo: Dictionary = Catalog.ZONE_META[z_key]
		var zcol: Color = zinfo.color
		var pad: float = spacing * (0.48 if z_start == z_end else 0.42)
		var zx0: float = clampf(_slot(z_start).x - pad, 16.0, c.size.x - 16.0)
		var zx1: float = clampf(_slot(z_end).x + pad, 16.0, c.size.x - 16.0)
		var span := zx1 - zx0
		if span >= 32.0:
			var zcaption: String = str(zinfo.title) if span >= 106.0 else str(zinfo.short) + "段"
			var mid_x := (zx0 + zx1) * 0.5
			var text_w := ceilf(face.get_string_size(zcaption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
			var wash_w := minf(span, text_w + 30.0)
			draw_brush_wash(c, Rect2(mid_x - wash_w * 0.5, apron_y - 10.5, wash_w, 19.0), Color(0.03, 0.03, 0.03, 0.78))
			_text(c, Vector2(mid_x, apron_y + 4.0), zcaption, 12, Color(zcol.lerp(IVORY_TEXT, 0.45), 0.84), maxf(46.0, wash_w))
		z_start = z_end + 1

func _draw_resonance_link(c: Control, prev_pos: Vector2, pos: Vector2, col: Color, idx: int) -> void:
	var pulse := 0.5 + 0.5 * sin(display_clock * 4.2 + float(idx) * 0.9)
	var span := prev_pos.distance_to(pos)
	if span < 4.0:
		return
	var dir := (pos - prev_pos) / span
	var perp := dir.orthogonal()
	var mid_link := (prev_pos + pos) * 0.5
	c.draw_line(prev_pos, pos, Color(col, 0.20 + 0.12 * pulse), 9.0 * zoom, true)
	c.draw_line(prev_pos, pos, col.lightened(0.24), 2.8 * zoom, true)
	for side: float in [-1.0, 1.0]:
		var bow: float = (8.5 + 2.8 * sin(display_clock * 3.8 + float(idx) + side * 0.8)) * zoom * side
		var arc_pts := PackedVector2Array()
		for step_i in 9:
			var t := float(step_i) / 8.0
			arc_pts.append(prev_pos.lerp(pos, t) + perp * (bow * sin(t * PI)))
		c.draw_polyline(arc_pts, Color(col.lightened(0.18), 0.32 + 0.22 * pulse), 1.4 * zoom, true)
	c.draw_circle(mid_link, (5.2 + 1.3 * pulse) * zoom, Color(col, 0.22))
	c.draw_circle(mid_link, 2.2 * zoom, col.lightened(0.35))

func _draw_body():
	var c := field
	var n: int = cent.segments.size()
	var head := _slot(-1)
	var spacing := STEP * zoom
	var campaign_tray: bool = c.size.y < 380.0
	_draw_tray(c, n, spacing)
	var order := range(n)
	var preview: bool = dragging and _can(pressed, target) and target.kind == "gap"
	if preview and pressed.kind == "body":
		order.erase(pressed.index)
		order.insert(target.index - int(target.index > pressed.index), -1)
	var sh_off := Vector2(3.5, 6.5) * zoom
	if not order.is_empty() and order.back() >= 0:
		c.draw_circle(_slot(n - 1) + sh_off, 20.0 * zoom, Color(0.01, 0.01, 0.01, 0.44))
		BodyArt.tail(c, _slot(n - 1), PI, zoom, false, Color.WHITE, display_clock)
	var hovered_hit := _hit(pointer, pressed if dragging else selected) if field.get_rect().has_point(pointer) else {}
	for i in range(n - 1, -1, -1):
		var pos := _slot(i)
		var idx: int = order[i]
		if idx < 0:
			c.draw_circle(pos, 26.0 * zoom, Color(GREEN, 0.16))
			BodyArt.segment(c, pos, PI, zoom, i * 0.8, [], Color(1, 1, 1, 0.38))
			continue
		if dragging and pressed.kind == "body" and idx == pressed.index:
			continue
		var seg: Dictionary = cent.segments[idx]
		var col: Color = Catalog.weapon_color(seg)
		var prev_pos: Vector2 = _slot(i - 1)
		var link: bool = i > 0 and order[i - 1] >= 0 and cent.segments[order[i - 1]].family == seg.family
		c.draw_line(prev_pos, pos, Color("0f110e"), 16.0 * zoom)
		c.draw_line(prev_pos, pos, Color("2e312a"), 11.0 * zoom)
		if link:
			_draw_resonance_link(c, prev_pos, pos, col, i)
		var body: Dictionary = {"kind": "body", "index": idx}
		c.draw_circle(pos + sh_off, 24.5 * zoom, Color(0.01, 0.01, 0.01, 0.48))
		var is_sel: bool = selected == body
		var is_drop: bool = (dragging and target == body and _can(pressed, target))
		var is_hot: bool = hovered_hit == body
		if is_drop:
			var pulse := 0.5 + 0.5 * sin(display_clock * 6.0)
			c.draw_circle(pos, (33.0 + 2.0 * pulse) * zoom, Color(GREEN, 0.24))
		elif is_sel or is_hot:
			c.draw_circle(pos, 32.0 * zoom, Color(IVORY_TEXT if is_sel else PAPER, 0.15 if is_sel else 0.08))
		if seg.evolved != "":
			Icons.Parts.fit(c, "wings", pos, 85.0 * zoom, display_clock * 2.4, PI * 0.5)
		BodyArt.segment(c, pos, PI, zoom, i * 0.8 + display_clock * 1.6)
		Icons.draw_mount(c, pos, 36.0 * zoom, seg, display_clock + i * 0.5)
		_draw_caption(body, pos, i, seg, spacing)
	# 展示时收起触须，避免越过操作提示。
	var feelers := Flagella.resting(display_clock)
	for strand: PackedVector2Array in feelers:
		for i in range(1, strand.size()):
			strand[i] = strand[0].lerp(strand[i], minf(0.72, 0.83 / zoom))
	c.draw_circle(head + sh_off, 26.0 * zoom, Color(0.01, 0.01, 0.01, 0.46))
	BodyArt.head(c, head, PI, zoom, display_clock, feelers)
	if campaign_tray and n > 0:
		_draw_zone_apron(c, n, spacing)
	if selected.is_empty():
		return
	for i in n + 1:
		var gap := {"kind": "gap", "index": i}
		if not _can(selected, gap):
			continue
		var pos := gap_at(i)
		var hot := target == gap
		_draw_mount_point(pos, hot)

func _drag_icon(c: Control):
	var valid: bool = _can(pressed, target)
	var ring_col: Color = GREEN if valid else GOLD
	c.draw_circle(pointer + Vector2(5.0, 8.0), 33.0, Color(0.01, 0.01, 0.01, 0.56))
	c.draw_circle(pointer, 34.0, Color(ring_col, 0.18))
	Icons.Parts.fit(c, "saddle", pointer, 73, display_clock, 0.0, ring_col)
	Icons.draw_mount(c, pointer, 45.0, _item(pressed), display_clock)
