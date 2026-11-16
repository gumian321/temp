extends Control

const Guide = preload("res://scripts/field_guide.gd")
const UI = preload("res://scripts/game_ui.gd")
const Gear = preload("res://scripts/rogue/rogue_gear_art.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const Progress = preload("res://scripts/rogue/rogue_base_progress.gd")
const CATEGORIES = {"weapons": "武器专精", "survival": "生存", "mobility": "机动", "logistics": "后勤"}

var game
var progress: Progress
var category = "weapons"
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
	Guide.label(self, "基地强化", Rect2(80, 77, 560, 72), 48)
	UI.icon(self, "gold_coin", Vector2(1055, 96), 35)
	balance = Guide.label(self, "", Rect2(1100, 91, 260, 45), 25, Gear.BRASS)
	balance.name = "BaseGoldBalance"
	Guide.rule(self, Rect2(80, 169, 1280, 1))

	var index = 0
	for key in CATEGORIES:
		var tab = Guide.button(self, CATEGORIES[key], Rect2(80 + 199 * index, 193, 183, 51),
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
	Guide.button(self, "← 返回基地", Rect2(80, 782, 254, 56), game.show_menu, false, 22)
	Guide.button(self, "准备出击 →", Rect2(1086, 782, 274, 56), game.show_characters, true, 24)
	_show_category(category)
	UI.focus_if_live.call_deferred(weakref(tabs[category]))

func _show_category(key: String):
	category = key
	for id in tabs: tabs[id].set_pressed_no_signal(id == key)
	for child in offers.get_children():
		offers.remove_child(child)
		child.queue_free()
	balance.text = "储备金币 %d" % progress.gold
	notice.text = ""
	if key == "weapons":
		_show_weapons()
	else:
		_show_upgrades()

func _show_weapons():
	Guide.label(offers, "每项独立解锁。出击前可选一个已解锁的技能，直接从二阶起手。", Rect2(2, 0, 1260, 34), 20, Guide.MUTED)
	for i in Catalog.ACTIVES.size():
		var id: String = Catalog.ACTIVES[i]
		var x = (i % 4) * 324
		var y = 48 + floori(i / 4.0) * 130
		var tile = _tile(Rect2(x, y, 306, 116))
		_organ_icon(tile, id, Vector2(15, 14), 49)
		var name_label = Guide.label(tile, Catalog.name_of(id), Rect2(74, 13, 225, 36), 23)
		name_label.tooltip_text = Catalog.card(id).steps[1]
		var owned = id in progress.specializations
		var caption = "已解锁 · 二阶" if owned else "解锁 · %d 金币" % Progress.STARTER_PRICE
		var buy = Guide.button(tile, caption, Rect2(74, 60, 214, 42), _buy.bind(id, true), false, 18)
		buy.name = "BuySpecialization_" + id
		buy.disabled = not progress.can_buy_specialization(id)
		buy.tooltip_text = Catalog.card(id).steps[1]

func _show_upgrades():
	Guide.label(offers, "购买后对每次出击生效。下方显示累计效果与下一阶价格。", Rect2(2, 0, 1260, 34), 20, Guide.MUTED)
	var index = 0
	for id in Progress.UPGRADES:
		var spec: Dictionary = Progress.UPGRADES[id]
		if spec.category != category: continue
		var tile = _tile(Rect2(0, 48 + index * 132, 1278, 114))
		_organ_icon(tile, spec.icon, Vector2(25, 27), 60)
		Guide.label(tile, spec.title, Rect2(114, 17, 416, 40), 28)
		Guide.label(tile, spec.effect, Rect2(114, 61, 426, 33), 20, Guide.MUTED)
		var rank = progress.upgrade_rank(id)
		var cost = progress.upgrade_cost(id)
		var current: String = spec.format % progress.upgrade_value(id)
		var effect = "%d 阶 · %s" % [rank, current] if rank > 0 else "未强化"
		if cost > 0: effect += "  →  " + (spec.format % progress.upgrade_value(id, rank + 1))
		Guide.label(tile, effect, Rect2(610, 32, 374, 48), 24, Gear.BRASS)
		var caption = "%d 金币 · 升阶" % cost if cost > 0 else "已满阶"
		var buy = Guide.button(tile, caption, Rect2(1010, 29, 237, 56), _buy.bind(id, false), true, 22)
		buy.name = "BuyUpgrade_" + id
		buy.disabled = cost == 0 or progress.gold < cost
		index += 1

func _tile(rect: Rect2) -> Panel:
	var tile = Panel.new()
	tile.position = rect.position
	tile.size = rect.size
	tile.mouse_filter = MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", UI.flat_style(Color("282724"), Color("555047"), 0))
	offers.add_child(tile)
	return tile

func _organ_icon(parent: Control, id: String, at: Vector2, size_px: float):
	var icon = UI.icon(parent, "body", at, size_px) as TextureRect
	icon.texture = Gear.texture(game.db, id)
	icon.material = null

func _buy(id: String, specialization: bool):
	if game.screen != "base_upgrade": return
	var purchased = progress.buy_specialization(id) if specialization else progress.buy_upgrade(id)
	_show_category(category)
	if not purchased:
		notice.text = "这次购买未完成，请核对余额后重试。"
	else:
		game.audio_system.play(70)
	var button_name = ("BuySpecialization_" if specialization else "BuyUpgrade_") + id
	var button = offers.find_child(button_name, true, false)
	UI.focus_if_live.call_deferred(weakref(button if button != null and not button.disabled else tabs[category]))
