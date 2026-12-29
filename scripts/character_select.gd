extends Control
## Quiet selection screen: lobby bodies, pictograms and contextual explanations.
const UI = preload("res://scripts/game_ui.gd")
const Guide = preload("res://scripts/field_guide.gd")
const Roster = preload("res://scripts/character_roster.gd")
const Stage = preload("res://scripts/character_stage.gd")
const Symbols = preload("res://scripts/field_symbols.gd")
const SYMBOL_KEYS = Symbols.CHARACTER_KEYS
var game
var cards: Dictionary = {}
var stats: Dictionary = {}
var content: Control
var dossier: Control
var stage
var status: Label
var deploy_button: Button
var back_button: Button
var unlock_panel: Control
var unlock_progress: Label
var purchase_button: Button
var preview_id = "centipede"
var transition: Tween
var cave_swarm = false

func setup(owner_game, single_expedition: bool = false):
	game = owner_game; UI.protect(self); theme = UI.theme()
	cave_swarm = single_expedition
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_STOP
	preview_id = str(game.save.state.selected_character)
	resized.connect(layout_content); rebuild()

func layout_content():
	if not is_instance_valid(content): return
	var factor = minf(size.x / 1440.0, size.y / 900.0)
	content.scale = Vector2.ONE * factor
	content.position = (size - Vector2(1440, 900) * factor) * .5

static func symbol_texture(key: String) -> Texture2D:
	return Symbols.texture(key)

func symbol(parent: Control, key: String, at: Vector2, extent: float = 36) -> TextureRect:
	var node = TextureRect.new(); node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.texture = symbol_texture(key); node.name = "Symbol_" + key; node.position = at; node.size = Vector2.ONE * extent
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.mouse_filter = MOUSE_FILTER_IGNORE; node.material = UI.icon_material()
	node.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; parent.add_child(node)
	return node

func rebuild():
	for child in get_children(): remove_child(child); child.queue_free()
	cards.clear()
	content = Control.new(); content.name = "NestCanvas"; content.size = Vector2(1440, 900); add_child(content)
	Guide.page(content)
	back_button = Guide.button(content, "", Rect2(64, 27, 54, 48), game.show_menu)
	back_button.tooltip_text = game.db.ui("Back to base", "返回基地")
	symbol(back_button, "back", Vector2(12, 9), 30)
	Guide.label(content, game.db.ui("NEST", "虫巢"), Rect2(144, 29, 260, 45), 25)
	Guide.rule(content, Rect2(64, 89, 1310, 1))
	stage = Stage.new(); stage.name = "CharacterStage"; stage.position = Vector2(64, 104); stage.size = Vector2(830, 596)
	content.add_child(stage); stage.setup(preview_id)
	UI.Motion.tag(stage, 1, Vector2.ZERO, .6)
	var inspect = Control.new(); inspect.name = "InspectHint"; inspect.position = Vector2(86, 650); inspect.size = Vector2(40, 40)
	inspect.mouse_filter = MOUSE_FILTER_STOP; inspect.tooltip_text = game.db.ui("Drag to rotate · Scroll to zoom", "拖动观察 · 滚轮缩放")
	content.add_child(inspect); symbol(inspect, "inspect", Vector2.ZERO, 32).modulate = Color(Guide.PAPER, .55)
	Guide.rule(content, Rect2(915, 154, 1, 470), Color(Guide.PAPER, .15))
	dossier = Control.new(); dossier.name = "CharacterDossier"; dossier.position = Vector2(952, 154); dossier.size = Vector2(418, 504); content.add_child(dossier)
	Guide.rule(content, Rect2(64, 716, 1310, 1))
	for id in Roster.ids():
		var card = Guide.button(content, "", Rect2(64 + Roster.ids().find(id) * 430, 739, 408, 85), func(): choose(id), false, 22)
		card.name = "Choose_" + id; card.tooltip_text = ExpeditionText.text(str(Roster.config(id).display_name))
		cards[id] = card
		symbol(card, id, Vector2(20, 18), 48)
		Guide.label(card, ExpeditionText.text(str(Roster.config(id).display_name)), Rect2(89, 15, 224, 52), 29)
		var state_icon = symbol(card, "confirm", Vector2(351, 27), 30)
		state_icon.name = "SelectionState"
	deploy_button = Guide.button(content, "", Rect2(952, 739, 418, 85), deploy, true, 26)
	deploy_button.name = "DeployCharacter"
	status = Guide.label(content, "", Rect2(66, 851, 1250, 30), 16, Guide.ACCENT)
	status.visible = false
	update_dossier(); layout_content()

func metric(key: String, icon_key: String, value: String, at: Vector2, tip: String):
	var group = Control.new(); group.position = at; group.size = Vector2(128, 126)
	group.name = "Metric_" + key; group.mouse_filter = MOUSE_FILTER_STOP; group.tooltip_text = tip
	dossier.add_child(group); stats[key] = group
	symbol(group, icon_key, Vector2(40, 0), 44)
	var number = Guide.label(group, value, Rect2(0, 63, 128, 52), 24 if value.length() > 6 else 29)
	number.name = "Amount"; number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func update_dossier():
	if is_instance_valid(transition): transition.kill()
	for child in dossier.get_children(): dossier.remove_child(child); child.queue_free()
	stats.clear(); unlock_panel = null; unlock_progress = null; purchase_button = null
	var data = Roster.config(preview_id)
	var spider = preview_id == "spider"
	var unlocked = game.save.character_unlocked(preview_id)
	Guide.label(dossier, ExpeditionText.text(str(data.display_name)), Rect2(0, 0, 418, 110), 68)
	Guide.rule(dossier, Rect2(2, 126, 412, 1))
	var capacity_text = ExpeditionText.text(str(data.equipment_rule))
	var capacity = ExpeditionText.text("不限") if cave_swarm and not spider else str(data.slot_cap)
	metric("mounts", "body", capacity, Vector2(0, 159), game.db.ui("Maximum weapon mounts", "挂点上限") + " · " + capacity_text)
	var health = "%d%%" % roundi(float(data.health_multiplier) * 100)
	if cave_swarm: health = "%d" % (game.Run.STARTING_HEALTH + game.base_progress.upgrade_value("health"))
	metric("health", "health", health, Vector2(143, 159), ExpeditionText.text("初始生命") if cave_swarm else game.db.ui("Base health multiplier", "基础生命系数"))
	metric("speed", "speed", "%d%%" % roundi(float(data.speed_multiplier) * 100), Vector2(286, 159), game.db.ui("Base movement speed multiplier", "基础移速系数"))
	Guide.rule(dossier, Rect2(2, 302, 412, 1))
	var skill = Control.new(); skill.name = "CharacterAbility"; skill.position = Vector2(0, 330); skill.size = Vector2(418, 74)
	skill.mouse_filter = MOUSE_FILTER_STOP
	skill.tooltip_text = ExpeditionText.text("短暂冲刺并闪避伤害。") if cave_swarm else game.db.ui("Draw enemies into your firing zone with silk." if spider else "Coil up to concentrate mounted firepower.", "丝线牵敌，聚入火力范围。" if spider else "盘绕身体，集中武器火力。")
	dossier.add_child(skill)
	symbol(skill, "speed" if cave_swarm else ("silk" if spider else "coil"), Vector2(3, 7), 48)
	Guide.label(skill, ExpeditionText.text("冲刺") if cave_swarm else game.db.ui("PULL" if spider else "COIL", "牵引" if spider else "盘绕"), Rect2(70, 9, 210, 48), 24)
	symbol(skill, "timer", Vector2(294, 18), 27)
	var cooldown = "%d s" % int(data.skill_cooldown)
	if cave_swarm:
		cooldown = ExpeditionText.text("无冷却")
	Guide.label(skill, cooldown, Rect2(332, 14, 84, 42), 23).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if spider and not unlocked:
		unlock_panel = Control.new(); unlock_panel.name = "SpiderUnlock"; unlock_panel.position = Vector2(0, 433); unlock_panel.size = Vector2(418, 119)
		unlock_panel.mouse_filter = MOUSE_FILTER_STOP; unlock_panel.tooltip_text = unlock_text("spider")
		dossier.add_child(unlock_panel)
		symbol(unlock_panel, "lock", Vector2(0, 1), 25)
		Guide.label(unlock_panel, game.db.ui("PERMANENT", "永久解锁"), Rect2(38, 0, 175, 38), 18, Guide.ACCENT)
		var cost: int = game.BaseProgress.SPIDER_PRICE if cave_swarm else game.save.character_price("spider")
		var balance: int = game.base_progress.gold if cave_swarm else int(game.save.state.meta)
		unlock_progress = Guide.label(unlock_panel, "%d / %d" % [balance, cost], Rect2(215, 0, 200, 38), 20)
		unlock_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		unlock_progress.tooltip_text = ExpeditionText.text("基地金币 / 解锁价格") if cave_swarm else game.db.ui("Evolution points / price", "持有进化点 / 解锁价格")
		var caption = ExpeditionText.text("%d 金币 · 解锁蜘蛛") % cost if cave_swarm else game.db.ui("UNLOCK  %d", "解锁  %d") % cost
		purchase_button = Guide.button(unlock_panel, caption, Rect2(0, 48, 418, 56), purchase_spider, true, 23)
		purchase_button.name = "PurchaseSpider"
		purchase_button.disabled = balance < cost
		var shortage = ExpeditionText.text("还需 %d 金币") if cave_swarm else game.db.ui("Need %d more evolution points.", "还需 %d 进化点。")
		purchase_button.tooltip_text = shortage % (cost - balance) if purchase_button.disabled else unlock_text("spider")
	for id in cards:
		var active = id == preview_id
		for state in ["normal", "hover", "pressed", "hover_pressed"]: cards[id].add_theme_stylebox_override(state, Guide.skin(active or state != "normal", active))
		var chosen = str(game.save.state.selected_character) == id
		var state_icon = cards[id].get_node("SelectionState")
		state_icon.texture = symbol_texture("confirm" if chosen else "lock")
		state_icon.visible = chosen or not game.save.character_unlocked(id)
		cards[id].tooltip_text = ExpeditionText.text(str(Roster.config(id).display_name)) + " · " + (game.db.ui("Selected for next run", "下次出战") if chosen else (game.db.ui("Select", "选择") if game.save.character_unlocked(id) else unlock_text(id)))
	deploy_button.text = game.db.ui("DEPLOY  →", "出击  →") if unlocked else game.db.ui("CENTIPEDE  →", "蜈蚣出击  →")
	deploy_button.tooltip_text = game.db.ui("Choose an expedition", "选择远征") if unlocked else unlock_text("spider")
	status.text = ""; status.visible = false
	dossier.modulate.a = 0
	transition = create_tween(); transition.tween_property(dossier, "modulate:a", 1.0, .24)

func unlock_text(id: String) -> String:
	if id == "spider":
		if cave_swarm: return ExpeditionText.text("花费 %d 基地金币，在本存档永久解锁蜘蛛。") % game.BaseProgress.SPIDER_PRICE
		return game.db.ui("Spend %d evolution points to permanently unlock Spider.", "消耗 %d 进化点，永久解锁蜘蛛。") % game.save.character_price(id)
	return game.db.ui("Available from the start", "初始角色")

func purchase_spider():
	var bought: bool = game.choose_campaign_character("spider", true) if cave_swarm else game.save.unlock_character("spider")
	if not bought: show_error(); return
	game.audio_system.play(70)
	update_dossier()

func show_error():
	status.text = game.db.ui("Could not save changes. Please try again.", "更改未能保存，请重试。")
	status.visible = true

func choose(id: String):
	if not Roster.has_character(id): return
	preview_id = id; stage.show_character(id)
	var unlocked = game.save.character_unlocked(id)
	var saved: bool = true
	if unlocked: saved = game.choose_campaign_character(id) if cave_swarm else game.save.select_character(id)
	update_dossier()
	if not saved: show_error()
	elif unlocked: game.audio_system.play(70)

func deploy():
	var id = preview_id if game.save.character_unlocked(preview_id) else "centipede"
	var selected: bool = game.choose_campaign_character(id) if cave_swarm else game.save.select_character(id)
	if not selected: show_error(); return
	game.show_missions()
