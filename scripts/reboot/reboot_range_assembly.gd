extends "res://scripts/reboot/reboot_mount_board.gd"
## 试验场自由挂载：极简深黑骨墨风（无框暗穴展台 + #121312 黑曜石详情与 36 格深黑标本匣，零米黄纸卡、零几何线框）。
const RangeRun = preload("res://scripts/reboot/reboot_range.gd")
const Recipe = preload("res://scripts/reboot/reboot_range_recipe.gd")
const Centipede = preload("res://scripts/reboot/reboot_centipede.gd")

const FIELD := Rect2(36, 116, 942, 446)
const DOSSIER := Rect2(996, 116, 416, 272)

var panel
var studio_backdrop: Control
var library: Array[Dictionary] = []
var rank_buttons: Array[Button] = []
var apply_button: Button
var clear_button: Button
var cancel_button: Button
var center_btn: Button
var active_slot := 0
var recipe := Recipe.new(true)

func open(owner_panel):
	panel = owner_panel
	ui = panel.game.ui
	cent = Centipede.new()
	cent.segments = panel.preview.edit_pieces()
	name = "RangeAssembly"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Guide.page(self)
	studio_backdrop = _layer(Rect2(0, 0, 1440, 900), _draw_studio_workbench)
	Guide.label(self, "自由挂载", Rect2(44, 28, 174, 58), 34, IVORY_TEXT)
	capacity = Guide.label(self, "", Rect2(226, 37, 198, 42), 21, GOLD)
	Guide.label(self, "同名可重复挂载   ·   自动配齐蜕变被动", Rect2(444, 40, 396, 40), 16, STONE_MUTED)
	clear_button = Print.button(self, "清空", Rect2(856, 30, 120, 54), _clear_all, false, 18)
	style_bone_button(clear_button, "strip_dark", false, 20, 8)
	cancel_button = Print.button(self, "取消  Esc", Rect2(988, 30, 164, 54), cancel, false, 18)
	style_bone_button(cancel_button, "strip_dark", false, 20, 8)
	apply_button = Print.button(self, "开始试招  [E]", Rect2(1166, 30, 238, 54), apply, true, 21)
	style_bone_button(apply_button, "strip_crimson", true, 20, 8)
	_build_field()
	for g in recipe.glyphs:
		g.set_meta("bare_icon", true)
	recipe.position = Vector2(1008, 307)
	add_child(recipe)
	Guide.label(self, "选中体节的等级", Rect2(1008, 398, 360, 32), 17, STONE_MUTED)
	for i in RangeRun.EVOLVED:
		var label := "★ 蜕变" if i == RangeRun.EVOLVED - 1 else "Lv.%d" % (i + 1)
		var width := 87 if i == RangeRun.EVOLVED - 1 else 56
		var rb: Button = panel._button(self, label, Rect2(1008 + i * 61, 437, width, 44), _rank.bind(i + 1), 16)
		rb.set_meta("bone_kind", "obsidian_crimson" if i == RangeRun.EVOLVED - 1 else "obsidian_pill")
		rank_buttons.append(rb)
	use_button = panel._button(self, "卸下此节   Del", Rect2(1008, 498, 392, 50), _remove, 18)
	Guide.label(self, "武器库", Rect2(40, 578, 150, 36), 22, IVORY_TEXT)
	Guide.label(self, "点击追加到尾端   ·   拖到标本针插入   ·   拖到已有体节替换", Rect2(256, 580, 1140, 34), 16, STONE_MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var column := 0
	for family in Catalog.FAMILIES:
		var group: Dictionary = Catalog.FAMILIES[family]
		var left := 36.0 + column * 229
		Guide.label(self, group.name, Rect2(left + 4, 622, 104, 28), 17, group.color)
		Guide.label(self, "★ 蜕变", Rect2(left + 118, 623, 88, 28), 14, GOLD)
		for id in panel.preview.ids:
			if Catalog.weapon_info(id).family == family:
				library.append(RangeRun.piece(id, Catalog.MAX_WEAPON_LEVEL))
				library.append(RangeRun.piece(id, RangeRun.EVOLVED))
		column += 1
	overlay = _layer(Rect2(0, 0, 1440, 900), _draw_library)
	_fit()
	_select("body", panel.preview.slot)

func _build_field():
	field = _layer(FIELD, _draw_body)
	field.clip_contents = true
	Guide.label(self, "拖动体节调整顺序   ·   滚轮缩放   ·   拖动空白移动   ·   右键取消", Rect2(54, 124, 768, 30), 15, STONE_MUTED)
	center_btn = Print.button(self, "居中", Rect2(860, 121, 102, 40), _fit, false, 16)
	style_bone_button(center_btn, "strip_dark", false, 18, 6)
	hint = Guide.label(self, "", Rect2(54, 518, 906, 34), 17, GOLD)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title = Guide.label(self, "", Rect2(1018, 128, 372, 38), 23, IVORY_TEXT)
	details = Guide.label(self, "", Rect2(1018, 172, 372, 118), 14, IVORY_TEXT)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.clip_text = false
	details.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	details.add_theme_constant_override("line_spacing", 2)

func _draw_studio_workbench() -> void:
	var c := studio_backdrop
	draw_flourish(c, Vector2(720, 102), 420.0, Color(1, 1, 1, 0.44))
	var cur: Dictionary = _item(selected)
	var is_evo: bool = not cur.is_empty() and str(cur.get("evolved", "")) != ""
	var fill := Color(CHARRED_CRIMSON, 0.94) if is_evo else Color(OBSIDIAN_PANEL, 0.94)
	var rim := Color(CRIMSON_RIM, 0.50) if is_evo else BONE_HAIRLINE
	draw_obsidian_panel(c, DOSSIER, fill, rim, 0.34)
	c.draw_line(Vector2(1016, 298), Vector2(1392, 298), Color(0.88, 0.85, 0.78, 0.10), 1.0)
	draw_flourish(c, Vector2(720, 566), 440.0, Color(1, 1, 1, 0.34))

func _redraw():
	if is_instance_valid(studio_backdrop):
		studio_backdrop.queue_redraw()
	super._redraw()

func _draw_body():
	super._draw_body()

func _draw_caption(body: Dictionary, pos: Vector2, i: int, seg: Dictionary, spacing: float):
	var c := field
	var col := Catalog.weapon_color(seg)
	var zone: Dictionary = Catalog.ZONE_META[cent.segment_zone(i)]
	var px := clampi(int(spacing / 5.2), 12, 17)
	var top_mark := pos - Vector2(0, minf(zoom * 56.0, 124.0))
	_text(c, top_mark, "%02d · %s" % [i + 1, zone.short], px, zone.color, spacing)
	if selected == body or _can(selected, body):
		var dart_at := top_mark - Vector2(0, 31.0)
		Icons.Parts.fit(c, "dart", dart_at + Vector2(0, 1.5 * sin(display_clock * 4.2)),
			clampf(24.0 * zoom, 20.0, 30.0), display_clock, PI * 0.5, GOLD if selected != body else Color.WHITE)
	var foot := pos + Vector2(0, zoom * 51.0 + 16.0)
	_text(c, foot, Catalog.weapon_display_name(seg), px, GOLD if selected == body else IVORY_TEXT, spacing)
	_text(c, foot + Vector2(0, 21), "Lv.%d" % seg.level if seg.evolved == "" else "★ 超武", 14, col, spacing)
	if selected == body:
		draw_flourish(c, foot + Vector2(0, 30), minf(64.0, spacing * 0.70), Color(IVORY_TEXT, 0.85))

func _draw_mount_point(pos: Vector2, hot: bool):
	var r := clampf(zoom * 9, 11, 17)
	if hot:
		field.draw_circle(pos, r * 1.15, Color(GOLD, 0.20))
	Folio.fit(field, "needle", pos, 2.5 * r, PI * 0.5 + 0.05 * sin(display_clock * 6 + pos.x), GOLD.lightened(0.25) if hot else Color(1, 0.96, 0.86, 0.84))

func library_rect(i: int) -> Rect2:
	var col := floori(float(i) / 6.0)
	var row := floori(float(i % 6) / 2.0)
	return Rect2(36 + col * 229 + (i % 2) * 113, 660 + row * 72, 109, 63)

func _item(data: Dictionary) -> Dictionary:
	if data.get("kind") == "library":
		return library[data.index]
	return super._item(data)

func _hit(at: Vector2, source: Dictionary = {}) -> Dictionary:
	if FIELD.has_point(at):
		return super._hit(at, source)
	for i in library.size():
		if library_rect(i).has_point(at):
			return {"kind": "library", "index": i}
	return {}

func _can(src: Dictionary, dest: Dictionary) -> bool:
	if src.get("kind") == "library":
		return dest.get("kind") == "body" or (dest.get("kind") == "gap" and cent.segments.size() < Catalog.MAX_SEGMENTS)
	return dest.get("kind") == "gap" and super._can(src, dest)

func _drag_hint() -> String:
	if _can(pressed, target):
		if target.kind == "body":
			return "松开替换第 %d 节" % (target.index + 1)
		return "松开挂载"
	return "拖到体节上替换，或拖到标本针插入"

func _click_item(src: Dictionary):
	if src.kind == "library":
		_place(src, {"kind": "gap", "index": cent.segments.size()})
	else:
		_select("body", src.index)

func _place(src: Dictionary, dest: Dictionary):
	if not _can(src, dest):
		_select("body", active_slot)
		if cent.segments.size() == Catalog.MAX_SEGMENTS and src.kind == "library":
			hint.text = "已挂满 10 节。拖到已有体节替换，或先卸下一节。"
		return
	var idx: int = dest.index
	if src.kind == "library":
		var piece: Dictionary = _item(src).duplicate()
		if dest.kind == "gap":
			cent.segments.insert(idx, piece)
			_fit()
		else:
			cent.segments[idx] = piece
	else:
		var moved: Dictionary = cent.segments.pop_at(src.index)
		idx -= int(src.index < idx)
		cent.segments.insert(idx, moved)
	_select("body", idx)

func _select(kind: String, index: int):
	var n: int = cent.segments.size()
	if kind == "body" and n > 0:
		active_slot = clampi(index, 0, n - 1)
		selected = {"kind": "body", "index": active_slot}
	elif kind == "library":
		selected = {"kind": kind, "index": index}
	else:
		selected = {}
	var item := _item(selected)
	recipe.show_weapon(item.get("id", ""))
	var on_body: bool = selected.get("kind") == "body"
	capacity.text = "武器节  %d / %d" % [n, Catalog.MAX_SEGMENTS]
	apply_button.disabled = n == 0
	clear_button.disabled = n == 0
	use_button.disabled = not on_body
	hint.text = "点击下方武器即可挂载，选中体节后按 1 – 5 调级，按 6 蜕变。"
	var rank := 0
	if item.is_empty():
		title.text = "选择武器"
		title.add_theme_color_override("font_color", IVORY_TEXT)
		details.text = "从下方选取普通武器或蜕变超武。\n普通武器默认满级，每节都可以单独调级。"
	else:
		var evolved: bool = item.evolved != ""
		rank = RangeRun.EVOLVED if evolved else item.level
		title.text = "%s   %s" % [Catalog.weapon_display_name(item), "★ 蜕变" if evolved else "Lv.%d" % rank]
		title.add_theme_color_override("font_color", GOLD if evolved else IVORY_TEXT)
		var info := Catalog.weapon_info(item.id)
		details.text = ""
		if on_body:
			var zone: Dictionary = Catalog.ZONE_META[cent.segment_zone(active_slot)]
			details.text = "第 %d 节 · %s · 共振 +%d%%\n%s\n" % [active_slot + 1, zone.title, roundi(cent.adjacent_resonance_bonus(active_slot) * 100), zone.desc]
		details.text += Catalog.evolution_info(item.evolved).desc.trim_prefix("【蜕变超武】") if evolved else info.desc
	details.add_theme_color_override("font_color", Color("dfdAD0"))
	for i in rank_buttons.size():
		rank_buttons[i].disabled = not on_body
		panel._paint(rank_buttons[i], rank == i + 1, GOLD)
	_redraw()

func _rank(rank: int):
	if selected.get("kind") == "body" and not dragging:
		cent.segments[active_slot] = RangeRun.piece(cent.segments[active_slot].id, rank)
		_select("body", active_slot)

func _remove():
	if selected.get("kind") == "body" and not dragging:
		cent.segments.remove_at(active_slot)
		_fit()
		_select("body", active_slot)

func _clear_all():
	cent.segments.clear()
	active_slot = 0
	_fit()
	_select("", -1)

func apply():
	if dragging:
		return
	if panel.preview.apply_loadout(cent.segments, active_slot):
		panel.finish_assembly(true)
	else:
		hint.text = "请先挂载至少一把武器。"

func cancel():
	panel.finish_assembly(false)

func handle_key(key: Key):
	match key:
		KEY_E, KEY_ENTER: apply()
		KEY_ESCAPE:
			if dragging:
				_reset_gesture()
				_select("body", active_slot)
			else:
				cancel()
		KEY_DELETE, KEY_BACKSPACE: _remove()
		KEY_LEFT, KEY_RIGHT:
			if not cent.segments.is_empty() and not dragging:
				_select("body", posmod(active_slot + (1 if key == KEY_RIGHT else -1), cent.segments.size()))
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6: _rank(key - KEY_1 + 1)

func _draw_library():
	var c := overlay
	for i in library.size():
		var item := library[i]
		var rect := library_rect(i)
		var evo: bool = item.evolved != ""
		var hot := rect.has_point(pointer)
		var on: bool = (pressed.get("kind") == "library" and pressed.index == i) or (selected.get("kind") == "library" and selected.index == i)
		var lift := Vector2(0.0, -2.0 if (hot or on) else 0.0)
		var cell := Rect2(rect.position + lift, rect.size)
		var fill := Color(CHARRED_CRIMSON, 0.96) if evo else Color("181a17" if (hot or on) else "131413", 0.95)
		var rim := (Color(CRIMSON_RIM, 0.88 if (hot or on) else 0.44) if evo
			else (BONE_ACTIVE if (hot or on) else BONE_HAIRLINE))
		draw_obsidian_panel(c, cell, fill, rim, 0.34 if (hot or on) else 0.20)
		_icon(c, cell.position + Vector2(54.5, 20.5), 33.0, item)
		if evo:
			_text(c, cell.position + Vector2(96.0, 17.0), "★", 11, GOLD, 20)
		_text(c, cell.position + Vector2(54.5, 53.5), Catalog.weapon_display_name(item), 14, GOLD if evo else IVORY_TEXT, 102)
	if dragging:
		_drag_icon(c)

func _gui_input(event: InputEvent):
	super._gui_input(event)
	if event is InputEventMouseMotion and not dragging:
		overlay.queue_redraw()
