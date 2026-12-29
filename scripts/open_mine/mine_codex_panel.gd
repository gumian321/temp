extends Control

const Art := preload("res://scripts/open_mine/mine_popup_art.gd")
const UI := preload("res://scripts/game_ui.gd")
const Gear := preload("res://scripts/rogue/rogue_gear_art.gd")
const Characters := preload("res://scripts/character_art.gd")
const Props := preload("res://scripts/open_mine/mine_prop_art.gd")
const STAMPS := {"boss":"breach","rune":"crystal","weapon":"vanguard","creature":"jaw","form":"tail"}
const BEETLE := preload("res://assets/blue_ink/brood/enemy_beetle.png")
const QUEEN := preload("res://assets/blue_ink/brood/enemy_queen.png")
const MOTH := preload("res://assets/blue_ink/brood/enemy_moth.png")
const GRUB := preload("res://assets/blue_ink/brood/enemy_grub.png")
const BOSSES := {
	"jaw_den":["铁颚 · 冲锋兽", "引它撞岩，趁破绽绕到侧背进攻。", BEETLE],
	"queen_den":["巢母 · 育卵者", "打碎护卵，趁巢母露出破绽时进攻。", QUEEN],
	"molten_lord":["熔岩领主", "避开正面的蓄力冲撞，从侧背绕过重甲。", BEETLE],
	"plague_weaver":["疫巫 · 织疫者", "避开毒线和孢池。打碎护毒囊可让疫巫硬直。", QUEEN],
}
const CREATURES := {
	"grunt":["普通虫", GRUB], "runner":["疾虫", GRUB], "beetle":["重甲虫", BEETLE],
	"widow":["吐丝虫", MOTH], "shooter":["射手", MOTH], "acid":["酸甲虫", BEETLE],
	"queen":["巢母", QUEEN], "moth":["飞蛾", MOTH], "grub":["幼虫", GRUB],
	"mantis":["螳螂", preload("res://assets/blue_ink/brood/enemy_mantis.png")],
	"sac":["育卵囊", preload("res://assets/blue_ink/brood/enemy_sac.png")],
}

var game
var list: ScrollContainer
var tabs := {}
var headers := {}
var emblem: TextureRect
var sections: Array[GridContainer] = []
var cards: Array[Dictionary] = []
var selected: Button
var portrait: Art.Seal
var title: Label
var category: Label
var detail: Label

func setup(owner_game, overlay: Control):
	game = owner_game
	size = overlay.size
	mouse_filter = MOUSE_FILTER_IGNORE
	var heading := Art.label(self, tr("矿区图鉴"), Rect2(60, 45, 816, 62), 42)
	UI.Motion.tag(heading, 0, Vector2(0, 7), .23)
	Art.rail(self, Rect2(60, 120, 1320, 12), Art.GOLD, true)
	Art.button(overlay, tr("返回升降井"), Rect2(1066, 795, 314, 54), game.show_page.bind("act1_lift"), true)
	list = ScrollContainer.new()
	list.name = "CodexGrid"
	list.position = Vector2(60, 210)
	list.size = Vector2(903, 638)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.follow_focus = true
	add_child(list)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	list.add_child(body)
	var page := Art.surface(self, Rect2(986, 150, 394, 620))
	portrait = Art.seal(page, Rect2(115, 24, 164, 164), null, Art.GOLD, true)
	UI.Motion.tag(portrait,.45,Vector2.ZERO,.24)
	emblem = Art.Chrome.badge(page,"jaw",Rect2(41,289,33,33))
	title = Art.label(page, tr("尚未发现"), Rect2(24, 201, 346, 84), 27, Art.Guide.PAPER, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	category = Art.label(page, "", Rect2(78, 290, 260, 32), 17, Art.GOLD)
	category.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Art.rail(page, Rect2(24, 336, 346, 11))
	var reading := ScrollContainer.new()
	reading.position = Vector2(24, 369)
	reading.size = Vector2(346, 222)
	reading.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(reading)
	detail = Art.label(reading, "", Rect2(0, 0, 320, 95), 21, Art.DIM, true)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var r = game.p3
	var kinds := {"boss":"首领", "rune":"共鸣晶石", "weapon":"武器节", "creature":"虫群"}
	if game.p4 != null and r.chapter.milestones.has("act2_armory"): kinds.form = "形态"
	for key: String in r.codex:
		if key.begins_with("form:"): kinds.form = "形态"
	var order := ["all"] + kinds.keys()
	var widths := {}
	var space := 903.0 - (order.size()-1)*8
	for kind: String in order:
		var caption := tr("全部") if kind == "all" else tr(kinds[kind])
		widths[kind] = ceilf(UI.font().get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
		space -= widths[kind]
	var x := 60.0
	for kind: String in order:
		var caption := tr("全部") if kind == "all" else tr(kinds[kind])
		var width := floorf(widths[kind]+space/order.size())
		var tab := Art.button(self,caption,Rect2(x,148,width,48),_filter.bind(kind),false,18)
		x += width+8
		tab.name = "CodexTab_"+kind
		tabs[kind] = tab
		if kind != "all": _section(body,kind,caption)
	get_window().size_changed.connect(_layout)
	_layout()
	_filter("all")
	tabs.all.grab_focus()

func _filter(kind: String):
	for key: String in tabs:
		Art.style_button(tabs[key],key == kind)
	for key: String in headers:
		headers[key].visible = kind == "all" or kind == key
	for grid in sections:
		grid.visible = kind == "all" or grid.get_meta(&"codex_kind") == kind
	if is_instance_valid(selected): Art.style_button(selected,false,true)
	selected = null
	list.scroll_vertical = 0
	for row in cards:
		if row.known and (kind == "all" or kind == row.kind):
			_select(row)
			return
	title.text = tr("尚未发现")
	category.text = tabs[kind].text
	emblem.visible = kind != "all"
	if emblem.visible: emblem.texture = Art.Chrome.texture(STAMPS[kind])
	detail.text = ""
	portrait.locked = true
	portrait.art = null
	portrait.ink = Art.DIM
	portrait.queue_redraw()

func _roster(kind: String) -> Array[String]:
	var r = game.p3
	var result: Array[String] = []
	match kind:
		"boss":
			for spec: Dictionary in r.Stages.specs(r.save_edition()):
				if spec.has("elite_site") and spec.elite_site == "magma_lord": result.append("molten_lord")
				if spec.has("boss_site"): result.append(spec.boss_site)
		"rune": result.assign(r.Runes.DATA.keys())
	return result

func _section(parent: VBoxContainer, kind: String, section_name: String):
	var catalog := _roster(kind)
	var visible_ids := catalog.duplicate()
	var found := 0
	var r = game.p3
	for key: String in r.codex:
		if not key.begins_with(kind + ":") or not r.codex[key]: continue
		var id := key.substr(kind.length() + 1)
		if id.is_empty(): continue
		if catalog.is_empty() or id in catalog: found += 1
		if id not in visible_ids: visible_ids.append(id)
	var header := Art.label(parent, "", Rect2(0, 0, 877, 43), 23, Art.GOLD)
	header.custom_minimum_size.y = 44
	headers[kind] = header
	var progress := tr("已发现 %d 项") % found if catalog.is_empty() else tr("已发现 %d/%d") % [found, catalog.size()]
	header.text = "%s    %s" % [section_name, progress]
	if visible_ids.is_empty(): return
	var grid := GridContainer.new()
	grid.set_meta(&"codex_kind",kind)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	sections.append(grid)
	for id: String in visible_ids:
		var stamp := _entry(kind, id)
		var known: bool = r.codex.get(kind + ":" + id, false)
		var row := {"stamp":stamp, "category":section_name, "known":known, "kind":kind}
		var button := Art.button(grid, "", Rect2(0, 0, 274, 86), _select.bind(row), false, 18)
		button.name = "Codex_%s_%s" % [kind, id.validate_node_name()]
		Art.style_button(button,false,true)
		button.disabled = not known
		button.accessibility_name = stamp.title if known else tr("尚未发现")
		var seal := Art.seal(button, Rect2(10, 12, 62, 62), stamp.art if known else null, stamp.ink if known else Art.DIM, not known)
		UI.Motion.tag(seal, .5, Vector2.ZERO, .21)
		var caption := Art.label(button, button.accessibility_name, Rect2(79, 12, 185, 62), 19, Art.Guide.PAPER if known else Art.DIM, true)
		row.merge({"button":button, "caption":caption})
		if known:
			button.focus_entered.connect(_select.bind(row))
		cards.append(row)

func _layout():
	if not is_inside_tree(): return
	var columns := 3 if get_window().size.x >= 1100 else 2
	var width := 283.0 if columns == 3 else 430.0
	for grid in sections: grid.columns = columns
	for row in cards:
		row.button.custom_minimum_size.x = width
		row.caption.size.x = width - 88

func _select(row: Dictionary):
	if not row.known: return
	if is_instance_valid(selected): Art.style_button(selected,false,true)
	selected = row.button
	Art.style_button(selected,true,true)
	emblem.visible = true
	emblem.texture = Art.Chrome.texture(STAMPS[row.kind])
	var stamp: Dictionary = row.stamp
	title.text = stamp.title
	title.size.y = 84
	category.text = row.category
	detail.text = stamp.detail
	detail.size.y = 95
	portrait.locked = false
	portrait.art = stamp.art
	portrait.ink = stamp.ink
	portrait.queue_redraw()
	detail.get_parent().scroll_vertical = 0

func _entry(kind: String, id: String) -> Dictionary:
	var r = game.p3
	var record := {"title":id.replace("_", " ").capitalize(), "art":null, "detail":tr("已录入矿区图鉴。"), "ink":Art.GOLD}
	match kind:
		"boss":
			if BOSSES.has(id):
				var boss: Array = BOSSES[id]
				record.merge({"title":tr(boss[0]), "detail":tr(boss[1]), "art":boss[2]}, true)
		"rune":
			if r.Runes.DATA.has(id):
				var rune: Dictionary = r.Runes.DATA[id]
				var cut := AtlasTexture.new()
				cut.atlas = Props.ATLAS
				cut.region = Props.region(Props.RUNE)
				cut.filter_clip = true
				record.merge({"title":tr(rune.title),"detail":tr(rune.description),"ink":rune.ink,"art":cut},true)
		"weapon":
			if not Gear.Catalog.card(id).is_empty():
				record.title = r.gear_name(id)
				record.art = Gear.texture(game.db, id)
				record.detail = game.db.gear_effect(id, 1, true)
		"creature":
			if CREATURES.has(id):
				record.title = tr(CREATURES[id][0])
				record.art = CREATURES[id][1]
		"form":
			if id not in ["spider","centipede"]: return record
			record.title = tr("八足蜘蛛" if id == "spider" else "蜈蚣")
			record.art = Characters.portrait(id)
			if id == "spider": record.detail = tr("同一条腿上相接的两件武器可联动。")
	return record
