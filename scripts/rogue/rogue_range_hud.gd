extends Panel

const Guide = preload("res://scripts/field_guide.gd")
const UI = preload("res://scripts/game_ui.gd")
const Gear = preload("res://scripts/rogue/rogue_gear_art.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const WIDTH = 332.0
const MODES = {"skill": "技能", "link": "联动", "fusion": "二合"}
const FORMATIONS = {"single": "单靶", "pack": "群靶", "boss": "首领", "swarm": "虫潮"}
const RANK_Y = 103.0
const GRID_Y = 151.0
const ROW_HEIGHT = 67.0

var game
var barrage: Button
var head: Button
var body: Button
var link: Button
var mode_buttons: Dictionary = {}
var rank_buttons: Array[Button] = []
var formation_buttons: Dictionary = {}
var preset_buttons: Dictionary = {}
var tally: Label
var next_reading = 0.0

func setup(owner):
	game = owner
	name = "RangeHUD"
	z_index = 4
	mouse_filter = MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UI.flat_style(Color("181b19"), Color("5c6258"), 4))
	UI.protect(self)
	UI.Motion.skip(self)
	Guide.label(self, "组合试玩" if game.combination_trial else "技能测试场", Rect2(20, 13, 120, 30), 23)
	var exit = Guide.button(self, "← 返回", Rect2(226, 11, 86, 34), game.show_menu, false, 16)
	exit.name = "ExitRange"
	barrage = Guide.button(self, "满配", Rect2(145, 11, 73, 34), game.start_range_barrage, false, 16)
	barrage.name = "RangeBarrage"
	barrage.tooltip_text = "试打满阶体节和四档弹幕"
	var modes = MODES.keys()
	for i in modes.size():
		var mode: String = modes[i]
		var tab = Guide.button(self, MODES[mode], Rect2(20 + i * 98, 54, 94, 36), game.select_range_mode.bind(mode), false, 17)
		tab.name = "RangeMode_" + mode
		mode_buttons[mode] = tab
	for i in Catalog.MAX_LEVEL:
		var rank = i + 1
		var button = Guide.button(self, str(rank), Rect2(20 + i * 46, RANK_Y, 42, 36), game.set_range_rank.bind(rank), false, 20)
		button.name = "RangeRank_%d" % rank
		button.tooltip_text = "%d 阶 · 快捷键 %d" % [rank, rank]
		rank_buttons.append(button)
	link = Guide.button(self, "联动 关", Rect2(212, RANK_Y, 100, 36), game.toggle_range_link, false, 16)
	link.name = "RangeLinkSwitch"
	link.tooltip_text = "同一批目标、同阶体节下开关联动"
	var ids_by_mode = {"skill": ["core"] + Catalog.ACTIVES, "link": Catalog.LINKS.keys(), "fusion": Catalog.FUSED}
	for mode in modes:
		var ids: Array = ids_by_mode[mode]
		for i in ids.size():
			var at = Vector2(20 + (i % 4) * 74, GRID_Y + floori(i / 4.0) * ROW_HEIGHT)
			preset_buttons[ids[i]] = {"button": make_preset(ids[i], at), "mode": mode}
	var largest_list = maxi(Catalog.LINKS.size(), Catalog.ACTIVES.size() + 1)
	var footer_y = GRID_Y + ceili(largest_list / 4.0) * ROW_HEIGHT + 6.0
	Guide.rule(self, Rect2(20, footer_y - 8.0, 292, 1))
	if game.run.training:
		var formations = FORMATIONS.keys()
		var button_width = (292.0 - (formations.size() - 1) * 4.0) / formations.size()
		for i in formations.size():
			var formation: String = formations[i]
			var button = Guide.button(self, FORMATIONS[formation], Rect2(20 + i * (button_width + 4.0), footer_y, button_width, 35),
				game.set_range_formation.bind(formation), false, 17)
			button.name = "RangeFormation_" + formation
			formation_buttons[formation] = button
		footer_y += 42.0
	var reset = Guide.button(self, "↻ 复位", Rect2(20, footer_y, 121, 36), game.apply_skill_range.bind(true), false, 17)
	reset.name = "ResetRange"
	head = Guide.button(self, "头弹 关", Rect2(151, footer_y, 72, 36), game.toggle_range_head, false, 14)
	head.name = "RangeHead"
	head.tooltip_text = "头部攻击"
	body = Guide.button(self, "", Rect2(235, footer_y, 77, 36), game.toggle_range_body, false, 16)
	body.name = "RangeBody"
	body.tooltip_text = "切换虫体"
	Guide.rule(self, Rect2(20, footer_y + 46.0, 292, 1))
	tally = Guide.label(self, "", Rect2(21, footer_y + 54.0, 292, 25), 17, Color("c7cdc2"))
	tally.name = "RangeReading"
	size = Vector2(WIDTH, footer_y + 92.0)
	refresh_controls()
	reset_reading()

func make_preset(id: String, at: Vector2) -> Button:
	var recipe: Dictionary = Catalog.LINKS.get(id, {})
	var title: String = Catalog.name_of(id) if recipe.is_empty() else recipe.title
	if id == "core": title = "头弹"
	var button = Guide.button(self, "", Rect2(at, Vector2(69, 63)), game.select_range_preset.bind(id), false, 14)
	button.name = "RangePreset_" + id
	button.accessibility_name = title
	var texture_ids: Array = [id] if recipe.is_empty() else recipe.parts
	for i in texture_ids.size():
		var emblem = TextureRect.new()
		var edge = 42.0 if texture_ids.size() == 1 else 31.0
		emblem.texture = UI.icon_texture("burst") if id == "core" else Gear.texture(game.db, texture_ids[i])
		emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emblem.position = Vector2(13, 3) if texture_ids.size() == 1 else Vector2(4 + i * 29, 9)
		emblem.size = Vector2.ONE * edge
		emblem.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(emblem)
	var label = Guide.label(button, title, Rect2(1, 42, 67, 18), 13)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return button

func refresh_controls():
	for mode in mode_buttons:
		_mark_selected(mode_buttons[mode], mode == game.range_mode)
	_mark_selected(barrage, game.range_barrage)
	var rank: int = Catalog.MAX_LEVEL if game.range_mode == "fusion" else game.range_rank
	for i in rank_buttons.size():
		var button: Button = rank_buttons[i]
		button.disabled = game.range_mode == "fusion"
		_mark_selected(button, rank == i + 1)
	var linked: bool = game.range_mode == "link" and game.run.links.values().has(game.range_preset)
	link.text = "联动 开" if linked else "联动 关"
	link.disabled = game.range_mode != "link" or game.range_rank < 2
	_mark_selected(link, linked)
	for formation in formation_buttons:
		_mark_selected(formation_buttons[formation], formation == game.range_formation)
	var head_enabled: bool = game.run.training_head
	head.text = "头弹 开" if head_enabled else "头弹 关"
	head.disabled = game.range_preset == "core"
	_mark_selected(head, head_enabled)
	body.text = "蜈蚣" if game.player.character_id == "centipede" else "蜘蛛"
	for id in preset_buttons:
		var entry: Dictionary = preset_buttons[id]
		var button: Button = entry.button
		button.visible = entry.mode == game.range_mode
		if not button.visible: continue
		_mark_selected(button, game.range_preset == id and not game.range_barrage)
		var description = "切换 1–4 档对比弹幕"
		if id != "core": description = Catalog.LINKS[id].effect if entry.mode == "link" else Catalog.effect(id, rank)
		button.tooltip_text = button.accessibility_name + "\n" + description

func _mark_selected(button: Button, selected: bool):
	var style = button.get_theme_stylebox("normal") as StyleBoxFlat
	style.bg_color = Color("33312a") if selected else Color.TRANSPARENT
	style.border_color = Guide.ACCENT if selected else Guide.FAINT
	style.border_width_bottom = 2 if selected else 1

func reset_reading():
	next_reading = game.run.elapsed
	refresh()

func refresh():
	var run = game.run
	if run.elapsed < next_reading: return
	next_reading = run.elapsed + .20
	var duration: float = run.elapsed - game.range_sample_started
	var damage: float = run.damage_done - game.range_damage_start
	var dps = "—" if duration < 1.0 else str(roundi(damage / duration))
	var value = "%s DPS       %d 总伤害" % [dps, roundi(damage)]
	if tally.text != value: tally.text = value

func fit(view: Vector2):
	var factor = minf(clampf((view.y - 28.0) / size.y, .48, 1.0), clampf(view.x / 920.0, .48, 1.0))
	scale = Vector2.ONE * factor
	position = Vector2(view.x - WIDTH * factor - 16.0, maxf(12.0, (view.y - size.y * factor) * .5))
