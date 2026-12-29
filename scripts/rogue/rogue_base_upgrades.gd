extends Control

const Guide = preload("res://scripts/field_guide.gd")
const UI = preload("res://scripts/game_ui.gd")
const Gear = preload("res://scripts/rogue/rogue_gear_art.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const Progress = preload("res://scripts/rogue/rogue_base_progress.gd")
const Art = preload("res://scripts/combat_art.gd")
const CATEGORIES = {"weapons": "武器专精", "survival": "生存", "mobility": "机动", "logistics": "后勤"}

var game
var progress: Progress
var category = "weapons"
var weapon_element = ""
var tabs: Dictionary = {}
var offers: Control
var balance: Label
var notice: Label

func setup(owner_game):
	game = owner_game
	progress = game.base_progress
	size = Vector2(1440, 900)
	mouse_filter = MOUSE_FILTER_IGNORE
	Guide.page(self)
	Guide.label(self, ExpeditionText.text("基地强化"), Rect2(80, 77, 560, 72), 48)
	UI.icon(self, game.campaign_currency_ui().icon, Vector2(1216, 97), 35)
	balance = Guide.label(self, "", Rect2(1259, 91, 101, 45), 29)
	balance.name = "BaseGoldBalance"
	Guide.rule(self, Rect2(80, 169, 1280, 1))

	var index = 0
	for key in CATEGORIES:
		var tab = Guide.button(self, ExpeditionText.text(CATEGORIES[key]), Rect2(80 + 244 * index, 193, 228, 51),
			_show_category.bind(key), false, 22)
		tab.name = "BaseTab_" + key
		tab.toggle_mode = true
		tabs[key] = tab
		index += 1
	offers = Control.new()
	offers.position = Vector2(80, 267)
	offers.size = Vector2(1280, 453)
	offers.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(offers)
	notice = Guide.label(self, "", Rect2(82, 720, 1220, 34), 19, Color("ffad90"))
	notice.name = "BaseUpgradeStatus"
	Guide.rule(self, Rect2(80, 762, 1280, 1))
	Guide.button(self, ExpeditionText.text("← 返回基地"), Rect2(80, 782, 254, 56), game.show_menu, false, 22)
	Guide.button(self, ExpeditionText.text("准备出击 →"), Rect2(1086, 782, 274, 56), game.show_missions, true, 24)
	_show_category(category)
	UI.focus_if_live.call_deferred(weakref(tabs[category]))

func _show_category(key: String):
	category = key
	for id in tabs: tabs[id].set_pressed_no_signal(id == key)
	for child in offers.get_children():
		offers.remove_child(child)
		child.queue_free()
	balance.text = game.campaign_currency_ui().symbol + str(progress.gold)
	notice.text = ""
	if key == "weapons":
		_show_weapons()
	else:
		_show_upgrades()

func _show_weapons():
	Guide.label(offers, ExpeditionText.text("未携带武器时，可在整备巢领取设定的二阶起手。"), Rect2(2, 0, 1260, 34), 19, Guide.MUTED)
	var filters = [""] + Catalog.ELEMENT_ORDER
	for i in filters.size():
		var element: String = filters[i]
		var title = ExpeditionText.text("全部") if element.is_empty() else Catalog.element_caption(element)
		var filter = Guide.button(offers, title, Rect2(3 + i * 141, 38, 132, 37), _filter_weapons.bind(element),
			element == weapon_element, 17)
		filter.name = "SpecializationElement_" + ("all" if element.is_empty() else element)
		filter.toggle_mode = true
		filter.set_pressed_no_signal(element == weapon_element)
	var list = ScrollContainer.new()
	list.name = "SpecializationList"
	list.position = Vector2(0, 87)
	list.size = Vector2(1280, 358)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.follow_focus = true
	offers.add_child(list)
	var ids = Catalog.ACTIVES.filter(func(id):
		return weapon_element.is_empty() or Catalog.attack_element(id) == weapon_element)
	var grid = Control.new()
	grid.mouse_filter = MOUSE_FILTER_IGNORE
	grid.custom_minimum_size = Vector2(1257, ceili(float(ids.size()) / 5.0) * 101)
	list.add_child(grid)
	for i in ids.size():
		var id: String = ids[i]
		var x = (i % 5) * 258
		var y = floori(i / 5.0) * 101
		var tile = _tile(Rect2(x, y, 225, 94), grid)
		_organ_icon(tile, id, Vector2(12, 10), 44)
		var name_size := 21 if game.db.language.begins_with("Chinese") else 16
		var name_label = Guide.label(tile, "", Rect2(65, 2, 157, 44), name_size, Gear.tint(id))
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.name = "SpecializationName_" + id
		game.db.bind_gear_copy(name_label, &"text", game.db.gear_name.bind(id))
		tile.mouse_filter = MOUSE_FILTER_PASS
		game.db.bind_gear_copy(tile, &"tooltip_text", _specialization_tip.bind(id))
		var owned = id in progress.specializations
		var rect = Rect2(66, 47, 147, 35)
		if owned:
			var chosen = id == progress.selected_starter
			var equip = Guide.button(tile, ExpeditionText.text("二阶起手  ✓") if chosen else ExpeditionText.text("设为起手"), rect, _choose_starter.bind(id), false, 19)
			equip.name = "UseSpecialization_" + id
			game.db.bind_gear_copy(equip, &"tooltip_text", _specialization_tip.bind(id, chosen))
		else:
			var buy = _price_button(tile, rect, progress.specialization_cost(), _buy.bind(id, true), false)
			buy.name = "BuySpecialization_" + id
			buy.disabled = not progress.can_buy_specialization(id)
			game.db.bind_gear_copy(buy, &"tooltip_text", _specialization_tip.bind(id))

func _specialization_tip(id: String, chosen: bool = false) -> String:
	var tip = ExpeditionText.text("未带入武器时，出击可领取二阶%s。\n%s\n二阶 · %s") % [game.db.gear_name(id),
		game.db.gear_effect(id, 1, true), game.db.gear_effect(id, Progress.STARTER_RANK, true)]
	return tip + (ExpeditionText.text("\n点击取消。") if chosen else "")

func _filter_weapons(element: String):
	weapon_element = element
	_show_category("weapons")
	var button = offers.find_child("SpecializationElement_" + ("all" if element.is_empty() else element), true, false)
	UI.focus_if_live.call_deferred(weakref(button))

func _show_upgrades():
	var index = 0
	for id in Progress.UPGRADES:
		var spec: Dictionary = Progress.UPGRADES[id]
		if spec.category != category: continue
		if id == "coin_range" and not game.campaign_currency_ui().symbol.is_empty(): continue
		var tile = _tile(Rect2(0, 48 + index * 132, 1278, 114))
		_organ_icon(tile, spec.icon, Vector2(25, 27), 60)
		Guide.label(tile, ExpeditionText.text(spec.title), Rect2(114, 17, 416, 40), 28)
		Guide.label(tile, ExpeditionText.text(spec.effect), Rect2(114, 61, 426, 33), 20, Guide.MUTED)
		var rank = progress.upgrade_rank(id)
		var cost = progress.upgrade_cost(id)
		Guide.label(tile, ExpeditionText.text("当前  %d/%d") % [rank, spec.prices.size()], Rect2(552, 16, 155, 28), 16, Guide.MUTED)
		var current: String = spec.format % progress.upgrade_value(id) if rank > 0 else "0"
		var value = Guide.label(tile, current, Rect2(551, 48, 156, 48), 32)
		value.name = "UpgradeCurrent"
		if cost > 0:
			Guide.label(tile, "→", Rect2(719, 53, 52, 36), 23, Guide.MUTED)
			Guide.label(tile, ExpeditionText.text("下一阶"), Rect2(801, 16, 181, 28), 16, Guide.MUTED)
			Guide.label(tile, spec.format % progress.upgrade_value(id, rank + 1), Rect2(800, 48, 181, 48), 32, Gear.GREEN)
		var buy = _price_button(tile, Rect2(1024, 28, 219, 58), cost, _buy.bind(id, false), true)
		buy.name = "BuyUpgrade_" + id
		buy.disabled = cost == 0 or progress.gold < cost
		buy.tooltip_text = "%s · %s" % [ExpeditionText.text(spec.title), ExpeditionText.text(spec.effect)]
		index += 1

func _price_button(parent: Control, rect: Rect2, cost: int, action: Callable, primary: bool) -> Button:
	var money: Dictionary = game.campaign_currency_ui()
	var text = money.symbol + str(cost) if cost > 0 else ExpeditionText.text("已满")
	var button = Guide.button(parent, text, rect, action, primary, 23)
	if cost > 0:
		button.icon = UI.icon_texture(money.icon)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 28)
		button.accessibility_name = "%d %s" % [cost, money.name]
	return button

func _tile(rect: Rect2, parent: Control = null) -> Panel:
	var tile = Panel.new()
	tile.position = rect.position
	tile.size = rect.size
	tile.clip_contents = true
	tile.mouse_filter = MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", UI.flat_style(Color("20211e"), Color("40423a"), 0))
	(offers if parent == null else parent).add_child(tile)
	return tile

func _organ_icon(parent: Control, id: String, at: Vector2, size_px: float):
	var icon = UI.icon(parent, "body", at, size_px) as TextureRect
	icon.texture = Gear.texture(game.db, id)
	icon.material = null
	icon.name = "OrganIcon"

func _choose_starter(id: String):
	var selected = "" if id == progress.selected_starter else id
	var saved = progress.choose_starter(selected)
	_show_category(category)
	if not saved: notice.text = ExpeditionText.text("起手设置未保存，请重试。")
	var button = offers.find_child("UseSpecialization_" + id, true, false)
	UI.focus_if_live.call_deferred(weakref(button))

func _buy(id: String, specialization: bool):
	if game.screen != "base_upgrade": return
	var purchased = progress.buy_specialization(id) if specialization else progress.buy_upgrade(id)
	_show_category(category)
	if not purchased:
		notice.text = ExpeditionText.text("这次购买未完成，请核对余额后重试。")
	var button_name = ("UseSpecialization_" if purchased and specialization else ("BuySpecialization_" if specialization else "BuyUpgrade_")) + id
	var button = offers.find_child(button_name, true, false)
	if purchased:
		game.audio_system.play(70)
		if button != null: _play_upgrade(button.get_parent())
	UI.focus_if_live.call_deferred(weakref(button if button != null and not button.disabled else tabs[category]))

func _play_upgrade(tile: Control):
	var icon: TextureRect = tile.get_node("OrganIcon")
	var flash = TextureRect.new()
	flash.name = "UpgradeFlash"
	flash.texture = Art.texture("glint")
	flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flash.size = Vector2.ONE * 104.0
	flash.position = icon.position + (icon.size - flash.size) * .5
	flash.pivot_offset = flash.size * .5
	flash.scale = Vector2.ONE * .48
	flash.modulate = Color(Gear.GREEN, .88)
	flash.mouse_filter = MOUSE_FILTER_IGNORE
	tile.add_child(flash)
	UI.Motion.skip(flash)
	var tween = tile.create_tween().set_parallel(true)
	tween.tween_property(flash, "scale", Vector2.ONE * 1.22, .58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(flash, "modulate:a", 0.0, .58)
	var value: Label = tile.get_node_or_null("UpgradeCurrent")
	if value != null:
		value.self_modulate = Gear.GREEN
		tween.tween_property(value, "self_modulate", Color.WHITE, .62)
	tween.chain().tween_callback(flash.queue_free)
