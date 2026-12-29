extends "res://scripts/build_grid_ui.gd"
const ASSEMBLY_FACING = PI
const UI=preload("res://scripts/game_ui.gd")
const Guide=preload("res://scripts/field_guide.gd")
const BodyCanvas=preload("res://scripts/direct_body_canvas.gd")
const TrayIcon=preload("res://scripts/assembly_tray_icon.gd")
const MountControl=preload("res://scripts/build_mount_control.gd")
const Categories=preload("res://scripts/armament_categories.gd")
const DetailsPanel=preload("res://scripts/equipment_details_panel.gd")
const RogueCatalog=preload("res://scripts/rogue/rogue_catalog.gd")
const GearArt=preload("res://scripts/rogue/rogue_gear_art.gd")
const RecipeTile=preload("res://scripts/rogue/rogue_recipe_tile.gd")
const PassiveHint=preload("res://scripts/rogue/rogue_passive_hint.gd")
const BODY_RECT=Rect2(36,120,1368,592)
const DETAILS_RECT=Rect2(36,734,1368,136)
const ORGAN_BODY_RECT=Rect2(36,120,1368,664)
const ORGAN_STATUS_RECT=Rect2(36,806,1368,64)
const RESERVE_HEIGHT=78.0
const BACKPACK_HEIGHT=194.0
const RESERVE_CARD_SIZE = Vector2(168, 64)
const BACKPACK_CARD_SIZE = Vector2(256, 70)
const RECIPE_COLUMN_X=996.0
const RECIPE_GUTTER=14.0
const PASSIVE_CARD_SIZE = Vector2(180, 78)
const PASSIVE_CARD_GAP = 8
const PASSIVE_LIST_ROWS = 3
class SpiderPreview extends RefCounted:
	var head=Vector2.ZERO
	var facing=Vector2.UP
	var character_reset_serial=0
	var spider_rig=preload("res://scripts/spider_rig.gd").new()
	var counts:Array=[]
	var parts:Array=[]
	func spider_leg_count(leg:int)->int:return int(counts[leg])
	func spider_mount(leg:int,depth:int)->int:return depth*8+leg+1
	func part_at(mount:int)->int:
		for i in range(1,parts.size()):
			if int(parts[i].segment)==mount:return i
		return -1

func assembly_guidance()->String:
	if cave_swarm and game.run.campaign_armory and game.run.auto_assembly_enabled:
		return ExpeditionText.text("同名武器自动合成，等级最高的武器升一阶。")
	if cave_swarm: return ExpeditionText.text("同名武器可跨阶合成 · 拖到要保留的那一节")
	if player.character_id=="spider":return ExpeditionText.text("拖动调整腿部 · 同元素同阶叠放合成（最高四阶）")
	return ExpeditionText.text("拖到前后侧让位 · 同元素同阶叠放合成 · 右键取消") if player.character_id=="centipede" else ExpeditionText.text("拖入已占挂点将替换旧模块 · 不可撤销")

var chain_scroll: ScrollContainer
var inventory_scroll: ScrollContainer
var insert_targets: Dictionary = {}
var landing_segment = -1
var landing_left = 0.0
var drag_cancelled = false
var scroll_remainder = 0.0
var drag_pointer = Vector2.ZERO
var cave_swarm = false
var campaign_armory = false
var body_rect := BODY_RECT
var sell_button: Button
var recipe_panel: VBoxContainer
var recipe_scroll: ScrollContainer
var upgrade_button: Button
var reserve_button: Button
var auto_assembly_button: Button
var reserve_help: Label
var lead_mount: Dictionary = {}
var mount_guide: Control
var guide_clock = 0.0
var stash_open = false
var stash_store_button: Button
var passive_buttons: Dictionary = {}
var passive_scroll: ScrollContainer

func uses_ground_loot() -> bool:
	return cave_swarm and game.run.ground_loot

func organ_trading_enabled() -> bool:
	return true

func assembly_currency_text(symbol: String) -> String:
	return symbol + str(game.run.available_currency())

func setup(owner_game, allow_sales: bool = false):
	game=owner_game;player=game.player;db=game.db;theme=UI.theme();UI.protect(self)
	cave_swarm=allow_sales
	assembly_glass=UI.flat_style(Color("191b18"),Guide.FAINT,0)
	size=Vector2(1440,900);mouse_filter=Control.MOUSE_FILTER_IGNORE
	selected_segment=clampi(game.build_selected_segment,0,player.segment_count())
	if uses_ground_loot() and not game.run.reserve.is_empty():
		var index: int = game.run.reserve.size() - 1
		selected_data = {"kind": "inventory", "index": index}
		selected_data.merge(game.run.reserve_item(index))
	elif not cave_swarm and game.reward_flow_active and not player.pending.is_empty():
		selected_data={"kind":"inventory","index":0,"id":player.pending[0]}
	rebuild()

var assembly_glass:StyleBoxFlat
var details_panel: DetailsPanel
var passive_hint: PassiveHint
var body_canvas
var spider_preview
func merge_carried_weapons():
	if uses_ground_loot() and game.run.auto_merge_weapons():
		selected_data = {}
		inspected_data = {}
		hovered_target = {}

func rebuild():
	if not is_inside_tree() or is_queued_for_deletion():return
	merge_carried_weapons()
	rebuilding=true
	var old_poses=body_canvas.display_poses.duplicate(true) if is_instance_valid(body_canvas) else {}
	var old_center=body_canvas.center if is_instance_valid(body_canvas) else Vector2.ZERO
	var old_adjusted=body_canvas.view_adjusted if is_instance_valid(body_canvas) else false
	var old_zoom=body_canvas.zoom if is_instance_valid(body_canvas) and (old_adjusted or player.parts.size()-1<=old_poses.size()) else 0.0
	var old_pan=body_canvas.pan if is_instance_valid(body_canvas) else Vector2.ZERO
	for child in get_children():remove_child(child);child.queue_free()
	mount_guide = null
	passive_buttons.clear()
	passive_scroll = null
	recipe_scroll = null
	inventory.clear();slots.clear();segment_buttons.clear();insert_targets.clear()
	var base_refit: bool = cave_swarm and game.run.base_refit
	campaign_armory = uses_ground_loot() and game.run.campaign_armory
	var heading := Guide.label(self, ExpeditionText.text("当前配装") if base_refit else ExpeditionText.text("装备"),
		Rect2(52, 30, 166, 50), 30)
	heading.name = "AssemblyTitle"
	var heading_width := heading.get_theme_font("font").get_string_size(heading.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	if heading_width > 166:
		heading.add_theme_font_size_override("font_size", floori(30.0 * 166 / heading_width))
	if uses_ground_loot():
		var active := 0
		for part in player.parts.slice(1):
			if RogueCatalog.card(part.id).get("kind") == "active": active += 1
		var passive = RogueCatalog.count_slots(game.run.build, "passive")
		var installed: int = player.parts.size() - 1
		var capacity = text_at(ExpeditionText.text("武器节 %d") % installed, Vector2(236, 20), Vector2(190, 31), 21)
		capacity.name = "SegmentCapacity"
		var usage = text_at(ExpeditionText.text("主动 %d · 被动 %d") % [active, passive], Vector2(236, 52), Vector2(205, 50), 15)
		if player.detached_module_count() > 0: usage.text += ExpeditionText.text(" · 断节 %d") % player.detached_module_count()
		usage.name = "SegmentTypes"
		usage.add_theme_color_override("font_color", Guide.MUTED)
	else:
		text_at(ExpeditionText.text("已安装 / 容量"),Vector2(206,23),Vector2(170,22),13).add_theme_color_override("font_color",Guide.MUTED)
		var capacity=text_at("%02d / %d"%[player.parts.size()-1,10 if cave_swarm else player.module_cap()],Vector2(206,48),Vector2(170,32),22)
		capacity.mouse_filter=MOUSE_FILTER_PASS;capacity.tooltip_text=ExpeditionText.text("已安装模块 / 身体容量")
	if cave_swarm:
		if uses_ground_loot():
			var wallet: Dictionary = game.campaign_currency_ui() if game.run.uses_gold() else {"icon": "scrap", "symbol": ""}
			UI.icon(self, wallet.icon, Vector2(453, 21), 24)
			var amount = text_at(assembly_currency_text(wallet.symbol), Vector2(485, 18), Vector2(144, 29), 19)
			amount.name = "EquipmentCurrency"
		else:
			text_at(ExpeditionText.text("矿石 %d")%game.run.currency,Vector2(408,28),Vector2(180,30),19)
			text_at(ExpeditionText.text("拖动调整挂点 · 点击体节可出售"),Vector2(408,60),Vector2(350,25),16).add_theme_color_override("font_color",Guide.MUTED)
	else: make_fusion_hint(Vector2(442,25))
	if player.character_id=="spider":
		spider_preview=SpiderPreview.new();spider_preview.parts=player.parts.duplicate(true)
		for leg in range(8):spider_preview.counts.append(player.spider_leg_count(leg))
		spider_preview.spider_rig.ensure(spider_preview)
	body_rect = ORGAN_BODY_RECT if uses_ground_loot() else BODY_RECT
	var body_size := body_rect.size
	var reserve_height = BACKPACK_HEIGHT if campaign_armory else RESERVE_HEIGHT
	if uses_ground_loot() or not player.pending.is_empty():
		body_size.y -= reserve_height
	if cave_swarm and game.run.uses_links():
		body_size.x = RECIPE_COLUMN_X - body_rect.position.x - RECIPE_GUTTER
	body_canvas=BodyCanvas.new();body_canvas.position=body_rect.position;body_canvas.size=body_size;add_child(body_canvas);body_canvas.setup(self)
	UI.Motion.tag(body_canvas,1,Vector2.ZERO,.4)
	if old_zoom>0:
		body_canvas.zoom=old_zoom;body_canvas.pan=old_pan+(body_canvas.center-old_center)*old_zoom;body_canvas.view_adjusted=old_adjusted
		for uid in old_poses:
			if body_canvas.display_poses.has(uid):body_canvas.display_poses[uid]=old_poses[uid]
		body_canvas.layout_hotspots()
	if cave_swarm:
		if organ_trading_enabled():
			sell_button=Guide.button(self,ExpeditionText.text("出售体节"),Rect2(856,28,188,56),sell_selected,false,20)
			sell_button.name="SellSelectedOrgan"
		if game.run.uses_links():
			recipe_panel=VBoxContainer.new()
			recipe_panel.position=Vector2(RECIPE_COLUMN_X,body_rect.position.y+RECIPE_GUTTER)
			recipe_panel.size=Vector2(body_rect.end.x-RECIPE_COLUMN_X-RECIPE_GUTTER,0)
			recipe_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
			recipe_panel.add_theme_constant_override("separation",7)
			add_child(recipe_panel)
			if campaign_armory:
				if game.run.expedition: add_armory_controls()
				contain_recipe_list()
		if uses_ground_loot():
			if organ_trading_enabled():
				upgrade_button = Guide.button(self,"",Rect2(412,50,212,36),upgrade_selected,false,18)
				upgrade_button.name = "UpgradeSelectedOrgan"
				upgrade_button.tooltip_text = ExpeditionText.text("消耗金币升阶") if game.run.uses_gold() else ExpeditionText.text("消耗矿石升阶")
			reserve_button = Guide.button(self,ExpeditionText.text("使用"),Rect2(632,28,212,56),use_selected_reserve,false,20)
			reserve_button.name = "UsePendingItem"
			if game.run.uses_gold():
				auto_assembly_button = Guide.button(self, "", Rect2(1055, 28, 164, 56), toggle_auto_assembly, false, 17)
				auto_assembly_button.name = "AutoAssembly"
				auto_assembly_button.toggle_mode = true
				auto_assembly_button.tooltip_text = ExpeditionText.text("自动将同名武器合到最高阶的一件上。没有可合成的武器时装入空位。")
				refresh_auto_assembly()
	else:
		reward_button=picture_button("loot",Vector2(940,28),ExpeditionText.text("查看尚未选择的奖励"),game.show_rewards,game.run.packs)
		reward_button.visible=game.run.packs>0
		armor_button=picture_button("armor",Vector2(1008,28),ExpeditionText.text("加固所选模块"),reinforce_selected,int(player.actions.wall))
		armor_button.visible=player.actions.wall>0
	if not uses_ground_loot():
		action_button("−",Vector2(1084,28),Vector2(56,56),func():body_canvas.zoom_at(1/1.2,body_canvas.size/2)).tooltip_text=ExpeditionText.text("缩小")
		action_button("+",Vector2(1152,28),Vector2(56,56),func():body_canvas.zoom_at(1.2,body_canvas.size/2)).tooltip_text=ExpeditionText.text("放大")
	return_button=Guide.button(self,game.assembly_return_title() if cave_swarm else ExpeditionText.text("继续战斗  →"),Rect2(1232,28,172,56),game.finish_building,true,21)
	return_button.tooltip_text=ExpeditionText.text("保存配装并返回基地 · E / Esc") if base_refit else ExpeditionText.text("返回战斗 · E / Esc")
	var shortcut=text_at("E / Esc",Vector2(1292,88),Vector2(112,22),13);shortcut.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;shortcut.add_theme_color_override("font_color",Guide.MUTED)
	if uses_ground_loot():
		return_button.draw.connect(paint_return_focus)
	inventory_scroll=ScrollContainer.new()
	inventory_scroll.position=Vector2(body_rect.position.x+16,body_rect.end.y-reserve_height+4)
	inventory_scroll.size=Vector2(body_rect.size.x-32,reserve_height-4)
	inventory_scroll.visible=uses_ground_loot() or not player.pending.is_empty()
	inventory_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;add_child(inventory_scroll)
	var row: Container
	if campaign_armory:
		var grid = GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 8)
		row = grid
		var header := inventory_scroll.position
		var count = text_at(ExpeditionText.text("背包 %d/%d") % [game.run.reserve.size(), game.run.reserve_capacity()],
			header, Vector2(160, 32), 18)
		count.name = "BackpackCapacity"
		inventory_scroll.position.y += 35.0
		inventory_scroll.size.y -= 35.0
		inventory_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		reserve_help = text_at("", header + Vector2(180, 0), Vector2(inventory_scroll.size.x - 188, 32), 17)
		reserve_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
	inventory_scroll.add_child(row)
	if uses_ground_loot() and not campaign_armory:
		var count = Label.new()
		count.text = ExpeditionText.text("待装")
		count.custom_minimum_size = Vector2(62,64)
		count.add_theme_font_size_override("font_size", 18)
		count.add_theme_color_override("font_color", Guide.PAPER)
		row.add_child(count)
		var help_left = inventory_scroll.position.x + count.custom_minimum_size.x + 16.0
		help_left += game.run.reserve_capacity() * (RESERVE_CARD_SIZE.x + 12.0)
		reserve_help = text_at("", Vector2(help_left, inventory_scroll.position.y),
			Vector2(body_rect.end.x - help_left - 24.0, RESERVE_CARD_SIZE.y), 17)
	if uses_ground_loot():
		reserve_help.name = "ReserveMountHelp"
		reserve_help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		reserve_help.add_theme_color_override("font_color", Guide.MUTED)
	var card_size := BACKPACK_CARD_SIZE if campaign_armory else RESERVE_CARD_SIZE
	var item_count: int = game.run.reserve.size() if uses_ground_loot() else player.pending.size()
	for i in item_count:
		var control=TrayIcon.new()
		control.custom_minimum_size = card_size if uses_ground_loot() else Vector2(64, 64)
		row.add_child(control)
		var data = {"kind":"inventory","index":i}
		if uses_ground_loot():
			data.merge(game.run.reserve_item(i))
		else:
			data.id = player.pending[i]
		control.setup(self,{"kind":"inventory","index":i},data)
		inventory.append(control)
	if uses_ground_loot():
		for i in range(item_count, game.run.reserve_capacity()):
			var slot = Panel.new()
			slot.name = "EmptyReserve_%d" % i
			slot.custom_minimum_size = card_size
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_theme_stylebox_override("panel", UI.flat_style(Color("191b18"), Guide.FAINT, 1))
			row.add_child(slot)
	details_panel=DetailsPanel.new()
	details_panel.status_only = uses_ground_loot()
	var details_rect := ORGAN_STATUS_RECT if details_panel.status_only else DETAILS_RECT
	details_panel.position=details_rect.position
	details_panel.size=details_rect.size
	add_child(details_panel)
	if base_refit:
		var deploy = Guide.button(self, ExpeditionText.text("出击 →"), Rect2(1193, 813, 191, 50), game.show_missions, true, 22)
		deploy.name = "DeployFromLoadout"
		deploy.tooltip_text = ExpeditionText.text("保存配装并选择关卡")
	if uses_ground_loot():
		mount_guide = Control.new()
		mount_guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mount_guide.mouse_filter = MOUSE_FILTER_IGNORE
		mount_guide.draw.connect(paint_mount_guide)
		add_child(mount_guide)
	hint=text_at("",Vector2(62,body_rect.position.y+body_size.y-38),Vector2(1240,30),18);hint.add_theme_color_override("font_color",UI.RED);hint.visible=false
	if uses_ground_loot(): bind_passive_details()
	rebuilding=false;refresh_controls();queue_redraw()
	var focus_target=segment_buttons.get(selected_segment,return_button)
	if selected_data.get("kind") == "inventory":
		var selected_index = int(selected_data.get("index", -1))
		if selected_index >= 0 and selected_index < inventory.size(): focus_target = inventory[selected_index]
	elif selected_data.get("kind") == "passive":
		focus_target = passive_buttons.get(selected_data.part.id, focus_target)
	UI.focus_if_live.call_deferred(weakref(focus_target))

func add_armory_controls():
	add_passive_list()
	recipe_panel.position.y = passive_scroll.get_rect().end.y + 11.0
	stash_store_button = null
	var run = game.run
	if not run.can_access_stash(): return
	var stash_top := recipe_panel.position.y
	var browse = Guide.button(self, ExpeditionText.text("查看联动") if stash_open else ExpeditionText.text("整备库 %d") % run.stash.size(),
		Rect2(RECIPE_COLUMN_X, stash_top, 174, 38), toggle_stash, false, 17)
	browse.name = "BrowseStash"
	recipe_panel.position.y = browse.get_rect().end.y + 7.0
	if not stash_open: return
	stash_store_button = Guide.button(self, ExpeditionText.text("存入所选"), Rect2(1181, stash_top, 203, 38), store_selected, false, 17)
	stash_store_button.name = "StoreSelected"
	var scroll = ScrollContainer.new()
	scroll.position = recipe_panel.position
	var stash_bottom := body_rect.end.y - BACKPACK_HEIGHT - 11.0
	scroll.size = Vector2(388, stash_bottom - scroll.position.y)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for index in run.stash.size():
		var item: Dictionary = run.stash[index]
		var take = Guide.button(list, ExpeditionText.text("%s  ·  %d 阶  →  待装") % [run.gear_name(item.id), item.rank],
			Rect2(0, 0, 358, 44), withdraw_selected.bind(index), false, 17)
		take.name = "WithdrawStash_%d" % index
		take.custom_minimum_size.y = 44
		db.bind_gear_text(take, &"text", take.text)
		db.bind_gear_copy(take, &"tooltip_text", func(): return game.organ_details(item, true).get("description", ""))

func contain_recipe_list():
	recipe_scroll = ScrollContainer.new()
	recipe_scroll.name = "EquipmentRecipes"
	recipe_scroll.position = recipe_panel.position
	recipe_scroll.size = Vector2(recipe_panel.size.x, body_rect.end.y - BACKPACK_HEIGHT - 11 - recipe_panel.position.y)
	recipe_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	recipe_scroll.follow_focus = true
	add_child(recipe_scroll)
	recipe_panel.reparent(recipe_scroll, false)
	recipe_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func add_passive_list():
	var run = game.run
	var passives: Array = run.equipped_passives()
	var width = recipe_panel.size.x
	var heading = text_at(ExpeditionText.text("已生效被动 · %d") % passives.size(), recipe_panel.position, Vector2(width, 35), 21)
	heading.name = "EquippedPassiveCount"
	heading.add_theme_color_override("font_color", GearArt.GREEN)
	text_at(ExpeditionText.text("拾取即生效 · 同名自动升阶 · 不占背包"), recipe_panel.position + Vector2(0, 36), Vector2(width, 25), 15) \
		.add_theme_color_override("font_color", Guide.MUTED)
	passive_scroll = ScrollContainer.new()
	passive_scroll.name = "EquippedPassives"
	passive_scroll.position = recipe_panel.position + Vector2(0, 65)
	passive_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(passive_scroll)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", PASSIVE_CARD_GAP)
	grid.add_theme_constant_override("v_separation", PASSIVE_CARD_GAP)
	var rows := ceili(float(passives.size()) / grid.columns)
	var visible_rows = clampi(rows, 1, PASSIVE_LIST_ROWS)
	if rows > visible_rows:
		# Leave a pixel beyond the final card for the integer scrollbar at fractional window scales.
		var padding := MarginContainer.new()
		padding.add_theme_constant_override("margin_bottom", 2)
		passive_scroll.add_child(padding)
		padding.add_child(grid)
	else:
		passive_scroll.add_child(grid)
	passive_scroll.size = Vector2(width, visible_rows * PASSIVE_CARD_SIZE.y + (visible_rows - 1) * PASSIVE_CARD_GAP)
	if passives.is_empty():
		var empty = Label.new()
		empty.text = ExpeditionText.text("尚未获得被动")
		empty.custom_minimum_size.y = PASSIVE_CARD_SIZE.y
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.add_theme_color_override("font_color", Guide.MUTED)
		grid.add_child(empty)

	var normal = UI.flat_style(Color("212520"), Color("414940"), 5)
	var hover = UI.flat_style(Color("263029"), Color(GearArt.GREEN, .52), 5)
	var selected = UI.flat_style(Color("2b3a30"), Color(GearArt.GREEN, .85), 5)
	var focus = Guide.focus_skin()
	for id in passives:
		var title = RogueCatalog.name_of(id)
		var rank = ExpeditionText.text("%d 阶") % run.lv(id)
		var button = Button.new()
		button.name = "Passive_" + id
		button.accessibility_name = "%s · %s" % [title, rank]
		button.custom_minimum_size = PASSIVE_CARD_SIZE
		button.toggle_mode = true
		button.clip_contents = true
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", selected)
		button.add_theme_stylebox_override("hover_pressed", selected)
		button.add_theme_stylebox_override("focus", focus)
		button.pressed.connect(select_passive.bind(id))
		button.focus_entered.connect(_reveal_passive.bind(button), CONNECT_DEFERRED)
		UI.protect(button)
		grid.add_child(button)

		var icon = TextureRect.new()
		icon.name = "PassiveIcon"
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = GearArt.texture(db, id)
		button.add_child(icon)
		icon.position = Vector2(8, 17)
		icon.size = Vector2(31, 31)
		var passive_name := Guide.label(button, title, Rect2(45, 2, 128, 52), 15)
		passive_name.name = "PassiveName"
		passive_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		passive_name.add_theme_constant_override("line_spacing", -3)
		Guide.label(button, rank, Rect2(45, 54, 128, 24), 14, GearArt.GREEN).name = "PassiveRank"
		passive_buttons[id] = button

func _reveal_passive(button: Button):
	if not is_instance_valid(passive_scroll) or not passive_scroll.is_ancestor_of(button): return
	# ScrollContainer rounds its global-space adjustment down on a fitted canvas.
	# The grid and the integer scroll offset use the same unscaled coordinates.
	var bottom := ceili(button.position.y + button.size.y - passive_scroll.size.y)
	passive_scroll.scroll_vertical = clampi(passive_scroll.scroll_vertical, bottom, floori(button.position.y))

func toggle_stash():
	stash_open = not stash_open
	rebuild.call_deferred()

func store_selected():
	var run = game.run
	var changed = run.stash_reserve(int(selected_data.get("index", -1))) if selected_data.get("kind") == "inventory" \
		else run.stash_equipped(selected_data.get("part", {}).get("id", ""), selected_data.get("part", {}).get("segment", -1))
	if not changed: return
	selected_data = {}
	rebuild.call_deferred()

func withdraw_selected(index: int):
	if not game.run.withdraw_stash(index):
		toast(ExpeditionText.text("待装栏已满，先存回一件。"))
		return
	rebuild.call_deferred()

func bind_passive_details():
	passive_hint = PassiveHint.new()
	add_child(passive_hint)
	for id in passive_buttons:
		passive_hint.bind_button(passive_buttons[id], describe_mounted_passive.bind(id))
	for button in segment_buttons.values():
		var id: String = button.payload.part.id
		if not PassiveHint.is_passive(id): continue
		passive_hint.bind_button(button, describe_mounted_passive.bind(id))
	for button in inventory:
		var item: Dictionary = button.payload
		if not PassiveHint.is_passive(item.id): continue
		passive_hint.bind_button(button, PassiveHint.details.bind(game.run, item.id, item.rank, true))

func describe_mounted_passive(id: String) -> String:
	return PassiveHint.details(game.run, id, game.run.lv(id))

func select_passive(id: String):
	click({"kind": "passive"}, {"kind": "passive", "part": {"id": id, "rank": game.run.lv(id)}})
	_reveal_passive(passive_buttons[id])

func inspect(data: Dictionary):
	if rebuilding: return
	inspected_data = data
	var shown = inspected_data if not inspected_data.is_empty() else selected_data
	details_panel.present(equipment_details(shown))

func _process(dt:float):
	super._process(dt)
	var was_landing = landing_left > 0.0
	landing_left=maxf(0,landing_left-dt)
	if was_landing and landing_left == 0.0 and is_instance_valid(return_button): return_button.queue_redraw()
	if is_instance_valid(mount_guide) and not lead_mount.is_empty() and (guide_clock < 4.1 or game.run.build.is_empty()):
		guide_clock += dt
		mount_guide.queue_redraw()

func paint_mount_guide():
	if lead_mount.is_empty() or not active_drag_data.is_empty(): return
	var index = int(selected_data.get("index", -1))
	if index < 0 or index >= inventory.size(): return
	var start: Vector2 = mount_guide.get_global_transform().affine_inverse() * inventory[index].get_global_rect().get_center()
	var finish: Vector2 = body_canvas.position + body_canvas.world_to_view(lead_mount.world)
	var control = start.lerp(finish, .43) + Vector2(0, -95)
	var progress = fmod(guide_clock / 1.85, 1.0)
	var fade = 1.0
	if not game.run.build.is_empty():
		fade = clampf((4.0 - guide_clock) * 1.4, 0.0, 1.0)
	var dot = start.bezier_interpolate(control, control, finish, progress)
	for i in range(1, 21):
		var ratio = float(i) / 21.0
		var at = start.bezier_interpolate(control, control, finish, ratio)
		mount_guide.draw_circle(at, 2.15, Color(GearArt.BRASS, .36 * fade), true, -1, true)
	GearArt.emblem(mount_guide, GearArt.texture(db, selected_data.id), dot, 42.0, Color(1, 1, 1, sin(progress * PI) * .72 * fade))

func paint_return_focus():
	var starter_installed = landing_segment >= 1 and game.run.pickup_count == 1 and game.run.build.size() == 1
	if game.run.reserve.is_empty() and (landing_left > 0.0 or starter_installed):
		var extent = return_button.size
		GearArt.frame(return_button, Rect2(Vector2.ZERO, extent), GearArt.BRASS, Color(GearArt.BRASS, .12), 2.6)
		GearArt.arrow(return_button, Vector2(extent.x - 31, extent.y * .5), Vector2(extent.x - 14, extent.y * .5), GearArt.BRASS, 2.2)

func refresh_mount_targets():
	lead_mount = {}
	if selected_data.get("kind") != "inventory" or not active_drag_data.is_empty(): return
	var id: String = selected_data.id
	if RogueCatalog.card(id).is_empty(): return
	for button in segment_buttons.values():
		if button.payload.part.id != id: continue
		var merge = {"kind": "merge", "segment": int(button.payload.part.segment)}
		if can_drop(merge, selected_data):
			lead_mount = {"action": merge, "world": button.world, "mode": "upgrade"}
			return
	var preferred = tail_target if player.character_id == "centipede" else null
	var mount_order = insert_targets.values()
	if preferred != null:
		mount_order.erase(preferred)
		mount_order.push_front(preferred)
	for button in mount_order:
		if not can_drop(button.target, selected_data): continue
		lead_mount = {"action": button.target, "world": button.world, "mode": "install"}
		break
	if not lead_mount.is_empty(): return
	for button in segment_buttons.values():
		var replacement = {"kind": "merge", "segment": int(button.payload.part.segment)}
		if not can_drop(replacement, selected_data): continue
		lead_mount = {"action": replacement, "world": button.world, "mode": "swap"}
		break

func try_click_mount(target: Dictionary, payload: Dictionary) -> bool:
	if not uses_ground_loot() or selected_data.get("kind") != "inventory": return false
	var action = target
	if not payload.is_empty():
		action = {"kind": "merge", "segment": int(payload.part.segment)}
		if selected_data.id != payload.part.id and action != lead_mount.get("action"): return false
	if not can_drop(action, selected_data): return false
	drop(action, selected_data)
	return true

func _input(event):
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		drag_pointer=get_canvas_transform().affine_inverse()*event.position
	if not active_drag_data.is_empty() and ((event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT)):
		drag_cancelled=true
		get_viewport().set_input_as_handled()
		toast(ExpeditionText.text("已取消，元素保留在原位"))
		refresh_controls()

func refresh_controls():
	var pending = uses_ground_loot() and selected_data.get("kind") == "inventory"
	var index = int(selected_data.get("index", -1))
	var merge_partner: int = game.run.reserve_merge_partner(index) if pending else -1
	if uses_ground_loot():
		refresh_mount_targets()
		refresh_reserve_help(merge_partner >= 0)
		if is_instance_valid(mount_guide): mount_guide.queue_redraw()
	for id in passive_buttons:
		passive_buttons[id].set_pressed_no_signal(selected_data.get("kind") == "passive" and selected_data.get("part", {}).get("id") == id)
	var source = active_drag_data if not active_drag_data.is_empty() else selected_data
	for control in inventory:
		control.selected=selected_data.get("kind")=="inventory" and int(selected_data.get("index",-1))==int(control.target.index)
		control.merge_target = uses_ground_loot() and source.get("kind") == "inventory" and can_drop(control.target, source)
		control.queue_redraw()
	for segment in segment_buttons:
		var control=segment_buttons[segment]
		control.selected=selected_data.get("kind")=="mounted" and segment==selected_segment
		control.queue_redraw()
	for control in insert_targets.values():
		control.update_mount_input()
		control.queue_redraw()
	if is_instance_valid(body_canvas):body_canvas.queue_redraw()
	if cave_swarm:
		var id: String = selected_data.get("part",{}).get("id","")
		if organ_trading_enabled():
			var mount: int = selected_data.get("part", {}).get("segment", -1)
			var value: int = game.run.sale_value(id, mount)
			if pending:
				var item: Dictionary = game.run.reserve_item(index)
				if not item.is_empty(): value = game.run.gear_sale_value(item.id, item.rank)
			if is_instance_valid(stash_store_button): stash_store_button.disabled = value <= 0 or selected_data.get("kind") == "passive"
			sell_button.disabled = value == 0
			var currency_name: String = game.campaign_currency_ui().name if game.run.uses_gold() else ExpeditionText.text("矿石")
			sell_button.text = ExpeditionText.text("出售 · +%d %s") % [value, currency_name] if value > 0 else ExpeditionText.text("出售")
			if uses_ground_loot():
				var cost: int = game.run.organ_upgrade_cost(id, false, mount)
				upgrade_button.visible = cost > 0
				upgrade_button.disabled = game.run.available_currency() < cost
				upgrade_button.text = ExpeditionText.text("升阶 · %d %s") % [cost, currency_name]
		if game.run.uses_links():
			var recipe_weapon: String = selected_data.get("id", id) if not game.run.expedition else id
			refresh_recipes(recipe_weapon)
		if uses_ground_loot():
			reserve_button.visible = pending and RogueCatalog.card(selected_data.get("id", "")).is_empty()
			reserve_button.disabled = not game.run.reserve_usable(index)
			reserve_button.text = ExpeditionText.text("签订契约") if RogueCatalog.CONTRACTS.has(selected_data.get("id", "")) else ExpeditionText.text("解锁分潭")
			reserve_button.tooltip_text = game.organ_details(game.run.reserve_item(index), true).get("description", "") if reserve_button.visible else ""
			if reserve_button.visible and game.run.base_refit and RogueCatalog.CONTRACTS.has(selected_data.get("id", "")):
				reserve_button.tooltip_text = ExpeditionText.text("契约在出击后的整备中签订。")
			if merge_partner >= 0:
				reserve_button.show()
				reserve_button.disabled = false
				reserve_button.text = ExpeditionText.text("合成 · %d 阶") % game.run.reserve_merge_rank(merge_partner, index)
				reserve_button.tooltip_text = ExpeditionText.text("合成两件同名体节，成品留在背包。")
			if pending and selected_data.get("id", "") in RogueCatalog.ACTIVES:
				reserve_button.show()
				reserve_button.disabled = player.first_free_mount().x < 1
				reserve_button.text = ExpeditionText.text("接到尾部") if player.character_id == "centipede" else ExpeditionText.text("装入空腿位")
				reserve_button.tooltip_text = ExpeditionText.text("保留已有武器，新节单独攻击。拖到同名节上可为它升阶。")
			var selected: Dictionary = selected_data.get("part", {})
			var earlier: Dictionary = game.run.previous_merge_target(selected) if selected_data.get("kind") == "mounted" else {}
			if not earlier.is_empty():
				reserve_button.show()
				reserve_button.disabled = false
				reserve_button.text = ExpeditionText.text("合到前节 · %d 阶") % game.run.mounted_merge_rank(selected, earlier)
				reserve_button.tooltip_text = ExpeditionText.text("合入前方最近的同名武器。也可拖动指定目标。")
			var can_switch_pools = id == "plague_fused" and game.run.split_pools_unlocked
			reserve_button.position = Vector2(422, 47) if can_switch_pools else Vector2(632, 28)
			if can_switch_pools:
				reserve_button.show()
				reserve_button.disabled = false
				reserve_button.text = ExpeditionText.text("切回深潭") if game.run.split_pools else ExpeditionText.text("启用分潭")
	else: armor_button.disabled=selected_data.get("kind")!="mounted" or player.actions.wall<=0 or selected_data.get("part",{}).get("wall",false)
	details_panel.present(equipment_details(selected_data))

func toggle_auto_assembly():
	game.run.auto_assembly_enabled = not game.run.auto_assembly_enabled
	merge_carried_weapons()
	refresh_auto_assembly()
	rebuild.call_deferred()

func refresh_auto_assembly():
	var enabled: bool = game.run.auto_assembly_enabled
	auto_assembly_button.set_pressed_no_signal(enabled)
	auto_assembly_button.text = ExpeditionText.text("自动穿戴 %s") % (ExpeditionText.text("开") if enabled else ExpeditionText.text("关"))

func refresh_reserve_help(can_merge: bool):
	var run = game.run
	reserve_help.text = ExpeditionText.text("选中待装武器，查看可安装的位置。") if not run.reserve.is_empty() else ExpeditionText.text("被动拾取后自动生效，不占背包。")
	if run.base_refit and run.build.is_empty() and run.reserve.is_empty():
		reserve_help.text = ExpeditionText.text("出击拾取体节后，可在这里装配。")
	if selected_data.get("kind") != "inventory": return
	var index = int(selected_data.index)
	var item: Dictionary = run.reserve_item(index)
	var kind: String = RogueCatalog.card(item.get("id", "")).get("kind", "")
	if kind.is_empty():
		reserve_help.text = ""
		return
	if can_merge:
		reserve_help.text = ExpeditionText.text("拖到高亮的同名武器上，合成后比两件中较高的一件高一阶。")
		return
	if run.campaign_armory and kind == "passive":
		reserve_help.text = ExpeditionText.text("被动会自动装备并同时生效，不占背包。")
		return
	var installed: int = player.module_index(item.id)
	var replacing = installed > 0
	var mount: int = player.segment_index(installed) if replacing else player.first_free_mount().x
	var error: String = run.reserve_error(index, mount, replacing)
	if not error.is_empty():
		reserve_help.text = error
	elif replacing:
		reserve_help.text = ExpeditionText.text("拖到同名节上升阶，或拖到尾端接成新节。")
	else:
		var slot_type = ExpeditionText.text("主动") if kind == "active" else ExpeditionText.text("被动")
		reserve_help.text = ExpeditionText.text("点击高亮挂点，或拖过去安装%s体节。") % slot_type

func refresh_recipes(id: String):
	recipe_panel.visible = not (stash_open and game.run.can_access_stash())
	if is_instance_valid(recipe_scroll): recipe_scroll.visible = recipe_panel.visible
	if not recipe_panel.visible: return
	for node in recipe_panel.get_children():
		recipe_panel.remove_child(node)
		node.queue_free()
	var run = game.run
	var keys = run.link_recipes() if id.is_empty() and not run.expedition else run.links_for_weapon(id)
	var fusion_key: String = run.links.get(id, "") if run.can_fuse(id) else ""
	if not keys.is_empty(): UI.label(recipe_panel, ExpeditionText.text("技能联动"), Vector2.ZERO, 19, Guide.PAPER)
	for key in keys:
		var info: Dictionary = RogueCatalog.LINKS[key]
		var first: String = info.parts[0] if id.is_empty() else id
		var other: String = info.parts[1] if info.parts[0] == first else info.parts[0]
		var tile = RecipeTile.new()
		tile.name = "Recipe_" + key
		recipe_panel.add_child(tile)
		var element_id := RogueCatalog.link_element(key)
		var element = ExpeditionText.text(RogueCatalog.ELEMENT_NAMES[element_id]) if run.campaign_armory and not element_id.is_empty() else ""
		var ranks := Vector2i(run.lv(first), run.lv(other))
		var condition: int = run.link_requirement(key)
		if not run.expedition and condition == run.LinkRequirement.READY:
			var mounts: Vector2i = run.link_mounts(key)
			var pair_ranks := Vector2i(player.parts[mounts.x].fusion_level, player.parts[mounts.y].fusion_level)
			ranks = pair_ranks if first == info.parts[0] else Vector2i(pair_ranks.y, pair_ranks.x)
		tile.setup(db, info, [first, other], ranks, condition, run.links.get(first, "") == key,
			run.reserve.any(func(item): return item.id == other), element, run.link_min_rank(),
			[run.gear_name(first), run.gear_name(other)])
		tile.action(key, activate_recipe.bind(key), change_selected_fusion if key == fusion_key else Callable())
	if run.split_mount(id) > 0:
		var split = Guide.button(recipe_panel, ExpeditionText.text("拆回两节"), Rect2(0, 0, 118, 34), change_selected_fusion, false, 16)
		split.name = "SplitFusion"
		split.size_flags_horizontal = Control.SIZE_SHRINK_END
	recipe_panel.size.y = 0

func activate_recipe(key: String):
	game.run.select_link(key)
	refresh_controls()

func change_selected_fusion():
	var part: Dictionary = selected_data.get("part", {})
	if not game.change_fusion(part.get("id", "")): return
	inspected_data = {}
	hovered_target = {}
	selected_segment = int(part.segment)
	game.build_selected_segment = selected_segment
	rebuild.call_deferred()

func upgrade_selected():
	var id: String = selected_data.get("part", {}).get("id", "")
	if not game.run.upgrade_with_currency(id, false, selected_data.get("part", {}).get("segment", -1)): return
	game.audio_system.play(70)
	rebuild.call_deferred()

func use_selected_reserve():
	if selected_data.get("kind") == "mounted" and not (selected_data.part.id == "plague_fused" and game.run.split_pools_unlocked):
		var earlier: Dictionary = game.run.previous_merge_target(selected_data.part)
		if not earlier.is_empty(): drop({"kind": "merge", "segment": earlier.segment}, selected_data)
		return
	var index = int(selected_data.get("index", -1))
	if selected_data.get("kind") == "inventory" and selected_data.get("id", "") in RogueCatalog.ACTIVES:
		if game.run.mount_reserve(index, player.first_free_mount().x, false):
			selected_data = {}
			game.audio_system.play(70)
			rebuild.call_deferred()
		return
	var merge_partner: int = game.run.reserve_merge_partner(index)
	if merge_partner >= 0:
		drop({"kind": "inventory", "index": index}, inventory[merge_partner].payload)
		return
	var id: String = selected_data.get("part", {}).get("id", "")
	if id == "plague_fused" and game.run.toggle_split_pools():
		game.audio_system.play(70)
		refresh_controls()
		return
	if not game.run.use_reserve(index): return
	game.audio_system.play(70)
	selected_data = {}
	rebuild.call_deferred()

func sell_selected():
	if uses_ground_loot() and selected_data.get("kind") == "inventory":
		if game.run.sell_reserve(int(selected_data.get("index", -1))) <= 0: return
		game.audio_system.play(70)
	elif game.sell_module(str(selected_data.get("part",{}).get("id","")), selected_data.get("part", {}).get("segment", -1)) <= 0: return
	selected_data={};inspected_data={};hovered_target={};selected_segment=0
	game.build_selected_segment=0
	rebuild.call_deferred()

func cancel_selection():
	selected_data={};inspected_data={};hovered_target={};selected_segment=0
	refresh_controls()

func _draw():
	if has_meta(&"convoy_workshop"):
		var depot = get_meta(&"convoy_workshop")
		depot.stationery(self,Rect2(0,0,1440,900),true)
		draw_style_box(depot.plaque(true,true),body_rect)
		return
	draw_rect(Rect2(0,0,1440,900),Guide.INK)
	if assembly_glass != null: draw_style_box(assembly_glass, body_rect)
	if not campaign_armory: draw_line(Vector2(36,105),Vector2(1404,105),Guide.FAINT,1,true)

func draw_head(canvas:CanvasItem,at:Vector2,scale_factor:float):
	if has_meta(&"convoy_workshop"):
		get_meta(&"convoy_workshop").paint_vehicle(canvas,at,scale_factor,true)
		return
	if player.character_id!="centipede":
		var texture=preload("res://scripts/character_art.gd").portrait(player.character_id)
		if texture!=null:canvas.draw_texture_rect(texture,Rect2(at-Vector2.ONE*50*scale_factor,Vector2.ONE*100*scale_factor),false)
		return
	if player.segment_count()==0:Art.tail(canvas,at,ASSEMBLY_FACING,scale_factor,true)
	Art.segment(canvas,at,ASSEMBLY_FACING,scale_factor,0,true)

func element_bounds(scale_factor:float,part:Dictionary={})->Vector2:
	var index=player.parts.find(part)
	return Vector2.ONE*player.module_size(index if index>=0 else 1)*scale_factor

func draw_element(canvas,texture:Texture2D,at:Vector2,scale_factor:float,part:Dictionary={},tint:Color=Color.WHITE):
	var extent=Ink.fitted_size(texture,element_bounds(scale_factor,part))
	canvas.draw_set_transform(at,ASSEMBLY_FACING+PI/2)
	canvas.draw_texture_rect(texture,Rect2(-extent/2,extent),false,tint)
	canvas.draw_set_transform(Vector2.ZERO)

func draw_segment(canvas:CanvasItem,segment:int,at:Vector2,scale_factor:float=0.95,_additional:int=0):
	if has_meta(&"convoy_workshop"):
		get_meta(&"convoy_workshop").paint_vehicle(canvas,at,scale_factor,false)
		var mounted = player.part_at(segment)
		if mounted > 0:
			var art = db.core_sprite(db.asset(player.parts[mounted].id))
			if art != null: draw_element(canvas,art,at,scale_factor,player.parts[mounted])
		return
	if player.character_id!="centipede":
		canvas.draw_circle(at,32*scale_factor,Color(UI.TEAL,.1))
		var slot_index=player.part_at(segment)
		if slot_index>0:draw_element(canvas,db.core_sprite(db.asset(player.parts[slot_index].id)),at,scale_factor,player.parts[slot_index])
		else:canvas.draw_texture_rect(UI.icon_texture("body"),Rect2(at-Vector2.ONE*18,Vector2.ONE*36),false)
		return
	if segment==player.segment_count():Art.tail(canvas,at,ASSEMBLY_FACING,scale_factor)
	Art.segment(canvas,at,ASSEMBLY_FACING,scale_factor,0,false)
	var index=player.part_at(segment)
	if index<1:return
	var texture=db.core_sprite(db.asset(player.parts[index].id))
	if texture==null:return
	var center=at+player.display_slot_offset(segment).rotated(ASSEMBLY_FACING)*scale_factor
	draw_element(canvas,texture,center,scale_factor,player.parts[index])

func equipment_details(data:Dictionary)->Dictionary:
	var part:Dictionary=data.get("part",{})
	if uses_ground_loot():
		var pending = data.get("kind") == "inventory"
		return game.organ_status(game.run.reserve_item(int(data.index)) if pending else part, pending)
	if cave_swarm: return game.organ_details(part)
	var core:Dictionary=db.asset(data.get("id",part.get("id","")))
	if core.is_empty():return {}
	var badge=Categories.reward_badge(db,core)
	var health="%d / %d"%[maxf(0,part.hp),part.max_hp] if not part.is_empty() else str(int(core.get("CoreHealth",90)))
	var stats=""
	if core.has("coreProjectile"):
		var projectile:Dictionary=db.asset(core.coreProjectile)
		var index=player.parts.find(part)
		var damage=float(projectile.get("projectileDamage",{}).get("hullDamage",0))
		if index>0:damage*=1+player.attack_boost(index,core)
		stats=ExpeditionText.text("伤害 %.1f   ·   射速 %.1f/s\n射程 %.0f")%[damage,float(core.get("turretRateOfFire",0)),db.range_units(core.get("turretRange",1))*48]
		var shape=preload("res://scripts/combat_evolution.gd").description(preload("res://scripts/weapon_feedback.gd").family(core),int(part.get("fusion_level",1)))
		if not shape.is_empty():stats=ExpeditionText.text("单轮伤害 %.1f   ·   射速 %.1f/s\n射程 %.0f\n%s")%[damage*int(core.get("barrageProjectileCount",1)),float(core.get("turretRateOfFire",0)),db.range_units(core.get("turretRange",1))*48,shape]
	elif core.get("class","") in ["MinesCore","MineSpawnerCore"]:
		stats=preload("res://scripts/combat_evolution.gd").description("mine",int(part.get("fusion_level",1)))
	elif core.get("class","")=="DroneCore" and db.asset(core.get("coreDrone","")).get("class","")=="ProjectileDrone":
		stats=preload("res://scripts/combat_evolution.gd").description("drone",int(part.get("fusion_level",1)))
	return {"title":db.title(core),"texture":preload("res://scripts/mutation_branches.gd").core_texture(player,core),"role":str(badge.text),"role_color":badge.color,"tier":int(part.get("fusion_level",1)),"health":health,"stats":stats,"description":db.armament_description(core)}

func picture_button(key:String,at:Vector2,tip:String,callback:Callable,count:int=-1)->Button:
	var button=action_button("",at,Vector2(56,56),callback)
	UI.icon(button,key,Vector2(8,8),40);button.tooltip_text=tip
	if count>=0:
		var badge=Label.new();badge.text=str(count);badge.position=Vector2(27,34);badge.size=Vector2(26,18)
		badge.add_theme_font_size_override("font_size",13);badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		badge.mouse_filter=MOUSE_FILTER_IGNORE;button.add_child(badge)
	return button

func make_fusion_hint(at:Vector2):
	var guide=Control.new();guide.position=at;guide.size=Vector2(218,62);guide.mouse_filter=MOUSE_FILTER_PASS
	guide.tooltip_text=ExpeditionText.text("奖励自动安装；相同元素、相同阶数优先二合一，最高四阶。也可拖动两个相同模块手动合成。");add_child(guide)
	var texture=db.core_sprite(db.named("Core_Gun_Gatling"))
	for i in 3:
		var art=TextureRect.new();art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.texture=texture
		art.position=Vector2([0,66,160][i],3);art.size=Vector2(44,46);art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter=MOUSE_FILTER_IGNORE;guide.add_child(art)
		for tier in (2 if i==2 else 1):
			var mark=ColorRect.new();mark.color=UI.TEAL;mark.position=art.position+Vector2(11+tier*12,49);mark.size=Vector2(9,3);mark.mouse_filter=MOUSE_FILTER_IGNORE;guide.add_child(mark)
	for op in [["+",46],["→",119]]:
		var label=Label.new();label.text=op[0];label.position=Vector2(op[1],14);label.add_theme_font_size_override("font_size",20);label.mouse_filter=MOUSE_FILTER_IGNORE;guide.add_child(label)

func begin_drag(data:Dictionary):
	if is_instance_valid(passive_hint): passive_hint.clear()
	drag_cancelled=false;active_drag_data=data
	refresh_controls()

func end_drag():
	var had_drag = not active_drag_data.is_empty() or drag_cancelled
	active_drag_data={};hovered_target={}
	if uses_ground_loot() and is_instance_valid(hint): hint.hide()
	drag_cancelled=false
	if had_drag: refresh_controls()

func hover_mount(target:Dictionary):
	if rebuilding:return
	if hovered_target==target:return
	# Keep the backpack preview while the body canvas has no target of its own.
	if target.is_empty() and hovered_target.get("kind") == "inventory":
		var index = int(hovered_target.index)
		if index < inventory.size() and inventory[index].get_global_rect().has_point(drag_pointer): return
	hovered_target=target
	if uses_ground_loot() and active_drag_data.get("kind") == "inventory":
		var text = "" if target.get("kind") == "inventory" else reserve_drop_error(target, active_drag_data)
		if text.is_empty() and target.get("kind") == "merge":
			var index: int = player.part_at(int(target.segment))
			var id: String = player.parts[index].id
			if id == active_drag_data.id:
				text = ExpeditionText.text("%s · 升到 %d 阶") % [RogueCatalog.name_of(id), game.run.combined_organ_rank(player.parts[index].fusion_level, active_drag_data.rank)]
			else:
				text = ExpeditionText.text("换下 %s · %d 阶放回待装栏") % [RogueCatalog.name_of(id), player.parts[index].fusion_level]
				var link: String = game.run.links.get(id, "")
				if not link.is_empty(): text += ExpeditionText.text(" · 断开") + ExpeditionText.text(RogueCatalog.LINKS[link].title)
		hint.text = db.gear_text(text)
		hint.visible = not text.is_empty() and not target.is_empty()
	for control in insert_targets.values():control.queue_redraw()
	if is_instance_valid(body_canvas):body_canvas.queue_redraw()
	for control in segment_buttons.values():control.queue_redraw()
	queue_redraw()

func can_drop(target:Dictionary,data:Dictionary)->bool:
	if drag_cancelled:return false
	if uses_ground_loot() and data.get("kind") == "inventory":
		return reserve_drop_error(target, data).is_empty()
	if target.get("kind")=="merge":
		var other=player.part_at(int(target.get("segment",-1)))
		if other<=0:return false
		if data.get("kind")=="mounted":
			if uses_ground_loot() and game.run.campaign_armory: return game.run.mounted_merge_rank(data.part, player.parts[other]) > 0
			return player.parts.find(data.get("part",{}))>0 and player.can_merge(data.part,player.parts[other])
		var index=int(data.get("index",-1))
		return data.get("kind")=="inventory" and index>=0 and index<player.pending.size() and player.pending[index]==data.get("id") and player.can_merge({"id":data.id},player.parts[other])
	if target.get("kind")=="mount":
		var mount=int(target.before)
		if mount<1 or mount>player.module_cap():return false
		if player.character_id=="spider":
			var leg=int(player.spider_leg_for_mount(mount))
			var depth=int(player.spider_depth_for_mount(mount))
			var count=int(player.spider_leg_count(leg))
			var occupied=player.part_at(mount)>0
			if data.get("kind")=="inventory":
				var index=int(data.get("index",-1))
				return not occupied and depth==count and count<4 and index>=0 and index<player.pending.size() and player.pending[index]==data.get("id")
			if data.get("kind")!="mounted":return false
			var index=player.parts.find(data.get("part",{}))
			if index<=0 or int(data.part.segment)==mount:return false
			if occupied:return true
			if depth!=count or count>=4:return false
			return int(player.spider_leg_for_mount(int(data.part.segment)))!=leg or int(player.spider_depth_for_mount(int(data.part.segment)))<count-1
		if data.get("kind")=="inventory":return int(data.index)>=0 and int(data.index)<player.pending.size() and player.pending[int(data.index)]==data.id
		return data.get("kind")=="mounted" and player.parts.find(data.get("part",{}))>0 and int(data.part.segment)!=mount
	if target.get("kind")=="swap":
		if data.get("kind")!="mounted":return false
		var index=player.parts.find(data.get("part",{}))
		var other=player.part_at(int(target.get("segment",-1)))
		return index>0 and other>0 and index!=other
	if target.get("kind")!="gap":return false
	var before=int(target.get("before",-1))
	if before<1 or before>player.segment_count()+1:return false
	if data.get("kind")=="inventory":
		var index=int(data.get("index",-1))
		return index>=0 and index<player.pending.size() and player.pending[index]==data.get("id") and player.parts.size()-1+player.detached_module_count()<player.module_cap()
	if data.get("kind")=="mounted":
		var index=player.parts.find(data.get("part",{}))
		if index<=0:return false
		var segment=int(player.parts[index].segment)
		return before!=segment and before!=segment+1
	return false

func drop_rejection(target:Dictionary,data:Dictionary)->String:
	if uses_ground_loot() and data.get("kind") == "inventory":
		return reserve_drop_error(target, data)
	if target.get("kind")=="merge":
		var other=player.part_at(int(target.get("segment",-1)))
		if other>0:
			var source:Dictionary=data.get("part",{}) if data.get("kind")=="mounted" else {"id":data.get("id","")}
			var part:Dictionary=player.parts[other]
			if source.get("id")!=part.id:return ExpeditionText.text("不同模块不能合成，可拖到体节之间或尾部。")
			if uses_ground_loot() and game.run.campaign_armory:
				if source == part: return ExpeditionText.text("请选择另一节同名武器。")
				if source.get("hp", 0.0) > 0.0 and part.hp > 0.0 and not game.run.expedition \
						and game.run.uses_links() and game.run.combined_organ_rank(source.fusion_level, part.fusion_level) == 0:
					return game.run.merge_rank_error()
				if maxi(source.fusion_level, part.fusion_level) >= game.run.weapon_level_cap: return ExpeditionText.text("已有武器满阶，两件均已保留。")
				return ExpeditionText.text("需要两节完好的自有武器。")
			if int(part.get("fusion_level",1))>=player.MAX_FUSION_LEVEL:return ExpeditionText.text("目标已达四阶上限，可拖到空位。")
			if int(source.get("fusion_level",1))!=int(part.get("fusion_level",1)):return ExpeditionText.text("只能同阶合成：当前 %d 阶，目标 %d 阶。")%[int(source.get("fusion_level",1)),int(part.get("fusion_level",1))]
			if float(source.get("hp",1))<=0 or float(part.hp)<=0:return ExpeditionText.text("损毁模块不能合成，可拖到空位。")
		return ExpeditionText.text("这里不能合成，请选择同元素、同阶的模块。")
	if data.get("kind")=="inventory" and target.get("kind") in ["gap","mount"] and player.parts.size()-1+player.detached_module_count()>=player.module_cap():
		return ExpeditionText.text("挂点已满（含待找回的断节），请先合成模块。") if player.detached_module_count()>0 else ExpeditionText.text("挂点已满，请先合成同元素、同阶模块。")
	return ExpeditionText.text("请拖到有效挂点。") if player.character_id!="centipede" else ExpeditionText.text("请拖到体节之间或尾部。")

func drop(target:Dictionary,data:Dictionary):
	if not can_drop(target,data):toast(drop_rejection(target,data));return
	if target.get("kind") == "inventory":
		var index: int = game.run.merge_reserve(int(data.index), int(target.index))
		if index < 0: return
		selected_data = {"kind": "inventory", "index": index}
		selected_data.merge(game.run.reserve_item(index))
		active_drag_data = {}
		hovered_target = {}
		game.audio_system.play(70)
		rebuild.call_deferred()
		return
	var before=int(target.get("before",-1))
	var changed=false
	var part:Dictionary={}
	if uses_ground_loot() and data.kind == "inventory":
		var replace = target.kind == "merge"
		var mount = int(target.segment) if replace else before
		changed = game.run.mount_reserve(int(data.index), mount, replace)
		if changed: part = player.parts[player.part_at(mount)]
	elif target.get("kind")=="merge":
		var other=player.part_at(int(target.segment))
		part=player.parts[other]
		if uses_ground_loot() and game.run.campaign_armory:
			changed = game.run.merge_mounted(data.part, part)
		else:
			changed=player.merge_pending(int(data.index),other) if data.kind=="inventory" else player.merge_parts(player.parts.find(data.part),other)
	elif data.kind=="inventory":
		changed=player.install_module(data.id,before)
		if changed:
			player.pending.remove_at(int(data.index));part=player.parts[player.part_at(before)]
	else:
		part=data.part
		if target.get("kind")=="mount" and player.part_at(before)>0:changed=player.swap_piece(player.parts.find(part),player.part_at(before))
		elif target.get("kind")=="swap":changed=player.swap_piece(player.parts.find(part),player.part_at(int(target.segment)))
		else:changed=player.move_to_mount(player.parts.find(part),before)
	if not changed:toast(player.last_error);return
	if cave_swarm: game.run.refresh_links()
	if is_instance_valid(body_canvas):body_canvas.capture_drop(part)
	selected_segment=int(part.segment);game.build_selected_segment=selected_segment
	landing_segment=selected_segment;landing_left=0.65
	selected_data={"kind":"mounted","part":part}
	active_drag_data={};hovered_target={}
	game.audio_system.play(70)
	if not cave_swarm and game.reward_flow_active:game.reward_placement_changed.call_deferred()
	else:rebuild.call_deferred()
	game.queue_redraw()

func reserve_drop_error(target: Dictionary, data: Dictionary) -> String:
	var index = int(data.get("index", -1))
	var item: Dictionary = game.run.reserve_item(index)
	if item.is_empty() or item.id != data.get("id", ""): return ExpeditionText.text("请选择待装体节。")
	var kind: String = target.get("kind", "")
	if kind == "inventory":
		if item.rank == data.get("rank") and game.run.reserve_merge_rank(index, int(target.index)) > 0: return ""
		var other: Dictionary = game.run.reserve_item(int(target.index))
		if not game.run.expedition and game.run.uses_links() and index != int(target.index) \
				and item.id == other.get("id", "") and game.run.combined_organ_rank(item.rank, other.rank) == 0:
			return game.run.merge_rank_error()
		return ExpeditionText.text("请选择两件同名且未满 %d 阶的武器。") % game.run.weapon_level_cap
	if kind == "merge": return game.run.reserve_error(index, int(target.segment), true)
	if kind not in ["gap", "mount"]: return ExpeditionText.text("请拖到身体挂点。")
	return game.run.reserve_error(index, int(target.before), false)

func click(target:Dictionary,data:Dictionary):
	if data.is_empty():
		return
	selected_data=data.duplicate()
	guide_clock = 0.0
	if data.get("kind")=="mounted":
		selected_segment=int(data.part.segment)
		game.build_selected_segment=selected_segment
	refresh_controls()

func show_segment_during_drag(_segment:int):pass

func action_button(title: String, at: Vector2, extent: Vector2, callback: Callable, disabled: bool = false) -> Button:
	var button=Guide.button(self,title,Rect2(at,extent),callback,false,22)
	button.disabled=disabled
	return button
