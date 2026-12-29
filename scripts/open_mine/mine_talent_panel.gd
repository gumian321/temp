extends Control

const Art := preload("res://scripts/open_mine/mine_popup_art.gd")
const TalentData := preload("res://scripts/open_mine/mine_p1_talents.gd")
const UI := preload("res://scripts/game_ui.gd")
const Chrome := preload("res://scripts/open_mine/mine_field_chrome.gd")
const ICONS := preload("res://assets/open_mine/mine_talent_icons.png")
# Atlas order is independent of future changes to branch order and balance.
const SLOTS := ["sharp_jaw", "jaw_stamina", "rich_nose", "stone_feast", "blast_dash", "shrapnel_dig", "breach_fury", "greed_overload",
	"tunnel_slide", "keen_feeler", "haste_nerve", "light_dash", "static_dash", "sonar_mark", "volt_eel", "high_overclock",
	"sharp_eyes", "tough_links", "heavy_head", "vanguard_edge", "venom_tail", "link_amp", "dual_resonance", "compact_core",
	"thick_shell", "regen_sap", "glow_pouch", "blood_feast", "tail_turret", "low_berserk", "sever_counter", "molt_revive"]
const ROWS := [83, 218, 353]
const HEIGHT := 109
const BRANCH_HEIGHT := 478
const GAP := 8

var game
var grid := GridContainer.new()
var scroll := ScrollContainer.new()
var groups: Array[Dictionary] = []
var rows: Array[Dictionary] = []
var selection := Vector2i.ZERO
var title: Label
var level: Label
var description: Label
var requirements: Label
var points: Label
var wash: Button
var hero: Token

class Token extends Control:
	var slot := 0
	var rank := 0
	var limit := 0
	var ink := Color.WHITE
	var locked := false
	var exclusive := false
	var ready_to_learn := false
	var chosen := false
	var compact := false

	func _init():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw():
		var center := Vector2(size.x*.5,26) if compact else Vector2(41,size.y*.5)
		var extent := 47.0 if compact else minf(size.y - 4, 62)
		var disk := Rect2(center-Vector2.ONE*extent*.5,Vector2.ONE*extent)
		var span := extent*.78
		var region := Rect2(4+64*(slot%8),4+64*floori(slot/8.0),56,56)
		draw_texture_rect_region(ICONS,Rect2(center-Vector2.ONE*span*.5,Vector2.ONE*span),region,Art.DIM if locked else Color.WHITE)
		if limit == 0: return
		var mark := disk.position + disk.size * .79
		if exclusive:
			draw_circle(mark,9,Art.SHEET)
			for sign_x in [-1,1]:
				var axis := Vector2(sign_x*4,4)
				draw_line(mark-axis,mark+axis,Color("#f2947e"),2.3,true)
		elif locked:
			draw_texture_rect(Chrome.texture("lock"),Rect2(mark-Vector2.ONE*10,Vector2.ONE*20),false)
		elif ready_to_learn:
			draw_circle(mark,7.5,Art.SHEET)
			draw_circle(mark,4.5,Art.JADE,true,-1,true)
		if chosen:
			draw_rect(Rect2(Vector2.ONE*3,size-Vector2.ONE*6),Color(ink,.85),false,2.0,true)
		var x := size.x*.5 if compact else 41.0
		for i in limit:
			var pip := Vector2(x + (i-(limit-1)*.5)*12, size.y-9)
			draw_circle(pip,3.4,ink if i<rank else Color("#67685e"),true,-1,true)

func setup(owner_game, overlay: Control):
	game = owner_game
	size = overlay.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var heading := Art.label(self,tr("虫体天赋"),Rect2(55,31,480,63),42)
	UI.Motion.tag(heading,0,Vector2(0,7),.23)
	points = Art.label(self,"",Rect2(533,39,476,50),23,Art.GOLD)
	points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var back := tr("返回矿区") if game.talent_return_page.is_empty() else tr("返回")
	Art.button(overlay,back+"  K / Esc",Rect2(1106,39,278,51),game.toggle_talents,true)
	Art.rail(self,Rect2(56,100,1328,10),Art.GOLD,true)
	scroll.name = "TalentBranches"
	scroll.position = Vector2(56,121)
	scroll.size = Vector2(1328,485)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",12)
	scroll.add_child(grid)
	var sheet := Art.surface(self,Rect2(56,619,1328,233))
	hero = Token.new()
	hero.size = Vector2(86,86)
	hero.position = Vector2(26,32)
	sheet.add_child(hero)
	title = Art.label(sheet,"",Rect2(123,20,313,76),26,Art.GOLD,true)
	level = Art.label(sheet,"",Rect2(125,98,309,34),19,Art.DIM)
	requirements = Art.label(sheet,"",Rect2(31,136,406,78),18,Art.JADE,true)
	description = Art.label(sheet,"",Rect2(467,24,538,180),21,Art.Guide.PAPER,true)
	description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Art.rail(sheet,Rect2(468,207,535,9))
	wash = Art.button(overlay,tr("洗点 · 15 铜"),Rect2(1085,724,267,47),game.wash_mine_talents,false,20)
	wash.name = "WashTalents"
	var camp := Art.label(sheet,tr("洗点仅在井口营地开放。"),Rect2(1020,154,285,54),16,Art.DIM,true)
	camp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for branch in TalentData.BRANCHES.size(): _add_branch(branch,overlay)
	get_window().size_changed.connect(_layout)
	_layout()
	refresh()
	rows[0].inspect.grab_focus()

func _add_branch(branch: int,overlay: Control):
	var data: Dictionary = TalentData.BRANCHES[branch]
	var panel := Art.surface(grid,Rect2(0,0,320,BRANCH_HEIGHT))
	var banner := Art.label(panel,tr(data.name),Rect2(20,11,280,40),20,data.color)
	var spent := Art.label(panel,"",Rect2(20,51,272,24),15,Art.DIM)
	spent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var tiers: Array[Label] = []
	for tier in 3:
		var text := "T1" if tier == 0 else tr("T%d · 同系投入 %d 点") % [tier+1,TalentData.REQUIRED[tier]]
		if tier == 2: text = tr("T3 · 同系投入 %d 点 · 二选一") % TalentData.REQUIRED[tier]
		tiers.append(Art.label(panel,text,Rect2(20,ROWS[tier]-25,277,23),15,Art.DIM))
	var tiles: Array[Dictionary] = []
	for index in data.nodes.size():
		var spec: Array = data.nodes[index]
		var inspect := Art.button(panel,"",Rect2(0,0,84,HEIGHT),_inspect.bind(branch,index),false,17)
		Art.style_button(inspect,false,true)
		inspect.name = "InspectTalent_"+spec[0]
		inspect.focus_entered.connect(_inspect.bind(branch,index))
		inspect.gui_input.connect(_navigate.bind(branch,index))
		inspect.accessibility_name = tr(spec[1])
		var token := Token.new()
		token.slot = SLOTS.find(spec[0])
		token.limit = spec[2]
		token.ink = data.color
		inspect.add_child(token)
		var nameplate := Art.label(inspect,tr(spec[1]),Rect2(5,48,80,46),16,Art.Guide.PAPER,true)
		var state := Art.label(inspect,"",Rect2(0,0,90,31),16,Art.DIM,true)
		var purchase := Art.button(overlay,"",Rect2(1085,653,267,56),game.learn_mine_talent.bind(branch,index),true)
		purchase.name = "Talent_"+spec[0]
		var tile := {"inspect":inspect,"nameplate":nameplate,"token":token,"label":state,"button":purchase,"branch":branch,"index":index}
		tiles.append(tile)
		rows.append(tile)
	groups.append({"panel":panel,"banner":banner,"spent":spent,"tiers":tiers,"tiles":tiles})

func _layout():
	if not is_inside_tree(): return
	var room := Vector2(get_window().size)
	var scale_factor := minf(room.x / size.x,room.y / size.y)
	var columns := 4 if scale_factor >= .79 else (2 if scale_factor >= .71 else 1)
	# Two lines of the translated name must fit below the icon.
	if columns == 4:
		for tile in rows:
			var label: Label = tile.nameplate
			var font := label.get_theme_font("font")
			var bounds := font.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_CENTER,88,16)
			if bounds.y > 45 or bounds.x > 89:
				columns = 2
				break
	grid.columns = columns
	var compact := columns == 4
	var width := floorf((scroll.size.x - (0 if compact else 22) - (columns-1)*12)/columns)
	for group in groups:
		group.panel.custom_minimum_size = Vector2(width,BRANCH_HEIGHT)
		group.banner.size.x = width-40
		group.spent.size.x = width-43
		for tier: Label in group.tiers: tier.size.x = width-36
		for tile: Dictionary in group.tiles:
			var index: int = tile.index
			var tier := TalentData.tier(index)
			var count := 2 if tier == 2 else 3
			var column := index-tier*3
			var extent := floorf((width-26-2*GAP)/3)
			var left := (width-count*extent-(count-1)*GAP)*.5
			tile.inspect.position = Vector2(left+column*(extent+GAP),ROWS[tier])
			tile.inspect.custom_minimum_size = Vector2(extent,HEIGHT)
			tile.inspect.size = tile.inspect.custom_minimum_size
			tile.token.size = tile.inspect.size
			tile.token.compact = compact
			tile.token.queue_redraw()
			var nameplate: Label = tile.nameplate
			nameplate.position = Vector2(3,49) if compact else Vector2(79,11)
			nameplate.size = Vector2(extent-6,46) if compact else Vector2(extent-88,47)
			nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if compact else HORIZONTAL_ALIGNMENT_LEFT
			nameplate.add_theme_font_size_override("font_size",16 if compact else 18)
			tile.label.visible = not compact
			tile.label.position = Vector2(79,59)
			tile.label.size = Vector2(extent-87,42)
	scroll.ensure_control_visible.call_deferred(rows[selection.x*8+selection.y].inspect)

func _navigate(event: InputEvent, branch: int, index: int):
	if not event is InputEventKey or not event.pressed: return
	var next := index
	var target := branch
	match event.keycode:
		KEY_PAGEUP: target -= grid.columns
		KEY_PAGEDOWN: target += grid.columns
		KEY_HOME: target = 0
		KEY_END: target = groups.size()-1
		KEY_LEFT: next -= 1
		KEY_RIGHT: next += 1
		KEY_UP: next -= 3
		KEY_DOWN: next = mini(7,index+3) if index<6 else 8
		_: return
	if next < 0 or next > 7: return
	rows[clampi(target,0,groups.size()-1)*8+next].inspect.grab_focus()
	get_viewport().set_input_as_handled()

func _inspect(branch: int,index: int):
	if selection == Vector2i(branch,index): return
	selection = Vector2i(branch,index)
	refresh()

func _status(talents: TalentData, branch: int, index: int) -> String:
	var spec: Array = TalentData.BRANCHES[branch].nodes[index]
	var tier := TalentData.tier(index)
	if talents.rank(spec[0]) >= spec[2]: return tr("已满级")
	if tier == 2 and talents.rank(TalentData.BRANCHES[branch].nodes[13 - index][0]) > 0: return tr("互斥")
	if talents.invested(branch) < TalentData.REQUIRED[tier]: return tr("需投入 %d 点") % TalentData.REQUIRED[tier]
	if talents.points < TalentData.COSTS[tier]: return tr("点数不足")
	return tr("可学习")

func refresh(branch := -1, index := -1):
	if branch >= 0 and index >= 0: selection = Vector2i(branch, index)
	var r = game.p1
	var talents: TalentData = r.talents
	points.text = tr("Lv.%d   ·   可用天赋点 %d") % [r.level, talents.points]
	for branch_index in groups.size():
		var group := groups[branch_index]
		var branch_data: Dictionary = TalentData.BRANCHES[branch_index]
		var spent := talents.invested(branch_index)
		group.spent.text = tr("已投入 %d 点") % spent
		for depth in 3:
			group.tiers[depth].add_theme_color_override("font_color",branch_data.color if spent >= TalentData.REQUIRED[depth] else Art.DIM)
		for tile: Dictionary in group.tiles:
			var spec: Array = branch_data.nodes[tile.index]
			var rank := talents.rank(spec[0])
			var tier := TalentData.tier(tile.index)
			var eligible := talents.eligible(branch_index, tile.index)
			var state := _status(talents, branch_index, tile.index)
			var chosen := selection == Vector2i(branch_index, tile.index)
			tile.label.text = "%d/%d  ·  %s" % [rank, spec[2], state]
			var token: Token = tile.token
			token.chosen = chosen
			token.exclusive = tier == 2 and talents.rank(branch_data.nodes[13-tile.index][0]) > 0
			token.locked = spent < TalentData.REQUIRED[tier] or token.exclusive
			token.rank = rank
			token.ready_to_learn = eligible
			token.queue_redraw()
			tile.inspect.tooltip_text = tr(spec[1]) + "   " + tile.label.text + "\n" + tr(spec[3])
			tile.nameplate.add_theme_color_override("font_color",Art.DIM if token.locked else Art.Guide.PAPER)
			var normal: StyleBoxFlat = tile.inspect.get_theme_stylebox("normal")
			normal.bg_color = Art.Guide.INK if token.locked else Art.INSET
			normal.border_color = branch_data.color if chosen else Art.EDGE
			tile.button.disabled = not eligible
			tile.button.visible = chosen
			if not chosen: continue
			hero.slot = token.slot
			hero.locked = token.locked
			hero.queue_redraw()
			title.text = tr(spec[1])
			title.add_theme_color_override("font_color", branch_data.color)
			description.text = tr(spec[3])
			level.text = tr("T%d · 阶级 %d/%d") % [tier + 1, rank, spec[2]]
			requirements.text = tr("本系已投入 %d 点 · 学习消耗 %d 点") % [spent, TalentData.COSTS[tier]]
			if tier == 2:
				var other: String = tr(branch_data.nodes[13 - tile.index][1])
				requirements.text += "\n" + tr("与「%s」互斥") % other
			tile.button.text = tr("学习 · %d 点") % TalentData.COSTS[tier] if eligible else state
	wash.disabled = talents.ranks.is_empty() or not r.at_camp() or r.available_bank() < 15
