extends Panel

const Guide = preload("res://scripts/field_guide.gd")
const UI = preload("res://scripts/game_ui.gd")
const Gear = preload("res://scripts/rogue/rogue_gear_art.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const WIDTH = 332.0
const MODES = {"skill": "技能", "link": "联动", "fusion": "二合"}
const FORMATIONS = {"single": "单靶", "pack": "群靶", "boss": "首领", "swarm": "虫潮"}
const RANK_Y = 103.0
const RANK_COLUMNS = 5
const FILTER_Y = 172.0
const GRID_Y = 207.0
const ROW_HEIGHT = 67.0
const PAGE_SIZE = 16
const ACTION_STYLE := &"RangeAction"
const OPTION_STYLE := &"RangeOption"
const SELECTED_STYLE := &"RangeSelected"
const SURFACE := Color("#272530")
const TILE := Color("#35323e")
const LINE := Color("#4b4654")
const TEXT := Color("#f5ebdf")
const MUTED := Color("#c1b7c0")
const ACCENT := Color("#f1ca89")
static var range_theme: Theme

var game
var barrage: Button
var head: Button
var body: Button
var link: Button
var mode_buttons: Dictionary = {}
var rank_buttons: Array[Button] = []
var formation_buttons: Dictionary = {}
var preset_buttons: Dictionary = {}
var filter_buttons: Dictionary = {}
var preset_lists: Dictionary = {}
var filter_element = ""
var last_mode = ""
var page = 0
var previous_page: Button
var next_page: Button
var page_reading: Label
var tally: Label
var next_reading = 0.0

func setup(owner):
	game = owner
	name = "RangeHUD"
	z_index = 4
	mouse_filter = MOUSE_FILTER_STOP
	theme = _make_theme()
	add_theme_stylebox_override("panel", UI.flat_style(SURFACE, LINE, 6))
	UI.protect(self)
	UI.Motion.skip(self)
	Guide.label(self, ExpeditionText.text("组合试玩") if game.combination_trial else ExpeditionText.text("技能测试场"), Rect2(20, 13, 128, 30), 22, TEXT)
	var exit := _button(ExpeditionText.text("返回"), Rect2(260, 11, 52, 34), game.show_menu, 15, ACTION_STYLE)
	exit.name = "ExitRange"
	barrage = _button(ExpeditionText.text("满配"), Rect2(201, 11, 52, 34), game.start_range_barrage, 15, ACTION_STYLE)
	barrage.name = "RangeBarrage"
	barrage.tooltip_text = ExpeditionText.text("试打十阶体节和四档头弹")
	Guide.rule(self, Rect2(20, 47, 292, 1), LINE)
	var modes = MODES.keys()
	for i in modes.size():
		var mode: String = modes[i]
		var tab := _button(ExpeditionText.text(MODES[mode]), Rect2(20 + i * 99, 55, 94, 34), game.select_range_mode.bind(mode), 16, ACTION_STYLE)
		tab.name = "RangeMode_" + mode
		mode_buttons[mode] = tab
	for i in Catalog.MAX_LEVEL:
		var rank = i + 1
		var at := Vector2(20 + i % RANK_COLUMNS * 40, RANK_Y + floori(float(i) / RANK_COLUMNS) * 31)
		var button := _button(str(rank), Rect2(at, Vector2(36, 27)), game.set_range_rank.bind(rank), 18)
		button.name = "RangeRank_%d" % rank
		button.tooltip_text = ExpeditionText.text("%d 阶 · 快捷键 %d") % [rank, rank % 10]
		rank_buttons.append(button)
	link = _button(ExpeditionText.text("联动 关"), Rect2(221, RANK_Y + 11, 91, 34), game.toggle_range_link, 15)
	link.name = "RangeLinkSwitch"
	link.tooltip_text = ExpeditionText.text("同一批目标、同阶体节下开关联动")
	var filters: Array = [""] + Catalog.ELEMENT_ORDER
	var filter_width := (292.0 - (filters.size() - 1) * 4.0) / filters.size()
	for i in filters.size():
		var element: String = filters[i]
		var label: String = ExpeditionText.text("全") if element.is_empty() else ExpeditionText.text(Catalog.ELEMENT_NAMES[element])
		var rect := Rect2(20 + i * (filter_width + 4.0), FILTER_Y, filter_width, 28)
		var button := _button(label, rect, set_element.bind(element), 14)
		button.name = "RangeElement_" + ("all" if element.is_empty() else element)
		filter_buttons[element] = button
	preset_lists = {"skill": ["core"] + Catalog.ACTIVES, "link": Catalog.LINKS.keys(), "fusion": Catalog.FUSED}
	for mode in modes:
		for id in preset_lists[mode]:
			preset_buttons[id] = make_preset(id, Vector2.ZERO)
	var pager_y = GRID_Y + PAGE_SIZE / 4 * ROW_HEIGHT + 2.0
	previous_page = _button(ExpeditionText.text("‹ 上页"), Rect2(20, pager_y, 87, 31), change_page.bind(-1), 14, ACTION_STYLE)
	next_page = _button(ExpeditionText.text("下页 ›"), Rect2(225, pager_y, 87, 31), change_page.bind(1), 14, ACTION_STYLE)
	previous_page.name = "RangePrevious"
	next_page.name = "RangeNext"
	page_reading = Guide.label(self, "", Rect2(110, pager_y, 112, 31), 15, MUTED)
	page_reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page_reading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var footer_y = pager_y + 43.0
	Guide.rule(self, Rect2(20, footer_y - 8.0, 292, 1), LINE)
	if game.run.training:
		var formations = FORMATIONS.keys()
		var button_width = (292.0 - (formations.size() - 1) * 4.0) / formations.size()
		for i in formations.size():
			var formation: String = formations[i]
			var button := _button(ExpeditionText.text(FORMATIONS[formation]), Rect2(20 + i * (button_width + 4.0), footer_y, button_width, 35),
				game.set_range_formation.bind(formation), 15)
			button.name = "RangeFormation_" + formation
			formation_buttons[formation] = button
		footer_y += 42.0
	var reset := _button(ExpeditionText.text("复位"), Rect2(20, footer_y, 117, 34), game.apply_skill_range.bind(true), 15)
	reset.name = "ResetRange"
	head = _button(ExpeditionText.text("头弹 关"), Rect2(151, footer_y, 72, 34), game.toggle_range_head, 14)
	head.name = "RangeHead"
	head.tooltip_text = ExpeditionText.text("头部攻击")
	body = _button("", Rect2(235, footer_y, 77, 34), game.toggle_range_body, 15)
	body.name = "RangeBody"
	body.tooltip_text = ExpeditionText.text("切换虫体")
	Guide.rule(self, Rect2(20, footer_y + 46.0, 292, 1), LINE)
	tally = Guide.label(self, "", Rect2(21, footer_y + 54.0, 292, 25), 17, MUTED)
	tally.name = "RangeReading"
	size = Vector2(WIDTH, footer_y + 92.0)
	refresh_controls()
	reset_reading()
	game.db.gear_presentation_changed.connect(refresh_controls)


static func _make_theme() -> Theme:
	if range_theme != null: return range_theme
	range_theme = UI.theme().duplicate() as Theme
	var focus := UI.flat_style(Color.TRANSPARENT, Color("#c1c5d2"), 6, 3)
	focus.draw_center = false
	focus.set_expand_margin_all(1)
	for variant in [ACTION_STYLE, OPTION_STYLE, SELECTED_STYLE]:
		range_theme.set_type_variation(variant, &"Button")
		var selected: bool = variant == SELECTED_STYLE
		var plain: bool = variant == ACTION_STYLE
		var fill := Color("#554536") if selected else (Color.TRANSPARENT if plain else TILE)
		var border := Color("#b9996d") if selected else Color.TRANSPARENT
		var hover := Color("#65523e") if selected else Color("#433e4c")
		var pressed := Color("#493c31") if selected else Color("#2b2934")
		range_theme.set_stylebox("normal", variant, UI.flat_style(fill, border, 6, 3))
		range_theme.set_stylebox("hover", variant, UI.flat_style(hover, border, 6, 3))
		range_theme.set_stylebox("pressed", variant, UI.flat_style(pressed, border, 6, 3))
		range_theme.set_stylebox("hover_pressed", variant, UI.flat_style(pressed, border, 6, 3))
		range_theme.set_stylebox("disabled", variant, UI.flat_style(Color(fill, fill.a * .47), Color(border, border.a * .4), 6, 3))
		range_theme.set_stylebox("focus", variant, focus)
		range_theme.set_color("font_color", variant, ACCENT if selected else (MUTED if plain else TEXT))
		for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			range_theme.set_color(state, variant, ACCENT if selected else TEXT)
		range_theme.set_color("font_disabled_color", variant, Color("#b7a180") if selected else Color("#89818c"))
	return range_theme


func _button(text: String, rect: Rect2, callback: Callable, font_size: int, variant := OPTION_STYLE) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = variant
	button.set_meta(&"range_base_style", variant)
	button.add_theme_font_size_override("font_size", font_size)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	button.position = rect.position
	button.custom_minimum_size = rect.size
	UI.protect(button)
	add_child(button)
	button.size = rect.size
	return button


func make_preset(id: String, at: Vector2) -> Button:
	var recipe: Dictionary = Catalog.LINKS.get(id, {})
	var button := _button("", Rect2(at, Vector2(69, 63)), game.select_range_preset.bind(id), 14)
	button.name = "RangePreset_" + id
	var texture_ids: Array = [id] if recipe.is_empty() else recipe.parts
	for i in texture_ids.size():
		var emblem = TextureRect.new()
		var edge = 36.0 if texture_ids.size() == 1 else 27.0
		emblem.texture = UI.icon_texture("burst") if id == "core" else Gear.texture(game.db, texture_ids[i])
		emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emblem.position = Vector2(16.5, 5) if texture_ids.size() == 1 else Vector2(6 + i * 30, 10)
		emblem.size = Vector2.ONE * edge
		emblem.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(emblem)
	var label = Guide.label(button, "", Rect2(1, 41, 67, 19), 13, TEXT)
	label.name = "PresetName"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return button

func refresh_controls():
	if not is_inside_tree(): return
	if last_mode != game.range_mode:
		last_mode = game.range_mode
		filter_element = ""
		page = maxi(0, preset_lists[last_mode].find(game.range_preset)) / PAGE_SIZE
	for mode in mode_buttons:
		_mark_selected(mode_buttons[mode], mode == game.range_mode)
	_mark_selected(barrage, game.range_barrage)
	var rank: int = game.range_rank
	for i in rank_buttons.size():
		var button: Button = rank_buttons[i]
		button.disabled = game.range_mode == "fusion" and i + 1 < Catalog.PATTERN_LEVELS
		_mark_selected(button, rank == i + 1)
	var linked: bool = game.range_mode == "link" and game.run.links.values().has(game.range_preset)
	link.text = ExpeditionText.text("联动 开") if linked else ExpeditionText.text("联动 关")
	link.disabled = game.range_mode != "link" or game.range_rank < 2
	_mark_selected(link, linked)
	for formation in formation_buttons:
		_mark_selected(formation_buttons[formation], formation == game.range_formation)
	var head_enabled: bool = game.run.training_head
	head.text = ExpeditionText.text("头弹 开") if head_enabled else ExpeditionText.text("头弹 关")
	head.disabled = game.range_preset == "core"
	_mark_selected(head, head_enabled)
	body.text = ExpeditionText.text("蜈蚣") if game.player.character_id == "centipede" else ExpeditionText.text("蜘蛛")
	for element in filter_buttons:
		var button: Button = filter_buttons[element]
		button.visible = game.range_mode != "fusion"
		_mark_selected(button, element == filter_element)
	var ids = matching_presets()
	var pages = maxi(1, ceili(float(ids.size()) / PAGE_SIZE))
	page = clampi(page, 0, pages - 1)
	var shown = ids.slice(page * PAGE_SIZE, (page + 1) * PAGE_SIZE)
	previous_page.visible = pages > 1
	next_page.visible = pages > 1
	page_reading.visible = pages > 1
	previous_page.disabled = page == 0
	next_page.disabled = page == pages - 1
	page_reading.text = "%d / %d" % [page + 1, pages]
	for id in preset_buttons: preset_buttons[id].visible = id in shown
	for i in shown.size():
		var id: String = shown[i]
		var button: Button = preset_buttons[id]
		button.position = Vector2(20 + (i % 4) * 74, GRID_Y + floori(i / 4.0) * ROW_HEIGHT)
		_mark_selected(button, game.range_preset == id and not game.range_barrage)
		var title: String = ExpeditionText.text("头弹")
		var description = ExpeditionText.text("头弹有四档，五至十阶使用第四档。")
		if last_mode == "link":
			title = ExpeditionText.text(Catalog.LINKS[id].title)
			description = game.db.gear_text(Catalog.LINKS[id].effect)
		elif id != "core":
			title = game.db.gear_name(id)
			description = game.db.gear_effect(id, rank, true)
		button.get_node("PresetName").text = title
		button.accessibility_name = title
		button.tooltip_text = title + "\n" + description
		if id != "core" and last_mode == "skill":
			button.tooltip_text += "\n" + Catalog.element_caption(Catalog.attack_element(id))

func matching_presets() -> Array:
	var ids: Array = preset_lists[game.range_mode]
	if filter_element.is_empty(): return ids
	return ids.filter(func(id): return Catalog.attack_element(id) == filter_element)

func set_element(element: String):
	filter_element = element
	page = 0
	refresh_controls()

func change_page(direction: int):
	page += direction
	refresh_controls()

func _mark_selected(button: Button, selected: bool):
	var variant: StringName = SELECTED_STYLE if selected else button.get_meta(&"range_base_style")
	if button.theme_type_variation != variant:
		button.theme_type_variation = variant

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
	var value = ExpeditionText.text("%s DPS       %d 总伤害") % [dps, roundi(damage)]
	if tally.text != value: tally.text = value

func fit(view: Vector2):
	var factor = minf(clampf((view.y - 28.0) / size.y, .48, 1.0), clampf(view.x / 920.0, .48, 1.0))
	scale = Vector2.ONE * factor
	position = Vector2(view.x - WIDTH * factor - 16.0, maxf(12.0, (view.y - size.y * factor) * .5))
