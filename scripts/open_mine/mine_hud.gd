extends Control

const Guide = preload("res://scripts/field_guide.gd")
const UI = preload("res://scripts/game_ui.gd")
const Battle = preload("res://scripts/battle_hud.gd")
const Chart = preload("res://scripts/open_mine/mine_chart.gd")
const Chrome := preload("res://scripts/open_mine/mine_field_chrome.gd")
const Assembly = preload("res://scripts/open_mine/mine_assembly.gd")
const SaveMenu = preload("res://scripts/rogue/rogue_save_menu.gd")
const Mine = preload("res://scripts/open_mine/mine_run.gd")
const Land = preload("res://scripts/open_mine/mine_terrain.gd")
const ExcavationLock = Mine.CompactLand.ExcavationLock
const GEAR = preload("res://scripts/rogue/rogue_gear_art.gd")
const PopupArt := preload("res://scripts/open_mine/mine_popup_art.gd")
const TalentPanel := preload("res://scripts/open_mine/mine_talent_panel.gd")
const MoltPanel := preload("res://scripts/open_mine/mine_molt_panel.gd")
const CodexPanel := preload("res://scripts/open_mine/mine_codex_panel.gd")
const DESIGN := Vector2(1440, 900)
const LEAD_WIDTH := 416.0
const LEAD_LINE_HEIGHT := 26.0
const BODY_PITCH := 49.0
const BODY_START := 112.0
const RANK_INK := [Color("#9aa9a5"), Color("#85ceb5"), Color("#b9acd8"), Color("#e9bd79"), Color("#ed9677")]

const MATERIALS := {"acid":"酸囊", "crystal":"晶心", "venom_gland":"毒晶", "iron_marrow":"熔铁",
	"overclock_core":"超频核心", "blast_core":"爆破芯"}

var game
var stage := Control.new()
var field := Control.new()
var page_ground := ColorRect.new()
var overlay: Control
var reset_notice: Label
var assembly: Assembly
var health: Battle.Meter
var district_name: Label
var lead_stack := VBoxContainer.new()
var lead_cards: Array[Dictionary] = []
var crystal_heart: Label
var body_strip: Panel
var body_slots: Array[Dictionary] = []
var body_caption: Label
var mounts_until := -INF
var context_card: Panel
var context: Label
var context_detail: Label
var keycap: Control
var key_name: Label
var message: Label
var receipt_card: Panel
var receipt_icon := TextureRect.new()
var receipt_source: Label
var receipt_reward: Label
var minimap: Chart
var map_key: Label
var mine_wallet: Label
var boss_meter: Battle.Meter
var boss_name: Label
var boss_status: Label
var boss_frame: Panel
var boss_identity := -1
var stamina: Panel
var xp_meter: Panel
var shortcuts: Array[Control] = []
var combat_hints: Label
var jaw_track: JawTrack
var stamina_reading: Label
var xp_fill: ColorRect
var xp_reading: Label
var level_badge: Label
var talent_points: Label
var boss_emblem: TextureRect
var material_rows: Array[Dictionary] = []
var wallet_cells: Array[Dictionary] = []
var wallet_materials: Label
var copper_gain: Label
var wallet_run := 0
var health_run := 0
var body_links: LinkTracks
var scan_visible := false
var handoff_card: Panel
var handoff_status: Label
var handoff_title: Label
var handoff_detail: Label
var handoff_accent: ColorRect
var handoff_life: ColorRect
var task_timer: Panel
var task_timer_text: Label
var talent_panel: TalentPanel
var talent_buttons: Array[Dictionary] = []
var atmosphere_button: Button
var camera_button: Button
var atmosphere_status: Label

class Keycap extends Control:
	func _draw():
		Guide.Print.keycap(self,Rect2(Vector2.ZERO,size))

class JawTrack extends Control:
	var fill := 1.0
	var surge := 1.0

	func _draw():
		var frame := Rect2(Vector2.ZERO,size)
		draw_rect(frame, Guide.FAINT)
		var track := frame.grow(-2)
		draw_rect(track, Guide.INK)
		var filled := Rect2(track.position, Vector2(track.size.x * fill, track.size.y))
		if filled.has_area():
			var tint := Color("#a95548").lerp(Color("#bd8a48"), smoothstep(.16, .38, fill))
			tint = tint.lerp(Color("#397e6e"), smoothstep(.38, .66, fill))
			draw_rect(filled, tint)
			if surge < 1.0:
				var band := Rect2(track.position.x + track.size.x * surge - 17.0, 0, 34, size.y).intersection(filled)
				if band.has_area(): draw_rect(band, Color("#9dffde", .62 * (1.0 - surge)))
		for ratio in [.20, .50]:
			var x: float = track.position.x + track.size.x * ratio
			draw_line(Vector2(x,track.end.y-4),Vector2(x,track.end.y),Color(Guide.PAPER,.6),1.0)

class LinkTracks extends Control:
	var pairs := PackedVector2Array()

	func _draw():
		for pair in pairs:
			var left := Vector2(BODY_START + 20.0 + minf(pair.x, pair.y) * BODY_PITCH, 44)
			var right := Vector2(BODY_START + 20.0 + maxf(pair.x, pair.y) * BODY_PITCH, 44)
			var drop := Vector2(0, 6 if absf(pair.x - pair.y) == 1.0 else 11)
			var bridge := PackedVector2Array([left, left + drop, right + drop, right])
			draw_polyline(bridge, Color("#091612"), 4.0, true)
			draw_polyline(bridge, Color("#89dec7"), 1.8, true)
			for joint in [left, right]: draw_circle(joint, 2.4, Color("#c6f5d6"))
			var middle := (left + right) * .5 + drop
			draw_texture_rect(Chrome.texture("resonance"), Rect2(middle - Vector2(7,7), Vector2(14,14)), false)

func setup(owner_game):
	game = owner_game
	UI.protect(self)
	theme = UI.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page_ground.color = Guide.INK
	page_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(page_ground)
	page_ground.hide()
	add_child(stage)
	stage.size = DESIGN
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(field)
	field.size = DESIGN
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_fit)
	_fit()

	health = Battle.Meter.new("armor",Battle.LIFE_FILL,Vector2(257,34),true)
	health.name = "HeadHealth"
	health.position = Vector2(24,22)
	health.tooltip_text = tr("头部耐久")
	field.add_child(health)
	lead_stack.position = Vector2(24, 72)
	if game.run.exploration != null:
		mine_wallet = _text(field,"",Rect2(24,62,460,31),18)
		mine_wallet.name = "MineWallet"
		_field_outline(mine_wallet)
		lead_stack.position.y = 100
	if game.run.chapter != null:
		boss_name = _text(field,"",Rect2(458,16,521,34),22)
		boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_field_outline(boss_name)
		boss_meter = Battle.Meter.new("armor",Color("#c87468"),Vector2(455,29),true)
		boss_meter.position = Vector2(491,53)
		boss_meter.name = "MineBossHealth"
		field.add_child(boss_meter)
	lead_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lead_stack.add_theme_constant_override("separation", 6)
	field.add_child(lead_stack)
	_add_lead_card()
	crystal_heart = _text(lead_cards[0].panel,"♥",Rect2(370,5,28,28),20,Guide.ACCENT)
	crystal_heart.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crystal_heart.pivot_offset = crystal_heart.size * 0.5
	crystal_heart.hide()
	district_name = _text(field,"",Rect2(1080,11,333,31),19)
	district_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_field_outline(district_name)
	minimap = Chart.new()
	minimap.position = Vector2(1242,43)
	minimap.size = Vector2(174,174)
	field.add_child(minimap)
	minimap.setup(game,false)
	map_key = _text(field,"",Rect2(1000,218,413,30),16)
	map_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_field_outline(map_key)

	var p1_mode: bool = game.p1 != null
	body_strip = _panel(field,Rect2(24,744 if p1_mode else 755,370 if p1_mode else 352,64 if p1_mode else 52))
	body_caption = _text(body_strip,"",Rect2(10,7,98 if p1_mode else 87,46 if p1_mode else 38),14,Guide.MUTED,p1_mode)
	for i in 5:
		var slot := Control.new()
		slot.position = Vector2((BODY_START if p1_mode else 97.0) + i*BODY_PITCH,5)
		slot.size = Vector2(44,41)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body_strip.add_child(slot)
		var badge: Panel
		if p1_mode: badge = _panel(slot,Rect2(0,0,40,38))
		var picture := TextureRect.new()
		if p1_mode: picture.position = Vector2(2,2)
		picture.size = Vector2(32,30)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(picture)
		var rank := _text(slot,"",Rect2(20,1,24,25),14)
		rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_field_outline(rank)
		_bar(slot,Rect2(1,34,33,3),Guide.FAINT)
		var role := Chrome.badge(slot, "vanguard", Rect2(-3,17,17,17)) if p1_mode else null
		body_slots.append({"node":slot,"picture":picture,"bar":_bar(slot,Rect2(1,34,33,3),Guide.PAPER),
			"rank":rank,"id":"","badge":badge,"role":role})
	if p1_mode:
		body_links = LinkTracks.new()
		body_links.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body_strip.add_child(body_links)
	var armory := Guide.button(field,tr("装备") if p1_mode else tr("装备") + "   E",Rect2(24 if p1_mode else 20,823 if p1_mode else 822,146 if p1_mode else 226,46 if p1_mode else 52),
		game.show_build,true,18 if p1_mode else 22)
	armory.name = "OpenEquipment"
	var pause_rect := Rect2(296,823,115,46) if p1_mode else Rect2(258,826,147,44)
	var pause_button := Guide.button(field,tr("暂停") if p1_mode else tr("暂停") + "   Esc",pause_rect,game.show_page.bind("pause"),false,17 if p1_mode else 18)
	for button in [armory, pause_button]:
		button.focus_mode = Control.FOCUS_NONE
		button.button_down.connect(func(): game.wait_for_release = true)
	if p1_mode:
		_setup_p1_field()
		_shortcut_key(armory,"E")
		_shortcut_key(pause_button,"Esc")
	if game.run.combat_overhaul: _setup_combat_keys()

	receipt_card = _panel(field,Rect2(958,332 if p1_mode else 265,458,100),"notice")
	receipt_icon.position = Vector2(45,26)
	receipt_icon.size = Vector2(48,48)
	receipt_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	receipt_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	receipt_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	receipt_card.add_child(receipt_icon)
	receipt_source = _text(receipt_card,"",Rect2(106,12,310,23),15,Guide.INK)
	receipt_reward = _text(receipt_card,"",Rect2(106,34,307,54),18,Guide.INK,true)
	context_card = _panel(field,Rect2(414,799,612,76),"rail")
	keycap = Keycap.new()
	keycap.position = Vector2(53,22)
	keycap.size = Vector2(37,30)
	keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	context_card.add_child(keycap)
	key_name = _text(keycap,"",Rect2(0,0,37,30),19,Guide.INK)
	key_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	context = _text(context_card,"",Rect2(105,11,450,28),20)
	context_detail = _text(context_card,"",Rect2(105,39,450,26),16,Guide.MUTED)
	message = _text(field,"",Rect2(432,738,576,48) if p1_mode else Rect2(331,742,778,37),17 if p1_mode else 19,Guide.PAPER,p1_mode)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field_outline(message)
	_setup_task_feedback()
	refresh()

func _setup_p1_field():
	health.show_trailing = true
	health.danger_threshold = .30
	health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	district_name.add_theme_font_size_override("font_size", 17)
	map_key.add_theme_font_size_override("font_size", 14)
	_setup_wallet()
	if boss_meter != null: _setup_boss_field()
	lead_stack.position.y = 125.0
	stamina = _panel(field,Rect2(62,57,219,26))
	stamina.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	stamina.name = "JawStamina"
	jaw_track = JawTrack.new()
	jaw_track.size = stamina.size
	jaw_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamina.add_child(jaw_track)
	stamina_reading = _text(stamina,"",Rect2(Vector2.ZERO,stamina.size),16)
	stamina_reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field_outline(stamina_reading)
	xp_meter = _panel(field,Rect2(24,89,257,28))
	xp_meter.name = "TalentExperience"
	level_badge = _text(xp_meter,"",Rect2(5,0,54,24),14)
	level_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar(xp_meter,Rect2(68,22,104,3),Color("#68533c"))
	xp_fill = _bar(xp_meter,Rect2(68,22,104,3),Color("#e2b678"))
	xp_reading = _text(xp_meter,"",Rect2(67,1,107,21),14)
	xp_reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	talent_points = _text(xp_meter,"",Rect2(179,0,76,25),14,Color("#f2cb87"))
	talent_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var talent_button := Guide.button(field,tr("天赋"),Rect2(177,823,113,46),game.toggle_talents,false,17)
	talent_button.name = "OpenTalents"
	talent_button.focus_mode = Control.FOCUS_NONE
	talent_button.button_down.connect(func(): game.wait_for_release = true)
	_shortcut_key(talent_button,"K")

func _shortcut_key(button: Button, shortcut: String):
	button.text += " " + shortcut
	shortcuts.append(button)

func _add_keycap(parent: Control, area: Rect2, nameplate: String, font_size: int):
	var cap := Keycap.new()
	cap.position = area.position
	cap.size = area.size
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cap)
	var label := _text(cap,nameplate,Rect2(Vector2.ZERO,area.size - Vector2(0, 3)),font_size,Guide.INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _setup_combat_keys():
	combat_hints = _text(field, tr("右键 / Shift · 集火　空格 · 冲刺"), Rect2(1049,823,367,46), 15)
	combat_hints.name = "CombatControls"
	combat_hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_field_outline(combat_hints)
	combat_hints.tooltip_text = tr("极限闪避成功会回颚能，并缩短攻击冷却。")
	combat_hints.mouse_filter = Control.MOUSE_FILTER_PASS

func _setup_wallet():
	mine_wallet.position = Vector2(1144,249)
	mine_wallet.size = Vector2(272,35)
	mine_wallet.clip_text = true
	mine_wallet.self_modulate.a = 0.0
	copper_gain = _text(field,"",Rect2(1058,249,80,35),18,Color("#ffd794"))
	copper_gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_field_outline(copper_gain)
	for i in 2:
		var plate := _panel(mine_wallet, Rect2(i*138,0,134,35))
		Chrome.badge(plate, "copper" if i == 0 else "vault", Rect2(7,6,23,23))
		_text(plate,tr("随身" if i == 0 else "安全库"),Rect2(32,0,49,35),13,Guide.PAPER)
		var balance := _text(plate,"",Rect2(80,0,46,35),18,Color("#f2d4a0"))
		balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		balance.pivot_offset = Vector2(balance.size.x, balance.size.y * .5)
		wallet_cells.append({"balance":balance,"value":-1,"tween":null})
	wallet_materials = _text(field,"",Rect2(1144,288,272,28),13)
	wallet_materials.self_modulate.a = 0.0
	for id: String in MATERIALS:
		var plate := _panel(wallet_materials, Rect2(0,0,132,29))
		Chrome.badge(plate, id, Rect2(7,5,19,19))
		var value := _text(plate, "", Rect2(30,0,96,29), 14)
		material_rows.append({"panel":plate, "label":value, "id":id})

func _setup_boss_field():
	boss_frame = _panel(field,Rect2(474,14,491,96))
	field.move_child(boss_frame, 0)
	boss_meter.position = Vector2(492,46)
	boss_meter.show_trailing = true
	boss_meter.danger_low = false
	boss_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_meter.phase_ticks = PackedFloat32Array([1.0/3.0, 2.0/3.0])
	boss_name.position = Vector2(503, 15)
	boss_name.size = Vector2(434, 33)
	boss_name.add_theme_font_size_override("font_size",19)
	boss_status = _text(field,"",Rect2(550,80,340,24),15,Color("#f2c487"))
	boss_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_emblem = Chrome.badge(boss_frame, "vanguard", Rect2(15,9,24,24))

func _setup_task_feedback():
	var instrumented: bool = game.p1 != null
	handoff_card = _panel(field,Rect2(450,153 if instrumented else 99,540,100))
	handoff_card.name = "ObjectiveHandoff"
	handoff_accent = _bar(handoff_card,Rect2(0,0,5,100),Guide.PAPER)
	handoff_status = _text(handoff_card,"",Rect2(20,7,497,21),16)
	handoff_status.name = "TaskFeedbackStatus"
	handoff_title = _text(handoff_card,"",Rect2(20,28,501,31),23,Guide.PAPER,instrumented)
	handoff_title.name = "TaskFeedbackTitle"
	handoff_detail = _text(handoff_card,"",Rect2(20,60,501,34),15,Guide.PAPER,true)
	handoff_detail.name = "TaskFeedbackReward"
	handoff_life = _bar(handoff_card,Rect2(5,97,535,3),Guide.PAPER)
	if instrumented:
		handoff_title.resized.connect(_fit_handoff)
		handoff_detail.resized.connect(_fit_handoff)
		_fit_handoff()
	task_timer = _panel(field,Rect2(535,113 if game.p1 != null else 99,370,29 if game.p1 != null else 34))
	task_timer.name = "ObjectiveTimer"
	task_timer_text = _text(task_timer,"",Rect2(5,1,360,task_timer.size.y-2),17,Color("#f0bb8a"))
	task_timer_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _fit_handoff():
	handoff_detail.position.y = handoff_title.get_rect().end.y + 2.0
	handoff_card.size.y = handoff_detail.get_rect().end.y + 9.0
	handoff_accent.size.y = handoff_card.size.y
	handoff_life.position.y = handoff_card.size.y - handoff_life.size.y

func _process(_dt: float):
	if not is_instance_valid(handoff_card) or not field.visible: return
	_refresh_task_feedback()
	if jaw_track == null: return
	var r: Mine = game.run
	var pulse: bool = minimap.sonar_wave_active()
	if pulse or scan_visible: minimap.queue_redraw()
	scan_visible = pulse
	var dash_feedback: float = clampf((r.elapsed - r.combat_actions.counter_at) / .28, 0.0, 1.0) if r.combat_actions != null else 1.0
	if jaw_track.surge != dash_feedback:
		jaw_track.surge = dash_feedback
		jaw_track.queue_redraw()

func sonar_obstacles() -> Array[Rect2]:
	var blocks: Array[Rect2] = []
	if not field.is_visible_in_tree(): return blocks
	var candidates: Array = [mine_wallet, wallet_materials, boss_frame, handoff_card,
		task_timer, receipt_card, context_card, body_strip, combat_hints]
	if game.p1 != null:
		candidates.append_array([health, stamina, xp_meter, minimap, map_key, district_name, copper_gain])
	candidates.append_array(shortcuts)
	for row in lead_cards: candidates.append(row.panel)
	if not message.text.is_empty(): candidates.append(message)
	var viewport := get_viewport_rect()
	for control: Control in candidates:
		if not is_instance_valid(control) or not control.is_visible_in_tree(): continue
		var box := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
		box = box.grow(4.0).intersection(viewport)
		if box.has_area(): blocks.append(box)
	return blocks

func _fit():
	var factor := minf(size.x/DESIGN.x,size.y/DESIGN.y)
	stage.scale = Vector2.ONE * factor
	stage.position = (size-DESIGN*factor)*0.5

func _add_lead_card():
	var panel := _panel(lead_stack, Rect2(0, 0, LEAD_WIDTH, 73))
	var inset := 26 if game.p1 != null else 16
	Guide.rule(panel, Rect2(inset - 12, 11, 3, 19) if game.p1 != null else Rect2(0,7,3,26), Guide.ACCENT)
	var title := _text(panel, "", Rect2(inset, 6, 366 - inset, 29), 19)
	var detail := _text(panel, "", Rect2(inset, 38, 402 - inset, LEAD_LINE_HEIGHT), 16, Guide.PAPER, true)
	panel.custom_minimum_size = Vector2(LEAD_WIDTH, detail.get_rect().end.y + 9)
	detail.resized.connect(func(): panel.custom_minimum_size.y = detail.get_rect().end.y + 9)
	lead_cards.append({"panel":panel, "title":title, "detail":detail})

func _panel(parent: Control, rect: Rect2, print_key := "") -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skin: StyleBox = UI.flat_style(Color(Guide.INK,.95),Guide.FAINT,0) if print_key.is_empty() else Guide.Print.skin(print_key)
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	return panel

func _bar(parent: Control, rect: Rect2, ink: Color) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = ink
	bar.position = rect.position
	bar.size = rect.size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bar)
	return bar

func _text(parent: Control, value: String, rect: Rect2, px: int, ink := Guide.PAPER, wrap := false) -> Label:
	var label := Guide.label(parent,value,rect,px,ink)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		label.clip_text = false
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _field_outline(label: Label):
	label.add_theme_constant_override("outline_size",4)
	label.add_theme_color_override("font_outline_color",Guide.INK)

func refresh():
	if game == null or minimap == null: return
	var r: Mine = game.run
	district_name.text = tr(r.mine_title())
	health.reading(r.hp,r.max_hp,"%d / %d" % [ceili(r.hp),int(r.max_hp)])
	if health.show_trailing and health_run != r.get_instance_id():
		health_run = r.get_instance_id()
		boss_identity = -1
		health.reset_trail()
	if boss_meter != null: _refresh_boss(r)
	_refresh_body(r)
	_refresh_leads(r)
	_refresh_context(r)
	var gained := r.receipt_text()
	receipt_card.visible = not gained.is_empty()
	if receipt_card.visible:
		receipt_icon.texture = GEAR.texture(game.db,r.receipt.organ)
		receipt_source.text = tr(r.receipt.source)
		receipt_reward.text = gained
	message.text = r.announcement if r.announcement_left > 0 else ""
	if r.exploration != null:
		var wait := maxf(0.0, r.exploration.sonar_ready - r.elapsed)
		var sonar := tr("R 声呐就绪") if wait == 0.0 else tr("R 声呐 %.1f 秒") % wait
		map_key.text = sonar + "     Tab  " + tr("矿图")
		mine_wallet.text = tr("随身铜矿 %d    安全库 %d") % [r.exploration.carried, r.currency]
		if game.p1 != null:
			copper_gain.visible = r.exploration.carried > 0 and r.elapsed - game.p1.copper_pickup_at < game.p1.COPPER_PICKUP_TIME
			if copper_gain.visible:
				copper_gain.text = "+%d" % game.p1.copper_pickup_amount
				mine_wallet.text = tr("随身铜矿 %d (+%d)    安全库 %d") % [r.exploration.carried, game.p1.copper_pickup_amount, r.currency]
			map_key.text = sonar + "  ·  Tab " + tr("矿图")
			_refresh_wallet(r)
	else:
		map_key.text = "G  %s     Tab  %s" % [tr("委托簿"),tr("矿图")]
		if r.has_crystal_to_find():
			map_key.text = "R  %s     %s" % [tr("晶心探测"), map_key.text]
	if game.p1 != null: _refresh_p1_field()
	_refresh_task_feedback()
	minimap.queue_redraw()

func _refresh_p1_field():
	var r = game.p1
	var ratio: float = r.stamina_ratio()
	if jaw_track.fill != ratio:
		jaw_track.fill = ratio
		jaw_track.queue_redraw()
	var stamina_text := tr("颚能 %d / %d · 恢复中") if r.drill_exhausted else tr("颚能 %d / %d")
	stamina_reading.text = stamina_text % [ceili(r.stamina), int(r.max_stamina())]
	xp_fill.size.x = 104.0 * clampf(r.xp / r.next_xp, 0.0, 1.0)
	xp_reading.text = "XP %d/%d" % [r.xp, r.next_xp]
	level_badge.text = "Lv.%d" % r.level
	talent_points.visible = r.talents.points > 0
	talent_points.text = tr("K · %d 点") % r.talents.points

func _refresh_boss(r: Mine):
	var actor: Dictionary = r.boss
	var shown: bool = actor.get("mine_boss",false) and actor.hp > 0.0 and r.pos.distance_squared_to(actor.pos) < 780.0 ** 2
	boss_meter.visible = shown
	boss_name.visible = shown
	if boss_frame != null:
		boss_frame.visible = shown
		boss_status.hide()
	if not shown:
		boss_identity = -1
		return
	var title: String = actor.get("title", Mine.Chapter.Encounters.TITLES[clampi(r.district,0,1)])
	boss_name.text = tr("%s · 第 %d 阶段") % [tr(title), actor.phase]
	var vulnerable: bool = actor.get("mine_vulnerable",0.0) > 0.0 or actor.get("mine_rock_left",0.0) > 0.0
	boss_meter.reading(actor.hp,actor.max_hp,"%d / %d" % [ceili(actor.hp),int(actor.max_hp)])
	if boss_frame == null:
		if actor.get("mine_vulnerable",0.0) > 0.0: boss_name.text += "  ·  " + tr("破绽")
		return
	if boss_identity != actor.uid:
		boss_identity = actor.uid
		boss_meter.reset_trail()
	var status := tr("破绽") if vulnerable else ""
	if status.is_empty() and actor.get("guarded_eggs",0) > 0: status = tr("护卵中")
	if status.is_empty() and actor.get("ward",0.0) > 0.0: status = tr("护盾中")
	boss_status.text = status
	boss_status.visible = not status.is_empty()
	boss_emblem.visible = boss_status.visible
	if boss_emblem.visible:
		var emblem := "breach" if vulnerable else ("lock" if actor.get("guarded_eggs",0) > 0 else "vanguard")
		boss_emblem.texture = Chrome.texture(emblem)
		boss_status.add_theme_color_override("font_color", Color("#ffba86") if vulnerable else Color("#a5dfde"))
	var rim := Color("#e6b66e") if vulnerable else Color("#95816d")
	if boss_meter.track_rim != rim:
		boss_meter.track_rim = rim
		boss_meter.queue_redraw()

func _refresh_wallet(r: Mine):
	var balances := [r.exploration.carried, r.currency]
	var same_run := wallet_run == r.get_instance_id()
	wallet_run = r.get_instance_id()
	for i in wallet_cells.size():
		var cell := wallet_cells[i]
		var value: int = balances[i]
		if same_run and value == cell.value: continue
		var readout: Label = cell.balance
		if is_instance_valid(cell.tween): cell.tween.kill()
		readout.text = str(value)
		var font_size := 18
		while font_size > 11 and UI.font().get_string_size(readout.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 1.17 > readout.size.x:
			font_size -= 1
		readout.add_theme_font_size_override("font_size",font_size)
		readout.scale = Vector2.ONE
		if same_run and value > cell.value and field.visible:
			readout.scale = Vector2.ONE * 1.17
			cell.tween = UI.Motion.animation(readout)
			cell.tween.tween_property(readout,"scale",Vector2.ONE,.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		cell.value = value
	var labels := PackedStringArray()
	for id: String in MATERIALS:
		if r.bag.get(id,0) > 0: labels.append("%s %d" % [tr(MATERIALS[id]), r.bag[id]])
	var inventory := "  ·  ".join(labels)
	wallet_materials.visible = not labels.is_empty()
	if wallet_materials.text != inventory:
		wallet_materials.text = inventory
		_layout_materials(r)
	receipt_card.position.y = (wallet_materials.get_rect().end.y if wallet_materials.visible else mine_wallet.get_rect().end.y) + 6.0

func _layout_materials(r: Mine):
	var x := wallet_materials.size.x
	var y := 0.0
	var column := (wallet_materials.size.x - 4.0) * .5
	for row in material_rows:
		var amount: int = r.bag.get(row.id, 0)
		row.panel.visible = amount > 0
		if amount <= 0: continue
		var label: Label = row.label
		label.text = "%s %d" % [tr(MATERIALS[row.id]), amount]
		var font_size := 14
		var font := label.get_theme_font("font")
		var width := ceilf(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + 39.0
		while width > column and font_size > 12:
			font_size -= 1
			width = ceilf(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + 39.0
		label.add_theme_font_size_override("font_size", font_size)
		width = minf(width, wallet_materials.size.x)
		if x < width:
			x = wallet_materials.size.x
			y += 31.0
		row.panel.position = Vector2(x - width, y)
		row.panel.size.x = width
		label.size.x = width - 37.0
		x -= width + 4.0
	wallet_materials.size.y = y + 29.0

func _refresh_task_feedback():
	var r: Mine = game.run
	var notice := r.handoff
	var visible_notice := r.task_feedback_active()
	handoff_card.visible = visible_notice
	if visible_notice:
		var age: float = r.elapsed - notice.born
		var duration := r.task_feedback_duration()
		var followup: bool = notice.kind == "complete" and age >= Mine.TASK_NEXT_BEAT and not notice.next.is_empty()
		var status: String = tr("新目标") if followup else _task_status(notice.kind)
		var color := Color("#9ee8cf") if followup or notice.kind == "accepted" else Color("#f5cf8c")
		if notice.kind == "progress": color = Color("#c6ccb6")
		var handoff_y := 153.0 if game.p1 != null else 99.0
		var entrance := 7.0 if game.p1 != null else 15.0
		handoff_card.position.y = handoff_y - entrance * (1.0 - smoothstep(0.0,.23,age))
		handoff_card.modulate.a = lerpf(.52,1.0,smoothstep(0.0,.16,age)) * (1.0 - smoothstep(duration-.28,duration,age))
		handoff_accent.color = color
		handoff_life.color = Color(color,.66)
		handoff_life.size.x = 535.0 * clampf(1.0-age/duration,0.0,1.0)
		handoff_status.text = status
		handoff_status.add_theme_color_override("font_color",color)
		var title := tr(notice.next.title if followup else notice.get("title_key", notice.done))
		var detail := tr(notice.next.detail if followup else notice.get("detail_key", notice.reward))
		if handoff_title.text != title:
			handoff_title.text = title
			if game.p1 != null: handoff_title.size.y = 31.0
		if handoff_detail.text != detail:
			handoff_detail.text = detail
			if game.p1 != null: handoff_detail.size.y = 34.0
	var warning: String = game.p3.chapter.timed_warning() if game.p3 != null else ""
	if warning.is_empty() and r.chapter != null:
		var drill: Dictionary = r.chapter.encounters.drill
		if not drill.is_empty(): warning = tr("守卫钻机 · 剩余 %d 秒") % ceili(drill.left)
	task_timer.visible = not warning.is_empty()
	if game.p1 == null: task_timer.position.y = 207.0 if visible_notice else 99.0
	task_timer_text.text = tr(warning)

func _task_status(kind: String) -> String:
	match kind:
		"accepted": return tr("任务已接取")
		"complete": return tr("✓ 任务完成")
		_: return tr("任务进度")

func _refresh_body(r: Mine):
	var shown: Array[int] = []
	var count: int = r.body.segment_count()
	var p1_mode: bool = game.p1 != null
	if r.elapsed < mounts_until:
		var start := maxi(1, count - body_slots.size() + 1)
		for mount in range(start, count + 1):
			var index: int = r.body.part_at(mount)
			if index > 0: shown.append(index)
		body_caption.text = tr("身节") if start == 1 else "%d–%d" % [start,count]
	else:
		for index in range(1, r.body.parts.size()):
			var part: Dictionary = r.body.parts[index]
			if (r.elapsed < float(part.get("p1_hurt_at", -INF)) + 5.0 if game.p1 != null else part.hp <= part.max_hp * .35):
				shown.append(index)
				if shown.size() == body_slots.size(): break
		body_caption.text = tr("受损身节")
	if p1_mode:
		if shown.is_empty():
			for index: int in r.body.body_part_indices():
				shown.append(index)
				if shown.size() == body_slots.size(): break
			body_caption.text = tr("身节")
		var intact: int = r.body.parts.size() - 1
		var detached: bool = not r.body.detached_fragments.is_empty()
		body_caption.text = tr("身节 %d · 断节") % [intact] if detached else "%s\n%d" % [body_caption.text, intact]
		body_strip.visible = intact > 0 or detached
	else:
		body_strip.visible = not shown.is_empty()
	if not body_strip.visible: return
	body_strip.size.x = (119.0 if p1_mode else 104.0) + BODY_PITCH * shown.size()
	var live: Array = game.p1.live_parts() if p1_mode else []
	for i in body_slots.size():
		var slot: Dictionary = body_slots[i]
		slot.node.visible = i < shown.size()
		if not slot.node.visible: continue
		var part: Dictionary = r.body.parts[shown[i]]
		if slot.id != part.id:
			slot.picture.texture = GEAR.texture(game.db,part.id)
			slot.id = part.id
		slot.rank.text = str(part.fusion_level)
		var integrity := clampf(float(part.hp)/part.max_hp,0,1)
		slot.bar.size.x = 33 * integrity
		slot.bar.color = Guide.ACCENT if integrity <= 0.35 else Guide.PAPER
		if p1_mode:
			var border: Color = Color("#d97569") if integrity <= .35 else RANK_INK[clampi(int(part.fusion_level)-1,0,RANK_INK.size()-1)]
			var style: StyleBoxFlat = slot.badge.get_theme_stylebox("panel")
			var tint := Color(border,.72)
			if style.border_color != tint: style.border_color = tint
			var role: String = game.p1.role_for(part, live)
			slot.role.visible = not role.is_empty()
			if slot.role.visible: slot.role.texture = Chrome.texture(role)
	if p1_mode: _refresh_body_links(r, shown)

func _refresh_body_links(r: Mine, shown: Array[int]):
	var slots := {}
	for i in shown.size(): slots[r.body.parts[shown[i]].get("item_uid",-1)] = i
	var pairs := PackedVector2Array()
	for edge: Dictionary in game.p1.active_edges:
		var first: int = edge.item_uids[0]
		var second: int = edge.item_uids[1]
		if slots.has(first) and slots.has(second): pairs.append(Vector2(slots[first],slots[second]))
	if body_links.pairs != pairs:
		body_links.pairs = pairs
		body_links.queue_redraw()

func set_crystal_pulse(strength: float):
	crystal_heart.visible = strength >= 0.0
	if crystal_heart.visible:
		crystal_heart.scale = Vector2.ONE * (1.0 + 0.38 * strength)
		crystal_heart.self_modulate.a = 0.50 + 0.50 * strength

func _refresh_leads(r: Mine):
	if game.p1 != null:
		var entries := [_exploration_lead(r)]
		var near: Dictionary = game.p1.work.target if not game.p1.work.target.is_empty() else game.p1.work.candidate()
		if game.act1 != null:
			var side: Dictionary = game.p3.chapter.nearby_side() if game.p3 != null else game.act1.chapter.breakwall_hint()
			if not side.is_empty(): entries.append(side)
		elif near.get("job") == "drill":
			entries.append({"title":tr("附近支线 · 失落钻机"),"detail":tr("按住 F 启动，守住 20 秒。")})
		_show_leads(entries, r.crystal_heartbeat_interval() > 0.0)
		return
	if r.exploration != null:
		_show_leads([_exploration_lead(r)], r.crystal_heartbeat_interval() > 0.0)
		return
	var entries: Array[Dictionary] = []
	if not r.jobs.active.is_empty():
		entries.append({"title":tr(r.jobs.spec().title), "detail":r.jobs.stage_hint()})
	var detector_enabled := r.crystal_detector_enabled()
	var detector_has_card := false
	for spec: Dictionary in Mine.ORDERS[r.district]:
		if r.orders.get(spec.id) != "active": continue
		var held := mini(r.order_amount(spec), spec.count)
		var clue: String = spec.clue
		var pulse := false
		if held == spec.count:
			clue = "已记录取样，回补给点交付。" if spec.id == "acid" and r.bag.acid == 0 else "回补给点交付。"
		elif spec.id == "crystal":
			pulse = detector_enabled
			detector_has_card = pulse
			clue = "心跳越快，晶心越近。" if pulse else "按 R 开启晶心探测。"
		entries.append({"title":tr(spec.name), "detail":"%d / %d    %s" % [held, spec.count, tr(clue)], "pulse":pulse})
	if detector_enabled and not detector_has_card:
		entries.append({"title":tr("晶心探测"), "detail":tr("心跳越快，晶心越近。"), "pulse":true})
	if r.body.segment_count() == 0:
		var tip := "只剩头部时，可回补给点免费补一节棘针。"
		if not r.reserve.is_empty(): tip = "按 E 装上背包里的武器身节。"
		elif not r.body.detached_fragments.is_empty(): tip = "绕回断尾，接回幸存的身节。"
		entries.append({"title":tr("补充身节"), "detail":tr(tip)})
	if entries.is_empty():
		var next_lead := _route_lead(r)
		if not next_lead.is_empty(): entries.append(next_lead)
	_show_leads(entries, detector_enabled)

func _show_leads(entries: Array, detector_enabled: bool):
	lead_stack.visible = not entries.is_empty()
	for index in entries.size():
		if index == lead_cards.size(): _add_lead_card()
		var card := lead_cards[index]
		var entry: Dictionary = entries[index]
		card.panel.show()
		card.title.text = entry.title
		if game.p1 != null:
			card.title.add_theme_color_override("font_color",Color("#efc686") if index == 0 else Color("#89d4c1"))
		if card.detail.text != entry.detail:
			card.detail.text = entry.detail
			card.detail.size.y = LEAD_LINE_HEIGHT
		if entry.get("pulse", false) and crystal_heart.get_parent() != card.panel:
			crystal_heart.reparent(card.panel, false)
	for index in range(entries.size(), lead_cards.size()):
		lead_cards[index].panel.hide()
	if not detector_enabled: crystal_heart.hide()

func _exploration_lead(r: Mine) -> Dictionary:
	if r.chapter != null:
		var lead := r.chapter.lead()
		return {"title":tr(lead.title), "detail":tr(lead.detail)}
	var explore := r.exploration
	if not explore.claimed("molt_first"):
		return {"title":tr("初探信号"), "detail":tr("往东南铜脉走，按 R 探测墙后的遗蜕。")}
	if explore.deposited < 15:
		return {"title":tr("带回铜矿 · %d / 15") % explore.deposited, "detail":tr("靠近营地或已修复的矿站会自动入库。")}
	if explore.acid_level == 0:
		return {"title":tr("溶酸破岩"), "detail":tr("回营地学习一级溶酸。") if r.bag.acid > 0 else tr("沿西口虫壳清巢，取得一枚完整酸囊。")}
	if not explore.repaired("station_mid"):
		return {"title":tr("中层立足"), "detail":tr("顺东北残轨找断轨矿站。")}
	return {"title":tr("深处的巨兽心跳"), "detail":tr("靠近东北深处时，心跳会越来越急。"), "pulse":true}

func _route_lead(r: Mine) -> Dictionary:
	if r.district == 0:
		if not r.orders.has("copper"):
			var tip := "按住方向键或鼠标左键，向营地东南挖铜。" if r.currency < 18 else "铜矿已够，回营地接单交付。"
			return {"title":tr("修轨用铜"), "detail":tr(tip)}
		if not r.flags.has("rail"):
			return {"title":tr("断轨矿站"), "detail":tr("沿营地东侧的铁轨找矿站，带上 12 铜矿修绞盘。")}
		if not r.districts.has(1):
			return {"title":tr("通往白晶裂谷的废井"), "detail":tr("沿旧轨向东北走到吊井。")}
	elif not r.orders.has("crystal"):
		return {"title":tr("裂谷前哨"), "detail":tr("到前哨接取晶心订单。")}
	return {}

func _cue(key: String, title: String, detail := "", tint := Guide.PAPER):
	context_card.show()
	keycap.visible = not key.is_empty()
	key_name.text = key
	var left := 105.0 if keycap.visible else 56.0
	context.position = Vector2(left, 11 if not detail.is_empty() else 23)
	context.size.x = 556 - left
	context_detail.position.x = left
	context_detail.size.x = context.size.x
	context.text = title
	context.add_theme_color_override("font_color",tint)
	context_detail.text = detail
	context_detail.visible = not detail.is_empty()

func _refresh_context(r: Mine):
	context_card.hide()
	keycap.hide()
	var job_action := r.jobs.action_label()
	if not job_action.is_empty():
		_cue("F",tr(job_action),r.jobs.place_name(r.jobs.target()))
		return
	for enemy in r.enemies:
		if enemy.has("mine_post") and enemy.kind == "guard" and enemy.windup and r.pos.distance_to(enemy.pos) < 440 and r.line_clear(r.pos,enemy.pos):
			_cue("",tr(enemy.get("title","重甲守卫")),tr("横向躲开冲撞，趁它撞墙时绕到背后。"),Battle.ALERT)
			return
		if enemy.get("bite_at",Vector2.INF).is_finite():
			_tail_bite_cue()
			return
	if r.combat_actions != null and r.body.parts.size() > 1:
		for warning: Dictionary in r.warnings:
			if warning.kind != "tail_bite" or warning.get("mine_cancelled",false) or not warning.get("show_warning",true): continue
			if r.view_rect().has_point(warning.pos) and r.mine_point_lit(warning.pos):
				_tail_bite_cue()
				return
	if r.exploration != null:
		_refresh_exploration_context(r)
		return
	var place := r.landmark
	if not place.is_empty():
		var action := r.site_action(place)
		if place.kind == "nest" and r.acid_reserved_for_order():
			_cue("",tr("完整酸囊已收集"),tr("回补给点交付。"))
			return
		var can_craft: bool = place.kind == "nest" and r.bag.acid > 0
		if not r.can_receive_organ() and (can_craft or (not action.is_empty() and Mine.CACHE_REWARDS.has(place.kind))):
			_cue("E",tr(place.title),tr("背包已满，装上身节腾出位置。"))
			return
		if not action.is_empty():
			var detail := tr(action)
			if place.kind == "station" and r.flags.has("rail"): detail = tr("轨道已接通 · 订单与补给")
			_cue("F",tr(place.title),detail)
			return
		if can_craft:
			_cue("Q",tr("制成酸囊节"),tr("消耗一枚完整酸囊。"))
			return
		if place.kind == "nest" and r.orders.get("acid") == "active" and not r.residents.get(place.id,{}).has("cleared"):
			_cue("",tr(place.title),tr("击倒酸甲虫取得完整酸囊。"))
			return
	if game.pin.is_finite():
		var site: Dictionary = r.cave.site_by_id(game.pin_site)
		var offset: Vector2 = game.pin - r.pos
		var dirs := ["东","东南","南","西南","西","西北","北","东北"]
		var direction := tr(dirs[posmod(roundi(offset.angle()/(PI*.25)),8)])
		_cue("",tr("矿图标记") if site.is_empty() else tr(site.title),tr("%s · %d 米") % [direction,ceili(offset.length()/Land.CELL)])
	elif not r.jobs.active.is_empty():
		var key := r.jobs.target()
		var offset: Vector2 = r.jobs.point(key) - r.pos
		var dirs := ["东","东南","南","西南","西","西北","北","东北"]
		_cue("",r.jobs.place_name(key),tr("%s · %d 米") % [tr(dirs[posmod(roundi(offset.angle()/(PI*.25)),8)]),ceili(offset.length()/Land.CELL)])
	elif r.jobs.at_dispatch():
		_cue("G",tr("工程与运输"),tr("查看当地的矿区委托。"))
	elif r.cave.mining_active:
		var strata := ["松软岩层","白壳硬岩","铜矿脉","含铜晶脉"]
		var progress := tr("装备线索 %d%%") % (100 * r.dig_progress / r.work_to_next_find())
		var face: Vector2 = r.cave.workface_at(r.cave.mining_surface)
		if face.is_finite() and r.workface_progress.get(face,0) >= 0:
			progress = tr("富矿装备线索 %d/%d") % [r.workface_progress.get(face,0),Mine.WORKFACE_FIRST_ORE]
		_cue("",progress,tr(strata[r.cave.bite_stratum]))

func _tail_bite_cue():
	_cue("",tr("裂齿虫盯上了尾部"),tr("继续移动，把尾节带出红圈。"),Battle.ALERT)

func _refresh_exploration_context(r: Mine):
	if game.p1 != null:
		var work = game.p1.work
		var job: Dictionary = work.target if not work.target.is_empty() else work.candidate()
		if not job.is_empty():
			var instruction := tr("点按")
			if job.duration > 0.0:
				instruction = tr("短按补给 · 长按作业") if job.dock else tr("按住 F 完成")
			if work.hint_left > 0.0: instruction = tr(work.hint)
			_cue("F",tr(job.name),instruction,Color("#ffc478") if work.hint_left > 0.0 else Guide.PAPER)
			return
	if game.act1 != null:
		var gate: Dictionary = game.act1.lock_hint()
		if not gate.is_empty():
			_cue("",tr(gate.title),tr(gate.detail))
			return
	var site := r.nearby_site()
	if game.p1 == null and r.exploration.pack_is_nearest(site):
		_cue("F",tr("遗落矿包"),tr("收回 %d 铜矿") % r.exploration.pack.amount)
		return
	if game.p1 == null and not site.is_empty():
		_cue("F",tr(r.site_action(site)),tr(site.title))
		return
	match r.exploration.excavation_lock_ahead():
		ExcavationLock.WHITE_SHELL:
			_cue("",tr("白壳硬岩"),tr("需要一级溶酸才能凿开。"))
			return
		ExcavationLock.DEEP_CRYSTAL:
			_cue("",tr("深层晶壁"),tr("需要二级溶酸才能凿开。"))
			return
		ExcavationLock.SHAFT:
			_cue("",tr("封闭的废井"),tr("击败铁颚冲锋兽后才能凿开。"))
			return
	if game.p1 != null and not site.is_empty() and site.kind == "station":
		_cue("",tr(site.title),tr(r.site_detail(site)))
	elif not r.landmark.is_empty():
		_cue("",tr(r.landmark.title),tr(r.site_detail(r.landmark)))
	elif game.pin.is_finite():
		var offset: Vector2 = game.pin - r.pos
		var dirs := ["东","东南","南","西南","西","西北","北","东北"]
		var direction := tr(dirs[posmod(roundi(offset.angle() / (PI * .25)), 8)])
		var name := "矿图标记" if game.pin_echo.is_empty() else "声呐标记"
		_cue("",tr(name),tr("%s · %d 米") % [direction,ceili(offset.length() / Land.CELL)])
	elif r.cave.mining_active:
		var strata := ["松软岩层","白壳硬岩","铜矿脉","含铜晶脉"]
		_cue("",tr(strata[r.cave.bite_stratum]))

func _button(title: String, rect: Rect2, callback: Callable, active := true, primary := false) -> Button:
	var button := (PopupArt.button(overlay,title,rect,callback,primary) if game.p1 != null
		else Guide.button(overlay,title,rect,callback,primary,22))
	button.disabled = not active
	return button

func _heading(title: String, width := 1280.0):
	var heading := _text(overlay,title,Rect2(80,43,width,83),46)
	Guide.rule(overlay,Rect2(80,145,1280,1))
	if game.p1 != null:
		UI.Motion.tag(heading, 0, Vector2(0, 7), .23)

func _materials(r: Mine) -> String:
	return tr("铜矿 %d    酸囊 %d    晶心 %d") % [r.currency,r.bag.acid,r.bag.crystal]

func _jobs_page():
	var r: Mine = game.run
	var jobs := r.jobs
	var id: String = game.selected_job
	if not id in jobs.list():
		id = jobs.list()[0]
	var job: Dictionary = Mine.FieldJobs.JOBS[id]
	var working: bool = jobs.active.get("id","") == id
	_heading(tr("工程与运输"),800)
	var balance := _text(overlay,tr("铜矿 %d") % r.currency,Rect2(1010,60,350,56),23)
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Guide.rule(overlay,Rect2(572,183,1,554))
	var row := 0
	for key: String in jobs.list():
		var entry: Dictionary = Mine.FieldJobs.JOBS[key]
		var marker := ""
		if jobs.active.get("id","") == key: marker = "  ◁"
		elif jobs.completed.has(key) and not entry.get("repeat",false): marker = "  ✓"
		var choice := _button(tr(entry.title)+marker,Rect2(80,185+row*82,450,66),game.open_jobs.bind(key),true,key == id)
		choice.name = "Job_" + key
		row += 1
	_text(overlay,tr(job.title),Rect2(616,182,730,62),32)
	var destinations := jobs.place_name(job.to) if job.to != "face" else tr("钻班岩面")
	if id == "split": destinations += "  /  " + jobs.place_name("vault")
	_text(overlay,jobs.place_name(jobs.source(id))+"   →   "+destinations,Rect2(616,250,730,70),21,Guide.MUTED,true)
	_text(overlay,tr(job.brief),Rect2(616,328,725,106),22,Guide.PAPER,true)
	var gear_names := PackedStringArray()
	for gear: String in job.gear: gear_names.append(r.gear_name(gear))
	var copper: int = jobs.earned_copper() if working and jobs.active.stage == "reward" else job.copper
	_text(overlay,tr("%d 铜矿 · %d 级装备") % [copper,job.rank],Rect2(616,447,728,37),22)
	_text(overlay," / ".join(gear_names),Rect2(616,484,728,45),19,Guide.MUTED,true)
	var status := ""
	if working: status = jobs.stage_hint()
	elif jobs.completed.has(id) and not job.get("repeat",false): status = tr("已交付")
	elif job.has("needs") and not jobs.completed.has(job.needs):
		status = tr("先完成「%s」。") % tr(Mine.FieldJobs.JOBS[job.needs].title)
	elif not jobs.available(id): status = tr("线路通电或矿站修好后开放。")
	elif not jobs.active.is_empty(): status = tr("先交付或退回当前委托。")
	elif not jobs.at_dispatch(): status = tr("到营地、矿站或已开通的货点接单。")
	else: status = tr("可以重复接取") if job.get("repeat",false) else tr("可接单")
	_text(overlay,status,Rect2(616,537,735,66),19,Guide.PAPER,true)
	if working and jobs.active.stage == "reward" and jobs.near(jobs.point(jobs.target())):
		if r.can_receive_organ():
			for i in job.gear.size():
				var gear: String = job.gear[i]
				var claim := _button(r.gear_name(gear),Rect2(616+371*(i%2),612+61*(i/2),355,54),game.job_action.bind("claim",gear),true)
				claim.name = "Claim_" + gear
		else:
			_button(tr("背包已满 · 按 E 装配腾出位置"),Rect2(616,622,725,58),game.show_build)
	elif working and jobs.active.stage != "reward":
		if jobs.active.stage in ["wire","junction"]:
			_button(tr("收线重新铺设"),Rect2(616,620,352,56),game.job_action.bind("rewind"))
		_button(tr("退回委托"),Rect2(989,620,352,56),game.job_action.bind("return"))
	else:
		var enabled := jobs.active.is_empty() and jobs.available(id) and jobs.at_dispatch()
		var accept := _button(tr("接单"),Rect2(616,620,354,60),game.job_action.bind("accept",id),enabled,enabled)
		accept.name = "AcceptJob"
	if r.flags.get("freight_lift",false) and (jobs.near(jobs.point("station")) or jobs.near(jobs.point("seam"))):
		var lift := _button(tr("乘返程货梯"),Rect2(80,632,450,60),game.job_action.bind("lift"),jobs.active.get("stage","") != "wire")
		lift.name = "FreightLift"
	Guide.rule(overlay,Rect2(80,760,1280,1))
	_button(tr("装备")+"   E",Rect2(80,782,265,60),game.show_build)
	_button(tr("返回矿区"),Rect2(1040,782,320,60),game.close_page,true,true)

func show_page(mode: String):
	if is_instance_valid(overlay):
		stage.remove_child(overlay)
		overlay.queue_free()
	overlay = null
	reset_notice = null
	assembly = null
	talent_panel = null
	talent_buttons = []
	field.visible = mode.is_empty()
	page_ground.visible = not field.visible
	page_ground.color = Guide.INK
	page_ground.mouse_filter = Control.MOUSE_FILTER_STOP if game.p1 != null else Control.MOUSE_FILTER_IGNORE
	if mode.is_empty(): return
	if health.show_trailing:
		health.reset_trail()
		if boss_meter != null: boss_meter.reset_trail()
		for cell in wallet_cells:
			if is_instance_valid(cell.tween): cell.tween.kill()
			cell.balance.scale = Vector2.ONE
	overlay = Control.new()
	overlay.size = DESIGN
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	stage.add_child(overlay)
	if mode == "build":
		assembly = Assembly.new()
		assembly.name = "MineAssembly"
		overlay.add_child(assembly)
		assembly.setup(game,true)
		_mount_popup_motion(mode)
		return
	Guide.page(overlay)
	match mode:
		"map": _map_page()
		"board": _board()
		"m2_dock": _exploration_dock()
		"m2_molt": _exploration_molt()
		"talents": _talent_page()
		"act1_lift": _lift_page()
		"act1_codex": _codex_page()
		"act1_victory": _act1_victory()
		"act2_victory": _act2_victory()
		"armory": _armory_page()
		"act1_complete":
			_heading(tr("1-2 · 酸蚀旧矿道已完成"))
			_text(overlay,tr("东翼照明已启用，守井精英已击败。升降井总图已记录断轨铁颚域入口。"),
				Rect2(82,237,1180,70),25,Guide.PAPER,true)
			_button(tr("继续探索"),Rect2(82,359,409,62),game.close_page,true,true).name = "ContinueAct1"
		"jobs": _jobs_page()
		"pause": _pause_page()
		"mine_reset":
			reset_notice = SaveMenu.mine_reset_prompt(overlay, game.slots.active_slot,
				func(): game.show_page(game.reset_return_page), game.restart_mine,
				game.slots.mine_v5_playtest or game.slots.mine_v5_m2 or game.slots.mine_v5_m3,
				"P4" if game.slots.mine_v11_p4 else ("P3" if game.slots.mine_v11_p3 else
					("P2" if game.slots.mine_v11_p2 else ("P1" if game.slots.mine_v11_p1 else ""))))
			if game.p1 != null:
				var card := reset_notice.get_parent() as Panel
				card.add_theme_stylebox_override("panel",UI.flat_style(PopupArt.SHEET,PopupArt.EDGE,0))
				var cancel := card.get_node("CancelSaveClear") as Button
				var confirm := card.get_node("ConfirmSaveClear") as Button
				PopupArt.style_button(cancel,true)
				PopupArt.style_button(confirm)
				confirm.add_theme_color_override("font_color",SaveMenu.ERROR_COLOR)
				PopupArt.rail(card,Rect2(40,187,734,10),PopupArt.GOLD,true)
				cancel.grab_focus()
		"conquest":
			_heading(tr("深渊征服"))
			_text(overlay,tr("铁颚冲锋兽与巢母育卵者均已击败。"),Rect2(80,239,1170,58),29)
			_button(tr("继续探索"),Rect2(80,345,421,62),game.continue_conquest,true,true).name = "ContinueConquest"
			_button(tr("重开矿区"),Rect2(80,431,421,58),game.request_mine_reset).name = "RestartMine"
		"repair":
			_heading(tr(game.run.nearby_site().title))
			_text(overlay,tr("修好绞盘，这里就能补身体、交订单，并乘矿车回营地。"),Rect2(80,252,955,70),26,Guide.PAPER,true)
			_text(overlay,tr("现有铜矿 %d / 需要 %d") % [game.run.currency,Mine.REPAIR_COST],Rect2(80,347,780,52),22,Guide.MUTED)
			_button(tr("接通矿车"),Rect2(80,447,430,72),game.action.bind("repair"),game.run.currency>=Mine.REPAIR_COST,true)
			_button(tr("返回矿区"),Rect2(1030,779,330,60),game.close_page)
		"rescue":
			_heading(tr("救援队找到了你"))
			var dock: Dictionary = game.run.cave.site_by_id(game.run.last_dock)
			var detail := tr("救援队会送你回到%s。矿道、物资和订单都会保留。") % tr(dock.title)
			if game.run.exploration != null:
				detail = tr("回到%s。武器和生态材料随你返回。") % tr(dock.title)
				var amount: int = game.run.exploration.pack.get("amount", 0)
				if amount > 0: detail += "  " + tr("阵亡处留下矿包，内有 %d 铜矿。") % amount
				if game.p1 != null: detail += "\n" + tr("本级未满经验扣除 30%，已取得的天赋点保留。")
			_text(overlay,detail,Rect2(80,259,970,110),26,Guide.PAPER,true)
			_button(tr("返回补给点"),Rect2(80,438,460,72),game.action.bind("rescue"),true,true)
		"save_error":
			_heading(tr(game.store.problem))
			_button(tr("重试保存"),Rect2(80,256,480,70),game.action.bind("retry"),true,true)
			_button(tr("载入磁盘存档"),Rect2(80,345,480,64),game.action.bind("reload"))
			_button(tr("返回主菜单"),Rect2(80,431,480,64),game.leave_without_write)
			_button(tr("重开矿区"),Rect2(80,520,480,64),game.request_mine_reset).name = "RestartMine"
	_mount_popup_motion(mode)

func _mount_popup_motion(mode: String):
	if game.p1 == null: return
	if mode in ["m2_dock","act1_lift","armory","m2_molt"] and get_viewport().gui_get_focus_owner() == null:
		for child in overlay.get_children():
			if child is Button and child.visible and not child.disabled:
				child.grab_focus()
				break
	UI.Motion.mount.call_deferred(weakref(overlay),mode,true)

func _exploration_dock():
	var r: Mine = game.run
	var site: Dictionary = r.cave.site_by_id(game.exploration_site)
	if game.p1 != null:
		_p1_dock(r, site)
		return
	var explore := r.exploration
	_heading(tr(site.title))
	_text(overlay,tr("随身铜矿 %d    安全库 %d") % [explore.carried, r.currency],Rect2(82,141,660,44),22)
	_guide_back()
	if not explore.dock_available(site):
		var cost: int = explore.REPAIR_COST[site.id]
		_text(overlay,tr(r.site_detail(site)),Rect2(82,220,1010,70),23,Guide.MUTED,true)
		_button(tr("修复 · %d 铜") % cost,Rect2(82,310,370,62),game.exploration_action.bind("repair"),r.currency+explore.carried>=cost,true)
		return
	Guide.rule(overlay,Rect2(80,212,1280,1))
	var damaged: bool = r.hp < r.max_hp or r.body.parts.slice(1).any(func(part): return part.hp < part.max_hp)
	_button(tr("免费修复头部和身节") if damaged else tr("耐久已满"),Rect2(82,255,395,56),game.exploration_action.bind("mend"),damaged,damaged).name = "RepairLoadout"
	_button(tr("装备") + "   E",Rect2(82,330,395,56),game.show_build)
	if site.kind == "station":
		_button(tr("乘矿车回营"),Rect2(82,405,395,56),game.exploration_action.bind("ride"),true,true).name = "RideToCamp"
		return
	if r.chapter != null:
		if site.kind == "camp" and r.district == 1:
			_button(tr("返回旧铜矿"),Rect2(82,405,395,56),game.exploration_action.bind("return_shaft"),
				not r.chapter.encounters.cargo_carried()).name = "ReturnToCopper"
		_chapter_abilities(r)
		return
	_text(overlay,tr("声呐试验配装"),Rect2(570,243,745,54),27)
	var names := ["0 级 · 750 px · 暖白微光", "1 级 · 1050 px · 三色回声", "2 级 · 1350 px · 矿图残影"]
	for level in 3:
		var active := level == explore.sonar_level
		_button(tr(names[level]),Rect2(570,310+level*68,568,54),game.exploration_action.bind("sonar",str(level)),not active,active).name = "SonarLevel_%d" % level
	var acid_label := "一级溶酸已解锁" if explore.acid_level > 0 else "学习一级溶酸 · 完整酸囊 %d/1"
	var acid_text := tr(acid_label) if explore.acid_level > 0 else tr(acid_label) % mini(1,r.bag.acid)
	_button(acid_text,Rect2(570,558,568,60),game.exploration_action.bind("acid"),explore.acid_level==0 and r.bag.acid>0,true).name = "LearnAcid"
	_text(overlay,tr("首枚完整酸囊用于开启白壳岩通路。"),Rect2(570,632,596,48),18,Guide.MUTED)

func _chapter_abilities(r: Mine):
	_text(overlay,tr("探索与掘地能力"),Rect2(525,225,835,45),26)
	var index := 0
	for id: String in Mine.Chapter.ABILITIES:
		var node: Dictionary = Mine.Chapter.ABILITIES[id]
		var level := r.chapter.grade(id)
		var maxed: bool = level >= node.prices.size()
		var x := 525 + (index % 2) * 424
		var y := 287 + floori(index / 2.0) * 139
		_panel(overlay,Rect2(x,y,410,130))
		_text(overlay,tr("%s  %d/%d 级") % [tr(node.name),level,node.prices.size()],Rect2(x+16,y+5,377,36),19)
		_text(overlay,tr(node.steps[clampi(level,0,node.steps.size()-1)]),Rect2(x+16,y+42,378,42),16,Guide.MUTED,true)
		if not maxed:
			var price := tr("升级 · %d 铜") % node.prices[level]
			if id == "acid": price = tr("学习 · 1 完整酸囊") if level == 0 else tr("升级 · 1 晶心")
			var can_buy := r.chapter.can_buy(id)
			_button(price,Rect2(x+15,y+84,372,35),game.exploration_action.bind("buy",id),can_buy,can_buy).name = "Ability_" + id
		index += 1

# Children paint the amounts. The original button still owns the whole price row.
func _cost_button(id: String, action: String, cost: Dictionary, description: String,
		rect: Rect2, callback: Callable, enabled: bool):
	var button := _button(action,rect,callback,enabled,enabled)
	button.name = id
	button.tooltip_text = description
	button.accessibility_name = description
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size",18)
	var left := rect.size.x - 14 - cost.size() * 80
	for key: String in cost:
		var badge := Chrome.badge(button,key,Rect2(left,(rect.size.y-26)*.5,26,26))
		var amount := PopupArt.label(button,str(cost[key]),Rect2(left+31,0,46,rect.size.y),19,PopupArt.GOLD)
		if not enabled:
			badge.modulate = Color("#999f9a")
			amount.modulate = Color("#b7b8b7")
		left += 80

func _stock_line(parent: Control, key: String, caption: String, value: int, rect: Rect2):
	var icon := Chrome.badge(parent,key,Rect2(rect.position+Vector2(0,(rect.size.y-27)*.5),Vector2.ONE*27))
	UI.Motion.tag(icon,.6,Vector2.ZERO,.2)
	PopupArt.label(parent,"%s  %d" % [caption,value],Rect2(rect.position+Vector2(33,0),rect.size-Vector2(33,0)),17,PopupArt.GOLD)

func _p1_dock(r: Mine, site: Dictionary):
	_heading(tr(site.get("title", "营地补给")), 827)
	var cash := _panel(overlay, Rect2(932, 59, 428, 49))
	_stock_line(cash,"copper",tr("随身"),r.exploration.carried,Rect2(20,0,188,49))
	_stock_line(cash,"vault",tr("安全库"),r.currency,Rect2(220,0,190,49))
	_guide_back()
	if site.is_empty(): return
	if not r.exploration.dock_available(site):
		var repair := _panel(overlay, Rect2(82, 184, 822, 356))
		_text(repair, tr("改造"), Rect2(24, 15, 770, 47), 25, PopupArt.GOLD)
		PopupArt.rail(repair, Rect2(24, 67, 774, 10))
		_text(repair, tr(r.site_detail(site)), Rect2(24, 93, 760, 130), 23, PopupArt.DIM, true)
		var cost: int = r.chapter.P1_REPAIR[site.id]
		_cost_button("RepairStation",tr("修复"),{"copper":cost},tr("修复 · %d 铜") % cost,
			Rect2(106,451,374,57),game.exploration_action.bind("repair"),r.chapter.can_restore(site))
		return
	var prep := _panel(overlay, Rect2(82, 182, 429, 315 if site.kind != "station" else 250))
	_text(prep, tr("整备"), Rect2(20, 12, 391, 44), 26, PopupArt.GOLD)
	PopupArt.rail(prep, Rect2(20, 58, 389, 9))
	var damaged: bool = r.hp < r.max_hp or r.body.parts.slice(1).any(func(part): return part.hp < part.max_hp)
	_button(tr("免费修复头部和身节") if damaged else tr("耐久已满"), Rect2(102, 271, 389, 52),
		game.exploration_action.bind("mend"), damaged, damaged).name = "RepairLoadout"
	_button(tr("装备") + "   E", Rect2(102, 337, 389, 52), game.show_build)
	if site.kind != "station":
		_button(tr("天赋") + "   K", Rect2(102, 403, 389, 52), game.toggle_talents)
	var has_trip: bool = site.kind == "station" or game.act1 != null or r.district == 1
	if has_trip:
		var route := _panel(overlay, Rect2(82, 516, 429, 227 if site.kind != "station" else 158))
		_text(route, tr("出发"), Rect2(20, 9, 389, 43), 25, PopupArt.GOLD)
		PopupArt.rail(route, Rect2(20, 56, 389, 9))
	if site.kind == "station":
		_button(tr("乘矿车回营"), Rect2(102, 602, 389, 53), game.exploration_action.bind("ride"), true, true).name = "RideToCamp"
		return
	if game.act1 != null:
		_button(tr("升降井总图"), Rect2(102, 601, 389, 53), game.open_act1_lift, true, true).name = "Act1Lift"
		if game.p4 != null and r.chapter.milestones.has("act2_armory"):
			_button(tr("军械库 · 形态与配装"), Rect2(102, 672, 389, 49), game.open_armory).name = "OpenMineArmory"
	elif r.district == 1:
		_button(tr("返回旧铜矿"), Rect2(102, 601, 389, 53), game.exploration_action.bind("return_shaft")).name = "ReturnToCopper"
	_p1_hardware(r)

func _p1_hardware(r: Mine):
	var stock := _panel(overlay, Rect2(535, 182, 825, 561))
	_text(stock, tr("改造"), Rect2(22, 11, 783, 44), 26, PopupArt.GOLD)
	PopupArt.rail(stock, Rect2(22, 58, 781, 9),PopupArt.GOLD,true)
	_stock_line(stock,"acid",tr("酸囊"),r.bag.acid,Rect2(393,13,198,43))
	_stock_line(stock,"crystal",tr("晶心"),r.bag.crystal,Rect2(600,13,202,43))
	var act2_hardware: bool = game.p4 != null and r.chapter.milestones.has("act2_armory")
	var index := 0
	for id: String in game.p1.P1Chapter.P1_HARDWARE:
		if game.act1 != null and r.district == 0 and id == "acid": continue
		var node: Dictionary = game.p1.P1Chapter.P1_HARDWARE[id]
		var level := mini(r.chapter.grade(id), 2)
		var x := 557 + index * 394
		var card := PopupArt.surface(overlay, Rect2(x, 263, 373, 192), PopupArt.EDGE, PopupArt.INSET)
		var act1_acid: bool = not act2_hardware and game.act1 != null and id == "acid" and level < 2 and (game.p3 == null or r.district != 3)
		var cap := 1 if act1_acid else 2
		var emblem := Chrome.badge(card,id,Rect2(20,14,35,35))
		UI.Motion.tag(emblem,.45+index*.4,Vector2(0,4),.22)
		_text(card,"%s   %d/%d" % [tr(node.name),level,cap],Rect2(63,11,293,39),21)
		var effect: String = "已解锁白壳硬岩通路" if act1_acid and level == 1 else node.steps[mini(level, 1)]
		_text(card, tr(effect), Rect2(15, 53, 343, 61), 18, PopupArt.DIM, true)
		if level < cap:
			var can_buy := r.chapter.can_buy(id)
			var cost := {"copper":node.prices[level]}
			var price := tr("升级 · %d 铜") % node.prices[level]
			if id == "acid":
				cost["acid" if level == 0 else "crystal"] = 1
				var material := tr("完整酸囊") if level == 0 else tr("晶心")
				price = tr("升级 · %d 铜 + 1 %s") % [node.prices[level], material]
			_cost_button("Ability_"+id,tr("升级"),cost,price,Rect2(x+18,391,337,45),
				game.exploration_action.bind("buy",id),can_buy)
		else:
			_text(card, tr("已满级"), Rect2(15, 130, 343, 50), 19, PopupArt.JADE)
		index += 1
	var reserved: int = r.currency - game.p1.available_bank()
	if reserved > 0:
		_text(overlay, tr("通行材料预留 %d 铜 · 可用 %d 铜") % [reserved, game.p1.available_bank()], Rect2(557, 464, 780, 40), 18, PopupArt.DIM)
	if act2_hardware:
		var upgraded: bool = r.chapter.acid_level >= 3
		var heat := PopupArt.surface(overlay, Rect2(557, 515, 767, 201), PopupArt.EDGE, PopupArt.INSET)
		_text(heat,tr("三级溶酸／热能"),Rect2(23,16,481,40),22,PopupArt.GOLD)
		var effect := tr("可凿穿玄武岩，熔浆灼烧降低 65%。") if upgraded else tr("需完成三座毒晶脉，预留 3 枚毒晶用于改造。")
		_text(heat,effect,Rect2(22,65,723,58),19,PopupArt.DIM,true)
		for i in 3:
			var key: String = ["venom_gland","iron_marrow","overclock_core"][i]
			_stock_line(heat,key,tr(MATERIALS[key]),r.bag[key],Rect2(23+i*237,130,238,44))
		_cost_button("Ability_heat",tr("已改造") if upgraded else tr("改造"),
			{} if upgraded else r.chapter.Act2.TECH_COST,tr("已改造") if upgraded else tr("改造 · 3 毒晶"),
			Rect2(1072,532,228,44),game.exploration_action.bind("buy","heat"),r.chapter.can_buy("heat"))

func _lift_page():
	var r = game.act1
	var act_view: int = game.lift_act if game.p4 != null else 1
	_heading(tr("升降井总图") if game.p4 != null else tr("第一幕 · 升降井总图"))
	if game.p4 != null:
		_button(tr("第一幕"), Rect2(82, 150, 157, 44), game.set_lift_act.bind(1), act_view != 1, act_view == 1).name = "LiftActOne"
		_button(tr("第二幕"), Rect2(250, 150, 157, 44), game.set_lift_act.bind(2), act_view != 2, act_view == 2).name = "LiftActTwo"
	else:
		_text(overlay,tr("已接通的矿层可从营地往返，随身铜矿和装备跟随角色。"), Rect2(82, 150, 1110, 47), 20, PopupArt.DIM)
	var edition: String = r.save_edition()
	var stages: Array = r.Stages.specs(edition)
	var first := 5 if act_view == 2 else 0
	var side := _panel(overlay, Rect2(1010, 228, 350, 489))
	_text(side, tr("当前矿层"), Rect2(20, 16, 310, 36), 20, PopupArt.GOLD)
	_text(side, tr(r.mine_title()), Rect2(20, 61, 310, 80), 28, Guide.PAPER, true)
	PopupArt.rail(side, Rect2(20, 144, 309, 10))
	_text(side, tr("已接通的矿层可从营地往返，随身铜矿和装备跟随角色。"),
		Rect2(20, 169, 310, 110), 19, PopupArt.DIM, true)
	if game.p3 != null:
		var open_mutation: bool = r.unlocked_floor(4) and (r.district != 4 or r.chapter.stage_cleared())
		var mutation_text := "异变矿井" if r.district != 4 else "开启新种子"
		if not r.unlocked_floor(4): mutation_text = "异变矿井 · 通关解锁"
		var mutation := _button(tr(mutation_text),Rect2(1030,574,310,49),game.choose_mutation,open_mutation,open_mutation)
		mutation.name = "OpenMutation"
		mutation.add_theme_font_size_override("font_size",16 if not r.unlocked_floor(4) else 19)
		_button(tr("图鉴"), Rect2(1030, 643, 310, 49), game.show_page.bind("act1_codex")).name = "Act1Codex"
	_bar(overlay, Rect2(106, 267, 3, 392), Color("#61584a"))
	for index in range(first, first + 4):
		var spec: Dictionary = stages[index]
		var y: int = 228 + (index - first) * 128
		var current: bool = r.district == index
		var available: bool = r.Stages.playable(index, edition) and r.unlocked_floor(index)
		var cleared: bool = r.chapter.milestones.has("complete:" + spec.id)
		var stamp := tr("已完成") if cleared else tr("已接通")
		if not r.Stages.playable(index, edition):
			stamp = tr("入口已记录 · 后续开放") if r.unlocked_floor(index) else tr("后续开放")
		elif not available: stamp = tr("挖通上一层的升降井后开启")
		if index == 5 and not available: stamp = tr("击败第一幕巢母后开启")
		var ink := PopupArt.GOLD if current else (PopupArt.JADE if available else PopupArt.DIM)
		var signet := PopupArt.seal(overlay,Rect2(82,y+27,52,52),
			Chrome.texture("focus" if current else "sonar"),ink,not available)
		UI.Motion.tag(signet,.35+(index-first)*.48,Vector2.ZERO,.21)
		var card := PopupArt.surface(overlay, Rect2(140, y, 837, 105), ink if current else PopupArt.EDGE)
		_text(card, spec.number, Rect2(18, 12, 75, 48), 25, ink)
		var title := _text(card, tr(spec.title), Rect2(96, 9, 501, 44), 25, ink)
		UI.Motion.tag(title,.5+(index-first)*.48,Vector2(0,4),.22)
		_text(card, stamp, Rect2(96, 59, 501, 32), 17, PopupArt.DIM)
		var action := tr("当前矿层") if current else (tr("前往这一层") if available else tr("未接通"))
		_button(action,Rect2(738,y+28,220,51),
			game.choose_act1_floor.bind(index), available and not current, available and not current).name = "LiftFloor_%d" % index
	_button(tr("返回营地补给"), Rect2(1030, 787, 330, 54), game.show_page.bind("m2_dock"), true, true)

func _act1_victory():
	var r = game.p3
	_heading(tr("第一幕通关"))
	_text(overlay,tr("巢母已击败 · 第二幕和异变矿井已开放") if game.p4 != null else tr("巢母已击败 · 异变矿井已开放"),
		Rect2(82,207,1146,55),29,Guide.PAPER)
	_text(overlay,tr("Lv.%d   击杀 %d   可用天赋点 %d") % [r.level,r.kills,r.talents.points],
		Rect2(82,293,1110,55),23,Guide.MUTED)
	_button(tr("继续探索"),Rect2(82,411,380,62),game.acknowledge_act1).name = "ContinueAct1Victory"
	_button(tr("返回营地升降井"),Rect2(479,411,398,62),game.explore_after_victory,true,true).name = "VictoryLift"

func _act2_victory():
	var r = game.p4
	_heading(tr("第二幕通关"))
	_text(overlay,tr("疫巫 · 织疫者已击败"),Rect2(82,207,1146,55),29)
	_text(overlay,tr("超频核心 ×1   熔铁 ×3   毒晶 ×2"),Rect2(82,288,1110,51),24,Guide.MUTED)
	_text(overlay,"Lv.%d   击杀 %d   可用天赋点 %d" % [r.level,r.kills,r.talents.points],Rect2(82,345,1110,50),21)
	_button(tr("继续探索"),Rect2(82,428,380,62),game.acknowledge_act2).name = "ContinueAct2Victory"
	_button(tr("返回营地"),Rect2(479,428,398,62),game.return_after_act2,true,true).name = "Act2VictoryCamp"

func _armory_page():
	var r = game.p4
	var inventory = r.armory
	var loads: Dictionary = inventory.presets
	_heading(tr("营地军械库"))
	_text(overlay,tr("虫体形态"),Rect2(82,160,190,48),23)
	for index in r.FORMS.size():
		var current: bool = r.form_id == r.FORMS[index]
		var form := tr("蜈蚣") if index == 0 else tr("八足蜘蛛")
		_button(tr("%s · 当前") % form if current else form,
			Rect2(249+index*257,161,244,47),game.armory_action.bind("form",index),not current,current).name = "ArmoryForm_%d" % index
	_text(overlay,tr("同一条腿上相接的两件武器可联动。"),Rect2(775,161,582,51),19,Guide.MUTED,true)
	for index in r.Armory.PRESET_COUNT:
		var x: int = 82+index*429
		var entry: Dictionary = loads.get(index,{})
		var missing: int = inventory.missing(r,index)
		var label := tr("空配装")
		if not entry.is_empty():
			label = tr("%s · %d 节") % [tr("八足蜘蛛") if entry.form == "spider" else tr("蜈蚣"),entry.mounts.size()]
			if missing > 0: label += tr(" · 缺 %d 件") % missing
		var card := _panel(overlay,Rect2(x,232,410,144))
		var badge := Chrome.badge(card,"vanguard" if not entry.is_empty() else "vault",Rect2(19,12,31,31))
		UI.Motion.tag(badge,.4+index*.55,Vector2.ZERO,.22)
		_text(card,tr("配装 %d") % (index+1),Rect2(59,7,313,45),22,PopupArt.GOLD)
		_text(card,label,Rect2(16,48,370,37),18,Guide.MUTED)
		_button(tr("保存当前"),Rect2(x+16,322,175,39),game.armory_action.bind("save",index)).name = "ArmorySave_%d" % index
		var ready: bool = not entry.is_empty() and missing == 0 and inventory.can_apply(r,index)
		_button(tr("换上配装"),Rect2(x+203,322,185,39),game.armory_action.bind("load",index),ready,ready).name = "ArmoryLoad_%d" % index
	_armory_items(r.reserve,82,tr("背包 %d/%d") % [r.reserve.size(),r.reserve_capacity()],tr("入库"),"stow",true)
	_armory_items(inventory.stock,731,tr("库存 %d") % inventory.stock.size(),tr("取回"),"withdraw",r.reserve.size() < r.reserve_capacity())
	_button(tr("返回营地"),Rect2(1038,783,321,53),game.show_page.bind("m2_dock"),true,true)

func _armory_items(items: Array, x: int, title: String, action_name: String, action: String, active: bool):
	_text(overlay,title,Rect2(x,395,610,47),22)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(x,449)
	scroll.size = Vector2(619,304)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",6)
	scroll.add_child(rows)
	for index in items.size():
		var item: Dictionary = items[index]
		var row := _panel(rows,Rect2(0,0,593,47))
		row.custom_minimum_size.y = 47
		PopupArt.seal(row,Rect2(10,3,41,41),GEAR.texture(game.db,item.id))
		_text(row,tr("%s · %d 阶") % [game.p4.gear_name(item.id),item.rank],Rect2(61,0,381,47),18)
		var button := PopupArt.button(row,action_name,Rect2(452,5,125,37),game.armory_action.bind(action,index),false,17)
		button.name = "Armory_%s_%d" % [action,index]
		button.disabled = not active

func _codex_page():
	if game.p3 == null: return
	var catalog := CodexPanel.new()
	overlay.add_child(catalog)
	catalog.setup(game, overlay)

func _talent_page():
	if game.p1 == null: return
	talent_panel = TalentPanel.new()
	overlay.add_child(talent_panel)
	talent_panel.setup(game, overlay)
	talent_buttons = talent_panel.rows

func refresh_talents(branch := -1, index := -1):
	if is_instance_valid(talent_panel): talent_panel.refresh(branch, index)

func _exploration_molt():
	var r: Mine = game.run
	var site: Dictionary = r.cave.site_by_id(game.exploration_site)
	if game.p1 != null:
		var gallery := MoltPanel.new()
		overlay.add_child(gallery)
		gallery.setup(game, overlay, site)
		return
	_heading(tr(site.title))
	_text(overlay,tr("选择一节武器"),Rect2(82,146,1150,60),25)
	_guide_back()
	var choices: Array = r.exploration.molt_choices(site.id)
	var full := r.reserve.size() >= r.reserve_capacity()
	for index in choices.size():
		var id: String = choices[index]
		var x := 82 + index * 431
		var card := _panel(overlay,Rect2(x,248,397,336))
		var icon := TextureRect.new()
		icon.texture = GEAR.texture(game.db,id)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(144,25)
		icon.size = Vector2(108,108)
		card.add_child(icon)
		var nameplate := _text(card,r.gear_name(id),Rect2(19,139,359,56),26)
		nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var pair_name := ""
		for key: String in r.links_for_weapon(id):
			var recipe: Dictionary = Mine.Catalog.LINKS[key]
			var partner: String = recipe.parts[1] if recipe.parts[0] == id else recipe.parts[0]
			if r.lv(partner) > 0:
				pair_name = tr("可与 %s 邻接联动") % r.gear_name(partner)
				break
		var mate := _text(card,pair_name,Rect2(13,201,371,42),17,Guide.MUTED)
		mate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var rank_caption := tr("领取 · %d 阶") % r.exploration.molt_rank(site.id) if r.chapter != null else tr("领取 · 1 阶")
		_button(rank_caption,Rect2(x+28,493,341,56),game.exploration_action.bind("claim",id),not full,index==0).name = "Molt_" + id
	if full:
		_text(overlay,tr("背包已满，遗蜕武器仍在石台上。"),Rect2(82,635,930,48),23,Guide.ACCENT)

func _guide_back():
	_button(tr("返回矿区"),Rect2(1030,779,330,60),game.close_page)

func _pause_page():
	var r: Mine = game.run
	if game.p1 != null:
		_p1_pause(r)
		return
	_heading(tr("矿区已暂停"),824)
	var mine_name := _text(overlay,tr(r.mine_title()),Rect2(936,62,424,58),24,Guide.MUTED)
	mine_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_button(tr("继续开拓") + "   Esc",Rect2(80,203,575,72),game.close_page,true,true)
	_button(tr("装备") + "   E",Rect2(80,292,575,62),game.show_build)
	_button(tr("保存并返回主菜单"),Rect2(80,370,575,62),game.leave_mine).name = "SaveAndReturn"
	_button(tr("重开矿区"),Rect2(80,446,575,48),game.request_mine_reset).name = "RestartMine"
	_text(overlay,tr("等级 %d · 经验 %d / %d") % [r.level,floori(r.xp),ceili(r.next_xp)],Rect2(80,504,575,42),23)
	_text(overlay,_materials(r),Rect2(80,553,600,42),20,Guide.MUTED)
	if not r.body.detached_fragments.is_empty():
		_text(overlay,tr("绕回断尾，接回幸存的身节。"),Rect2(80,603,600,46),18,Guide.PAPER,true)
	_text(overlay,tr("语言"),Rect2(80,674,570,36),19,Guide.MUTED)
	_language_choices(Vector2(80,720),287,268)
	Guide.rule(overlay,Rect2(723,201,1,572))
	_text(overlay,tr("操作"),Rect2(787,193,540,52),28)
	var keys := [
		["WASD / ↑↓←→",tr("移动，顶住岩壁挖掘")],
		[tr("鼠标左键"),tr("按住朝指针挖掘")],
		[tr("空格"),tr("冲刺")],["F",tr("与地点互动")],
		["Tab" if r.chapter != null else "Tab / M",tr("矿图")]
	]
	if r.exploration != null:
		keys.append(["R",tr("声呐脉冲")])
		keys.append(["E",tr("装备与联动排阵")])
	else:
		if r.has_crystal_to_find(): keys.append(["R",tr("晶心探测")])
		if r.bag.acid > 0 and not r.acid_reserved_for_order() and r.can_receive_organ(): keys.append(["Q",tr("制成酸囊节")])
	for i in keys.size():
		var y := 265 + i*64
		_text(overlay,keys[i][0],Rect2(789,y,181,41),20,Guide.MUTED)
		_text(overlay,keys[i][1],Rect2(979,y,381,41),21)
		Guide.rule(overlay,Rect2(790,y+48,570,1))

func _language_choices(at: Vector2, step: int, width: int):
	for i in 2:
		var locale := ExpeditionText.CHINESE if i == 0 else ExpeditionText.ENGLISH
		var selected := TranslationServer.get_locale() == locale
		var caption := tr("简体中文") if i == 0 else "English"
		var choice := _button(caption,Rect2(at+Vector2(step*i,0),Vector2(width,52)),game.set_mine_language.bind(locale),not selected,selected)
		choice.name = "LanguageChinese" if i == 0 else "LanguageEnglish"
		choice.toggle_mode = true
		choice.set_pressed_no_signal(selected)

func _p1_pause(r: Mine):
	_heading(tr("矿区已暂停"),824)
	_text(overlay,tr(r.mine_title()),Rect2(839,54,514,60),23,PopupArt.DIM,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var sheet := PopupArt.surface(overlay,Rect2(78,164,618,649))
	var resume := _button(tr("继续开拓")+"   Esc",Rect2(106,193,562,60),game.close_page,true,true)
	resume.name = "ResumeMine"
	_button(tr("装备")+"   E",Rect2(106,267,273,50),game.show_build)
	_button(tr("天赋")+"   K",Rect2(395,267,273,50),game.toggle_talents)
	_button(tr("保存并返回主菜单"),Rect2(106,332,562,52),game.leave_mine).name = "SaveAndReturn"
	_button(tr("重开矿区"),Rect2(106,398,562,45),game.request_mine_reset).name = "RestartMine"
	PopupArt.rail(sheet,Rect2(32,295,554,9),PopupArt.GOLD,true)
	_text(sheet,tr("等级 %d · 经验 %d / %d") % [r.level,floori(r.xp),ceili(r.next_xp)],Rect2(33,310,552,43),21)
	_stock_line(sheet,"vault",tr("安全库"),r.currency,Rect2(33,356,185,40))
	_stock_line(sheet,"acid",tr("酸囊"),r.bag.acid,Rect2(230,356,180,40))
	_stock_line(sheet,"crystal",tr("晶心"),r.bag.crystal,Rect2(421,356,174,40))
	if not r.body.detached_fragments.is_empty():
		_text(sheet,tr("绕回断尾，接回幸存的身节。"),Rect2(33,398,548,48),17,PopupArt.GOLD,true)
	_text(sheet,tr("语言"),Rect2(33,447,548,33),18,PopupArt.DIM)
	_language_choices(Vector2(106,651),289,273)
	atmosphere_button = _button("",Rect2(106,719,273,52),game.cycle_mine_atmosphere)
	atmosphere_button.name = "MineAtmosphereQuality"
	camera_button = _button("",Rect2(395,719,273,52),game.cycle_mine_camera)
	camera_button.name = "MineCameraMotion"
	for control in [atmosphere_button,camera_button]: control.add_theme_font_size_override("font_size",17)
	atmosphere_status = _text(overlay,"",Rect2(106,779,562,37),16,Guide.ACCENT,true)
	refresh_display_settings()
	var controls := PopupArt.surface(overlay,Rect2(722,164,638,649))
	var title := _text(controls,tr("操作"),Rect2(39,22,548,47),27,PopupArt.GOLD)
	UI.Motion.tag(title,.35,Vector2(0,5),.23)
	PopupArt.rail(controls,Rect2(39,76,560,9),PopupArt.GOLD,true)
	var keys := [
		["WASD / ↑↓←→",tr("移动，顶住岩壁挖掘")],
		[tr("鼠标左键"),tr("按住朝指针挖掘")],
		[tr("空格"),tr("冲刺")],["F",tr("与地点互动")],
		["Tab",tr("矿图")],["R",tr("声呐脉冲")],["E",tr("装备与联动排阵")],
		["K",tr("虫体天赋")],["Esc",tr("继续开拓")]
	]
	if r.combat_overhaul: keys.insert(2,[tr("右键 / Shift"),tr("集火")])
	for i in keys.size():
		var row: Array = keys[i]
		var y := 100+i*52
		_add_keycap(controls,Rect2(42,y,176,37),row[0],17)
		_text(controls,row[1],Rect2(244,y-4,361,44),19,Guide.PAPER,true)
	resume.grab_focus()

func refresh_display_settings():
	if not is_instance_valid(atmosphere_button) or not is_instance_valid(atmosphere_status): return
	atmosphere_button.text = tr("画面氛围 · 完整") if game.full_atmosphere else tr("画面氛围 · 精简")
	atmosphere_button.tooltip_text = tr("精简保留照明与预警，减少装饰粒子。")
	camera_button.text = tr(["镜头动效 · 标准","镜头动效 · 减弱","镜头动效 · 关闭"][game.camera_motion])
	camera_button.tooltip_text = tr("调整镜头前瞻、微变焦和震动。")
	atmosphere_status.text = tr("保存画面设置失败，可重试。") if game.display_save_failed else ""

func _map_page():
	var r: Mine = game.run
	_heading(tr(r.mine_title()))
	var chart := Chart.new()
	chart.name = "DistrictChart"
	chart.position = Vector2(80,178)
	chart.size = Vector2(866,577)
	chart.clip_contents = true
	overlay.add_child(chart)
	chart.setup(game,true)
	Guide.rule(overlay,Rect2(972,179,1,576))
	var x := 1000
	var y := 179
	var discovered := {}
	var has_spent := false
	for site in r.cave.sites:
		if r.charted_sites.has(site.id):
			discovered[site.kind] = true
			has_spent = has_spent or r.is_looted(site)
	if not discovered.is_empty():
		_text(overlay,tr("矿图图例"),Rect2(x,y,361,38),23)
		y += 46
		var i := 0
		for kind: String in Chart.KEY:
			if not discovered.has(kind): continue
			var pos := Vector2(x+174*(i%2),y+36*(i/2))
			var icon := Chart.MapIcon.new()
			icon.name = "Legend_" + kind
			icon.kind = kind
			icon.ink = Chart.KEY[kind][1]
			icon.position = pos
			icon.size = Vector2(22,28)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(icon)
			_text(overlay,tr(Chart.KEY[kind][0]),Rect2(pos+Vector2(31,0),Vector2(137,28)),17)
			i += 1
		y += ceili(i/2.0)*36 + 8
	_text(overlay,tr("粉色箭头是你，浅色点是走过的路。"),Rect2(x,y,360,43),16,Guide.MUTED,true)
	y += 51
	if r.exploration != null and r.exploration.sonar_level == 2:
		_text(overlay,tr("虚线圈是未探明的声呐残影，可以点选导航。"),Rect2(x,y,360,44),16,Guide.MUTED,true)
		y += 51
	var tasks := PackedStringArray()
	if not r.jobs.active.is_empty(): tasks.append(tr(r.jobs.spec().title))
	for spec in Mine.ORDERS[r.district]:
		if r.orders.get(spec.id) == "active":
			tasks.append("%s   %d / %d" % [tr(spec.name),mini(r.order_amount(spec),spec.count),spec.count])
	if not tasks.is_empty():
		Guide.rule(overlay,Rect2(x,y,360,1))
		y += 12
		_text(overlay,tr("当地订单"),Rect2(x,y,360,32),19)
		y += 35
		for task in tasks:
			_text(overlay,task,Rect2(x,y,360,27),16)
			y += 29
		y += 10
	Guide.rule(overlay,Rect2(x,y,360,1))
	y += 12
	var nameplate := _text(overlay,"",Rect2(x,y,360,36),21)
	var details := _text(overlay,"",Rect2(x,y+40,360,81),17,Guide.MUTED,true)
	var clear := _button(tr("清除标记"),Rect2(x,703,320,50),chart.clear_mark)
	clear.name = "ClearWaypoint"
	var show_mark := func():
		var site: Dictionary = r.cave.site_by_id(game.pin_site)
		clear.visible = game.pin.is_finite()
		nameplate.visible = clear.visible
		nameplate.text = tr("自选标记") if site.is_empty() else tr(site.title)
		details.position.y = y+40 if clear.visible else y
		if not site.is_empty(): details.text = tr(r.site_detail(site))
		elif clear.visible: details.text = tr("回到矿区后可查看标记的方向和距离。")
		else: details.text = tr("点选地点可查看用途。点选空地可留下自己的标记。")
	chart.waypoint_changed.connect(show_mark)
	show_mark.call()
	var map_help := tr("滚轮缩放 · 拖动平移 · 对勾表示已取空") if has_spent else tr("滚轮缩放 · 拖动平移")
	_text(overlay,map_help,Rect2(80,785,846,53),17,Guide.MUTED)
	_button(tr("返回矿区"),Rect2(1040,781,320,62),game.close_page,true,true)

func _board():
	var r: Mine = game.run
	var space := r.can_receive_organ()
	_heading(tr(r.nearby_site().title),665)
	var wallet := _text(overlay,_materials(r),Rect2(767,65,593,54),21)
	wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Guide.rule(overlay,Rect2(764,194,1,532))
	_text(overlay,tr("当地订单"),Rect2(80,188,638,49),27)
	var jobs_board := _button(tr("委托簿") + "   G",Rect2(390,182,326,56),game.open_jobs)
	jobs_board.name = "FieldContracts"
	for i in Mine.ORDERS[r.district].size():
		var spec: Dictionary = Mine.ORDERS[r.district][i]
		var y: int = 258 + i*202
		var status: String = r.orders.get(spec.id,"")
		var held := r.order_amount(spec)
		var ready: bool = status == "active" and held >= spec.count
		_text(overlay,tr(spec.name),Rect2(80,y,412,44),24,Guide.MUTED if status == "paid" else Guide.PAPER)
		var verb := "已交付" if status == "paid" else ("交付" if ready else ("收集中" if status == "active" else "接单"))
		var enabled := status.is_empty() or (ready and space)
		var button := _button(tr(verb),Rect2(525,y,191,52),game.order.bind(spec.id),enabled,enabled)
		button.name = "Order_" + str(spec.id)
		if status != "paid":
			var material: String = "酸囊取样记录" if spec.id == "acid" and held > r.bag.acid else Mine.ITEMS[spec.need]
			var detail := tr("%s %d/%d    ·    奖励 %s %d 阶") % [tr(material),mini(held,spec.count),spec.count,tr(Mine.ITEMS[spec.reward]),spec.rank]
			_text(overlay,detail,Rect2(80,y+58,636,37),18)
			if held < spec.count:
				_text(overlay,tr(spec.clue),Rect2(80,y+99,636,55),17,Guide.MUTED,true)
		Guide.rule(overlay,Rect2(80,y+174,636,1))
	_text(overlay,tr("补给工坊"),Rect2(813,188,547,49),27)
	var damaged: bool = r.hp < r.max_hp or r.body.parts.slice(1).any(func(part): return part.hp < part.max_hp)
	_button(tr("免费修复头部和身节") if damaged else tr("耐久已满"),Rect2(813,258,547,55),game.action.bind("mend"),damaged,damaged)
	var cost := r.spare_cost()
	_button(tr("备用棘针节 · %d 铜") % cost,Rect2(813,327,547,55),game.action.bind("spare"),r.currency>=cost and space)
	var row := 396
	if r.acid_recipe:
		_button(tr("再造酸囊节 · 18 铜"),Rect2(813,row,547,55),game.action.bind("acid"),r.currency>=18 and space)
	else:
		_text(overlay,tr("带一枚酸囊回站，可以学会再造。"),Rect2(833,row,505,49),17,Guide.MUTED,true)
	row += 69
	var pair := r.workshop_merge_pair()
	if pair.x > 0:
		var organ := tr(Mine.ITEMS[r.body.parts[pair.x].id])
		var merge := _button(tr("二合 %s") % organ,Rect2(813,row,547,55),game.action.bind("merge"))
		merge.name = "MergeOrgan"
		row += 69
	if r.flags.has("rail"):
		_button(tr("乘矿车到另一端"),Rect2(813,row,547,55),game.action.bind("ride"),not r.jobs.in_transit())
	var recent: Dictionary = r.pending_handoffs.back() if not r.pending_handoffs.is_empty() else r.handoff
	if r.task_feedback_active() and not recent.is_empty():
		var ink := Color("#f5cf8c") if recent.kind == "complete" else Color("#9ee8cf")
		_bar(overlay,Rect2(80,685,3,64),ink)
		_text(overlay,"%s · %s" % [_task_status(recent.kind),recent.done],Rect2(95,681,635,33),20,ink)
		_text(overlay,recent.reward,Rect2(95,713,635,43),16,Guide.PAPER,true)
		if not space:
			_text(overlay,tr("背包已满 · 按 E 装配腾出位置"),Rect2(813,702,547,50),17,Guide.MUTED,true)
	else:
		var feedback := r.receipt_text() if space else tr("背包已满 · 按 E 装配腾出位置")
		if not feedback.is_empty(): _text(overlay,feedback,Rect2(80,686,655,67),19,Guide.PAPER,true)
	Guide.rule(overlay,Rect2(80,762,1280,1))
	_button(tr("装备") + "   E",Rect2(80,785,265,58),game.show_build)
	_button(tr("返回矿区"),Rect2(1040,781,320,62),game.close_page,true,true)
