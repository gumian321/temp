extends "res://scripts/reboot/reboot_mount_board.gd"
## 暂停整备界面：与战斗主界面统一为极简深黑骨墨风（#121312 哑光黑曜石底 + 纯白粉笔木刻图标 + 骨纹分割线，零米黄纸卡、零几何线框）。
const Menu = preload("res://scripts/reboot/reboot_menu.gd")
const Notes = preload("res://scripts/reboot/reboot_field_notes.gd")
const FIELD := Rect2(54, 150, 1332, 332)
const DOSSIER := Rect2(54, 494, 546, 298)
const RECIPE_INSET := Rect2(76, 668, 502, 46)
const SHELF := Rect2(647, 576, 729, 199)

var backdrop: Control
var auto_button: Button
var bag_count: Button
var passives_tab: Button
var passive_list: Control
var empty: Label
var focus_icon: TextureRect
var subtitle: Label
var more_button: Button
var alternate: Button
var center_button: Button
var note: Label
var evo_icons: Array[TextureRect] = []
var show_bonus := false
var replacing := false

func setup(owner_ui):
	ui = owner_ui
	cent = ui.game.run.centipede
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Guide.page(self)
	backdrop = _layer(Rect2(0, 0, 1440, 900), _draw_workbench)
	Menu.label(self, "装备", Rect2(58, 22, 110, 66), 39, IVORY_TEXT)
	Menu.label(self, "已暂停", Rect2(168, 36, 130, 44), 19, STONE_MUTED)
	var gains: String = cent.treasure.summary()
	if not gains.is_empty():
		var short := gains.replace("   ·   ", "    ")
		var summary := Menu.label(self, "本局探宝    " + short, Rect2(314, 28, 780, 58), 16, GOLD)
		summary.name = "TreasureSummary"
		summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var resume_btn := Menu.button(self, "ResumeButton", "继续战斗   E", Rect2(1118, 24, 266, 64), ui.game.close_pause, 22, IVORY_TEXT)
	style_bone_button(resume_btn, "strip_crimson", true, 22, 8)
	capacity = Menu.label(self, "", Rect2(58, 116, 220, 38), 19, IVORY_TEXT)
	hint = Menu.label(self, "", Rect2(298, 116, 844, 38), 18, GOLD)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	field = _layer(FIELD, _draw_body)
	field.clip_contents = true
	center_button = Menu.button(self, "CenterButton", "居中", Rect2(1254, 115, 130, 42), _fit, 17, IVORY_TEXT)
	style_bone_button(center_button, "strip_dark", false, 20, 8)
	_build_inspector()
	_build_shelf()
	var help_btn := Menu.button(self, "HelpButton", "玩法说明", Rect2(54, 818, 158, 52), ui.show_help, 18, IVORY_TEXT)
	style_bone_button(help_btn, "strip_dark", false, 20, 8)
	var bloom_btn := Menu.button(self, "BloomMode", "", Rect2(226, 818, 196, 52), ui.game.cycle_bloom, 17, IVORY_TEXT)
	style_bone_button(bloom_btn, "strip_dark", false, 20, 8)
	ui.game.bind_bloom_button(bloom_btn)
	var notes_btn := Menu.button(self, "NotesButton", "本局记录", Rect2(436, 818, 166, 52), _show_notes, 18, IVORY_TEXT)
	style_bone_button(notes_btn, "strip_dark", false, 20, 8)
	if ui.game.run.survival != null:
		var links := Menu.button(self, "Breakthrough", "组合突破   C", Rect2(616,818,190,52), ui.game.open_survival_guide, 18, IVORY_TEXT)
		style_bone_button(links, "strip_dark", false, 20, 8)
		var map := Menu.button(self, "ExploredMap", "探索地图   M", Rect2(819,818,169,52), ui.game.open_survival_guide.bind("map"), 17, IVORY_TEXT)
		style_bone_button(map, "strip_dark", false, 20, 8)
	var coin_view := Menu.icon(self, "coin", Vector2(1016, 830), 28)
	coin_view.set_meta("bare_icon", true)
	Menu.label(self, "%d 铜币" % ui.game.run.copper_earned, Rect2(1052, 818, 146, 52), 19, GOLD)
	var retreat_btn := Menu.button(self, "RetreatButton", "撤回暗巢", Rect2(1212, 818, 172, 52), ui.confirm_retreat, 18, IVORY_TEXT)
	style_bone_button(retreat_btn, "strip_dark", false, 20, 8)
	overlay = _layer(Rect2(0, 0, 1440, 900), _draw_bag)
	_fit()
	_select_default()

func _show_notes():
	var page := Notes.new()
	ui.modal_layer.add_child(page)
	page.setup(ui.game)
	page.open(self)

func _build_inspector():
	focus_icon = Menu.icon(self, "saddle", Vector2(78, 514), 74)
	focus_icon.set_meta("bare_icon", true)
	title = Menu.label(self, "", Rect2(166, 510, 256, 38), 27, IVORY_TEXT)
	subtitle = Menu.label(self, "", Rect2(166, 550, 408, 26), 15, STONE_MUTED)
	more_button = Menu.button(self, "DetailsButton", "加成与蜕变", Rect2(426, 511, 152, 40), _toggle_details, 16, IVORY_TEXT)
	style_bone_button(more_button, "obsidian_pill", false, 14, 6)
	details = Menu.label(self, "", Rect2(78, 586, 498, 80), 17, IVORY_TEXT)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	details.clip_text = false
	details.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	details.add_theme_constant_override("line_spacing", 2)
	for x_pos: float in [84.0, 210.0, 340.0]:
		var glyph: TextureRect = Icons.view(null, 28)
		glyph.set_meta("bare_icon", true)
		glyph.position = Vector2(x_pos, 677.0)
		glyph.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(glyph)
		evo_icons.append(glyph)
	use_button = Menu.button(self, "UseButton", "", Rect2(76, 724, 242, 52), _use_selected, 19, IVORY_TEXT)
	style_bone_button(use_button, "strip_crimson", true, 20, 8)
	alternate = Menu.button(self, "AlternateButton", "", Rect2(336, 724, 242, 52), _alternate_action, 18, IVORY_TEXT)
	style_bone_button(alternate, "strip_dark", false, 20, 8)
	note = Menu.label(self, "", Rect2(78, 724, 496, 52), 17, STONE_MUTED)

func _build_shelf():
	bag_count = Menu.button(self, "BagTab", "", Rect2(647, 504, 178, 50), _show_passives.bind(false), 20)
	passives_tab = Menu.button(self, "PassiveTab", "被动  %d / %d" % [cent.passives.size(), Catalog.MAX_PASSIVES],
		Rect2(838, 504, 170, 50), _show_passives.bind(true), 20)
	passives_tab.visible = not cent.passives.is_empty()
	auto_button = Menu.button(self, "AutoAssembly", "", Rect2(1168, 504, 208, 48), _toggle_auto, 18, IVORY_TEXT)
	empty = Menu.label(self, "", Rect2(SHELF.position + Vector2(0, 26), SHELF.size - Vector2(0, 52)), 19, STONE_MUTED)
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.add_theme_constant_override("line_spacing", 10)
	passive_list = Control.new()
	passive_list.position = SHELF.position
	passive_list.size = SHELF.size
	passive_list.mouse_filter = MOUSE_FILTER_IGNORE
	passive_list.draw.connect(_draw_passive_tray)
	add_child(passive_list)
	var i := 0
	for pid in cent.passives:
		var info := Catalog.passive_info(pid)
		var pos := Vector2((i % 3) * 244, floori(float(i) / 3.0) * 102)
		var p_icon := Menu.icon(passive_list, pid, pos + Vector2(14, 19), 50)
		p_icon.set_meta("bare_icon", true)
		var line := Menu.label(passive_list, "%s\n%d / %d 级" % [info.name, cent.passives[pid], Catalog.MAX_PASSIVE_LEVEL],
			Rect2(pos + Vector2(74, 10), Vector2(152, 66)), 17, IVORY_TEXT)
		line.mouse_filter = MOUSE_FILTER_PASS
		line.tooltip_text = str(info.desc).get_slice("（", 0).trim_suffix("。")
		i += 1
	_show_passives(false)

func _draw_passive_tray() -> void:
	var idx := 0
	var keys: Array = cent.passives.keys()
	for slot_i in Catalog.MAX_PASSIVES:
		var pos := Vector2((slot_i % 3) * 244, floori(float(slot_i) / 3.0) * 102)
		var cell := Rect2(pos, Vector2(236, 92))
		if idx < keys.size():
			var pid: String = keys[idx]
			var lv: int = cent.passives[pid]
			draw_obsidian_panel(passive_list, cell, Color(OBSIDIAN_CELL, 0.94), BONE_HAIRLINE, 0.28)
			for pip_k in Catalog.MAX_PASSIVE_LEVEL:
				var pip_at := cell.position + Vector2(80.0 + float(pip_k) * 13.0, 74.0)
				passive_list.draw_circle(pip_at, 2.8 if pip_k < lv else 2.0,
					IVORY_TEXT if pip_k < lv else Color(STONE_MUTED, 0.24))
			idx += 1
		else:
			passive_list.draw_rect(cell, Color(OBSIDIAN_DEEP, 0.52))

func _style_drawer_tabs(passives_on: bool) -> void:
	style_bone_button(bag_count, "bare_tab", not passives_on, 16, 6)
	style_bone_button(passives_tab, "bare_tab", passives_on, 16, 6)

func _show_passives(active: bool):
	passive_list.visible = active
	auto_button.visible = not active
	empty.visible = not active and cent.reserve.is_empty()
	_style_drawer_tabs(active)
	if is_instance_valid(overlay):
		if active and selected.get("kind") == "bag":
			_select("body", 0)
		elif not active and not cent.reserve.is_empty():
			_select("bag", cent.reserve.size() - 1)
		_redraw()

func _select_default():
	if not cent.reserve.is_empty():
		_select("bag", cent.reserve.size() - 1)
	else:
		_select("body", 0)

func _select(kind: String, index: int):
	if index < 0:
		_select_default()
		return
	if selected.get("kind") != kind or selected.get("index") != index:
		show_bonus = false
	replacing = false
	selected = {"kind": kind, "index": index}
	if kind == "bag" and passive_list.visible:
		passive_list.hide()
		auto_button.show()
		_style_drawer_tabs(false)
	_update_selection()

func _update_selection():
	var item := _item(selected)
	if item.is_empty():
		return
	var bag: bool = selected.kind == "bag"
	var count: int = cent.segments.size()
	var spare: int = cent.reserve.size()
	capacity.text = "已装备   %d / %d" % [count, Catalog.MAX_SEGMENTS]
	bag_count.text = "背包  %d / %d" % [spare, Catalog.RESERVE_CAPACITY]
	auto_button.text = "自动装备   " + ("开" if cent.auto_assembly else "关")
	style_bone_button(auto_button, "strip_dark", cent.auto_assembly, 20, 7)
	auto_button.tooltip_text = ("关闭后，新武器将留在背包里。" if cent.auto_assembly else
		"开启后立即装备背包里的武器，优先合成同名武器。")
	empty.text = ("新武器会自动装备，同名武器优先升级。" if cent.auto_assembly else
		"新武器会留在此处，点选即可装备。")
	empty.visible = not passive_list.visible and spare == 0 and not dragging
	var info: Dictionary = Catalog.weapon_info(item.id)
	var evo: Dictionary = Catalog.evolution_info(item.evolved)
	var is_evo: bool = not evo.is_empty()
	focus_icon.texture = Icons.for_segment(item)
	title.text = Catalog.weapon_display_name(item)
	title.add_theme_color_override("font_color", GOLD if is_evo else IVORY_TEXT)
	var level := "%d 级" % item.level if not is_evo else "★ 已蜕变"
	var location := "背包" if bag else "第 %d 节" % (selected.index + 1)
	var z_key: String = str(info.preferred_zone) if bag else str(cent.segment_zone(int(selected.index)))
	var z_meta: Dictionary = Catalog.ZONE_META[z_key]
	var z_txt := "%s段专精" % str(z_meta.short) if bag else str(z_meta.short) + "段"
	subtitle.text = "%s  ·  %s  ·  %s  ·  %s" % [location, level, Catalog.FAMILIES[item.family].name, z_txt]
	subtitle.add_theme_color_override("font_color", STONE_MUTED)
	more_button.text = "武器效果" if show_bonus else "加成与蜕变"
	style_bone_button(more_button, "obsidian_pill", show_bonus, 14, 6)
	details.add_theme_font_size_override("font_size", 14 if show_bonus else 15)
	details.add_theme_constant_override("line_spacing", 1 if show_bonus else 2)
	details.add_theme_color_override("font_color", IVORY_TEXT if not show_bonus else Color("dfdAD0"))
	details.text = str(info.desc) if not is_evo else str(evo.desc).trim_prefix("【蜕变超武】")
	var skill_line := "%s · %s Lv.%d    %s" % ["装上后右键" if bag else "右键", Catalog.active_name(item), cent.active_rank(item.id), Catalog.active_desc(item)]
	details.tooltip_text = skill_line + "\n主动 3 级   " + Catalog.active_mastery(item.id)
	if show_bonus:
		details.text = _bonus_text(item, info, bag)
	else:
		details.text += "\n" + skill_line
	_sync_formula_icons(info)
	hint.text = ""
	note.text = ""
	use_button.visible = true
	alternate.visible = false
	if bag:
		_bag_actions(item)
	else:
		_body_actions(count, spare)
	style_bone_button(use_button, "strip_dark" if selected.kind == "body" else "strip_crimson", true, 20, 8)
	note.visible = not note.text.is_empty()
	_redraw()

func _sync_formula_icons(info: Dictionary) -> void:
	if evo_icons.size() < 3 or info.is_empty():
		return
	var pas := Catalog.passive_info(info.evolve_passive)
	var target_evo := Catalog.evolution_info(info.evolve_id)
	var ids := [str(_item(selected).id), str(info.evolve_passive), str(info.evolve_id)]
	var entries := [info, pas, target_evo]
	for k in 3:
		evo_icons[k].texture = Icons.texture(ids[k])
		evo_icons[k].tooltip_text = "%s\n%s" % [entries[k].name, str(entries[k].desc).trim_prefix("【蜕变超武】")]

func _bonus_text(item: Dictionary, info: Dictionary, bag: bool) -> String:
	var lines := PackedStringArray()
	if bag:
		lines.append("推荐位置    " + Catalog.ZONE_META[info.preferred_zone].title)
	else:
		var zone: Dictionary = Catalog.ZONE_META[cent.segment_zone(selected.index)]
		lines.append("%s段    %s" % [zone.short, zone.desc])
		var bonus := roundi(cent.adjacent_resonance_bonus(selected.index) * 100)
		lines.append("相邻同系武器让射速提高 %d%%。" % bonus if bonus > 0 else "每相邻一把同系武器，射速提高 15%。")
	if item.evolved == "":
		var passive: String = Catalog.passive_info(info.evolve_passive).name
		var evolution: String = Catalog.evolution_info(info.evolve_id).name
		if Catalog.can_evolve(item, cent.passives) and not bag:
			lines.append("已满足条件，升级或开标本箱可蜕变为「%s」。" % evolution)
		else:
			lines.append("武器 %d 级 ＋ %s → %s" % [Catalog.MAX_WEAPON_LEVEL, passive, evolution])
	else:
		lines.append("已由「%s」蜕变，达到最高等级。" % info.name)
	return "\n".join(lines)

func _toggle_details():
	show_bonus = not show_bonus
	_update_selection()

func _body_actions(count: int, spare: int):
	use_button.visible = count > 1 and spare < Catalog.RESERVE_CAPACITY
	use_button.text = "收回背包"
	if count > 1 and spare >= Catalog.RESERVE_CAPACITY:
		note.text = "背包已满，可在背包里选武器换上。"
	if count > 1:
		hint.text = "拖动武器可以换位"
		var match_index := _merge_target()
		if match_index >= 0:
			alternate.visible = true
			note.text = ""
			var rank: int = maxi(int(_item(selected).level), int(cent.segments[match_index].level)) + 1
			alternate.text = "合成至 %d 级" % rank
			hint.text = "与第 %d 节合成后，身体会缩短一节" % (match_index + 1)

func _bag_actions(item: Dictionary):
	var full: bool = cent.segments.size() >= Catalog.MAX_SEGMENTS
	var merge := _merge_target()
	if replacing:
		hint.text = "点选要换下的武器，它会放进背包"
		use_button.text = "取消替换"
	elif merge >= 0:
		var rank: int = maxi(int(item.level), int(cent.segments[merge].level)) + 1
		use_button.text = "合成至 %d 级" % rank
		alternate.text = "替换武器" if full else "单独装备"
		alternate.visible = true
		hint.text = "可与第 %d 节的「%s」合成" % [merge + 1, Catalog.weapon_display_name(item)]
	elif full:
		use_button.text = "替换武器"
		hint.text = "装备栏已满，换下的武器会放进背包"
	else:
		use_button.text = "装备到尾部"
		hint.text = "也可以点「＋」选择装备位置"

func _merge_target() -> int:
	var best := -1
	for i in cent.segments.size():
		if cent.can_place(selected.kind, selected.index, "body", i) and (best < 0 or cent.segments[i].level > cent.segments[best].level):
			best = i
	return best

func _toggle_auto():
	cent.auto_assembly = not cent.auto_assembly
	if cent.auto_assembly:
		cent.assemble_reserve()
		_fit()
	_select_default()
	ui.refresh_segment_strip()

func _use_selected():
	if replacing:
		replacing = false
		_update_selection()
	elif selected.kind == "body":
		_place(selected, {"kind": "bag", "index": cent.reserve.size()})
	else:
		var merge := _merge_target()
		if merge >= 0:
			_place(selected, {"kind": "body", "index": merge})
		else:
			_alternate_action()

func _alternate_action():
	if selected.kind == "body":
		_place(selected, {"kind": "body", "index": _merge_target()})
	elif cent.segments.size() >= Catalog.MAX_SEGMENTS:
		replacing = true
		_fit()
		_update_selection()
	else:
		_place(selected, {"kind": "gap", "index": cent.segments.size()})

func _click_item(src: Dictionary):
	if replacing and src.kind == "body":
		if cent.exchange_weapon(selected.index, src.index):
			_select("body", src.index)
			ui.refresh_segment_strip()
		return
	_select(src.kind, src.index)

func _place(src: Dictionary, dest: Dictionary):
	if not _can(src, dest):
		_update_selection()
		if dest.get("kind") == "bag" and src.kind == "body" and cent.segments.size() == 1:
			hint.text = "最后一把武器不能收回"
		elif dest.get("kind") == "gap" and src.kind == "bag" and cent.segments.size() >= Catalog.MAX_SEGMENTS:
			hint.text = "装备栏已满，请合成或替换武器"
		elif not _item(dest).is_empty() and src != dest:
			hint.text = "只有同名且未满级的武器可以合成"
		return
	var count: int = cent.segments.size()
	var idx: int = cent.place(src.kind, src.index, dest.kind, dest.index)
	if count != cent.segments.size():
		_fit()
	_select("bag" if dest.kind == "bag" else "body", idx)
	ui.refresh_segment_strip()

func _drag_hint() -> String:
	if not _can(pressed, target):
		return "拖到可放置的位置，右键取消"
	if target.kind == "gap":
		return "松开装到第 %d 节" % (1 + target.index - int(pressed.kind == "body" and pressed.index < target.index))
	if _item(target).is_empty():
		return "松开收回背包"
	return "松开合成至 %d 级" % (maxi(_item(target).level, _item(pressed).level) + 1)

func _input(event: InputEvent):
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key == KEY_ESCAPE and (replacing or dragging or panning):
		_reset_gesture()
		replacing = false
		_update_selection()
		get_viewport().set_input_as_handled()

func _gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_reset_gesture()
		replacing = false
		_update_selection()
		accept_event()
		return
	super._gui_input(event)
	if event is InputEventMouseMotion and not dragging:
		var hovered := _hit(pointer)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if not _item(hovered).is_empty() or _can(selected, hovered) else CURSOR_ARROW

func _center() -> Vector2:
	return field.size * 0.5 - Vector2(48, 16)

func _fit_zoom() -> float:
	return minf(2.02, super._fit_zoom())

func _redraw():
	center_button.visible = not pan.is_zero_approx() or not is_equal_approx(zoom, _fit_zoom())
	if is_instance_valid(backdrop):
		backdrop.queue_redraw()
	if is_instance_valid(passive_list) and passive_list.visible:
		passive_list.queue_redraw()
	super._redraw()

func bag_rect(i: int) -> Rect2:
	return Rect2(SHELF.position + Vector2((i % 5) * 148, floori(float(i) / 5.0) * 104), Vector2(137, 94))

func _hit(at: Vector2, source: Dictionary = {}) -> Dictionary:
	if FIELD.has_point(at):
		var local := at - FIELD.position
		var delta := local - _slot(0)
		var idx := roundi(delta.x / (STEP * zoom))
		var below := delta.y > 41 * zoom and delta.y < _label_y() + 30
		if below and idx >= 0 and idx < cent.segments.size():
			var piece := {"kind": "body", "index": idx}
			if source.get("kind") == "body" and not _can(source, piece):
				return {"kind": "gap", "index": idx + int(source.index < idx)}
			return piece
		var dest := super._hit(at, source)
		# 仅在显示插入点时接收体节间的点击，避免拖动空白时误换位。
		if dest.get("kind") == "gap" and not dragging:
			if selected.get("kind") == "body":
				if idx >= 0 and idx < cent.segments.size() and absf(delta.x / (STEP * zoom) - idx) < 0.42:
					return {"kind": "body", "index": idx}
			if local.distance_to(gap_at(dest.index)) > 20.0:
				return {}
		return dest
	if not passive_list.visible:
		for i in (Catalog.RESERVE_CAPACITY if dragging else cent.reserve.size()):
			if bag_rect(i).has_point(at):
				return {"kind": "bag", "index": i}
	return {}

func _label_y() -> float:
	return minf(54.0 * zoom + 17.0, 143.0)

func _draw_workbench() -> void:
	var c := backdrop
	draw_flourish(c, Vector2(720, 102), 420.0, Color(1, 1, 1, 0.46))

	# 左下：极简深黑曜石标本详情台（#121312 + 0.15 极细骨白边，让粉笔白木刻图标 100% 锐利凸显）
	var item := _item(selected)
	var is_evo: bool = not item.is_empty() and str(item.get("evolved", "")) != ""
	var card_fill := Color(CHARRED_CRIMSON, 0.94) if is_evo else Color(OBSIDIAN_PANEL, 0.94)
	var card_rim := Color(CRIMSON_RIM, 0.52) if is_evo else Color(0.88, 0.85, 0.78, 0.15)
	draw_obsidian_panel(c, DOSSIER, card_fill, card_rim, 0.38)
	c.draw_circle(Vector2(115, 551), 36.0, Color(GOLD if is_evo else IVORY_TEXT, 0.05))
	c.draw_line(Vector2(78, 581), Vector2(576, 581), Color(0.88, 0.85, 0.78, 0.11), 1.0)

	if not item.is_empty():
		var info := Catalog.weapon_info(item.id)
		var bag: bool = selected.get("kind") == "bag"
		_draw_formula_strip(c, item, info, bag)

func _draw_formula_strip(c: Control, item: Dictionary, info: Dictionary, bag: bool) -> void:
	var is_evo: bool = item.evolved != ""
	var has_pas: bool = cent.passives.has(info.evolve_passive)
	var ready: bool = not is_evo and Catalog.can_evolve(item, cent.passives) and not bag
	var rim := Color(CRIMSON_RIM, 0.44) if is_evo else (Color(GREEN, 0.42) if ready else Color(0.88, 0.85, 0.78, 0.11))
	draw_obsidian_panel(c, RECIPE_INSET, Color(OBSIDIAN_INSET, 0.72), rim, 0.0)
	var face: Font = UI.font()
	var pas := Catalog.passive_info(info.evolve_passive)
	var target_evo := Catalog.evolution_info(info.evolve_id)
	var lv_ok: bool = is_evo or int(item.level) >= Catalog.MAX_WEAPON_LEVEL
	# 1) 基础武器 + 等级进度
	c.draw_string(face, Vector2(116, 688), str(info.name), HORIZONTAL_ALIGNMENT_LEFT, 80, 13, IVORY_TEXT)
	var lv_sub := "满 5 级" if lv_ok else "%d / 5 级" % int(item.level)
	c.draw_string(face, Vector2(116, 704), lv_sub, HORIZONTAL_ALIGNMENT_LEFT, 80, 11, GREEN if lv_ok else STONE_MUTED)
	c.draw_string(face, Vector2(193, 697), "+", HORIZONTAL_ALIGNMENT_CENTER, 16, 15, STONE_MUTED)
	# 2) 催化被动 + 持有状态
	c.draw_string(face, Vector2(242, 688), str(pas.name), HORIZONTAL_ALIGNMENT_LEFT, 80, 13, IVORY_TEXT)
	var pas_sub := "已持有" if (has_pas or is_evo) else "需 1 级"
	c.draw_string(face, Vector2(242, 704), pas_sub, HORIZONTAL_ALIGNMENT_LEFT, 80, 11, GREEN if (has_pas or is_evo) else Color("df6d59"))
	c.draw_string(face, Vector2(323, 697), "→", HORIZONTAL_ALIGNMENT_CENTER, 16, 15, GOLD)
	# 3) 蜕变超武
	c.draw_string(face, Vector2(372, 688), str(target_evo.name), HORIZONTAL_ALIGNMENT_LEFT, 96, 13, GOLD)
	c.draw_string(face, Vector2(372, 704), "蜕变超武", HORIZONTAL_ALIGNMENT_LEFT, 96, 11, STONE_MUTED)
	var status_txt := "★ 已蜕变" if is_evo else ("可蜕变" if ready else ("催化已备" if has_pas else "缺催化"))
	var status_col := GOLD if is_evo else (GREEN if ready else (IVORY_TEXT if has_pas else STONE_MUTED))
	c.draw_string(face, Vector2(472, 696), status_txt, HORIZONTAL_ALIGNMENT_RIGHT, 96, 12, status_col)

func _draw_caption(body: Dictionary, pos: Vector2, _i: int, seg: Dictionary, spacing: float):
	var on := selected == body
	var match_piece: bool = selected.get("kind") == "bag" and _can(selected, body) and not replacing
	var hot := FIELD.has_point(pointer) and _hit(pointer) == body
	var col := GOLD if on or hot or replacing else IVORY_TEXT
	var mark := pos - Vector2(0, mini(109, roundi(55 * zoom)))
	if match_piece or (target == body and _can(pressed, target)):
		_text(field, mark, "可合成", 17, GREEN, spacing)
	elif on and cent.segments.size() > 1:
		Icons.Parts.fit(field, "dart", mark + Vector2(0, -6 + sin(display_clock * 3.5)),
			35.0, display_clock, PI * 0.5, GOLD)
	var foot := pos + Vector2(0, _label_y() - 7.0)
	if spacing >= 79:
		var px := mini(17, floori((spacing - 4) / Catalog.weapon_display_name(seg).length()))
		_text(field, foot, Catalog.weapon_display_name(seg), px, col, spacing)
		foot.y += 20.0
	_text(field, foot, "%d 级" % seg.level if seg.evolved == "" else "★ 已蜕变", 15,
		GOLD if seg.evolved != "" or on else STONE_MUTED, spacing)
	if on:
		draw_flourish(field, foot + Vector2(0, 9), minf(66.0, spacing * 0.70), Color(IVORY_TEXT, 0.85))

func _draw_mount_point(pos: Vector2, hot: bool):
	if not dragging and (selected.get("kind") != "bag" or alternate.visible) and pointer.distance_to(FIELD.position + pos) > 19.0:
		return
	hot = hot or pointer.distance_to(FIELD.position + pos) < 19.0
	var span := 38.0 if hot else 32.0
	draw_keycap_scrap(field, Rect2(pos - Vector2(span * 0.56, span * 0.46), Vector2(span * 1.12, span * 0.92)))
	_text(field, pos + Vector2(0, 8), "＋", 21, Color("181512"), span)

func _draw_bag():
	if not passive_list.visible:
		var show_grid: bool = not cent.reserve.is_empty() or dragging
		if show_grid:
			for slot_i in Catalog.RESERVE_CAPACITY:
				var rect := bag_rect(slot_i)
				if slot_i >= cent.reserve.size():
					var is_drop_slot: bool = dragging and pressed.kind == "body" and slot_i == cent.reserve.size() and cent.can_place("body", pressed.index, "bag", cent.reserve.size())
					if is_drop_slot:
						draw_obsidian_panel(overlay, rect, Color("121c16", 0.92), Color(GREEN, 0.68), 0.24)
						_text(overlay, rect.get_center() + Vector2(0, 6), "收回背包", 17, GREEN, 128)
					else:
						overlay.draw_rect(rect, Color(OBSIDIAN_DEEP, 0.60))
						_text(overlay, rect.get_center() + Vector2(0, 5), "%02d" % (slot_i + 1), 13, Color(STONE_MUTED, 0.20), 48)
					continue
				var ref := {"kind": "bag", "index": slot_i}
				var seg: Dictionary = cent.reserve[slot_i]
				var is_evo: bool = seg.evolved != ""
				var on := selected == ref or (target == ref and _can(pressed, target))
				var hot := rect.has_point(pointer)
				var lift := Vector2(0, -2.0 if on else (-1.0 if hot else 0.0))
				var cell_rect := Rect2(rect.position + lift, rect.size)
				var cell_fill := Color(CHARRED_CRIMSON, 0.96) if is_evo else Color("181a17" if (on or hot) else "131413", 0.95)
				var cell_rim := (Color(CRIMSON_RIM, 0.88 if (on or hot) else 0.50) if is_evo
					else (BONE_ACTIVE if on else (Color(0.90, 0.87, 0.80, 0.36) if hot else BONE_HAIRLINE)))
				draw_obsidian_panel(overlay, cell_rect, cell_fill, cell_rim, 0.38 if on else 0.24)
				if dragging and ref == pressed:
					continue
				var icon_at := cell_rect.position + Vector2(68.5, 34.0)
				_icon(overlay, icon_at, 46, seg)
				var level := "%d级" % seg.level if not is_evo else "★"
				var lv_col := GOLD if (is_evo or on) else STONE_MUTED
				var name_col := GOLD if is_evo else IVORY_TEXT
				_text(overlay, cell_rect.position + Vector2(114, 22), level, 13, lv_col, 34)
				_text(overlay, cell_rect.position + Vector2(68.5, 81), Catalog.weapon_display_name(seg), 16, name_col, 126)
	if dragging:
		_drag_icon(overlay)
