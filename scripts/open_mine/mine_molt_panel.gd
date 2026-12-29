extends Control

const Art := preload("res://scripts/open_mine/mine_popup_art.gd")
const UI := preload("res://scripts/game_ui.gd")
const Gear := preload("res://scripts/rogue/rogue_gear_art.gd")
const Run := preload("res://scripts/rogue/rogue_run.gd")
const SLOTS := 4

var tiles: Array[Dictionary] = []
var pages: HScrollBar
var slots := SLOTS

func setup(game, overlay: Control, site: Dictionary):
	var r = game.p1
	mouse_filter = MOUSE_FILTER_IGNORE
	size = overlay.size
	var id: String = site.get("id", "")
	var picked: bool = not id.is_empty() and r.exploration.claimed(id)
	var choices: Array = [] if picked or id.is_empty() else r.exploration.molt_choices(id)
	var full: bool = r.reserve.size() >= r.reserve_capacity()
	var heading := Art.label(self, tr(site.get("title", "武器遗蜕")), Rect2(76, 47, 1288, 64), 41)
	UI.Motion.tag(heading, 0, Vector2(0, 7), .23)
	Art.rail(self, Rect2(76, 119, 1288, 12), Art.GOLD, true)
	Art.button(overlay, tr("返回矿区"), Rect2(1044, 787, 320, 54), game.close_page, true)
	if choices.is_empty():
		var table := Art.surface(self,Rect2(419,262,602,286))
		if not picked: Art.seal(table,Rect2(253,22,96,96),null,Art.DIM,true)
		var status := tr("已领取遗蜕") if picked else tr("遗蜕尚未开放")
		Art.label(table,status,Rect2(40,112,522,42),28).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var hint := tr(r.site_detail(site)) if not site.is_empty() and not picked else ""
		Art.label(table,hint,Rect2(52,165,498,83),20,Art.DIM,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	Art.label(self, tr("选择一节武器"), Rect2(76, 144, 680, 43), 24, Art.DIM)
	Art.label(self, tr("背包 %d/%d") % [r.reserve.size(), r.reserve_capacity()],
		Rect2(1094, 144, 268, 43), 20, Art.GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var rank: int = r.exploration.molt_rank(id)
	if get_window().size.x < 1100 or TranslationServer.get_locale().begins_with("en"): slots = 3
	var width := 298.0 if choices.size() >= 4 and slots == 4 else 388.0
	for weapon: String in choices: _card(game, overlay, weapon, rank, width, full)
	_arrange(0, width)
	if choices.size() > slots:
		pages = HScrollBar.new()
		pages.name = "MoltScroll"
		pages.position = Vector2(108, 745)
		pages.size = Vector2(1224, 24)
		pages.max_value = choices.size()
		pages.page = slots
		pages.step = 1
		pages.value_changed.connect(func(start: float): _arrange(roundi(start), width))
		add_child(pages)
	if not full: tiles[0].claim.grab_focus()
	if full:
		Art.label(self, tr("背包已满，遗蜕武器仍在石台上。"), Rect2(76, 787, 921, 54), 23, Art.GOLD, true)

func _input(event: InputEvent):
	if not is_instance_valid(pages) or not is_visible_in_tree(): return
	var step := 0
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_PAGEDOWN: step = 1
		if event.keycode == KEY_PAGEUP: step = -1
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: step = 1
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: step = -1
	if step == 0: return
	pages.value += step
	if event is InputEventKey and not tiles[0].claim.disabled:
		tiles[int(pages.value) + (slots-1 if step > 0 else 0)].claim.grab_focus()
	get_viewport().set_input_as_handled()

func _card(game, overlay: Control, weapon: String, rank: int, width: float, full: bool):
	var r = game.p1
	var link: Dictionary = r.molt_link_preview(weapon)
	var linked := not link.is_empty()
	var table := Art.surface(self,Rect2(0,0,width,465),Art.JADE if linked else Art.EDGE)
	var weapon_color := Gear.tint(weapon).lerp(Art.Guide.PAPER,.26)
	var portrait := Art.seal(table,Rect2((width-130)*.5,16,130,130),Gear.texture(game.db,weapon))
	if full: portrait.modulate = Art.DIM
	UI.Motion.tag(portrait,.4+tiles.size()*.55,Vector2.ZERO,.23)
	var heading := Art.label(table,r.gear_name(weapon),Rect2(18,143,width-36,54),26,Art.Guide.PAPER,true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var usage := _weapon_use(r,weapon,rank)
	var role: String = Run.Catalog.card(weapon).get("role","")
	var purpose := tr({"close":"近身","mid":"中程","far":"远程","deploy":"布置型"}[usage])
	if not role.is_empty(): purpose += "   /   " + tr(role)
	var band := Art.label(table,purpose,Rect2(18,194,width-36,47),16,weapon_color,true)
	band.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Art.rail(table,Rect2(24,241,width-48,8),Art.Guide.FAINT)
	var effect: String = game.db.gear_effect(weapon,rank,true)
	var reading := Art.label(table,effect,Rect2(19,252,width-38,78),18,Art.Guide.PAPER,true)
	reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hint := _link_text(r,weapon,link)
	var note := Art.label(table,hint,Rect2(17,330,width-34,69),16,Art.JADE if linked else Art.DIM,true)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var claim := Art.button(overlay,tr("领取 · %d 阶") % rank,Rect2(0,0,width-52,48),
		game.exploration_action.bind("claim",weapon),true)
	claim.name = "Molt_"+weapon
	claim.disabled = full
	claim.tooltip_text = effect
	if linked: claim.tooltip_text += "\n" + tr(Run.Catalog.LINKS[link.recipe].title)
	tiles.append({"table":table,"claim":claim,"link":link})

func _arrange(start: int, width: float):
	var count := mini(slots, tiles.size())
	var spacing := 22.0 if count == 4 else 34.0
	var left := (size.x - count * width - (count - 1) * spacing) * .5
	for i in tiles.size():
		var pair := tiles[i]
		var visible_slot := i >= start and i < start + slots
		pair.table.visible = visible_slot
		pair.claim.visible = visible_slot
		if not visible_slot: continue
		var x := left + (i - start) * (width + spacing)
		pair.table.position = Vector2(x,228)
		pair.claim.position = Vector2(x+26,632)

func _weapon_use(r, id: String, rank: int) -> String:
	if id in ["nest", "pool", "shale_pit", "basalt_guard", "roving_eye"]: return "deploy"
	if id in ["blade", "orb", "cleave"]: return "close"
	var pattern := Run.Catalog.pattern_rank(rank)
	var native := float(Run.WEAPON_TARGET_RANGE.get(id, 650.0))
	if Run.ElementalWeapons.REACH.has(id):
		native = Run.ElementalWeapons.REACH[id][pattern - 1]
	elif Run.BranchWeapons.SPECS.has(id):
		native = Run.BranchWeapons.SPECS[id][1] + (pattern - 1) * 32.0
	var reach: float = r.weapon_target_range(id, native)
	if reach < 260.0: return "close"
	return "mid" if reach <= 420.0 else "far"

func _link_text(r, id: String, link: Dictionary) -> String:
	if not link.is_empty():
		var partner: String = r.gear_name(link.partner)
		var where := tr("插在第 %d 节") % link.mount
		if link.leg >= 0: where = tr("第 %d 条腿 · 挂点 %d") % [link.leg + 1,r.body.spider_depth_for_mount(link.mount) + 1]
		var caption := tr("%s · 与 %s 联动") % [where, partner]
		if link.replaces: caption += "\n" + tr("会替换现有联动")
		return caption
	for key: String in r.links_for_weapon(id):
		var recipe: Dictionary = Run.Catalog.LINKS[key]
		var partner: String = recipe.parts[1] if recipe.parts[0] == id else recipe.parts[0]
		if r.live_parts().any(func(part): return part.id == partner):
			return tr("联动搭档 · %s（需排阵）") % r.gear_name(partner)
	return ""
