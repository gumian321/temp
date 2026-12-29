extends CanvasLayer
## 《铁颚洞穴 · 蜕壳录》极简黑曜骨墨 UI：与战斗主界面完全统一——深邃哑光煤黑底（#121312）、极细骨白微边、手绘骨枝卷草纹（flourish）与高对比纯白木刻图标，零浅色旧纸、零程序几何线框。
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Menu = preload("res://scripts/reboot/reboot_menu.gd")
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Icons = preload("res://scripts/reboot/reboot_skill_icons.gd")
const PillarArt = preload("res://scripts/four_pillars/pillar_art.gd")
const Enemies = preload("res://scripts/reboot/reboot_enemies.gd")
const Story = preload("res://scripts/reboot/reboot_story.gd")
const Terrain = preload("res://scripts/reboot/reboot_terrain.gd")
const UI = preload("res://scripts/game_ui.gd")
const Guide = preload("res://scripts/field_guide.gd")

const BONE_INK = preload("res://assets/reboot/ui/hud_bone_ink.png")
const TORN_STRIPS = preload("res://assets/reboot/ui/torn_strips.png")

const SRC_FLOURISH := Rect2(349, 360, 646, 66)
const SRC_KEYCAP := Rect2(983, 524, 285, 156)
const SRC_STRIP_DARK := Rect2(79, 114, 865, 160)
const SRC_STRIP_CRIMSON := Rect2(80, 346, 864, 162)
const SRC_BRUSH_WASH := Rect2(82, 797, 866, 141)

const INK := Guide.INK
const BG := UI.BG
const PANEL := UI.PANEL
const PAPER := Guide.PAPER
const TEXT := UI.TEXT
const MUTED := Guide.MUTED
const FAINT := Guide.FAINT
const ACCENT := Color("d98569")
const GOLD := Color("e4c588")
const MINT := Color("84c4a0")
const CYAN := Color("88c8cc")

# 与战斗 HUD 完全一致的清爽暗场色板
const SOOT_CARD := Color("#121312")
const SOOT_INSET := Color("#0b0c0b")
const CHARRED_CRIMSON_BG := Color("#1b100f")
const STARK_IVORY := Color("#f0ebe0")
const BODY_STONE := Color("#cac5ba")
const META_STONE := Color("#a8a49a")
const SPOT_MOSS := Color("#84c4a0")
const SPOT_VERMILION := Color("#c84632")
const SPOT_VERMILION_LIGHT := Color("#e46854")
const SPOT_GOLD := Color("#e4c588")
const KEY_INK := Color("#181512")

const HudBackdrop = preload("res://scripts/reboot/reboot_combat_hud.gd")

# ==================== 1. 极简黑曜微边面板与手撕暗色按钮样式 ====================
class SleekObsidianStyle extends StyleBox:
	var fill_col := Color(0.071, 0.075, 0.071, 0.94)
	var rim_col := Color(0.88, 0.85, 0.78, 0.16)
	var top_wash := Color(0.0, 0.0, 0.0, 0.0)
	var cast_shadow := true
	var draw_crown := false
	var crown_tint := Color(0.94, 0.88, 0.80, 0.52)

	func _init(bg: Color, border: Color, pad_x := 24, pad_y := 22, shadow := true, wash := Color(0, 0, 0, 0), with_crown := false, crown_col := Color(0.94, 0.88, 0.80, 0.52)) -> void:
		fill_col = bg
		rim_col = border
		top_wash = wash
		cast_shadow = shadow
		draw_crown = with_crown
		crown_tint = crown_col
		content_margin_left = pad_x
		content_margin_right = pad_x
		content_margin_top = pad_y
		content_margin_bottom = pad_y

	func _draw(rid: RID, rect: Rect2) -> void:
		if rect.size.x <= 2.0 or rect.size.y <= 2.0:
			return
		if cast_shadow and fill_col.a > 0.05:
			RenderingServer.canvas_item_add_rect(
				rid,
				Rect2(rect.position + Vector2(0.0, 6.0), rect.size),
				Color(0.015, 0.015, 0.015, 0.48 * fill_col.a)
			)
		if fill_col.a > 0.005:
			RenderingServer.canvas_item_add_rect(rid, rect, fill_col)
		if top_wash.a > 0.005:
			var wh: float = minf(96.0, rect.size.y * 0.28)
			var pts := PackedVector2Array([
				rect.position + Vector2(1.0, 1.0),
				Vector2(rect.end.x - 1.0, rect.position.y + 1.0),
				Vector2(rect.end.x - 1.0, rect.position.y + wh),
				Vector2(rect.position.x + 1.0, rect.position.y + wh),
			])
			var c_top := top_wash
			var c_bot := Color(top_wash.r, top_wash.g, top_wash.b, 0.0)
			RenderingServer.canvas_item_add_polygon(rid, pts, PackedColorArray([c_top, c_top, c_bot, c_bot]))
		if rim_col.a > 0.005:
			var w := 1.0
			RenderingServer.canvas_item_add_rect(rid, Rect2(rect.position, Vector2(rect.size.x, w)), rim_col)
			RenderingServer.canvas_item_add_rect(rid, Rect2(Vector2(rect.position.x, rect.end.y - w), Vector2(rect.size.x, w)), rim_col)
			RenderingServer.canvas_item_add_rect(rid, Rect2(rect.position + Vector2(0.0, w), Vector2(w, maxf(0.0, rect.size.y - 2.0))), rim_col)
			RenderingServer.canvas_item_add_rect(rid, Rect2(Vector2(rect.end.x - w, rect.position.y + w), Vector2(w, maxf(0.0, rect.size.y - 2.0))), rim_col)
		if draw_crown and rect.size.x > 140.0:
			var fw: float = minf(132.0, rect.size.x * 0.42)
			var fh: float = fw * (SRC_FLOURISH.size.y / SRC_FLOURISH.size.x)
			var dst := Rect2(Vector2(rect.get_center().x - fw * 0.5, rect.position.y + 6.0), Vector2(fw, fh))
			RenderingServer.canvas_item_add_texture_rect_region(rid, dst, BONE_INK.get_rid(), SRC_FLOURISH, crown_tint, false)

class TornStripStyle extends StyleBox:
	var tex: Texture2D
	var region: Rect2
	var slice_l := 52.0
	var slice_r := 52.0
	var slice_t := 34.0
	var slice_b := 34.0
	var tint := Color.WHITE
	var cast_shadow := true

	func _init(texture_in: Texture2D, src_region: Rect2, ml: float, mr: float, mt: float, mb: float, pad_x := 22, pad_y := 9, modulate_in := Color.WHITE, with_shadow := true) -> void:
		tex = texture_in
		region = src_region
		slice_l = ml
		slice_r = mr
		slice_t = mt
		slice_b = mb
		tint = modulate_in
		cast_shadow = with_shadow
		content_margin_left = pad_x
		content_margin_right = pad_x
		content_margin_top = pad_y
		content_margin_bottom = pad_y

	func _draw(rid: RID, rect: Rect2) -> void:
		TornStripStyle.paint_nine(rid, tex, region, rect, slice_l, slice_r, slice_t, slice_b, tint, cast_shadow)

	static func paint_nine(rid: RID, texture_in: Texture2D, src: Rect2, rect: Rect2, ml: float, mr: float, mt: float, mb: float, col := Color.WHITE, shadow := true) -> void:
		if texture_in == null or rect.size.x <= 2.0 or rect.size.y <= 2.0 or col.a <= 0.002:
			return
		var tex_rid: RID = texture_in.get_rid()
		if shadow:
			RenderingServer.canvas_item_add_rect(
				rid,
				Rect2(rect.position + Vector2(2.0, 4.0), Vector2(maxf(1.0, rect.size.x - 4.0), maxf(1.0, rect.size.y - 2.0))),
				Color(0.015, 0.015, 0.015, 0.46 * col.a)
			)
		var sx_scale: float = minf(1.0, rect.size.x / maxf(1.0, (ml + mr) * 2.1))
		var sy_scale: float = minf(1.0, rect.size.y / maxf(1.0, (mt + mb) * 2.1))
		var s: float = minf(sx_scale, sy_scale)
		var dl: float = roundf(ml * s)
		var dr: float = roundf(mr * s)
		var dt: float = roundf(mt * s)
		var db: float = roundf(mb * s)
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
				var src_cell := Rect2(src.position + Vector2(float(sx[ix]), float(sy[iy])), Vector2(float(sx[ix + 1]) - float(sx[ix]), float(sy[iy + 1]) - float(sy[iy])))
				RenderingServer.canvas_item_add_texture_rect_region(rid, dst_cell, tex_rid, src_cell, col, false)

class CavernModalShade extends Control:
	var lamp_col := Color("#231c15")
	var base_alpha := 0.88

	func _init(tint := Color("#231c15"), alpha := 0.88) -> void:
		lamp_col = tint
		base_alpha = alpha
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.036, 0.035, base_alpha))
		var c := size * 0.5
		var max_r: float = maxf(size.x, size.y) * 0.50
		for step in 6:
			var frac: float = 1.0 - float(step) / 6.0
			draw_circle(c + Vector2(0.0, -16.0), max_r * frac, Color(lamp_col, 0.042 * (1.0 - frac * 0.5)))

class BoneFlourishHeader extends Control:
	var caption := ""
	var sub_caption := ""

	func _init(title_in: String, sub_in := "") -> void:
		caption = title_in
		sub_caption = sub_in
		custom_minimum_size = Vector2(0, 64 if not sub_in.is_empty() else 46)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var mid: float = size.x * 0.5
		var ty := 24.0
		var f: Font = UI.font()
		var tw: float = f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var fl_w := 146.0
		var fl_h := 15.0
		var gap := 22.0
		draw_set_transform(Vector2(mid - tw * 0.5 - gap - fl_w * 0.5, ty - 2.0), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect_region(BONE_INK, Rect2(Vector2(-fl_w * 0.5, -fl_h * 0.5), Vector2(fl_w, fl_h)), SRC_FLOURISH, Color(1.0, 1.0, 1.0, 0.84))
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect_region(BONE_INK, Rect2(Vector2(mid + tw * 0.5 + gap, ty - 2.0 - fl_h * 0.5), Vector2(fl_w, fl_h)), SRC_FLOURISH, Color(1.0, 1.0, 1.0, 0.84))
		draw_string_outline(f, Vector2(mid - 360.0, ty + 10.0), caption, HORIZONTAL_ALIGNMENT_CENTER, 720.0, 30, 6, Color(0.03, 0.03, 0.03, 0.96))
		draw_string(f, Vector2(mid - 360.0, ty + 10.0), caption, HORIZONTAL_ALIGNMENT_CENTER, 720.0, 30, STARK_IVORY)
		if not sub_caption.is_empty():
			draw_string_outline(f, Vector2(mid - 460.0, 52.0), sub_caption, HORIZONTAL_ALIGNMENT_CENTER, 920.0, 15, 4, Color(0.03, 0.03, 0.03, 0.92))
			draw_string(f, Vector2(mid - 460.0, 52.0), sub_caption, HORIZONTAL_ALIGNMENT_CENTER, 920.0, 15, META_STONE)

class BoneFlourishRule extends Control:
	var flourish_tint := Color(0.92, 0.89, 0.82, 0.54)
	var span_w := 172.0

	func _init(tint := Color(0.92, 0.89, 0.82, 0.54), w := 172.0, min_h := 18.0) -> void:
		flourish_tint = tint
		span_w = w
		custom_minimum_size = Vector2(0, min_h)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var fw: float = minf(span_w, size.x * 0.78)
		var fh: float = fw * (SRC_FLOURISH.size.y / SRC_FLOURISH.size.x)
		var cy: float = size.y * 0.5
		var mid: float = size.x * 0.5
		draw_texture_rect_region(BONE_INK, Rect2(Vector2(mid - fw * 0.5, cy - fh * 0.5), Vector2(fw, fh)), SRC_FLOURISH, flourish_tint)

class EquipKeyButtonOverlay extends Control:
	var host_btn: Button

	func _init(btn: Button) -> void:
		host_btn = btn
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if host_btn != null and host_btn.is_hovered():
			draw_texture_rect_region(TORN_STRIPS, Rect2(Vector2(-6.0, 2.0), size + Vector2(12.0, -4.0)), SRC_BRUSH_WASH, Color(1.0, 1.0, 1.0, 0.42))
		var cy: float = size.y * 0.5
		var krect := Rect2(Vector2(0.0, roundf(cy - 12.0)), Vector2(34.0, 24.0))
		draw_texture_rect_region(BONE_INK, Rect2(krect.position + Vector2(1.0, 2.0), krect.size), SRC_KEYCAP, Color(0.02, 0.02, 0.02, 0.52))
		draw_texture_rect_region(BONE_INK, krect, SRC_KEYCAP, Color.WHITE)
		draw_string(UI.font(), Vector2(krect.position.x, roundf(cy + 5.0)), "E", HORIZONTAL_ALIGNMENT_CENTER, krect.size.x, 14, KEY_INK)

# ==================== 2. 极简暗场雷达图与无框体节图标链 ====================
class MinimapControl extends Control:
	var game_ref
	var large := false
	const Chart = preload("res://scripts/reboot/survival/survival_chart.gd")

	func _draw() -> void:
		var full := Rect2(Vector2.ZERO, size)
		draw_rect(full, Color("#0f100f", 0.84))
		draw_rect(full, Color(0.88, 0.85, 0.78, 0.16), false, 1.0)
		if game_ref == null or game_ref.run == null:
			return
		var run = game_ref.run
		if run.survival != null:
			Chart.paint(self, run, large)
			return
		var b: Rect2 = run.cave.bounds
		var pad := 10.0
		var inner := Rect2(pad, pad, size.x - pad * 2.0, size.y - pad * 2.0)

		var to_map := func(p: Vector2) -> Vector2:
			var u: float = (p.x - b.position.x) / maxf(1.0, b.size.x)
			var v: float = (p.y - b.position.y) / maxf(1.0, b.size.y)
			return inner.position + Vector2(u * inner.size.x, v * inner.size.y)

		for route in run.cave.routes:
			var points := PackedVector2Array()
			for pos in route:
				points.append(to_map.call(pos))
			draw_polyline(points, Color(PAPER, 0.40), 1.6, true)
		for pos in run.cave.chamber_xp:
			if not run.survey.has(pos):
				Icons.Parts.fit(self, "crystal", to_map.call(pos), 5.0, run.elapsed * 0.6 + Cels.phase(pos))

		for v in run.cave.vaults:
			if not v.looted:
				Icons.Parts.fit(self, "vault" if v.opened else "gate", to_map.call(v.pos), 12.0, run.elapsed + Cels.phase(v.pos))
		for ap in run.cave.alarm_pockets:
			if not ap.triggered:
				Icons.Parts.fit(self, "crystal_5", to_map.call(ap.pos), 10.5, run.elapsed * 0.8 + Cels.phase(ap.pos))
		if run.merchant_present and not run.merchant_traded:
			Icons.Parts.fit(self, "shop", to_map.call(Terrain.MERCHANT_POS), 14.0, run.elapsed)
		for ch in run.chests:
			if not ch.opened and not ch.has("vault_id"):
				Icons.Parts.fit(self, "coffer", to_map.call(ch.pos), 11.5, run.elapsed + 0.1 * ch.pos.x)

		if not run.enemy_mgr.boss.is_empty():
			Icons.Parts.fit(self, "ironjaw", to_map.call(run.enemy_mgr.boss.pos), 20.0, run.elapsed)
		for i in 4:
			var site: Dictionary = run.hunt.sites[i]
			var where: Vector2 = to_map.call(site.pos)
			if site.stage == run.hunt.BROKEN:
				draw_string(UI.font(), where + Vector2(-8, 5), "破", HORIZONTAL_ALIGNMENT_CENTER, 16, 11, MUTED)
				continue
			var current: bool = i == run.hunt.target(run.centipede.head)
			var d := 19.0 if current else 15.0
			draw_circle(where, d * 0.56, Color(INK, 0.88))
			if site.stage == run.hunt.OPEN:
				PillarArt.column(self, i, where + Vector2(0, d * 0.5), d)
			else:
				PillarArt.portrait(self, i, where, d)

		var pp: Vector2 = to_map.call(run.centipede.head)
		var fdir: Vector2 = run.centipede.facing.normalized()
		if "kit" in run:
			if not run.chain.loose.is_empty():
				var part: Vector2 = to_map.call(run.chain.nearest(run.centipede.head))
				var mint := Color("#95ffcd")
				draw_dashed_line(pp,part,mint,1.6,3.0,true)
				draw_texture_rect(run.ink.crops["broken"],Rect2(part-Vector2(9,9),Vector2(18,18)),false,mint)
			for n in [run.marked, run.ping if run.ping_until>run.elapsed else 0]:
				if not n: continue
				var point: Vector2 = run.prey_position(n)
				if not point.is_finite(): continue
				var aim: Vector2 = to_map.call(point)
				draw_dashed_line(pp, aim, SPOT_GOLD, 1.5, 3.0, true)
				draw_texture_rect(run.ink.crops[run.ink.Book.part(n)],Rect2(aim-Vector2(8,8),Vector2(16,16)),false)
		if run.sonar_until > run.elapsed:
			var scan_pulse: float = 0.55 + 0.45 * sin(run.elapsed * 8.5)
			for site in run.discoveries.sites:
				if not site.opened:
					draw_circle(to_map.call(site.pos), 2.5, Color(CYAN, 0.78 * scan_pulse))
			for room in run.discoveries.hollows.rooms:
				if not room.opened and not room.retired:
					draw_circle(to_map.call(room.pos), 3.6, Color(SPOT_GOLD, 0.82 * scan_pulse))
			var dest: Vector2 = to_map.call(run.sonar_target if run.enemy_mgr.boss.is_empty() else run.enemy_mgr.boss.pos)
			if pp.distance_squared_to(dest) > 4.0:
				draw_dashed_line(pp, dest, STARK_IVORY, 1.4, 4.0, true)
				for sw in run.sonar_waves:
					var sr: float = float(sw.radius) / b.size.x * inner.size.x
					Cels.once(self, Cels.ECHO, 1.0 - float(sw.life) / float(sw.max_life), to_map.call(sw.pos) + pp.direction_to(dest) * sr * 0.7, Vector2.ONE * sr, pp.angle_to_point(dest))
			Cels.loop(self, Cels.SPARKS, run.elapsed, dest - Vector2(0, 9), Vector2.ONE * 15.0)
		else:
			var auto_idx: int = run.hunt.target(run.centipede.head)
			var auto_dest: Vector2 = to_map.call(run.hunt.waypoint(auto_idx) if run.enemy_mgr.boss.is_empty() else run.enemy_mgr.boss.pos)
			if pp.distance_squared_to(auto_dest) > 9.0:
				draw_dashed_line(pp, auto_dest, Color(STARK_IVORY, 0.30), 1.1, 4.0, true)
		Icons.Parts.fit(self, "head", pp, 18.0, run.elapsed, fdir.angle())
		Icons.Parts.fit(self, "dart", pp + fdir * 11.0, 9.5, run.elapsed, fdir.angle())

class BareSegmentSlot extends Control:
	var is_overheated := false
	var is_selected := false
	var cooldown := 0.0
	var pulse_clock := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(34, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c + Vector2(0.0, 1.0), 15.0, Color(0.03, 0.03, 0.025, 0.52))
		if is_overheated:
			var hpulse: float = 0.5 + 0.5 * sin(pulse_clock * 18.0)
			draw_circle(c, 15.0, Color(0.75, 0.22, 0.16, 0.28 + 0.22 * hpulse))
		if is_selected:
			var dpulse: float = 0.5 + 0.5 * sin(pulse_clock * 5.0)
			draw_texture_rect_region(BONE_INK, Rect2(c - Vector2(23, 16), Vector2(46, 32)), SRC_BRUSH_WASH, Color("#ffce6b", 0.58))
			draw_texture_rect_region(BONE_INK, Rect2(c + Vector2(-22, 13), Vector2(44, 8)), SRC_FLOURISH, Color("#ffde84", 0.78 + 0.21 * dpulse))

# ==================== 4. 主控制器状态 ====================
var game
var root: Control
var screen_layer: Control
var hud_layer: Control
var modal_layer: Control
var comms_layer: Control

var portraits := {}

# HUD 控件
var hud_backdrop: HudBackdrop
var hp_icon: TextureRect
var lbl_announce: Label
var lbl_map_tag: Label
var btn_body: Button
var seg_strip: HBoxContainer
var minimap: MinimapControl

# 剧情通讯队列
var comms_queue: Array[Dictionary] = []
var comms_blocking := false
var comms_timer := 0.0

func setup(owner_game) -> void:
	game = owner_game
	layer = 10
	root = Control.new()
	root.name = "RebootUIRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UI.theme()
	UI.protect(root)
	add_child(root)

	_load_assets()
	screen_layer = _make_full_layer("ScreenLayer")
	hud_layer = _make_full_layer("HudLayer")
	modal_layer = _make_full_layer("ModalLayer")
	comms_layer = _make_full_layer("CommsLayer")
	_build_hud()
	hud_layer.visible = false

func _make_full_layer(n: String) -> Control:
	var c := Control.new()
	c.name = n
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	return c

func _load_assets() -> void:
	for k in Story.SPEAKERS:
		portraits[k] = Folio.texture(Story.SPEAKERS[k].portrait)

func _print_icon(host: Control, key: String, at: Vector2, extent: int) -> TextureRect:
	var glyph := Icons.view(Folio.texture(key), extent)
	glyph.set_meta("bare_icon", true)
	glyph.position = at
	host.add_child(glyph)
	return glyph

func _bare_icon_view(tex: Texture2D, extent: int) -> TextureRect:
	var glyph := Icons.view(tex, extent)
	glyph.set_meta("bare_icon", true)
	glyph.custom_minimum_size = Vector2(extent, extent)
	return glyph

func _choice_icon(c: Dictionary) -> Texture2D:
	if str(c.kind) == "heal":
		return Folio.texture("tonic")
	if c.has("icon_id"):
		return Icons.texture(str(c.icon_id))
	return Icons.texture(str(c.id))

func _clear(node: Node) -> void:
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()

func _lbl(text: String, sz: int = 18, col: Color = STARK_IVORY, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _obsidian_card_style(is_crimson := false, hovered := false, pad_x := 24, pad_y := 22) -> SleekObsidianStyle:
	if is_crimson:
		var bg := Color("#211211", 0.96) if hovered else Color(CHARRED_CRIMSON_BG, 0.95)
		var rim := Color(SPOT_VERMILION_LIGHT, 0.88) if hovered else Color(SPOT_VERMILION, 0.56)
		var wash := Color("#461914", 0.28 if hovered else 0.20)
		var crown := Color("#f2d5b8", 0.82 if hovered else 0.64)
		return SleekObsidianStyle.new(bg, rim, pad_x, pad_y, true, wash, true, crown)
	var bg_std := Color("#171917", 0.96) if hovered else Color(SOOT_CARD, 0.94)
	var rim_std := Color(0.92, 0.89, 0.82, 0.62) if hovered else Color(0.88, 0.85, 0.78, 0.16)
	var wash_std := Color(0.92, 0.89, 0.82, 0.045) if hovered else Color(0, 0, 0, 0)
	return SleekObsidianStyle.new(bg_std, rim_std, pad_x, pad_y, true, wash_std, false)

func _obsidian_inset_style(is_crimson := false, pad_x := 14, pad_y := 12) -> SleekObsidianStyle:
	var rim := Color(SPOT_VERMILION, 0.24) if is_crimson else Color(0.88, 0.85, 0.78, 0.09)
	return SleekObsidianStyle.new(Color(SOOT_INSET, 0.64), rim, pad_x, pad_y, false)

func _torn_strip_style(src: Rect2, pad_x := 22, pad_y := 9, tint := Color.WHITE, shadow := true) -> TornStripStyle:
	return TornStripStyle.new(TORN_STRIPS, src, 52.0, 52.0, 34.0, 34.0, maxi(20, pad_x), maxi(8, pad_y), tint, shadow)

func _style_plate_button(b: Button, primary := false, inset := 22) -> void:
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_color_override("font_color", STARK_IVORY)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", SPOT_GOLD)
	b.add_theme_color_override("font_focus_color", SPOT_GOLD)
	b.add_theme_color_override("font_disabled_color", Color(META_STONE, 0.48))

	var px: int = maxi(22, inset)
	var src: Rect2 = SRC_STRIP_CRIMSON if primary else SRC_STRIP_DARK
	b.add_theme_stylebox_override("normal", _torn_strip_style(src, px, 9, Color.WHITE))
	b.add_theme_stylebox_override("hover", _torn_strip_style(src, px, 9, Color(1.15, 1.12, 1.08)))
	b.add_theme_stylebox_override("hover_pressed", _torn_strip_style(src, px, 9, Color(1.10, 1.08, 1.05)))
	b.add_theme_stylebox_override("pressed", _torn_strip_style(src, px, 9, Color(0.82, 0.80, 0.78)))
	b.add_theme_stylebox_override("disabled", _torn_strip_style(SRC_STRIP_DARK, px, 9, Color(0.66, 0.66, 0.64, 0.68), false))
	b.add_theme_stylebox_override("focus", _torn_strip_style(src, px, 9, Color(1.16, 1.12, 1.06)))

func _keycap_scrap_badge(parent: Control, caption: String) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.custom_minimum_size = Vector2(30, 24)
	plate.add_theme_stylebox_override("panel", TornStripStyle.new(BONE_INK, SRC_KEYCAP, 28.0, 28.0, 22.0, 22.0, 8, 2, Color.WHITE, false))
	parent.add_child(plate)
	var l := _lbl(caption, 14, KEY_INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(l)
	return plate

func _portrait_frame(speaker_id: String, min_sz: Vector2, border_col: Color = Color(0.88, 0.85, 0.78, 0.22)) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = min_sz
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", SleekObsidianStyle.new(Color("#0c0d0c", 0.92), Color(border_col, 0.28), 4, 4, false))
	var tr := Icons.view(portraits.get(speaker_id, null), minf(min_sz.x, min_sz.y))
	tr.set_meta("bare_icon", true)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(tr)
	return frame

func _bind_card_lift(card: Control, hover_scale := 1.026) -> void:
	var sync_pivot := func():
		card.pivot_offset = (card.size * 0.5).round()
	card.resized.connect(sync_pivot)
	sync_pivot.call_deferred()
	var animate := func(enter: bool):
		card.pivot_offset = (card.size * 0.5).round()
		var tw := card.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.set_trans(Tween.TRANS_BACK if enter else Tween.TRANS_CUBIC)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(card, "scale", Vector2.ONE * (hover_scale if enter else 1.0), 0.15)
	card.mouse_entered.connect(animate.bind(true))
	card.mouse_exited.connect(animate.bind(false))
	card.focus_entered.connect(animate.bind(true))
	card.focus_exited.connect(animate.bind(false))

func _menu_page() -> Menu:
	_clear(screen_layer)
	_clear(modal_layer)
	_clear(comms_layer)
	comms_queue.clear()
	comms_blocking = false
	hud_layer.visible = false
	screen_layer.visible = true
	var page := Menu.new()
	screen_layer.add_child(page)
	page.setup(game)
	return page

func show_title() -> void:
	_menu_page().title()

func show_hub(upgrades_first := false) -> void:
	_menu_page().hub(upgrades_first)

func show_help() -> void:
	_open_sheet(false)

func confirm_retreat() -> void:
	_open_sheet(true)

func _open_sheet(retreat: bool) -> void:
	var host := modal_layer if game.pause_open else screen_layer
	var page := host.get_child(0) as Control
	var sheet := Menu.new()
	host.add_child(sheet)
	sheet.setup(game)
	sheet.open_sheet(page, retreat)

# ==================== 5. 局内极简骨刻 HUD ====================
func _build_hud() -> void:
	_clear(hud_layer)

	hud_backdrop = HudBackdrop.new()
	hud_backdrop.name = "HudBackdrop"
	hud_backdrop.ui_ref = self
	hud_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(hud_backdrop)

	hp_icon = _print_icon(hud_layer, "molt_heart", Vector2(28, 24), 32)
	hp_icon.pivot_offset = Vector2(16.0, 16.0)
	hp_icon.modulate = Color(1.0, 1.0, 1.0, 0.0)

	lbl_announce = _lbl("", 17, STARK_IVORY)
	lbl_announce.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_announce.set_anchors_preset(Control.PRESET_TOP_WIDE)
	lbl_announce.offset_top = 72
	lbl_announce.offset_bottom = 104
	lbl_announce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_announce.add_theme_color_override("font_outline_color", INK)
	lbl_announce.add_theme_constant_override("outline_size", 5)
	hud_layer.add_child(lbl_announce)

	btn_body = Button.new()
	btn_body.name = "AdjustBodyButton"
	btn_body.focus_mode = Control.FOCUS_NONE
	btn_body.text = "装备"
	btn_body.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn_body.add_theme_font_size_override("font_size", 16)
	btn_body.add_theme_color_override("font_color", STARK_IVORY)
	btn_body.add_theme_color_override("font_hover_color", Color.WHITE)
	btn_body.add_theme_color_override("font_pressed_color", SPOT_GOLD)
	btn_body.add_theme_color_override("font_outline_color", INK)
	btn_body.add_theme_constant_override("outline_size", 5)
	btn_body.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn_body.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_body.offset_left = 18
	btn_body.offset_top = -42
	btn_body.offset_right = 176
	btn_body.offset_bottom = -8
	var empty_st := StyleBoxEmpty.new()
	empty_st.content_margin_left = 44
	empty_st.content_margin_right = 8
	empty_st.content_margin_top = 2
	empty_st.content_margin_bottom = 2
	for st_name in ["normal", "hover", "hover_pressed", "pressed", "focus", "disabled"]:
		btn_body.add_theme_stylebox_override(st_name, empty_st)
	var key_overlay := EquipKeyButtonOverlay.new(btn_body)
	btn_body.add_child(key_overlay)
	btn_body.mouse_entered.connect(func(): key_overlay.queue_redraw())
	btn_body.mouse_exited.connect(func(): key_overlay.queue_redraw())
	btn_body.pressed.connect(func(): game.open_pause())
	hud_layer.add_child(btn_body)

	seg_strip = HBoxContainer.new()
	seg_strip.name = "SegmentStrip"
	seg_strip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	seg_strip.offset_left = 18
	seg_strip.offset_top = -84
	seg_strip.offset_right = 440
	seg_strip.offset_bottom = -46
	seg_strip.add_theme_constant_override("separation", 4)
	seg_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(seg_strip)
	seg_strip.visible = true

	minimap = MinimapControl.new()
	minimap.name = "TacticalMinimap"
	minimap.game_ref = game
	minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	minimap.offset_left = 14
	minimap.offset_top = 98
	minimap.offset_right = 212
	minimap.offset_bottom = 236
	minimap.modulate.a = 0.78
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(minimap)

	lbl_map_tag = _lbl("R 探暗脉  ·  T 换目标", 12, META_STONE)
	lbl_map_tag.set_anchors_preset(Control.PRESET_TOP_LEFT)
	lbl_map_tag.offset_left = 14
	lbl_map_tag.offset_top = 238
	lbl_map_tag.offset_right = 212
	lbl_map_tag.offset_bottom = 258
	lbl_map_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_map_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_map_tag.add_theme_color_override("font_outline_color", INK)
	lbl_map_tag.add_theme_constant_override("outline_size", 4)
	lbl_map_tag.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	lbl_map_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(lbl_map_tag)
	minimap.visible = true
	lbl_map_tag.visible = true

func show_game_hud() -> void:
	_clear(screen_layer)
	_clear(modal_layer)
	comms_layer.visible = true
	screen_layer.visible = false
	hud_layer.visible = true
	seg_strip.visible = true
	minimap.visible = true
	hud_backdrop.last_upgrade = -100.0
	if not "kit" in game.run:
		refresh_segment_strip()
	update_hud(0.0)

func update_hud(dt: float) -> void:
	if game.run == null or not hud_layer.visible:
		return
	var run = game.run
	var t: float = float(run.elapsed)
	var cent = run.centipede
	var boss_on: bool = run.hunt.near_guard() or (run.hunt.engaged and not run.enemy_mgr.boss.is_empty())
	var ch = game.world_view.chambers
	var found: bool = ch != null and (ch.reporting or ch.hollows.reporting)
	lbl_announce.offset_top = 122 if boss_on else 72
	lbl_announce.offset_bottom = lbl_announce.offset_top + 32
	var note: String = str(run.announcement) if float(run.announcement_timer) > 0.0 else ""
	if float(run.hunt.focus_until) > t:
		note = str(run.hunt.focus_label)
	if found or note.begins_with("声呐") or note.begins_with("锁定") or note.begins_with("自动跟踪"):
		note = ""
	lbl_announce.text = note
	var sonar_active: bool = float(run.sonar_until) > t
	minimap.visible = not ("kit" in run and run.hunting_starter())
	minimap.modulate.a = 0.54 if run.elapsed - run.actives.last_cast < 0.20 else (0.96 if sonar_active else 0.78)
	lbl_map_tag.visible = minimap.visible and int(run.hunt.broken) < 4
	lbl_map_tag.text = ("声呐透视 %.0fs · T 换柱" % maxf(1.0, float(run.sonar_until) - t)) if sonar_active else "R 探暗脉  ·  T 换目标"
	if run.survival != null:
		lbl_map_tag.text = ("回声 %d 秒  ·  M 地图" % ceili(float(run.sonar_until)-t)) if sonar_active else "R 声呐   ·   M 探索地图"
	minimap.queue_redraw()
	seg_strip.visible = not "kit" in run
	if seg_strip.visible:
		if seg_strip.get_child_count() != cent.segments.size():
			refresh_segment_strip()
		_sync_segment_strip_live(run, t)
	hp_icon.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if seg_strip.visible and hud_backdrop.last_upgrade != cent.treasure.changed_at:
		hud_backdrop.last_upgrade = cent.treasure.changed_at
		refresh_segment_strip()
	hud_backdrop.queue_redraw()

	if comms_layer.visible and not comms_blocking and comms_timer > 0.0:
		comms_timer -= dt
		if comms_layer.get_child_count() > 0:
			var radio := comms_layer.get_child(0) as CanvasItem
			radio.modulate.a = clampf(comms_timer / 0.55, 0.0, 1.0)
		if comms_timer <= 0.0:
			advance_dialogue()

func refresh_segment_strip() -> void:
	if seg_strip == null or game.run == null:
		return
	_clear(seg_strip)
	var cent = game.run.centipede
	btn_body.text = "装备" if cent.reserve.is_empty() else "装备 · %d" % cent.reserve.size()
	for i in cent.segments.size():
		var seg: Dictionary = cent.segments[i]
		var evo: bool = not str(seg.get("evolved", "")).is_empty()
		var slot := BareSegmentSlot.new()
		var ic := Icons.view(Icons.for_segment(seg), 28)
		ic.set_meta("bare_icon", true)
		ic.name = "Weapon"
		ic.position = Vector2(3, 3)
		slot.add_child(ic)
		var cd := _lbl("", 13, SPOT_GOLD)
		cd.name = "ActiveCooldown"
		cd.position = Vector2(0, -20)
		cd.size = Vector2(34, 19)
		cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd.add_theme_color_override("font_outline_color", INK)
		cd.add_theme_constant_override("outline_size", 5)
		cd.visible = false
		slot.add_child(cd)
		var lv := _lbl("★" if evo else str(seg.level), 11, SPOT_GOLD if evo else STARK_IVORY)
		lv.name = "LvTag"
		lv.position = Vector2(0, 19)
		lv.size = Vector2(33, 15)
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lv.add_theme_color_override("font_outline_color", INK)
		lv.add_theme_constant_override("outline_size", 4)
		slot.add_child(lv)
		seg_strip.add_child(slot)

func _sync_segment_strip_live(run, t: float) -> void:
	var cent = run.centipede
	var n: int = mini(seg_strip.get_child_count(), cent.segments.size())
	var chosen: Dictionary = run.actives.selected(cent)
	for i in n:
		var slot := seg_strip.get_child(i) as BareSegmentSlot
		if slot == null:
			continue
		var seg: Dictionary = cent.segments[i]
		var overheated: bool = (cent.has_method("is_segment_overheated") and cent.is_segment_overheated(i)) or float(seg.get("overheat", 0.0)) > 0.0
		var selected := is_same(chosen, seg)
		var changed: bool = slot.is_overheated != overheated or slot.is_selected != selected or overheated or selected
		slot.is_overheated = overheated
		slot.is_selected = selected
		slot.pulse_clock = t + float(i) * 0.4
		var left := ceilf(run.actives.remaining(seg.id, t) * 10.0) * 0.1
		if slot.cooldown != left:
			slot.cooldown = left
			var cd := slot.get_node("ActiveCooldown") as Label
			cd.visible = left > 0.0
			cd.text = "%.1f" % left
			slot.get_node("Weapon").modulate.a = 0.62 if left > 0.0 else 1.0
		var lv := slot.get_node_or_null("LvTag") as Label
		if lv != null:
			var evo: bool = not str(seg.get("evolved", "")).is_empty()
			lv.text = "热" if overheated else ("★" if evo else str(seg.level))
			lv.add_theme_color_override("font_color", SPOT_VERMILION_LIGHT if overheated else (SPOT_GOLD if evo or selected else STARK_IVORY))
		if changed:
			slot.queue_redraw()

# ==================== 8. 升级三选一：深煤黑极简骨墨牌（#121312）与焦赤蜕变牌（#1b100f） ====================
func _build_card_evolution_inset(parent: VBoxContainer, card: Dictionary, cent, is_crimson: bool) -> void:
	var inset := PanelContainer.new()
	inset.name = "EvolutionGuide"
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.custom_minimum_size = Vector2(0, 158)
	inset.add_theme_stylebox_override("panel", _obsidian_inset_style(is_crimson, 14, 12))
	parent.add_child(inset)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 5)
	inset.add_child(box)

	var guide: Dictionary = card.guide
	if card.kind == "active":
		box.add_child(_lbl("%s  ·  主动 %d → %d 级" % [Catalog.weapon_info(card.id).name, card.rank, card.rank + 1], 15, SPOT_GOLD))
		_add_stat_row(box, "基础威力", card.before.damage, card.after.damage - card.before.damage, "")
		_add_stat_row(box, "独立冷却", card.before.cooldown, card.after.cooldown - card.before.cooldown, " 秒")
		if card.before.reach != card.after.reach:
			_add_stat_row(box, "射程", card.before.reach, card.after.reach - card.before.reach, "")
		var phase := "本级解锁" if card.rank == 2 else ("已解锁" if card.rank >= 3 else "3 级解锁")
		box.add_child(_lbl(phase + "  " + Catalog.active_mastery(card.id), 14, SPOT_GOLD if card.rank == 2 else BODY_STONE, true))
	elif guide.routes.is_empty():
		box.add_child(_lbl("本次收益", 15, SPOT_GOLD))
		var stats: Dictionary = cent.stats
		match str(card.id):
			"magnet_feelers":
				_add_stat_row(box, "吸附半径", float(stats.magnet), 55.0, "")
				_add_stat_row(box, "经验获取", float(stats.xp_gain) * 100.0, 10.0, "%")
			"swift_legs":
				_add_stat_row(box, "移动速度", float(stats.speed), 285.0 * 0.09, "")
				_add_stat_row(box, "冲刺恢复", float(stats.dash_rate) * 100.0, 14.0, "%")
			"molt_heart":
				_add_stat_row(box, "每秒回血", float(stats.regen), 2.2, "")
				_add_stat_row(box, "盘绕充能", float(stats.coil_rate) * 100.0, 22.0, "%")
			"nectar":
				_add_stat_row(box, "生命修复", float(cent.hp), minf(float(cent.max_hp) - float(cent.hp), float(cent.max_hp) * 0.45), "")
				box.add_child(_lbl("额外获得 25 铜币", 14, META_STONE))
	elif str(card.kind) == "passive":
		var owned: bool = cent.passives.has(guide.routes[0].passive)
		var hdr := HBoxContainer.new()
		hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hl := _lbl("可催化的蜕变", 15, SPOT_GOLD)
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.add_child(hl)
		hdr.add_child(_lbl("已持有" if owned else "本次获得", 13, SPOT_MOSS))
		box.add_child(hdr)
		for route in guide.routes:
			var rline := HBoxContainer.new()
			rline.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rline.add_theme_constant_override("separation", 6)
			var active_r: bool = int(route.level) > 0
			rline.add_child(_bare_icon_view(Icons.texture(str(route.weapon)), 22))
			var wn := _lbl(str(Catalog.weapon_info(str(route.weapon)).name), 14, STARK_IVORY if active_r else META_STONE)
			wn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rline.add_child(wn)
			var st_txt := ("%d/%d 级" % [int(route.level), Catalog.MAX_WEAPON_LEVEL]) if active_r else ("已蜕变" if bool(route.evolved) else "未挂载")
			rline.add_child(_lbl(st_txt, 13, SPOT_MOSS if active_r else META_STONE))
			rline.add_child(_lbl("→", 13, META_STONE))
			rline.add_child(_bare_icon_view(Icons.texture(str(route.evo)), 22))
			rline.add_child(_lbl(str(Catalog.evolution_info(str(route.evo)).name), 14, SPOT_GOLD if active_r else BODY_STONE))
			box.add_child(rline)
	else:
		var route: Dictionary = guide.routes[0]
		var evo := Catalog.evolution_info(str(route.evo))
		var weapon := Catalog.weapon_info(str(route.weapon))
		var passive := Catalog.passive_info(str(route.passive))
		var has_passive: bool = cent.passives.has(route.passive)

		var l1 := HBoxContainer.new()
		l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l1.add_theme_constant_override("separation", 6)
		l1.add_child(_bare_icon_view(Icons.texture(str(route.evo)), 28))
		var en := _lbl("蜕变 · " + str(evo.name), 17, SPOT_GOLD)
		en.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l1.add_child(en)
		if str(card.kind) == "evolve":
			l1.add_child(_lbl("已解锁", 14, SPOT_MOSS))
		box.add_child(l1)

		if str(card.kind) != "evolve":
			box.add_child(_lbl(str(evo.desc).trim_prefix("【蜕变超武】"), 13, META_STONE, true))

		var l2 := HBoxContainer.new()
		l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l2.add_theme_constant_override("separation", 6)
		l2.add_child(_bare_icon_view(Icons.texture(str(route.weapon)), 22))
		var wlbl := _lbl(str(weapon.name), 14, STARK_IVORY)
		wlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l2.add_child(wlbl)
		var progress := "%d / %d 级" % [int(route.level), Catalog.MAX_WEAPON_LEVEL]
		if str(card.kind) == "weapon":
			var next_lv: int = int(route.level) + 1
			var prefix := "" if cent.auto_assembly else ("叠加 " if int(route.level) > 0 else "挂载 ")
			progress = prefix + "%d → %d/%d 级" % [int(route.level), next_lv, Catalog.MAX_WEAPON_LEVEL]
		l2.add_child(_lbl(progress, 13, SPOT_MOSS if bool(guide.ready) else META_STONE))
		box.add_child(l2)

		var l3 := HBoxContainer.new()
		l3.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l3.add_theme_constant_override("separation", 6)
		l3.add_child(_bare_icon_view(Icons.texture(str(route.passive)), 22))
		var plbl := _lbl(str(passive.name), 14, STARK_IVORY)
		plbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l3.add_child(plbl)
		var p_status := "已持有" if has_passive else ("缺少 · 已满槽" if cent.passives.size() >= Catalog.MAX_PASSIVES else "缺少 · 需1级")
		l3.add_child(_lbl(p_status, 13, SPOT_MOSS if has_passive else SPOT_VERMILION_LIGHT))
		box.add_child(l3)

func _add_stat_row(box: VBoxContainer, title: String, old_v: float, delta_v: float, unit: String) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tl := _lbl(title, 14, META_STONE)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tl)
	row.add_child(_lbl("%s%s → %s%s" % [snappedf(old_v, 0.01), unit, snappedf(old_v + delta_v, 0.01), unit], 15, SPOT_MOSS))
	box.add_child(row)

func show_level_choices(choices: Array) -> void:
	_clear(modal_layer)
	comms_layer.visible = false
	modal_layer.add_child(CavernModalShade.new(Color("#1f1914"), 0.88))

	var board := PanelContainer.new()
	board.name = "LevelChoices"
	board.custom_minimum_size = Vector2(1180, 680)
	board.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	modal_layer.add_child(board)
	var fit := func():
		var extent: Vector2 = modal_layer.size
		var factor: float = minf(1.0, minf((extent.x - 28.0) / maxf(1.0, board.size.x), (extent.y - 24.0) / maxf(1.0, board.size.y)))
		board.scale = Vector2.ONE * maxf(factor, 0.1)
		board.position = ((extent - board.size * board.scale) * 0.5).round()
	board.resized.connect(fit)
	modal_layer.resized.connect(fit)
	board.tree_exiting.connect(func():
		if modal_layer.resized.is_connected(fit):
			modal_layer.resized.disconnect(fit)
	)
	fit.call()

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 16)
	board.add_child(stack)

	stack.add_child(BoneFlourishHeader.new("选择强化 · Lv.%d" % int(game.run.level)))

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 24)
	stack.add_child(row)

	var best := 0
	for choice in choices:
		best = maxi(best, int(choice.guide.priority))

	for i in choices.size():
		var c: Dictionary = choices[i]
		var is_evo: bool = str(c.kind) == "evolve"
		var new_skill: bool = c.kind == "weapon" and c.guide.cur_level == 0
		var ready: bool = bool(c.guide.ready)
		var highlight_card: bool = is_evo or ready
		var recommended: bool = best > 0 and int(c.guide.priority) == best

		var b := Button.new()
		b.name = "Choice%d" % (i + 1)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 536)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var st_norm := _obsidian_card_style(highlight_card, false, 24, 22)
		var st_hot := _obsidian_card_style(highlight_card, true, 24, 22)
		var st_down := SleekObsidianStyle.new(
			Color("#140b0a", 0.97) if highlight_card else Color("#0d0e0d", 0.97),
			Color(SPOT_VERMILION_LIGHT, 0.72) if highlight_card else Color(0.88, 0.85, 0.78, 0.36),
			24, 22, false
		)
		b.add_theme_stylebox_override("normal", st_norm)
		b.add_theme_stylebox_override("hover", st_hot)
		b.add_theme_stylebox_override("hover_pressed", st_hot)
		b.add_theme_stylebox_override("pressed", st_down)
		b.add_theme_stylebox_override("disabled", st_norm)
		b.add_theme_stylebox_override("focus", st_hot)
		b.pressed.connect(func(): game.pick_level_choice(i))
		row.add_child(b)
		_bind_card_lift(b, 1.026)

		var face := VBoxContainer.new()
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.offset_left = 24
		face.offset_right = -24
		face.offset_top = 24 if highlight_card else 20
		face.offset_bottom = -20
		face.add_theme_constant_override("separation", 7)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(face)

		# 顶栏：手撕羊皮纸键帽 1/2/3 + 克制局部色点签（无繁琐胶囊边框）
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_theme_constant_override("separation", 10)
		_keycap_scrap_badge(top, str(i + 1))

		var left_hint := ""
		var hint_col := SPOT_MOSS
		if ready:
			left_hint = "立即蜕变" if is_evo else "配齐条件"
			hint_col = SPOT_GOLD
		elif recommended:
			left_hint = "蜕变优先"
			hint_col = SPOT_MOSS
		elif c.kind == "active":
			left_hint = "解锁新效果" if c.rank == 2 else ("当前招式" if c.id == game.run.actives.selected_id else "已装招式")
			hint_col = SPOT_GOLD
		elif c.guide.get("resonance", false):
			left_hint = "同系共振"
			hint_col = SPOT_MOSS
		elif c.guide.has("combo"):
			left_hint = "元素连携"
			hint_col = CYAN
		elif c.guide.has("zone_tag"):
			left_hint = str(c.guide.zone_tag)
			hint_col = META_STONE
		if not left_hint.is_empty():
			var hl := _lbl(left_hint, 13, hint_col)
			hl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(hl)

		var sp_top := Control.new()
		sp_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(sp_top)

		var tag_l := _lbl(str(c.tag), 13, SPOT_GOLD if highlight_card else META_STONE)
		tag_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(tag_l)
		face.add_child(top)

		# 各类卡片的标题与图标保持对齐，留出双招式说明的空间。
		var icon_wrap := CenterContainer.new()
		icon_wrap.custom_minimum_size = Vector2(0, 90)
		icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var img := _bare_icon_view(_choice_icon(c), 84)
		icon_wrap.add_child(img)
		face.add_child(icon_wrap)

		var tlbl := _lbl(str(c.title), 23, SPOT_GOLD if is_evo or c.kind == "active" else STARK_IVORY, true)
		tlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		face.add_child(tlbl)

		var fl_col := Color("#e8a88e", 0.78) if highlight_card else Color(0.88, 0.85, 0.78, 0.42)
		face.add_child(BoneFlourishRule.new(fl_col, 164.0, 16.0))

		var description := str(c.desc)
		if new_skill:
			var fresh := {"id":c.id}
			var prefix := "右键" if game.run.centipede.auto_assembly else "装上后右键"
			face.add_child(_lbl(prefix + " · " + Catalog.active_name(fresh), 15, SPOT_GOLD))
			description = Catalog.active_desc(fresh) + "\n自动 · " + description
		elif is_evo:
			var evolved := {"id":c.guide.routes[0].weapon, "evolved":c.id}
			face.add_child(_lbl("右键蜕变 · " + Catalog.active_name(evolved), 15, SPOT_GOLD))
			description = Catalog.active_evolution_desc(evolved.id) + "\n自动 · " + description
		var dlbl := _lbl(description, 14 if new_skill or is_evo else 15, BODY_STONE, true)
		dlbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		face.add_child(dlbl)

		if not str(c.guide.get("breakthrough","")).is_empty():
			face.add_child(_lbl("组合  ·  " + str(c.guide.breakthrough), 14, SPOT_GOLD))
		elif c.guide.get("resonance", false):
			face.add_child(_lbl("同系相邻，两节攻击频率各 +15%", 14, SPOT_MOSS))
		elif c.guide.has("combo"):
			var combo_txt: String = str(c.guide.combo) + (" · 共用被动" if bool(c.guide.shared) else "")
			face.add_child(_lbl(combo_txt, 14, CYAN))

		# 半透明深暗黑内凹配方区（#0b0c0b @ 64%，宽裕内边距，文字绝不贴边）
		_build_card_evolution_inset(face, c, game.run.centipede, highlight_card)

		var act_str: String = "强化右键招式 · 不占体节" if c.kind == "active" else str(c.guide.hint)
		if str(c.kind) == "weapon" and not game.run.centipede.auto_assembly:
			act_str = "待装入袋 · " + str(c.guide.hint)
		elif str(c.kind) == "heal":
			act_str = "立即修复甲壳"
		elif is_evo:
			act_str = "第 %d 节 · 立即蜕变" % (int(c.segment_index) + 1)
		var act := _lbl(act_str, 14, SPOT_GOLD if highlight_card else (SPOT_MOSS if recommended else META_STONE))
		act.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		face.add_child(act)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 18)
	var controls := "按 1 / 2 / 3 或点击选择　·　滚轮切换招式，右键朝指针施放"
	if game.run.survival != null:
		controls = "按 1 / 2 / 3 或点击选择　·　C 查看组合突破"
	if not game.run.centipede.auto_assembly:
		controls += "　·　新武器先入背包，按 E 装上"
	var note := _lbl(controls, 15, META_STONE)
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(note)

	var b_reroll := Button.new()
	b_reroll.text = "样本重抽 (剩余%d次)" % int(game.run.rerolls_left)
	b_reroll.custom_minimum_size = Vector2(244, 48)
	_style_plate_button(b_reroll, false, 22)
	b_reroll.disabled = int(game.run.rerolls_left) <= 0
	b_reroll.pressed.connect(func(): game.run.reroll_level_choices())
	foot.add_child(b_reroll)
	stack.add_child(foot)

# ==================== 9. 暂停与甲壳装配页 ====================
func show_pause_segments() -> void:
	_clear(modal_layer)
	comms_layer.visible = false
	var assembly_script: GDScript = load("res://scripts/reboot/reboot_assembly.gd")
	var assembly: Control = assembly_script.new()
	assembly.name = "Assembly"
	modal_layer.add_child(assembly)
	assembly.setup(self)

# ==================== 10. 古裂标本匣 / 铃的黑市奇珍摊 / 结算 ====================
func show_chest_modal(summary: Dictionary) -> void:
	_clear(modal_layer)
	comms_layer.visible = false
	modal_layer.add_child(CavernModalShade.new(Color("#241b13"), 0.88))

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(center)

	var rewards: Array = summary.get("rewards", [])
	var has_evo := false
	for rline in rewards:
		if "蜕变" in str(rline) or "超武" in str(rline):
			has_evo = true
			break

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(560, 392)
	box.add_theme_stylebox_override("panel", _obsidian_card_style(has_evo, false, 32, 28))
	center.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	box.add_child(v)

	var icon_center := CenterContainer.new()
	icon_center.add_child(_bare_icon_view(Folio.texture("coffer"), 64))
	v.add_child(icon_center)

	var title_l := _lbl("古裂标本匣启封", 27, SPOT_GOLD if has_evo else STARK_IVORY)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title_l)

	v.add_child(BoneFlourishRule.new(Color("#e8a88e", 0.72) if has_evo else Color(0.88, 0.85, 0.78, 0.45), 186.0, 18.0))

	var list_inset := PanelContainer.new()
	list_inset.add_theme_stylebox_override("panel", _obsidian_inset_style(has_evo, 18, 14))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	for line in rewards:
		var rl := _lbl("·   " + str(line), 17, SPOT_GOLD if has_evo else STARK_IVORY, true)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv.add_child(rl)
	list_inset.add_child(lv)
	v.add_child(list_inset)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)

	var ok := Button.new()
	ok.text = "收下并继续  [Space / Enter]"
	ok.custom_minimum_size = Vector2(0, 50)
	_style_plate_button(ok, true, 24)
	ok.pressed.connect(func():
		refresh_segment_strip()
		game.close_modal()
	)
	v.add_child(ok)

func show_shop_modal(offers: Array) -> void:
	_clear(modal_layer)
	comms_layer.visible = false
	modal_layer.add_child(CavernModalShade.new(Color("#1b211d"), 0.88))

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(center)

	var stage := VBoxContainer.new()
	stage.custom_minimum_size = Vector2(1060, 548)
	stage.add_theme_constant_override("separation", 18)
	center.add_child(stage)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	top.add_child(_portrait_frame("ling", Vector2(88, 88), SPOT_MOSS))

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 5)
	tv.add_child(_lbl("暗道奇珍摊 · 逃亡商贩 铃", 26, STARK_IVORY))
	tv.add_child(_lbl("「只做一锤子买卖，挑完一件我就钻暗缝溜走！」", 15, META_STONE))
	top.add_child(tv)

	var coin_row := HBoxContainer.new()
	coin_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_row.add_theme_constant_override("separation", 8)
	coin_row.add_child(_bare_icon_view(Folio.texture("coin"), 24))
	coin_row.add_child(_lbl("持有 %d 铜币" % int(game.run.copper_earned), 18, SPOT_GOLD))
	top.add_child(coin_row)
	stage.add_child(top)

	stage.add_child(BoneFlourishRule.new(Color(0.88, 0.85, 0.78, 0.48), 260.0, 16.0))

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 22)
	stage.add_child(row)

	var lot_names := ["暗道奇珍 · 壹", "暗道奇珍 · 贰", "暗道奇珍 · 叁"]
	for i in offers.size():
		var o: Dictionary = offers[i]
		var cost: int = int(o.cost)
		var can_buy: bool = int(game.run.copper_earned) >= cost and not bool(o.get("disabled", false))
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st_rest := _obsidian_card_style(false, false, 24, 22)
		var st_hover := _obsidian_card_style(false, true, 24, 22)
		card.add_theme_stylebox_override("panel", st_rest)
		card.mouse_entered.connect(func(): if can_buy: card.add_theme_stylebox_override("panel", st_hover))
		card.mouse_exited.connect(func(): card.add_theme_stylebox_override("panel", st_rest))
		row.add_child(card)
		_bind_card_lift(card, 1.022)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 10)
		card.add_child(cv)

		var meta_bar := HBoxContainer.new()
		var lot_l := _lbl(str(lot_names[i % lot_names.size()]), 13, META_STONE)
		lot_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_bar.add_child(lot_l)
		meta_bar.add_child(_lbl("%d 铜币" % cost, 14, SPOT_GOLD if can_buy else SPOT_VERMILION_LIGHT))
		cv.add_child(meta_bar)

		cv.add_child(_lbl(str(o.title), 20, STARK_IVORY if can_buy else META_STONE, true))
		cv.add_child(BoneFlourishRule.new(Color(0.88, 0.85, 0.78, 0.34), 148.0, 14.0))

		var dl := _lbl(str(o.desc), 15, BODY_STONE if can_buy else META_STONE, true)
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(dl)

		var buy := Button.new()
		buy.text = "购入奇珍 (%d 铜币)" % cost
		buy.custom_minimum_size = Vector2(0, 48)
		_style_plate_button(buy, can_buy, 20)
		buy.disabled = not can_buy
		buy.pressed.connect(func(): game.buy_shop_offer(i))
		cv.add_child(buy)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	var b_close := Button.new()
	b_close.text = "先不交易，继续探索  [ESC]"
	b_close.custom_minimum_size = Vector2(272, 46)
	_style_plate_button(b_close, false, 22)
	b_close.pressed.connect(func(): game.close_shop_modal())
	foot.add_child(b_close)
	stage.add_child(foot)

func show_result(did_win: bool, summary: Dictionary) -> void:
	_clear(modal_layer)
	hud_layer.visible = false
	if summary.get("survival",false):
		comms_layer.visible = false
		comms_queue.clear()
		_clear(comms_layer)
	modal_layer.add_child(CavernModalShade.new(Color("#241d15") if did_win else Color("#211211"), 0.92))

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(708, 504)
	box.add_theme_stylebox_override("panel", _obsidian_card_style(not did_win, false, 34, 28))
	center.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	box.add_child(v)

	var title_l := _lbl("淘汰铜窟 · 裁断突破" if did_win else "蜕壳中断 · 撤回暗巢", 32, SPOT_GOLD if did_win else STARK_IVORY)
	if summary.get("survival",false):
		title_l.text = "守住铜窟  ·  30:00" if did_win else "铜窟失守  ·  撤回暗巢"
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title_l)

	var sub_l := _lbl("钳姬 09 轰然倒塌，铜窟四象封锁链已彻底崩解！" if did_win else "穗已将你拖回暗巢深处，本局搜刮的铜币已悉数带回。", 15, META_STONE, true)
	if summary.get("survival",false):
		sub_l.text = "潮声退去。你活过了整整三十分钟，带着战利品返回暗巢。" if did_win else summary.advice
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub_l)

	v.add_child(BoneFlourishRule.new(Color(0.92, 0.88, 0.80, 0.56) if did_win else Color("#e8a88e", 0.62), 220.0, 18.0))

	var mins: int = int(float(summary.elapsed) / 60.0)
	var secs: int = int(float(summary.elapsed)) % 60
	var source: String = str(summary.get("last_foe", ""))
	var detail := "主动施放 %d 次" % int(summary.get("casts", 0))
	if not did_win and not source.is_empty():
		detail = "致命一击  " + source

	var stats_inset := PanelContainer.new()
	stats_inset.add_theme_stylebox_override("panel", _obsidian_inset_style(not did_win, 20, 16))
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)

	var l1 := _lbl("%s   ·   破柱 %d / 4   ·   %s" % [str(summary.get("scheme", "猛烈")).left(10), int(summary.get("seals", 0)), detail], 18, SPOT_GOLD if did_win else SPOT_VERMILION_LIGHT)
	if summary.get("survival",false):
		l1.text = "击败首领 %d 只   ·   突破 %d 组   ·   %s" % [summary.bosses, summary.links, detail]
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(l1)

	var l2 := _lbl("存活 %02d:%02d   ·   等级 Lv.%d   ·   虫潮峰值 %d 只" % [mins, secs, int(summary.get("level", 1)), int(summary.get("peak", 0))], 17, STARK_IVORY)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(l2)

	var l3 := _lbl("击杀虫群 %d   ·   破壁矿岩 %d   ·   体节数 %d" % [int(summary.get("kills", 0)), int(summary.get("walls_broken", 0)), int(summary.get("segments", 1))], 16, BODY_STONE)
	l3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(l3)
	if summary.get("survival",false) and summary.links > 0:
		var combos := _lbl(summary.breakthroughs, 15, SPOT_MOSS, true)
		combos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sv.add_child(combos)
		if summary.link_casts > 0:
			var record := _lbl(summary.link_record, 16, STARK_IVORY)
			record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sv.add_child(record)

	if int(summary.get("discoveries", 0)) > 0:
		var l4 := _lbl("岩层发现 %d 处   ·   遗迹种类 %d / 4" % [int(summary.discoveries), int(summary.discovery_types)], 16, SPOT_MOSS)
		l4.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sv.add_child(l4)
	if int(summary.get("caches", 0)) + int(summary.get("hives", 0)) > 0:
		var l5 := _lbl("藏金窟 %d 处 (开箱 %d 次)   ·   虫巢 %d 处 (王浆 %d 份)" % [int(summary.caches), int(summary.cache_boxes), int(summary.hives), int(summary.nectars)], 16, SPOT_MOSS)
		l5.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sv.add_child(l5)

	stats_inset.add_child(sv)
	v.add_child(stats_inset)

	var hrow := HBoxContainer.new()
	hrow.alignment = BoxContainer.ALIGNMENT_CENTER
	hrow.add_theme_constant_override("separation", 8)
	hrow.add_child(_bare_icon_view(Folio.texture("coin"), 24))
	hrow.add_child(_lbl("带回铜币 +%d（暗巢总储备 %d 铜币）" % [int(summary.get("copper", 0)), int(game.save_data.copper)], 19, SPOT_GOLD))
	v.add_child(hrow)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 20)
	var b1 := Button.new()
	b1.text = "返回暗巢强化"
	b1.custom_minimum_size = Vector2(236, 50)
	_style_plate_button(b1, false, 22)
	b1.pressed.connect(game.show_hub.bind(true))
	var b2 := Button.new()
	b2.name = "RetryRun"
	b2.text = "再守一局" if summary.get("survival",false) else "立刻再战第 1 关"
	b2.custom_minimum_size = Vector2(236, 50)
	_style_plate_button(b2, true, 22)
	b2.pressed.connect(game.start_chapter_1.bind(0,bool(summary.get("survival",false))))
	btns.add_child(b1)
	btns.add_child(b2)
	v.add_child(btns)

func clear_modal() -> void:
	_clear(modal_layer)
	comms_layer.visible = true

# ==================== 11. 剧情通讯：深煤黑极简微边铭牌 ====================
func enqueue_dialogue(beat_id: String, blocking: bool) -> void:
	var lines := Story.beat(beat_id)
	if lines.is_empty():
		return
	if blocking and not comms_blocking:
		comms_queue.clear()
	for entry in lines:
		comms_queue.append(entry)
	comms_blocking = comms_blocking or blocking
	if comms_blocking and game.run != null:
		game.run.paused = true
	_render_current_dialogue()

func _render_current_dialogue() -> void:
	_clear(comms_layer)
	if comms_queue.is_empty():
		comms_blocking = false
		comms_timer = 0.0
		if game != null and game.has_method("sync_pause_state"):
			game.sync_pause_state()
		return
	var cur: Dictionary = comms_queue[0]
	var spk: Dictionary = Story.speaker(str(cur.speaker))
	comms_timer = 0.0 if comms_blocking else 4.5

	var spk_col := Color(spk.color)
	var panel := PanelContainer.new()
	panel.name = "SpecimenCommsCard"
	if comms_blocking:
		comms_layer.add_child(CavernModalShade.new(Color(spk_col.darkened(0.75)), 0.74))
		panel.set_anchors_preset(Control.PRESET_CENTER)
		panel.offset_left = -404
		panel.offset_top = -128
		panel.offset_right = 404
		panel.offset_bottom = 128
	else:
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		panel.offset_left = -416
		panel.offset_top = 76
		panel.offset_right = -18
		panel.offset_bottom = 178

	var rim_c := Color(spk_col.lerp(STARK_IVORY, 0.45), 0.34 if comms_blocking else 0.20)
	panel.add_theme_stylebox_override("panel", SleekObsidianStyle.new(
		Color(SOOT_CARD, 0.95 if comms_blocking else 0.90),
		rim_c,
		20 if comms_blocking else 14,
		16 if comms_blocking else 12,
		true
	))
	comms_layer.add_child(panel)

	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE if not comms_blocking else Control.MOUSE_FILTER_PASS
	h.add_theme_constant_override("separation", 16 if comms_blocking else 12)
	panel.add_child(h)
	h.add_child(_portrait_frame(str(cur.speaker), Vector2(108, 108) if comms_blocking else Vector2(68, 68), spk_col))

	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE if not comms_blocking else Control.MOUSE_FILTER_PASS
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 5)

	v.add_child(_lbl("%s  ·  %s" % [str(spk.name), str(spk.title)], 15 if comms_blocking else 12, spk_col.lerp(STARK_IVORY, 0.32)))

	var body := _lbl(str(cur.line), 17 if comms_blocking else 14, STARK_IVORY, true)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)

	if comms_blocking:
		var foot := HBoxContainer.new()
		foot.alignment = BoxContainer.ALIGNMENT_END
		var cont := Button.new()
		cont.text = "继续  [Space / Enter]"
		cont.custom_minimum_size = Vector2(228, 44)
		_style_plate_button(cont, true, 22)
		cont.pressed.connect(advance_dialogue)
		foot.add_child(cont)
		v.add_child(foot)
	h.add_child(v)

func advance_dialogue() -> bool:
	if comms_queue.is_empty():
		return false
	comms_queue.pop_front()
	_render_current_dialogue()
	return true
