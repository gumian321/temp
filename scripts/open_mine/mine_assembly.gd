extends "res://scripts/build_chain_ui.gd"

const PopupArt := preload("res://scripts/open_mine/mine_popup_art.gd")

var stow_button: Button
var pickup_toggle: Button
var forge_button: Button
var scrap_button: Button
var confirmation: ColorRect
var rune_details: Label
var previous_focus: Control

class RuneChip extends Button:
	var rune_id: String

	func _get_drag_data(_at: Vector2):
		var preview := Label.new()
		preview.text = text
		preview.add_theme_font_size_override("font_size",19)
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_drag_preview(preview)
		return {"kind":"rune","rune_id":rune_id}

func organ_trading_enabled() -> bool:
	return false

func assembly_currency_text(_symbol: String) -> String:
	return tr("铜矿 %d") % game.run.available_currency()

func rebuild():
	if not is_inside_tree() or is_queued_for_deletion(): return
	stow_button = null
	forge_button = null
	scrap_button = null
	rune_details = null
	super.rebuild()
	body_canvas.show_head_weapon = true
	if game.p1 != null:
		UI.Motion.skip(body_canvas)
		UI.Motion.tag(get_node("AssemblyTitle"), 0, Vector2(0, 7), .23)
	var lost: int = game.run.body.detached_module_count()
	var condition := get_node("SegmentTypes") as Label
	condition.text = tr("断节 %d") % lost
	condition.visible = lost > 0
	details_panel.current_rank.custom_minimum_size.x = 300
	details_panel.element.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stow_button = Guide.button(self, tr("卸到背包"), Rect2(856,28,188,56), stow_selected, false, 19)
	stow_button.name = "StowOrgan"
	pickup_toggle = Guide.button(self, "", Rect2(1055,28,164,56), toggle_pickup, false, 17)
	pickup_toggle.name = "AutoEquipFinds"
	pickup_toggle.toggle_mode = true
	pickup_toggle.tooltip_text = tr("开启后，新装备会自动接上或合成。")
	return_button.tooltip_text = tr("保存配装并返回矿区 · E / Esc")
	if game.run.chapter != null and game.run.chapter.forge_available():
		forge_button = Guide.button(self,"",Rect2(618,86,207,31),_forge_selected,false,15)
		forge_button.name = "ForgeOrgan"
		scrap_button = Guide.button(self,"",Rect2(844,86,198,31),_salvage_selected,false,15)
		scrap_button.name = "SalvageOrgan"
	if game.p3 != null and (not game.p3.rune_inventory.is_empty() or not game.p3.sockets.is_empty()):
		_add_rune_tray()
	refresh_stow()
	refresh_pickup()
	_refresh_workshop()

func refresh_controls():
	super.refresh_controls()
	refresh_stow()
	_refresh_workshop()
	details_panel.visible = not selected_data.is_empty()
	_refresh_rune_details()

func _add_rune_tray():
	var r = game.p3
	var left := 52.0
	for id: String in r.Runes.DATA:
		var stacks: int = r.rune_inventory.get(id,0)
		if stacks == 0: continue
		var rune: Dictionary = r.Runes.DATA[id]
		var chip := RuneChip.new()
		chip.name = "Rune_" + id
		chip.rune_id = id
		chip.text = "%s ×%d" % [tr(rune.title),stacks]
		chip.tooltip_text = tr(rune.description)
		chip.position = Vector2(left,140)
		chip.size = Vector2(146,48)
		chip.add_theme_font_size_override("font_size",15)
		chip.tooltip_text = chip.text + "\n" + chip.tooltip_text
		add_child(chip)
		PopupArt.style_button(chip)
		chip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		chip.size = Vector2(146,48)
		chip.add_theme_color_override("font_color", rune.ink)
		left += 154.0
	rune_details = Guide.label(self,"",Rect2(52,194,890,29),17,Guide.MUTED)
	_refresh_rune_details()

func _refresh_rune_details():
	if not is_instance_valid(rune_details): return
	var r = game.p3
	var id: String = r.rune_of(selected_data.get("part",{}))
	if not id.is_empty():
		rune_details.text = "%s  ·  %s" % [tr(r.Runes.DATA[id].title),tr(r.Runes.DATA[id].description)]
	else:
		rune_details.text = tr("把共鸣晶石拖到武器上。替换的晶石会回到库存。") if not r.rune_inventory.is_empty() else ""

func _rune_target(target: Dictionary) -> Dictionary:
	if target.get("kind") != "merge": return {}
	var index: int = game.run.body.part_at(target.segment)
	return game.run.body.parts[index] if index > 0 else {}

func can_drop(target: Dictionary, data: Dictionary) -> bool:
	if data.get("kind") == "rune":
		return game.p3 != null and game.p3.can_equip_rune(_rune_target(target),data.rune_id)
	return super.can_drop(target,data)

func refresh_reserve_help(can_merge: bool):
	if selected_data.get("kind") == "inventory" and not can_merge:
		super.refresh_reserve_help(can_merge)
	elif can_merge:
		reserve_help.text = tr("同名武器阶位相加，合计最多 4 阶。") if game.run.m1_playtest \
			else tr("拖动身节换位。同名武器等级相加，最高 %d 级。") % game.run.weapon_level_cap
	else:
		reserve_help.text = tr("拖动身节调整顺序。") if game.run.body.segment_count() > 1 else ""

func try_click_mount(target: Dictionary, payload: Dictionary) -> bool:
	# A click on an installed weapon selects it for inspection or removal.
	return payload.is_empty() and super.try_click_mount(target, payload)

func refresh_stow():
	if not is_instance_valid(stow_button): return
	stow_button.visible = selected_data.get("kind") == "mounted" and game.run.body.parts.find(selected_data.get("part",{})) > 0
	stow_button.disabled = not game.run.can_stow_organ(selected_data.get("part", {}))
	stow_button.tooltip_text = tr("背包已满") if game.run.reserve.size() >= game.run.reserve_capacity() else ""

func stow_selected():
	var part: Dictionary = selected_data.get("part", {})
	if not game.run.stow_organ(part): return
	_save_p1_equipment()
	var index: int = game.run.reserve.size() - 1
	selected_data = {"kind":"inventory", "index":index}
	selected_data.merge(game.run.reserve_item(index))
	inspected_data = {}
	game.audio_system.play(70)
	rebuild.call_deferred()

func toggle_pickup():
	game.run.auto_equip_finds = not game.run.auto_equip_finds
	_save_p1_equipment()
	refresh_pickup()

func refresh_pickup():
	var enabled: bool = game.run.auto_equip_finds
	pickup_toggle.set_pressed_no_signal(enabled)
	pickup_toggle.text = tr("自动穿戴 %s") % (tr("开") if enabled else tr("关"))

func _inventory_slot() -> int:
	return int(selected_data.index) if selected_data.get("kind") == "inventory" else -1

func _refresh_workshop():
	if not is_instance_valid(forge_button): return
	var part: Dictionary = selected_data.get("part", {})
	var slot := _inventory_slot()
	var chapter = game.run.chapter
	var price: int = chapter.forge_price(part,slot)
	var salvage: int = chapter.salvage_value(part,slot)
	var item: Dictionary = chapter.forge_item(part,slot)
	var rank := int(item.get("rank",item.get("fusion_level",0)))
	var overclock: bool = (game.p4 != null and rank == 4 and game.p4.chapter.milestones.has("act2_armory"))
	forge_button.visible = price > 0 or overclock
	if overclock:
		forge_button.disabled = not chapter.can_overclock(part,slot)
		forge_button.text = tr("五阶超频 · 2铁 1毒 1芯")
		forge_button.tooltip_text = tr("2 熔铁、1 毒晶、1 超频核心。保留四阶攻击形态，武器伤害提高 20%。")
	else:
		forge_button.disabled = not chapter.can_forge(part,slot)
		forge_button.text = tr("锻造 · %d 铜 + 1 晶心") % price if rank == 3 else tr("锻造 · %d 铜") % price
		forge_button.tooltip_text = ""
	scrap_button.visible = salvage > 0
	scrap_button.text = tr("拆解 · +%d 铜") % salvage

func _forge_selected():
	var part: Dictionary = selected_data.get("part",{})
	var slot := _inventory_slot()
	var chapter = game.run.chapter
	var overclock: bool = game.p4 != null and chapter.can_overclock(part,slot)
	var upgraded: bool = chapter.overclock(part,slot) if overclock else chapter.forge(part,slot)
	if not upgraded: return
	game.dirty = true
	_save_p1_equipment()
	if _inventory_slot() >= 0: selected_data.merge(game.run.reserve_item(_inventory_slot()),true)
	game.audio_system.play(70)
	rebuild.call_deferred()

func _salvage_selected():
	var slot := _inventory_slot()
	var part: Dictionary = selected_data.get("part",{})
	var item: Dictionary = game.run.reserve_item(slot) if slot >= 0 else part
	if not game.run.chapter.salvage(part,slot): return
	if game.p1 != null: game.p1.release_socket(item.item_uid)
	game.dirty = true
	_save_p1_equipment()
	selected_data = {}
	inspected_data = {}
	game.audio_system.play(70)
	rebuild.call_deferred()

func _save_p1_equipment():
	if game.p1 == null: return
	game.dirty = true
	game.persist()

func paint_organ_annotations(canvas):
	if game.p1 == null: return
	var r = game.p1
	var parts: Array = r.live_parts()
	for mount in segment_buttons.values():
		var part: Dictionary = mount.payload.get("part",{})
		var role: String = r.role_for(part,parts)
		var pose: Dictionary = body_canvas.display_poses.get(part.get("feedback_uid", -1), {})
		if pose.is_empty() or body_canvas.dragging_part(part): continue
		var origin: Vector2 = body_canvas.world_to_view(pose.point)
		var spider: bool = player.character_id == "spider"
		var at := origin + Vector2(0, maxf(36.0, mount.size.y * .63))
		if spider:
			var direction := signf(origin.y - body_canvas.world_to_view(Vector2.ZERO).y)
			at = origin + Vector2(26, -direction * 19)

		if game.p3 != null:
			var id: String = game.p3.rune_of(part)
			if not id.is_empty():
				var crystal := at + (Vector2(16, -8) if spider else Vector2(0, 15))
				var corners := PackedVector2Array([crystal + Vector2.UP * 7, crystal + Vector2.RIGHT * 6,
					crystal + Vector2.DOWN * 7, crystal + Vector2.LEFT * 6])
				canvas.draw_circle(crystal, 9, PopupArt.SHEET, true, -1.0, true)
				canvas.draw_colored_polygon(corners, game.p3.Runes.DATA[id].ink)
		if role.is_empty(): continue
		var trained: bool = r.talents.rank("vanguard_edge" if role == "vanguard" else "venom_tail") > 0
		var ink := Color("#ffdc99") if trained and role != "resonance" else Color("#a5d2cb")
		var role_label := tr("共鸣")
		if role == "vanguard": role_label = "%s +%d%%" % [tr("锋"),roundi(100.0*r.role_rate(role))]
		elif role == "tail": role_label = "%s +%d%%" % [tr("尾"),roundi(100.0*r.role_damage(role))]
		var width := UI.font().get_string_size(role_label,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
		if spider or width + 8 > mount.size.x * 1.45:
			canvas.draw_texture_rect(PopupArt.Chrome.texture(role),Rect2(at-Vector2(9,15),Vector2.ONE*18),false,ink)
		else:
			canvas.draw_rect(Rect2(at-Vector2(width*.5+4,13),Vector2(width+8,19)),PopupArt.SHEET)
			canvas.draw_string(UI.font(),at-Vector2(width*.5,0),role_label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,ink)

func refresh_recipes(id: String):
	if game.p1 == null:
		super.refresh_recipes(id)
		return
	for node in recipe_panel.get_children():
		recipe_panel.remove_child(node)
		node.queue_free()
	var r = game.p1
	var part: Dictionary = selected_data.get("part", {})
	var choices: Array = r.possible_edges(part)
	recipe_panel.visible = not choices.is_empty()
	if is_instance_valid(recipe_scroll): recipe_scroll.visible = recipe_panel.visible
	if choices.is_empty(): return
	UI.label(recipe_panel,tr("相邻联动"),Vector2.ZERO,19,Guide.PAPER)
	for edge: Dictionary in choices:
		var key: String = edge.recipe_id
		var info: Dictionary = RogueCatalog.LINKS[key]
		var first: Dictionary = r.part_with_uid(edge.item_uids[0])
		var second: Dictionary = r.part_with_uid(edge.item_uids[1])
		var tile := RecipeTile.new()
		tile.name = "Recipe_%s_%d_%d" % [key, first.item_uid, second.item_uid]
		recipe_panel.add_child(tile)
		tile.setup(db,info,[first.id,second.id],Vector2i(first.fusion_level,second.fusion_level),
			r.LinkRequirement.READY,edge in r.active_edges,false,"",1,[r.gear_name(first.id),r.gear_name(second.id)])
		tile.action(key,_prefer_p1_edge.bind(edge),_confirm_p1_fusion.bind(edge,part.item_uid) if r.can_fuse_edge(edge) else Callable())
	recipe_panel.size.y = 0

func _prefer_p1_edge(edge: Dictionary):
	var preview: Dictionary = game.p1.link_preference_preview(edge)
	if not preview.lost.is_empty():
		var lines := PackedStringArray()
		for item in preview.lost:
			lines.append(tr("失去联动 · %s") % tr(RogueCatalog.LINKS[item.recipe_id].title))
		for item in preview.gained:
			lines.append(tr("新增联动 · %s") % tr(RogueCatalog.LINKS[item.recipe_id].title))
		_confirm_p1(tr("会替换现有联动"),"\n".join(lines),_apply_p1_edge.bind(edge))
		return
	_apply_p1_edge(edge)

func _apply_p1_edge(edge: Dictionary):
	if game.p1.prefer_edge(edge.recipe_id, edge.item_uids[0], edge.item_uids[1]):
		_save_p1_equipment()
		refresh_controls()

func _confirm_p1_fusion(edge: Dictionary, main: int):
	var info: Dictionary = RogueCatalog.LINKS[edge.recipe_id]
	var first: Dictionary = game.p1.part_with_uid(edge.item_uids[0])
	var second: Dictionary = game.p1.part_with_uid(edge.item_uids[1])
	if first.is_empty() or second.is_empty(): return
	var text := tr("消耗第 %d 节与第 %d 节，融合为 %s。") % [first.segment,second.segment,game.p1.gear_name(info.fusion)]
	_confirm_p1(tr("终极融合"),text,func():
		if not game.p1.fuse_edge(edge.recipe_id,edge.item_uids[0],edge.item_uids[1],main): return
		selected_data = {}
		_save_p1_equipment()
		game.audio_system.play(70)
		rebuild.call_deferred())

func _input(event):
	if is_instance_valid(confirmation):
		if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_E]:
			_close_confirmation()
			get_viewport().set_input_as_handled()
		return
	super._input(event)

func drop(target: Dictionary, data: Dictionary):
	if is_instance_valid(confirmation): return
	if data.get("kind") == "rune":
		if not can_drop(target,data): return
		var part := _rune_target(target)
		if game.p3.equip_rune(part.item_uid,data.rune_id):
			selected_data = {"kind":"mounted","part":part}
			_save_p1_equipment()
			game.audio_system.play(70)
			rebuild.call_deferred()
		return
	if game.p1 == null:
		super.drop(target,data)
		return
	if not can_drop(target,data):
		super.drop(target,data)
		return
	var other: int = player.part_at(int(target.get("segment",-1)))
	if target.kind == "merge" and other > 0:
		var part: Dictionary = player.parts[other]
		var mounted: bool = data.kind == "mounted"
		var item: Dictionary = data.part if mounted else game.run.reserve_item(data.index)
		if item.get("id") == part.id:
			var preview: Dictionary = game.p1.merge_preview(part,item,mounted)
			if not preview.is_empty():
				_confirm_p1(tr("合并为 %d 阶") % preview.rank,_preview_text(preview),_finish_p1_drop.bind(target,data))
				return
	if target.kind == "inventory":
		var rank: int = game.run.reserve_merge_rank(int(data.index),int(target.index))
		if rank > 0:
			_confirm_p1(tr("合并为 %d 阶") % rank,tr("保留目标背包件，消耗拖入的武器。"),_finish_p1_drop.bind(target,data))
			return
	_finish_p1_drop(target,data)

func use_selected_reserve():
	if game.p1 == null:
		super.use_selected_reserve()
		return
	if selected_data.get("kind") == "inventory" and selected_data.get("id","") in RogueCatalog.ACTIVES:
		var mount: Vector2i = player.first_free_mount()
		if mount.x > 0: drop({"kind":"gap","before":mount.x},selected_data)
	else: super.use_selected_reserve()

func _preview_text(preview: Dictionary) -> String:
	var result := tr("同类装配输出   %.2f → %.2f") % [preview.before,preview.after]
	if not preview.roles.is_empty(): result += "\n" + " · ".join(preview.roles)
	for edge in preview.lost:
		result += "\n" + tr("失去联动 · %s") % tr(RogueCatalog.LINKS[edge.recipe_id].title)
	for edge in preview.gained:
		result += "\n" + tr("新增联动 · %s") % tr(RogueCatalog.LINKS[edge.recipe_id].title)
	if not preview.safe: result += "\n" + tr("确认后按预览调整装配。")
	return result

func _finish_p1_drop(target: Dictionary, data: Dictionary):
	var before: Dictionary = game.assembly_loadout()
	drag_cancelled = false
	super.drop(target,data)
	if before != game.assembly_loadout(): _save_p1_equipment()

func _confirm_p1(title: String, description: String, accepted: Callable):
	_close_confirmation()
	previous_focus = get_viewport().gui_get_focus_owner()
	confirmation = ColorRect.new()
	confirmation.name = "ConfirmEquipment"
	confirmation.color = Color(0.05,0.06,0.05,.78)
	confirmation.size = size
	add_child(confirmation)
	var card := PopupArt.surface(confirmation,Rect2(328,228,784,420))
	var heading := PopupArt.label(card,title,Rect2(42,23,700,55),28,PopupArt.GOLD)
	UI.Motion.tag(heading,0,Vector2(0,5),.2)
	PopupArt.rail(card,Rect2(42,85,700,10),PopupArt.GOLD,true)
	var reading := ScrollContainer.new()
	reading.position = Vector2(42,108)
	reading.size = Vector2(700,197)
	reading.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(reading)
	var words := PopupArt.label(reading,description,Rect2(0,0,670,64),21,Guide.PAPER,true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var cancel := PopupArt.button(card,tr("取消"),Rect2(42,326,224,51),_close_confirmation,false,20)
	cancel.name = "CancelEquipmentChange"
	var confirm := PopupArt.button(card,tr("确认"),Rect2(518,326,224,51),func():
		_close_confirmation()
		accepted.call(),true,20)
	confirm.name = "ConfirmEquipmentChange"
	for button: Button in [cancel,confirm]:
		var other := button.get_path_to(confirm if button == cancel else cancel)
		button.focus_previous = other
		button.focus_next = other
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: button.set_focus_neighbor(side,other)
	cancel.grab_focus()
	UI.Motion.mount.call_deferred(weakref(confirmation),"build",true)

func _close_confirmation():
	if not is_instance_valid(confirmation): return
	remove_child(confirmation)
	confirmation.queue_free()
	confirmation = null
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree(): previous_focus.grab_focus()
	previous_focus = null
