extends Control

const Guide = preload("res://scripts/field_guide.gd")
const UI = preload("res://scripts/game_ui.gd")
const Gear = preload("res://scripts/rogue/rogue_gear_art.gd")
const Run = preload("res://scripts/rogue/rogue_run.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")

var game
var balance: Label
var heal: Button
var health: Label
var organs: Array[Button] = []

func setup(owner_game):
	game = owner_game
	position = Vector2(372, 192)
	size = Vector2(696, 516)
	mouse_filter = MOUSE_FILTER_IGNORE
	Guide.page(self)
	var money: Dictionary = game.campaign_currency_ui()
	var icon: String = money.icon
	UI.icon(self, icon, Vector2(40, 41), 44)
	Guide.label(self, ExpeditionText.text("行商 · 任选一项"), Rect2(94, 36, 304, 50), 25)
	UI.icon(self, icon, Vector2(408, 48), 25)
	balance = Guide.label(self, "", Rect2(437, 42, 83, 38), 23, Gear.BRASS)
	balance.name = "ShopBalance"
	var close = Guide.button(self, ExpeditionText.text("返回  [Esc]"), Rect2(521, 40, 137, 42), game.close_shop, false, 18)
	close.name = "CloseShop"
	Guide.rule(self, Rect2(36, 105, 624, 1))
	Guide.label(self, ExpeditionText.text("补血"), Rect2(37, 127, 216, 39), 23)
	heal = Guide.button(self, "", Rect2(505, 130, 152, 54), pay_heal, true, 23)
	heal.name = "BuyShopHeal"
	heal.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.icon(heal, icon, Vector2(26, 14), 25)
	UI.icon(self, "health", Vector2(40, 173), 26)
	health = Guide.label(self, "", Rect2(76, 171, 360, 34), 21, Guide.MUTED)
	Guide.rule(self, Rect2(36, 232, 624, 1))
	Guide.label(self, ExpeditionText.text("体节升阶 · 折扣 1 次"), Rect2(37, 257, 428, 38), 23)
	var scroll = ScrollContainer.new()
	scroll.position = Vector2(36, 317)
	scroll.size = Vector2(624, 158)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	scroll.add_child(row)
	for part in game.player.parts:
		var id: String = part.id
		if not game.run.build.has(id) or game.run.organ_upgrade_cost(id, true, part.segment) == 0: continue
		var button = Guide.button(row, "", Rect2(0, 0, 145, 132), promote.bind(id, part.segment), false, 21)
		button.name = "ShopUpgrade_%s_%d" % [id, part.segment]
		button.set_meta("organ", id)
		button.set_meta("mount", part.segment)
		var organ_name: String = game.run.gear_name(id)
		var art = UI.icon(button, "body", Vector2(43, 5), 58) as TextureRect
		art.texture = Gear.texture(game.db, id)
		game.db.bind_gear_text(art, &"tooltip_text", organ_name)
		art.mouse_filter = MOUSE_FILTER_PASS
		UI.icon(button, icon, Vector2(44, 95), 20)
		Guide.label(button, "", Rect2(67, 91, 61, 29), 20, Gear.BRASS).name = "Price"
		Guide.label(button, "", Rect2(42, 65, 101, 27), 17).name = "Ranks"
		game.db.bind_gear_text(button, &"tooltip_text", organ_name)
		organs.append(button)
	if organs.is_empty():
		Guide.label(self, ExpeditionText.text("装备体节后可升阶"), Rect2(42, 333, 460, 34), 19, Guide.MUTED)
	refresh_stock()
	UI.focus_if_live.call_deferred(weakref(close))

func refresh_stock():
	var run = game.run
	var available: int = run.available_currency()
	var symbol: String = game.campaign_currency_ui().symbol
	balance.text = symbol + str(available)
	health.text = "%d / %d    +%d%%" % [roundi(run.hp), roundi(run.max_hp), roundi(Run.SHOP_HEAL_FRACTION * 100.0)]
	heal.disabled = not run.can_buy_shop_heal()
	heal.text = symbol + str(run.shop_heal_price())
	heal.tooltip_text = ExpeditionText.text("生命和体节均已修复") if run.hp >= run.max_hp and not run._organs_need_repair() else ""
	for button in organs:
		var id: String = button.get_meta("organ")
		var mount: int = button.get_meta("mount")
		var cost: int = run.organ_upgrade_cost(id, true, mount)
		var rank: int = game.player.parts[game.player.part_at(mount)].fusion_level
		button.disabled = cost == 0 or available < cost
		button.get_node("Price").text = symbol + str(cost)
		button.get_node("Ranks").text = "%d → %d" % [rank, mini(rank + 1, Catalog.MAX_LEVEL)]

func pay_heal():
	if game.screen == "shop" and game.run.buy_shop_heal():
		_finish_purchase()

func promote(id: String, mount: int):
	if game.screen == "shop" and game.run.upgrade_with_currency(id, true, mount):
		_finish_purchase()

func _finish_purchase():
	game.audio_system.play(70)
	game.close_shop()
