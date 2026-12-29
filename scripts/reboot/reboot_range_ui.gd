extends Control
## 技能试验场：与战斗主界面统一为极简深黑骨墨风（#121312 黑曜石底 + 纯白粉笔木刻图标 + 骨纹装饰，零米黄纸卡、零几何线框）。
const RangeRun = preload("res://scripts/reboot/reboot_range.gd")
const RangeAssembly = preload("res://scripts/reboot/reboot_range_assembly.gd")
const Recipe = preload("res://scripts/reboot/reboot_range_recipe.gd")
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Icons = preload("res://scripts/reboot/reboot_skill_icons.gd")
const MountBoard = preload("res://scripts/reboot/reboot_mount_board.gd")
const UI = preload("res://scripts/game_ui.gd")
const Guide = preload("res://scripts/field_guide.gd")
const PAPER := Guide.PAPER
const MUTED := Guide.MUTED
const GOLD := Color("#f0c474")
const MINT := Color("#98dfbd")
const SPEEDS := [1.0, 0.5, 0.25]

var game
var preview: RangeRun
var studio_chrome: Control
var weapons_page: Control
var passive_page: Control
var reaction_page: Control
var reaction_buttons: Array[Button] = []
var feedback: Label
var weapon_rows: Array[Button] = []
var catalyst_icons: Array[TextureRect] = []
var evolution_rows: Array[Button] = []
var passive_rows: Array[Button] = []
var ranks: Array[Button] = []
var passive_ranks: Array[Button] = []
var formations: Array[Button] = []
var tabs: Array[Button] = []
var skill_name: Label
var description: Label
var recipe := Recipe.new()
var active_note: Label
var active_rank_button: Button
var tier_note: Label
var stats: Label
var passive_note: Label
var progress: ColorRect
var pause_button: Button
var speed_button: Button
var tour_button: Button
var numbers_button: Button
var mount_button: Button
var previous_button: Button
var next_button: Button
var slots: Array[Button] = []
var assembly: RangeAssembly
var restore_visible := true
var spoiler_guard := false
var passive_hint: Label
var speed_index := 0
var stats_delay := 0.0

func _button(parent: Control, caption: String, box: Rect2, on_press: Callable, px := 17) -> Button:
	var b := Button.new()
	b.position = box.position
	b.size = box.size
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", px)
	b.pressed.connect(on_press)
	parent.add_child(b)
	_paint(b, false)
	return b

func _skill_button(parent: Control, id: String, info: Dictionary, box: Rect2, on_press: Callable, is_evo := false) -> Button:
	var b := _button(parent, info.name, box, on_press)
	b.set_meta("bare_icon", true)
	b.set_meta("bone_kind", "brush_row_crimson" if is_evo else "brush_row")
	_paint(b, false)
	b.icon = Icons.texture(id)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Icons.animate_button(b, 26 if box.size.y < 38 else 36)
	b.add_theme_constant_override("h_separation", 5 if box.size.y < 38 else 9)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.tooltip_text = info.desc
	return b

func _paint(b: Button, active: bool, col := PAPER):
	var default_kind := "obsidian_pill" if (b.size.x < 126.0 or b.size.y < 38.0) else "strip_dark"
	var kind: String = str(b.get_meta("bone_kind", default_kind))
	MountBoard.style_bone_button(b, kind, active, 20, 8, col)

func setup(owner_game, session: RangeRun, guard_spoilers := false):
	game = owner_game
	preview = session
	spoiler_guard = guard_spoilers
	name = "SkillRange"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	studio_chrome = Control.new()
	studio_chrome.name = "StudioChrome"
	studio_chrome.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	studio_chrome.mouse_filter = MOUSE_FILTER_IGNORE
	studio_chrome.draw.connect(_draw_studio_chrome)
	add_child(studio_chrome)
	Guide.label(self, "技能试验场", Rect2(20, 14, 186, 46), 29, MountBoard.IVORY_TEXT)
	Guide.label(self, "免伤 · 不存档", Rect2(210, 25, 118, 26), 13, MountBoard.STONE_MUTED)
	for tab_spec: Array in [
		["武器与蜕变", Rect2(16, 68, 118, 42)],
		["基因被动", Rect2(139, 68, 100, 42)],
		["连携", Rect2(244, 68, 78, 42)],
	]:
		var tb: Button = _button(self, str(tab_spec[0]), tab_spec[1], _tab.bind(tabs.size()), 15)
		tb.set_meta("bone_kind", "bare_tab")
		tabs.append(tb)
	_build_list()
	_build_passives()
	_build_reactions()
	_tab(0)
	skill_name = Guide.label(self, "", Rect2(367, 15, 337, 46), 28)
	description = Guide.label(self, "", Rect2(369, 68, 1020, 34), 17, MountBoard.IVORY_TEXT)
	mount_button = _button(self, "自由挂载  E", Rect2(711, 17, 188, 44), _open_assembly, 18)
	mount_button.name = "MountSkills"
	mount_button.set_meta("bone_kind", "strip_crimson")
	mount_button.tooltip_text = "搭配最多 10 节武器，一起开火。"
	_paint(mount_button, true, GOLD)
	previous_button = _button(self, "上一个  ←", Rect2(915, 17, 137, 44), _previous)
	next_button = _button(self, "下一个  →", Rect2(1060, 17, 137, 44), _next)
	_button(self, "返回标题  Esc", Rect2(1221, 17, 191, 44), game.show_title).name = "ReturnToTitle"
	for i in Catalog.MAX_SEGMENTS:
		var b := _button(self, "", Rect2(367 + 105 * i, 65, 100, 48), _focus_slot.bind(i), 14)
		b.name = "Mount%d" % (i + 1)
		b.set_meta("bare_icon", true)
		b.set_meta("bone_kind", "obsidian_pill")
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.add_theme_constant_override("icon_max_width", 26)
		b.add_theme_constant_override("h_separation", 3)
		slots.append(b)
	for i in RangeRun.FORMATIONS.size():
		var fb := _button(self, RangeRun.FORMATIONS[i], Rect2(367 + 78 * i, 135, 72, 40), _formation.bind(i), 16)
		fb.set_meta("bone_kind", "obsidian_pill")
		formations.append(fb)
	formations[1].tooltip_text = "固定靶的生命值随武器节数增加，方便观察多把武器连续命中。"
	formations[3].tooltip_text = "水浇灭火甲，电击黏液，火烧菌群，骨刃破重甲。"
	numbers_button = _button(self, "伤害飘字  关", Rect2(680, 135, 124, 40), _toggle_numbers, 16)
	numbers_button.set_meta("bone_kind", "obsidian_pill")
	active_rank_button = _button(self, "主动 Lv.1", Rect2(367, 181, 124, 39), _active_level, 16)
	active_rank_button.name = "ActiveRank"
	active_rank_button.tooltip_text = "点击切换全部右键招式的强化等级，3 级解锁新效果。"
	active_note = Guide.label(self, "", Rect2(500, 182, 338, 36), 16, GOLD)
	active_note.add_theme_color_override("font_outline_color", Guide.INK)
	active_note.add_theme_constant_override("outline_size", 5)
	stats = Guide.label(self, "", Rect2(810, 139, 596, 36), 17, MountBoard.IVORY_TEXT)
	feedback = Guide.label(self, "", Rect2(846, 182, 560, 32), 17, MINT)
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	feedback.add_theme_color_override("font_outline_color", Guide.INK)
	feedback.add_theme_constant_override("outline_size", 6)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stats.add_theme_color_override("font_outline_color", Guide.INK)
	stats.add_theme_constant_override("outline_size", 5)
	for g in recipe.glyphs:
		g.set_meta("bare_icon", true)
	recipe.position = Vector2(367, 735)
	add_child(recipe)
	tier_note = Guide.label(self, "", Rect2(1008, 734, 404, 50), 15, MountBoard.STONE_MUTED)
	tier_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	progress = ColorRect.new()
	progress.position = Vector2(354, 730)
	progress.color = GOLD
	progress.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(progress)
	for i in Catalog.MAX_WEAPON_LEVEL:
		var rb := _button(self, "Lv.%d" % (i + 1), Rect2(367 + 72 * i, 790, 66, 42), _stage.bind(i + 1), 16)
		rb.set_meta("bone_kind", "obsidian_pill")
		ranks.append(rb)
	var evo_rank := _button(self, "★ 蜕变", Rect2(727, 790, 100, 42), _stage.bind(RangeRun.EVOLVED))
	evo_rank.set_meta("bone_kind", "obsidian_crimson")
	ranks.append(evo_rank)
	pause_button = _button(self, "暂停  P", Rect2(860, 790, 117, 42), _pause)
	pause_button.set_meta("bone_kind", "obsidian_pill")
	speed_button = _button(self, "1× 速度", Rect2(985, 790, 118, 42), _speed)
	speed_button.set_meta("bone_kind", "obsidian_pill")
	var replay_btn := _button(self, "重放  F", Rect2(1111, 790, 109, 42), _restart)
	replay_btn.set_meta("bone_kind", "obsidian_pill")
	_paint(replay_btn, false)
	tour_button = _button(self, "自动轮播", Rect2(1228, 790, 184, 42), _tour)
	tour_button.tooltip_text = "依次展示全部 %d 把满级武器和 %d 种蜕变，每项 %d 秒。" % [preview.ids.size(), Catalog.EVOLUTIONS.size(), RangeRun.TOUR_SECONDS]
	var bloom_btn := _button(self, "", Rect2(367, 845, 151, 40), game.cycle_bloom, 16)
	game.bind_bloom_button(bloom_btn)
	_button(self, "空格   蜕壳冲刺", Rect2(530, 845, 190, 40), _action.bind(KEY_SPACE), 16)
	_button(self, "Q   百足盘绕", Rect2(728, 845, 182, 40), _action.bind(KEY_Q), 16)
	_button(self, "R   声呐", Rect2(918, 845, 133, 40), _action.bind(KEY_R), 16)
	Guide.label(self, "WASD 移动   1–5 等级   6 蜕变   Tab 隐藏界面", Rect2(1062, 850, 360, 30), 14, MountBoard.STONE_MUTED)
	_refresh()

func _draw_studio_chrome() -> void:
	var c := studio_chrome
	c.draw_rect(Rect2(0, 0, 338, 900), Color("0e0f0e", 0.95))
	c.draw_line(Vector2(338, 12), Vector2(338, 888), Color(0.88, 0.85, 0.78, 0.11), 1.0)
	c.draw_rect(Rect2(339, 0, 1101, 120), Color("0e0f0e", 0.91))
	c.draw_line(Vector2(354, 120), Vector2(1424, 120), Color(0.88, 0.85, 0.78, 0.10), 1.0)
	c.draw_rect(Rect2(339, 728, 1101, 172), Color("0e0f0e", 0.94))
	c.draw_line(Vector2(354, 728), Vector2(1424, 728), Color(0.88, 0.85, 0.78, 0.11), 1.0)
	c.draw_line(Vector2(997, 738), Vector2(997, 780), Color(0.88, 0.85, 0.78, 0.12), 1.0)
	MountBoard.draw_brush_wash(c, Rect2(800, 134, 618, 44), Color(0, 0, 0, 0.50))
	MountBoard.draw_brush_wash(c, Rect2(444, 177, 416, 44), Color(0, 0, 0, 0.74))
	MountBoard.draw_flourish(c, Vector2(169, 113), 240.0, Color(1, 1, 1, 0.34))

func _page() -> Control:
	var page := Control.new()
	page.position = Vector2(18, 122)
	page.size = Vector2(304, 760)
	page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(page)
	return page

func _build_list():
	weapons_page = _page()
	var y := 0
	for family in Catalog.FAMILIES:
		var data: Dictionary = Catalog.FAMILIES[family]
		Guide.label(weapons_page, data.name, Rect2(5, y, 72, 24), 15, data.color)
		Guide.label(weapons_page, "催化", Rect2(129, y, 59, 24), 13, MountBoard.STONE_MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Guide.label(weapons_page, "蜕变", Rect2(193, y, 90, 24), 13, GOLD)
		y += 25
		for i in preview.ids.size():
			var id: String = preview.ids[i]
			var info := Catalog.weapon_info(id)
			if info.family != family:
				continue
			var base := _skill_button(weapons_page, id, info, Rect2(0, y, 129, 31), _choose.bind(i, false), false)
			base.name = "Base_" + id
			weapon_rows.append(base)
			var passive := Catalog.passive_info(info.evolve_passive)
			var evo := Catalog.evolution_info(info.evolve_id)
			var glyph := Icons.view(Icons.texture(info.evolve_passive), 26)
			glyph.set_meta("bare_icon", true)
			glyph.position = Vector2(145, y + 3)
			glyph.mouse_filter = MOUSE_FILTER_STOP
			glyph.tooltip_text = "%s  Lv.%d  +  %s  Lv.1  →  %s" % [info.name, Catalog.MAX_WEAPON_LEVEL, passive.name, evo.name]
			weapons_page.add_child(glyph)
			catalyst_icons.append(glyph)
			Guide.label(weapons_page, "+", Rect2(131, y + 4, 13, 24), 15, MountBoard.STONE_MUTED)
			Guide.label(weapons_page, "→", Rect2(172, y + 5, 16, 24), 14, GOLD)
			var evolved := _skill_button(weapons_page, info.evolve_id, evo, Rect2(188, y, 115, 31), _choose.bind(i, true), true)
			evolved.name = "Evolved_" + info.evolve_id
			evolution_rows.append(evolved)
			y += 34

func _build_reactions():
	reaction_page = _page()
	Guide.label(reaction_page, "点击组合，立即切换挂载", Rect2(5, 5, 293, 29), 18, MountBoard.IVORY_TEXT)
	Guide.label(reaction_page, "1.8 秒内命中同一目标，顺序不限", Rect2(5, 35, 300, 26), 14, MountBoard.STONE_MUTED)
	for key in Catalog.REACTIONS:
		var info: Dictionary = Catalog.REACTIONS[key]
		var y := 76 + reaction_buttons.size() * 84
		var names := "%s + %s" % [Catalog.weapon_info(info.weapons[0]).name, Catalog.weapon_info(info.weapons[1]).name]
		var b := _button(reaction_page, "", Rect2(0, y, 303, 76), _preset.bind(key))
		b.name = "Pair_" + key
		b.set_meta("bone_kind", "obsidian_pill")
		_paint(b, false)
		reaction_buttons.append(b)
		Guide.label(b, info.name, Rect2(16, 10, 88, 28), 18, info.color)
		Guide.label(b, names, Rect2(106, 12, 184, 25), 14, MountBoard.IVORY_TEXT)
		Guide.label(b, info.desc, Rect2(16, 41, 274, 24), 14, MountBoard.STONE_MUTED)
	var four_btn := _button(reaction_page, "四节连携   漩涡 / 电链 / 火球 / 腐酸", Rect2(0, 584, 303, 44), _preset.bind("all"), 15)
	four_btn.name = "FourElements"
	var counter_lbl := Guide.label(reaction_page, "水灭火甲   ·   电击黏液\n火烧菌群   ·   骨刃破甲", Rect2(10, 638, 284, 62), 16, GOLD)
	counter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(reaction_page, "切换到克制靶场", Rect2(0, 710, 303, 44), _formation.bind(3))

func _preset(key: String):
	var ids: Array = ["whirlpool", "arc_chain", "fireball", "acid_trail"] if key == "all" else Catalog.REACTIONS[key].weapons
	var items: Array[Dictionary] = []
	for id in ids:
		items.append(RangeRun.piece(id, Catalog.MAX_WEAPON_LEVEL))
	preview.apply_loadout(items, 0)
	preview.formation = 1
	_restart()

func _build_passives():
	passive_page = _page()
	passive_page.draw.connect(_draw_passives_page)
	passive_hint = Guide.label(passive_page, "", Rect2(4, 8, 296, 28), 16, MountBoard.STONE_MUTED)
	for i in Catalog.PASSIVES.size():
		var id: String = Catalog.PASSIVES.keys()[i]
		var info := Catalog.passive_info(id)
		var b := _skill_button(passive_page, id, info, Rect2(0, 44 + i * 53, 302, 47), _passive.bind(id), false)
		b.name = "Passive_" + id
		passive_rows.append(b)
	for i in Catalog.MAX_PASSIVE_LEVEL:
		var pr := _button(passive_page, "Lv.%d" % (i + 1), Rect2(i * 61, 476, 57, 40), _passive_level.bind(i + 1), 15)
		pr.set_meta("bone_kind", "obsidian_pill")
		passive_ranks.append(pr)
	passive_note = Guide.label(passive_page, "", Rect2(16, 538, 270, 148), 15, MountBoard.IVORY_TEXT)
	passive_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	passive_note.clip_text = false
	passive_note.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	passive_note.add_theme_constant_override("line_spacing", 3)
	_button(passive_page, "清除额外被动", Rect2(0, 704, 302, 46), _passive.bind(""))

func _draw_passives_page() -> void:
	MountBoard.draw_obsidian_panel(passive_page, Rect2(0, 524, 302, 172), Color(MountBoard.OBSIDIAN_PANEL, 0.94), MountBoard.BONE_HAIRLINE, 0.24)

func _tab(index: int):
	weapons_page.visible = index == 0
	passive_page.visible = index == 1
	reaction_page.visible = index == 2
	_paint(tabs[0], index == 0, GOLD)
	_paint(tabs[1], index == 1, MINT)
	_paint(tabs[2], index == 2, MINT)

func _is_evolution_masked(evo_id: String) -> bool:
	if not spoiler_guard:
		return false
	if game != null and game.save_data != null:
		return not game.save_data.is_compendium_unlocked("evolutions", evo_id)
	return true

func _refresh_spoiler_mask():
	for i in mini(preview.ids.size(), evolution_rows.size()):
		var wid: String = preview.ids[i]
		var info := Catalog.weapon_info(wid)
		var evo_id := str(info.evolve_id)
		var evo := Catalog.evolution_info(evo_id)
		var passive := Catalog.passive_info(info.evolve_passive)
		var b := evolution_rows[i]
		if _is_evolution_masked(evo_id):
			b.text = "？？？"
			b.tooltip_text = "未收录蜕变 · 解锁线索：%s Lv.%d + %s Lv.1" % [info.name, Catalog.MAX_WEAPON_LEVEL, passive.name]
		else:
			b.text = str(evo.name)
			b.tooltip_text = str(evo.desc)

func set_spoiler_guard(enabled: bool):
	spoiler_guard = enabled
	_refresh_spoiler_mask()

func _active_level():
	preview.active_stage = preview.active_stage % Catalog.MAX_ACTIVE_LEVEL + 1
	var equipped: Dictionary = preview.actives.selected(preview.centipede)
	for seg in preview.centipede.segments:
		preview.centipede.active_ranks[seg.id] = preview.active_stage
	preview.actives.ready_at.clear()
	_update_active()
	if not equipped.is_empty():
		preview.announce(Catalog.active_mastery(equipped.id) if preview.active_stage == 3 else "主动 Lv.%d" % preview.active_stage, 1.4)

func _update_active():
	var seg: Dictionary = preview.actives.selected(preview.centipede)
	if seg.is_empty():
		return
	var left: float = preview.actives.remaining(seg.id, preview.elapsed)
	active_rank_button.text = "主动 Lv.%d  ↻" % preview.active_stage
	var ready := "就绪" if left <= 0.0 else "%.1f 秒" % (ceilf(left * 10.0) * 0.1)
	active_note.text = "右键  %s    %s    滚轮切换" % [Catalog.active_name(seg), ready]
	active_rank_button.tooltip_text = "点击切换主动等级\n" + Catalog.active_desc(seg) + "\n3 级解锁   " + Catalog.active_mastery(seg.id)

func _refresh():
	_update_active()
	var combo: bool = preview.combining
	var seg: Dictionary = preview.centipede.segments[preview.slot if combo else 0]
	var info: Dictionary = Catalog.weapon_info(seg.id)
	var evo: bool = seg.evolved != ""
	var rank: int = RangeRun.EVOLVED if evo else seg.level
	var col: Color = Catalog.weapon_color(seg)
	recipe.show_weapon(seg.id)
	skill_name.text = "%s   ·   %s" % [Catalog.weapon_display_name(seg), "蜕变" if evo else "Lv.%d" % rank]
	skill_name.modulate = col
	description.visible = not combo
	previous_button.text = "卸下此节" if combo else "上一个  ←"
	previous_button.disabled = combo and preview.loadout.size() == 1
	next_button.text = "单招预览" if combo else "下一个  →"
	mount_button.text = "调整挂载  E" if combo else "自由挂载  E"
	_paint(mount_button, true, GOLD)
	passive_hint.text = "选择一项叠加到整套搭配" if combo else "选择一项叠加到当前武器"
	for i in slots.size():
		var b := slots[i]
		b.visible = combo and i < preview.loadout.size()
		if b.visible:
			var item: Dictionary = preview.loadout[i]
			var label: String = Catalog.weapon_display_name(item)
			b.icon = Icons.for_segment(item)
			Icons.animate_button(b, 26)
			b.add_theme_font_size_override("font_size", 12 if label.length() > 4 else 14)
			b.text = "%02d  %s\n%s" % [i + 1, "★" if item.evolved != "" else "Lv.%d" % item.level, label]
			b.tooltip_text = "%s   ·   点击后可单独调整等级" % label
			b.set_meta("bone_kind", "obsidian_crimson" if item.evolved != "" else "obsidian_pill")
			_paint(b, preview.slot == i, Catalog.weapon_color(item))
	description.text = Catalog.evolution_info(seg.evolved).desc.trim_prefix("【蜕变超武】") if evo else info.desc
	var note := "按 6 试用蜕变，自动配齐所需被动"
	if combo:
		skill_name.text = "组合试招    %d / %d" % [preview.loadout.size(), Catalog.MAX_SEGMENTS]
		var resonance := roundi(preview.centipede.adjacent_resonance_bonus(preview.slot) * 100)
		note = "第 %d 节   %s    ·    共振 +%d%%" % [preview.slot + 1, Catalog.weapon_display_name(seg), resonance]
	elif evo:
		note = "已配备  %s  Lv.%d" % [Catalog.passive_info(info.evolve_passive).name, preview.centipede.passives.get(info.evolve_passive, 0)]
	elif rank > 1:
		note = "本级    " + str(info.upgrades[rank - 2])
	var passive_shown: bool = not combo and evo and preview.passive_id == info.evolve_passive
	if not preview.passive_id.is_empty() and not passive_shown:
		note += "\n额外被动    %s  Lv.%d" % [Catalog.passive_info(preview.passive_id).name, preview.passive_level]
	elif combo:
		note += "\n点上方体节调级，在「武器与蜕变」里追加挂载"
	tier_note.text = note
	for i in preview.ids.size():
		_paint(weapon_rows[i], seg.id == preview.ids[i] and not evo, col)
		_paint(evolution_rows[i], seg.id == preview.ids[i] and evo, GOLD)
	_refresh_spoiler_mask()
	for i in ranks.size():
		_paint(ranks[i], i + 1 == rank, GOLD if evo else col)
	for i in formations.size():
		_paint(formations[i], i == preview.formation, MINT)
	for i in passive_rows.size():
		_paint(passive_rows[i], Catalog.PASSIVES.keys()[i] == preview.passive_id, MINT)
	for i in passive_ranks.size():
		_paint(passive_ranks[i], i + 1 == preview.passive_level, MINT)
	passive_note.text = "被动会改变属性或攻击表现。蜕变时自动装备所需的一级被动。"
	if not preview.passive_id.is_empty():
		passive_note.text = Catalog.passive_info(preview.passive_id).desc + "\n\n" + _passive_stats()
	tour_button.text = "停止轮播" if preview.touring else "自动轮播"
	tour_button.set_meta("bone_kind", "strip_crimson" if preview.touring else "strip_dark")
	_paint(tour_button, preview.touring, GOLD)
	progress.visible = preview.touring
	progress.size = Vector2(0, 2)
	pause_button.text = "继续  P" if preview.paused else "暂停  P"
	_paint(pause_button, preview.paused, GOLD)
	_update_stats()

func _passive_stats() -> String:
	var c = preview.centipede
	var s: Dictionary = c.stats
	match preview.passive_id:
		"keen_eye": return "暴击率 %d%%   伤害 ×%.2f" % [roundi(s.crit * 100), s.damage]
		"hyper_nerve": return "攻击频率 ×%.2f" % s.haste
		"acid_gland": return "范围 ×%.2f   持续 ×%.2f" % [s.area, s.duration]
		"brass_pin": return "投射物 +%d   伤害 ×%.2f" % [s.extra_proj, s.damage]
		"chitin_plate": return "生命 %d   减伤 %d%%" % [c.max_hp, roundi(s.armor * 100)]
		"swift_legs": return "移速 %.0f   冲刺恢复 %.2f 秒" % [s.speed, c.dash_cooldown]
		"magnet_feelers": return "吸附半径 %.0f   经验 ×%.2f" % [s.magnet, s.xp_gain]
		"molt_heart": return "每秒回血 %.2f   充能 ×%.2f" % [s.regen, s.coil_rate]
	return ""

func _update_stats():
	_update_active()
	var reactions = preview.weapons.reactions
	var recent := PackedStringArray()
	for i in reaction_buttons.size():
		var key: String = Catalog.REACTIONS.keys()[i]
		var n: int = reactions.counts.get(key, 0)
		var info: Dictionary = Catalog.REACTIONS[key]
		if n > 0:
			recent.append("%s ×%d" % [info.name, n])
		var b := reaction_buttons[i]
		if b.get_meta("triggered", false) != (n > 0):
			b.set_meta("triggered", n > 0)
			_paint(b, n > 0, info.color)
	if reactions.counters > 0:
		recent.append("克制 ×%d" % reactions.counters)
	feedback.text = "    ".join(recent.slice(0, 4))
	if recent.size() > 4:
		feedback.text += "\n" + "    ".join(recent.slice(4))
	feedback.size.y = 58 if recent.size() > 4 else 32
	stats.text = "命中  %d      伤害  %d      击杀  %d" % [preview.hits, roundi(preview.damage), preview.kills]
	if preview.formation == 1 and preview.centipede.segments.size() > 1:
		stats.text = "靶血量 ×%d      " % preview.centipede.segments.size() + stats.text
	if preview.passive_id == "magnet_feelers":
		stats.text += "      经验  %.1f" % preview.xp
	stats_delay = 0.12

func _toggle_numbers():
	preview.show_damage = not preview.show_damage
	numbers_button.text = "伤害飘字  开" if preview.show_damage else "伤害飘字  关"
	_paint(numbers_button, preview.show_damage, MINT)
	if not preview.show_damage:
		preview.floaters.clear()
		game.world_view.threat_overlay.queue_redraw()

func _restart():
	preview.reset_preview()
	game.world_view.reset_pose()
	game.world_view.sync(0.0)
	_refresh()

func _open_assembly():
	if assembly != null:
		return
	restore_visible = visible
	hide()
	assembly = RangeAssembly.new()
	game.ui.modal_layer.add_child(assembly)
	assembly.open(self)

func finish_assembly(applied: bool):
	var page := assembly
	assembly = null
	game.ui.modal_layer.remove_child(page)
	page.queue_free()
	visible = applied or restore_visible
	if applied:
		_tab(0)
		_restart()

func _focus_slot(i: int):
	preview.slot = i
	preview.actives.selected_id = preview.centipede.segments[i].id
	_refresh()

func _remove_slot():
	if not preview.combining or preview.loadout.size() <= 1:
		return
	preview.loadout.remove_at(preview.slot)
	preview.slot = mini(preview.slot, preview.loadout.size() - 1)
	_restart()

func _previous():
	if preview.combining:
		_remove_slot()
	else:
		_cycle(-1)

func _next():
	if preview.combining:
		_solo()
		_restart()
	else:
		_cycle(1)

func _solo():
	var item: Dictionary = preview.loadout[preview.slot]
	preview.weapon_index = preview.ids.find(item.id)
	preview.stage = RangeRun.EVOLVED if item.evolved != "" else item.level
	preview.combining = false

func _choose(i: int, evolved: bool):
	preview.touring = false
	if preview.combining:
		if preview.loadout.size() >= Catalog.MAX_SEGMENTS:
			tier_note.text = "已挂满 %d 节。选中体节卸下，或按 E 拖动替换。" % Catalog.MAX_SEGMENTS
			return
		preview.slot = preview.loadout.size()
		preview.loadout.append(RangeRun.piece(preview.ids[i], RangeRun.EVOLVED if evolved else Catalog.MAX_WEAPON_LEVEL))
		_restart()
		return
	preview.weapon_index = i
	preview.stage = RangeRun.EVOLVED if evolved else mini(preview.stage, Catalog.MAX_WEAPON_LEVEL)
	_restart()

func _cycle(direction: int):
	if preview.combining:
		_focus_slot(posmod(preview.slot + direction, preview.loadout.size()))
		return
	_choose(posmod(preview.weapon_index + direction, preview.ids.size()), preview.stage == RangeRun.EVOLVED)

func _stage(value: int):
	preview.touring = false
	if preview.combining:
		preview.loadout[preview.slot] = RangeRun.piece(preview.loadout[preview.slot].id, value)
	else:
		preview.stage = value
	_restart()

func _formation(i: int):
	preview.formation = i
	_restart()

func _passive(id: String):
	preview.passive_id = id
	_restart()

func _passive_level(value: int):
	preview.passive_level = value
	_restart()

func _tour():
	if preview.combining:
		_solo()
	preview.touring = not preview.touring
	if preview.touring:
		preview.stage = Catalog.MAX_WEAPON_LEVEL
		_restart()
	else:
		_refresh()

func _pause():
	preview.paused = not preview.paused
	pause_button.text = "继续  P" if preview.paused else "暂停  P"
	_paint(pause_button, preview.paused, GOLD)
	_update_stats()

func _speed():
	speed_index = (speed_index + 1) % SPEEDS.size()
	preview.speed = SPEEDS[speed_index]
	speed_button.text = "%s× 速度" % str(preview.speed)
	_paint(speed_button, speed_index > 0, MINT)

func _action(key: Key):
	if preview.paused:
		_pause()
	match key:
		KEY_Q: preview.trigger_coil()
		KEY_R: preview.trigger_sonar()
		KEY_SPACE: preview.trigger_dash(preview.centipede.facing)

func advance(delta: float, direction: Vector2):
	if assembly != null or preview.paused:
		return
	var dt: float = delta * float(preview.speed)
	# 轮播时带着拖尾与哨塔走出一段弧线，避免连续部署都被同一节甲壳挡住。
	if preview.touring and direction.is_zero_approx() and preview.ids[preview.weapon_index] in ["acid_trail", "bone_sentry"]:
		direction = Vector2.from_angle(-0.5 + preview.elapsed * 1.32)
	preview.step(dt, direction)
	if preview.touring:
		progress.size.x = 1070.0 * minf(1.0, preview.elapsed / RangeRun.TOUR_SECONDS)
		if preview.elapsed >= RangeRun.TOUR_SECONDS:
			if preview.stage == RangeRun.EVOLVED:
				preview.stage = Catalog.MAX_WEAPON_LEVEL
				preview.weapon_index = (preview.weapon_index + 1) % preview.ids.size()
			else:
				preview.stage = RangeRun.EVOLVED
			_restart()
			return
	game.world_view.sync(dt)
	stats_delay -= delta
	if stats_delay <= 0.0:
		_update_stats()

func handle_input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if assembly != null:
		assembly.handle_key(key)
		return true
	match key:
		KEY_E: _open_assembly()
		KEY_DELETE, KEY_BACKSPACE: _remove_slot()
		KEY_ESCAPE: game.show_title()
		KEY_TAB: visible = not visible
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6: _stage(key - KEY_1 + 1)
		KEY_LEFT: _cycle(-1)
		KEY_RIGHT: _cycle(1)
		KEY_P: _pause()
		KEY_F: _restart()
		KEY_SPACE, KEY_R, KEY_Q: _action(key)
		_: return false
	return true
