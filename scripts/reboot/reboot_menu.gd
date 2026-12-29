extends Control
## 极简暗黑骨刻墨绘菜单（与实战 HUD 完全统一）：深渊黑曜底色、极细骨白发丝边、高对比粉白木刻图标、手绘骨枝分隔纹与紧凑残页键帽。
## 零浅米色棉纸、零盒中盒堆叠、零程序几何倒角或红方框印章。
const UI = preload("res://scripts/game_ui.gd")
const Guide = preload("res://scripts/field_guide.gd")
const Print = preload("res://scripts/reboot/reboot_press.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Story = preload("res://scripts/reboot/reboot_story.gd")
const Icons = preload("res://scripts/reboot/reboot_skill_icons.gd")
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Specimen = preload("res://scripts/reboot/reboot_title_specimen.gd")

const PAPER := Color("f0ebe0")
const MUTED := Color("a4a096")
const DIM := Color("726e66")
const GOLD := Color("e8c688")
const VERMILION := Color("d45540")
const JADE := Color("6eb896")
const KEY_INK := Color("181512")

const STARTER_EFFECTS := {
	"spine_lance": "骨矛穿透一排敌人",
	"arc_chain": "闪电在敌人之间跳跃",
	"acid_trail": "身后留下减速酸池",
	"specimen_pin": "从空中钉住敌人",
	"fireball": "爆炸后分裂成小火球",
	"water_jet": "水流穿透并击退敌人",
}

const COMP_TABS := [
	{"id": "enemies", "title": "洞窟奇虫"},
	{"id": "evolutions", "title": "超武蜕变"},
	{"id": "actives", "title": "右键招式"},
	{"id": "discoveries", "title": "岩层秘迹"},
]

class FolioChrome extends Control:
	var panels: Array[Dictionary] = []
	var flourishes: Array[Dictionary] = []
	var keycaps: Array[Rect2] = []
	var title_stage := false

	func _init() -> void:
		name = "FolioChrome"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		set_meta(&"ui_motion_skip", true)

	func add_panel(rect: Rect2, ornate := false, crimson := false, crown_flourish := false) -> void:
		panels.append({"rect": rect, "ornate": ornate, "crimson": crimson, "crown": crown_flourish})
		queue_redraw()

	func add_sheet(rect: Rect2, kind := "obsidian") -> void:
		var is_crim: bool = kind in ["crimson", "card_cinnabar", "alert"]
		add_panel(rect, is_crim, is_crim, is_crim)

	func add_tablet(rect: Rect2, _accent := GOLD, ornate := false, _watermark := "", _bg := Color("121312", 0.94), _cut := 10.0) -> void:
		add_panel(rect, ornate, false, ornate)

	func add_plaque(rect: Rect2, _accent := GOLD, ornate := false, _caption := "", _bg := Color("121312", 0.94)) -> void:
		add_panel(rect, ornate, false, ornate)

	func add_seal(_rect: Rect2, _chars: String) -> void:
		pass

	func add_flourish(center: Vector2, width := 280.0, alpha := 0.86) -> void:
		flourishes.append({"center": center, "width": width, "alpha": alpha})
		queue_redraw()

	func add_divider(center: Vector2, span: float, _col := GOLD, _ornate := true) -> void:
		add_flourish(center, clampf(span * 0.40, 140.0, 380.0), 0.84)

	func add_keycap(rect: Rect2) -> void:
		keycaps.append(rect)
		queue_redraw()

	func _draw() -> void:
		# 沉降深渊煤黑底幕（保留底层细微岩尘肌理，彻底消除灰闷感）
		draw_rect(Rect2(Vector2.ZERO, size), Color("0c0d0c", 0.64))

		var glow_at := Vector2(299.0, 316.0) if title_stage else Vector2(size.x * 0.5, size.y * 0.44)
		draw_set_transform(glow_at, 0.0, Vector2(1.0, 0.66))
		draw_circle(Vector2.ZERO, 520.0 if not title_stage else 400.0, Color("1f1913", 0.12))
		draw_circle(Vector2.ZERO, 280.0 if not title_stage else 235.0, Color("2e2418", 0.11))
		draw_set_transform(Vector2.ZERO)

		if title_stage:
			Print.draw_brush_wash(self, Vector2(299.0, 224.0), Vector2(396.0, 102.0), 0.52)
			Print.draw_flourish(self, Vector2(299.0, 146.0), 200.0, Color(1.0, 0.96, 0.88, 0.66))
			Print.draw_flourish(self, Vector2(299.0, 337.0), 238.0, Color(1.0, 0.97, 0.90, 0.88))

		for p in panels:
			Print.draw_obsidian_card(self, p.rect, false, bool(p.ornate), bool(p.crimson), bool(p.crown))

		for f in flourishes:
			Print.draw_flourish(self, f.center, float(f.width), Color(1.0, 0.97, 0.91, float(f.alpha)))

		for kr in keycaps:
			Print.keycap(self, kr)

class UpgradeObsidianRow extends Control:
	var rank_cur := 0
	var rank_max := 1
	var maxed := false

	func _init(rect: Rect2, cur: int, cap: int) -> void:
		position = rect.position
		size = rect.size
		rank_cur = cur
		rank_max = maxi(1, cap)
		maxed = cur >= cap
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_meta(&"ui_motion_skip", true)

	func _draw() -> void:
		Print.draw_obsidian_card(self, Rect2(Vector2.ZERO, size), false, maxed, false, false)
		var dot_x := 322.0
		var dot_y := 36.0
		for k in rank_max:
			var filled: bool = k < rank_cur
			var at := Vector2(dot_x + float(k) * 15.0, dot_y)
			if filled:
				draw_circle(at, 4.0, GOLD if maxed else PAPER)
			else:
				draw_circle(at, 3.2, Color(PAPER, 0.16))

class ObsidianBackdrop extends Control:
	var is_crimson := false
	var show_crown := false
	var divider_y := -1.0

	func _init(rect: Rect2, crimson := false, crown := false, div_y := -1.0) -> void:
		position = rect.position
		size = rect.size
		is_crimson = crimson
		show_crown = crown
		divider_y = div_y
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_meta(&"ui_motion_skip", true)

	func _draw() -> void:
		Print.draw_obsidian_card(self, Rect2(Vector2.ZERO, size), false, is_crimson or show_crown, is_crimson, show_crown)
		if divider_y > 0.0:
			Print.draw_flourish(self, Vector2(size.x * 0.5, divider_y), clampf(size.x * 0.62, 140.0, 270.0), Color(1.0, 0.97, 0.90, 0.72))

var game
var chrome: FolioChrome
var previous: Control
var return_focus: Control
var hub_body: Control
var wallet: Label
var starter_tab: Button
var upgrade_tab: Button
var compendium_tab: Button
var hub_tab_index := 0
var equipped: Label
var sui_bark_label: Label
var sui_bark_index := 0
var difficulty_buttons: Dictionary = {}
var diff_summary_label: Label
var compendium_cat := "enemies"
var compendium_page := 0
var compendium_selected := 0

func setup(owner_game):
	game = owner_game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Guide.page(self)
	chrome = FolioChrome.new()
	add_child(chrome)

# 主行动采用手撕朱砂/炭黑条带（充裕留白）；次级条目彻底无框，悬停浮现浅灰骨墨刷痕与标本骨针。
static func button(host: Control, id: String, caption: String, rect: Rect2, action: Callable,
		px := 20, color := PAPER, plate := "") -> Button:
	var b := Button.new()
	b.name = id
	b.text = caption
	b.position = rect.position
	b.size = rect.size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_focus_color", Color("fff9ee"))
	b.add_theme_color_override("font_hover_color", Color("fffaf0"))
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_disabled_color", Color("76726a"))
	b.add_theme_color_override("font_shadow_color", Color(0.01, 0.01, 0.01, 0.72))
	b.add_theme_constant_override("shadow_offset_x", 1)
	b.add_theme_constant_override("shadow_offset_y", 2)
	var use_plate: bool = not plate.is_empty()
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		if use_plate:
			var kind: String = "strip_dark" if state == "disabled" else plate
			var skin := Print.skin(kind, 22)
			if state == "hover":
				skin.modulate_color = Color(1.14, 1.10, 1.06)
			elif state in ["pressed", "hover_pressed", "disabled"]:
				skin.modulate_color = Color(0.74, 0.72, 0.70)
			b.add_theme_stylebox_override(state, skin)
		else:
			var box := StyleBoxEmpty.new()
			box.content_margin_left = 14
			box.content_margin_right = 14
			box.content_margin_top = 4
			box.content_margin_bottom = 4
			b.add_theme_stylebox_override(state, box)
	var fbox := StyleBoxEmpty.new()
	fbox.content_margin_left = 14
	fbox.content_margin_right = 14
	b.add_theme_stylebox_override("focus", fbox)
	Print.attach_motion(b, use_plate)
	b.pressed.connect(action)
	host.add_child(b)
	return b

static func _apply_obsidian_card_button(b: Button, active := false, crimson := false, quiet := false) -> void:
	var normal := Print.obsidian_card_skin(active, active or crimson, crimson, 20, active and crimson)
	if quiet:
		normal.bg_color = Color("0f100f", 0.90)
		normal.border_color = Color(0.88, 0.85, 0.78, 0.08)
	var hover := Print.obsidian_card_skin(true, active or crimson, crimson, 20, active and crimson)
	var pressed := Print.obsidian_card_skin(true, true, crimson, 20, active and crimson)
	pressed.bg_color = Color("0e0f0e", 0.96)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("focus", hover)

static func tab_style(b: Button, on: bool):
	b.add_theme_stylebox_override("normal", Print.tab_skin(on, false))
	b.add_theme_stylebox_override("hover", Print.tab_skin(on, true))
	b.add_theme_stylebox_override("pressed", Print.tab_skin(true, true))
	b.add_theme_stylebox_override("hover_pressed", Print.tab_skin(true, true))
	b.add_theme_stylebox_override("focus", Print.tab_skin(on, true))
	b.add_theme_color_override("font_color", PAPER if on else MUTED)
	b.add_theme_color_override("font_hover_color", Color("fffaf0") if on else PAPER)

static func label(host: Control, value: String, rect: Rect2, px: int, color := PAPER) -> Label:
	var line := Guide.label(host, value, rect, px, color)
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return line

static func keycap_text(host: Control, value: String, rect: Rect2, px := 14) -> Label:
	var line := Guide.label(host, value, rect, px, KEY_INK)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	line.add_theme_color_override("font_outline_color", Color.TRANSPARENT)
	line.add_theme_constant_override("outline_size", 0)
	return line

static func icon(host: Control, id: String, position_at: Vector2, span: int) -> TextureRect:
	var view := Icons.view(Icons.texture(id), span)
	view.position = position_at
	host.add_child(view)
	return view

func _carved_heading(text_val: String, rect: Rect2, px: int, col := PAPER) -> Label:
	var h := label(self, text_val, rect, px, col)
	h.add_theme_color_override("font_shadow_color", Color(0.01, 0.01, 0.01, 0.88))
	h.add_theme_constant_override("shadow_offset_x", 2)
	h.add_theme_constant_override("shadow_offset_y", 3)
	h.add_theme_color_override("font_outline_color", Color("0b0c0b", 0.94))
	h.add_theme_constant_override("outline_size", 4)
	return h

func title():
	name = "TitleCanvas"
	chrome.title_stage = true
	var specimen := Specimen.new()
	specimen.position = Vector2(504, 143)
	specimen.size = Vector2(895, 596)
	add_child(specimen)
	var heading := _carved_heading("铁颚洞穴", Rect2(64, 156, 470, 132), 86)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var subtitle := label(self, "蜕  壳  录", Rect2(98, 281, 402, 46), 25, GOLD)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_shadow_color", Color(0.01, 0.01, 0.01, 0.82))
	subtitle.add_theme_constant_override("shadow_offset_x", 1)
	subtitle.add_theme_constant_override("shadow_offset_y", 2)
	var mode := label(self, "每 3 分钟迎战首领    ·    活过 30 分钟", Rect2(114,352,370,35),18,PAPER)
	mode.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	button(self, "StartButton", "百节蜕神  ·  生存", Rect2(114, 400, 370, 78),
		game.start_survival, 29, PAPER, "alert")
	button(self, "HuntButton", "猎虫夺器  ·  金牙首猎", Rect2(122, 494, 354, 62), game.start_hunt, 23, GOLD)
	button(self, "HubButton", "经典武器与强化", Rect2(122, 566, 354, 58), game.show_hub, 23)
	button(self, "SkillRangeButton", "经典技能试验场", Rect2(122, 632, 354, 58), game.show_skill_range, 23)
	button(self, "HelpButton", "玩法说明", Rect2(122, 698, 354, 58), game.ui.show_help, 23)
	button(self, "LegacyButton", "旧版四关", Rect2(1055, 791, 146, 54), game.open_legacy_edition, 18, MUTED)
	button(self, "ExitButton", "退出游戏", Rect2(1226, 791, 146, 54), get_tree().quit, 18, MUTED)

func hub(upgrades_first: bool):
	name = "HubCanvas"
	# 仅保留穗暗巢手记一条极薄黑曜底板 + 底部骨枝分隔，顶部页签与铜币读数彻底无框呼吸
	chrome.add_panel(Rect2(84, 94, 1272, 76))
	chrome.add_flourish(Vector2(720, 656), 340.0, 0.78)
	_carved_heading("经典武器", Rect2(84, 20, 224, 62), 40)

	starter_tab = button(self, "StarterTab", "初始武器", Rect2(326, 26, 156, 54), _set_hub_tab.bind(0), 21)
	upgrade_tab = button(self, "UpgradeTab", "永久强化", Rect2(494, 26, 156, 54), _set_hub_tab.bind(1), 21)
	compendium_tab = button(self, "CompendiumTab", "博物手账", Rect2(662, 26, 188, 54), _set_hub_tab.bind(2), 21)

	icon(self, "coin", Vector2(1134, 36), 32)
	wallet = label(self, "", Rect2(1176, 25, 180, 54), 23, GOLD)

	# 穗 · 暗巢互动手记
	icon(self, "sui", Vector2(102, 102), 60)
	label(self, "穗 · 暗巢手记", Rect2(178, 101, 220, 20), 13, GOLD)
	sui_bark_label = label(self, "", Rect2(178, 123, 1018, 40), 15, PAPER)
	sui_bark_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sui_bark_label.clip_text = true
	_refresh_sui_bark()
	button(self, "SuiBarkButton", "交谈 ▸", Rect2(1214, 109, 124, 46), _cycle_sui_bark, 16, GOLD, "panel")

	hub_body = Control.new()
	hub_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hub_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(hub_body)

	# 巡检强度（无框骨墨页签，清爽不堆盒）
	label(self, "巡检强度", Rect2(86, 680, 108, 44), 18, GOLD)
	difficulty_buttons.clear()
	var diff_order: Array = game.save_data.DIFFICULTY_ORDER
	for di in diff_order.size():
		var did: String = str(diff_order[di])
		var dinfo: Dictionary = game.save_data.difficulty_info(did)
		var db := button(self, "Difficulty_" + did, str(dinfo.name), Rect2(200 + di * 124, 677, 114, 50), _select_difficulty.bind(did), 18)
		difficulty_buttons[did] = db
	diff_summary_label = label(self, "", Rect2(716, 680, 640, 44), 16, MUTED)
	diff_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	button(self, "BackButton", "返回首页", Rect2(84, 758, 192, 64), game.show_title, 20, PAPER, "panel")
	equipped = label(self, "", Rect2(296, 758, 730, 64), 18, MUTED)
	equipped.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button(self, "DeployButton", "使用经典武器出战", Rect2(1056, 752, 300, 74), game.start_chapter_1, 25, PAPER, "alert")

	_refresh_difficulty_bar()
	_set_hub_tab(1 if upgrades_first else 0)

func _cycle_sui_bark() -> void:
	sui_bark_index += 1
	_refresh_sui_bark()

func _refresh_sui_bark() -> void:
	if is_instance_valid(sui_bark_label):
		sui_bark_label.text = Story.hub_bark(game.save_data.has_cleared("copper_pit"), sui_bark_index)

func _select_difficulty(diff_id: String) -> void:
	if game.save_data.set_difficulty(diff_id):
		_refresh_difficulty_bar()
		_refresh_hub_summary()

func _refresh_difficulty_bar() -> void:
	var cur_diff: String = str(game.save_data.difficulty)
	for did in difficulty_buttons:
		var db: Button = difficulty_buttons[did]
		tab_style(db, did == cur_diff)
	if is_instance_valid(diff_summary_label):
		diff_summary_label.text = str(game.save_data.difficulty_info(cur_diff).summary)

func _refresh_hub_summary() -> void:
	if is_instance_valid(wallet):
		wallet.text = "%d 铜币" % game.save_data.copper
	if is_instance_valid(compendium_tab):
		compendium_tab.text = "博物手账  %d" % game.save_data.compendium_unlocked_count()
	if is_instance_valid(equipped):
		var current: String = Catalog.FAMILIES[game.save_data.starter_family].starter
		var dinfo: Dictionary = game.save_data.difficulty_info()
		equipped.text = "强度 %s（×%.2f）    初始武器 %s" % [str(dinfo.name), float(dinfo.copper_mult), str(Catalog.weapon_info(current).name)]
		if game.save_data.has_cleared("copper_pit"):
			equipped.text = "第一关已通关    " + equipped.text

func _show_tab(upgrades: bool):
	_set_hub_tab(1 if upgrades else 0)

func _set_hub_tab(index: int) -> void:
	hub_tab_index = clampi(index, 0, 2)
	game.ui._clear(hub_body)
	tab_style(starter_tab, hub_tab_index == 0)
	tab_style(upgrade_tab, hub_tab_index == 1)
	if is_instance_valid(compendium_tab):
		tab_style(compendium_tab, hub_tab_index == 2)
	_refresh_difficulty_bar()
	_refresh_hub_summary()
	if hub_tab_index == 0:
		_starters()
	elif hub_tab_index == 1:
		_upgrades()
	else:
		_compendium()

func _starters():
	label(hub_body, "选一把开局武器，换武器不花铜币。", Rect2(86, 188, 960, 32), 17, MUTED)
	var families := Catalog.FAMILIES.keys()
	for i in families.size():
		var family_id: String = families[i]
		var family: Dictionary = Catalog.FAMILIES[family_id]
		var info := Catalog.weapon_info(family.starter)
		var zshort: String = Catalog.ZONE_META[str(info.get("preferred_zone", "mid"))].short
		var active: bool = game.save_data.starter_family == family_id
		var pos := Vector2(84 + (i % 3) * 432, 230 + (i / 3) * 200)
		var tile := button(hub_body, "Starter_" + family_id, "", Rect2(pos, Vector2(408, 180)), _choose.bind(family_id), 20, PAPER, "obsidian")
		_apply_obsidian_card_button(tile, active, active, false)
		tile.tooltip_text = str(info.desc) + "\n右键 · " + Catalog.active_desc({"id":family.starter})
		icon(tile, family.starter, Vector2(26, 44), 92)
		label(tile, str(info.name), Rect2(138, 17, 246, 36), 23, PAPER)
		label(tile, str(STARTER_EFFECTS.get(family.starter, info.role)), Rect2(138, 58, 246, 32), 16, MUTED)
		label(tile, "右键 · " + Catalog.active_name({"id":family.starter}), Rect2(138, 92, 246, 28), 16, GOLD)
		label(tile, "%s  ·  %s段专精" % [str(family.name), zshort], Rect2(138, 130, 186, 28), 14, GOLD if active else DIM)
		if active:
			var seal := label(tile, "已选", Rect2(310, 130, 74, 28), 15, VERMILION)
			seal.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _choose(id: String):
	if game.save_data.starter_family != id:
		game.save_data.set_starter_family(id)
		_set_hub_tab(0)
		hub_body.get_node("Starter_" + id).grab_focus()

func _upgrades():
	label(hub_body, "点击价格购买强化，以后每局都生效。", Rect2(86, 188, 960, 32), 17, MUTED)
	var icons := {"vitality": "molt_heart", "might": "spine_lance", "bite": "bite", "magnet": "magnet_feelers", "dash": "swift_legs", "reroll": "wings"}
	for i in Catalog.META_UPGRADES.size():
		var item: Dictionary = Catalog.META_UPGRADES[i]
		var rank: int = game.save_data.rank_of(item.id)
		var maxed: bool = rank >= item.max_rank
		var cost := Catalog.upgrade_cost(item.id, rank)
		var can_buy: bool = not maxed and game.save_data.copper >= cost
		var at := Vector2(84 + (i % 2) * 648, 230 + (i / 2) * 134)
		var row_card := UpgradeObsidianRow.new(Rect2(at, Vector2(624, 118)), rank, int(item.max_rank))
		hub_body.add_child(row_card)
		icon(hub_body, icons[item.id], at + Vector2(24, 29), 60)
		label(hub_body, str(item.name), Rect2(at + Vector2(102, 20), Vector2(156, 32)), 21, PAPER)
		label(hub_body, "%d / %d" % [rank, item.max_rank], Rect2(at + Vector2(256, 21), Vector2(58, 30)), 16, GOLD if rank > 0 else DIM)
		var desc := label(hub_body, str(item.desc), Rect2(at + Vector2(102, 58), Vector2(332, 42)), 15, MUTED)
		desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var buy := button(hub_body, "Buy_" + str(item.id), "已满级" if maxed else "%d 铜币" % cost,
			Rect2(at + Vector2(448, 32), Vector2(154, 54)), _buy.bind(item.id), 18, PAPER, "alert" if can_buy else "panel")
		buy.disabled = not can_buy
		if not can_buy and not maxed:
			buy.tooltip_text = "还差 %d 铜币" % (cost - game.save_data.copper)

func _buy(id: String):
	if game.save_data.buy_upgrade(id):
		game.play_sfx("levelup")
		_set_hub_tab(1)
		var purchase := hub_body.get_node("Buy_" + id) as Button
		if not purchase.disabled:
			purchase.grab_focus()
		else:
			upgrade_tab.grab_focus()

func _compendium() -> void:
	for ci in COMP_TABS.size():
		var ctab: Dictionary = COMP_TABS[ci]
		var cid: String = str(ctab.id)
		var entries_all: Array[Dictionary] = Folio.compendium_entries(cid)
		var unlocked_n: int = entries_all.size() if cid == "actives" else game.save_data.compendium_unlocked_count(cid)
		var cb := button(hub_body, "CompCat_" + cid, "%s  %d/%d" % [str(ctab.title), unlocked_n, entries_all.size()],
			Rect2(84 + ci * 198, 186, 186, 48), _switch_comp_cat.bind(cid), 17)
		tab_style(cb, cid == compendium_cat)

	var entries: Array[Dictionary] = Folio.compendium_entries(compendium_cat)
	var per_page := 6
	var total_pages: int = maxi(1, ceili(float(entries.size()) / float(per_page)))
	compendium_page = clampi(compendium_page, 0, total_pages - 1)
	compendium_selected = clampi(compendium_selected, 0, maxi(0, entries.size() - 1))

	if total_pages > 1:
		button(hub_body, "CompPrev", "◂ 上一页", Rect2(666, 594, 102, 40), _turn_comp_page.bind(-1), 16)
		var plbl := label(hub_body, "%d / %d" % [compendium_page + 1, total_pages], Rect2(768, 594, 54, 40), 16, MUTED)
		plbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button(hub_body, "CompNext", "下一页 ▸", Rect2(822, 594, 102, 40), _turn_comp_page.bind(1), 16)

	var start_i: int = compendium_page * per_page
	var end_i: int = mini(entries.size(), start_i + per_page)
	for slot_i in range(start_i, end_i):
		var local_i: int = slot_i - start_i
		var entry: Dictionary = entries[slot_i]
		var eid: String = str(entry.id)
		var unlocked: bool = compendium_cat == "actives" or game.save_data.is_compendium_unlocked(compendium_cat, eid)
		var selected_card: bool = slot_i == compendium_selected
		var cpos := Vector2(84 + (local_i % 2) * 412, 248 + (local_i / 2) * 112)
		var card_btn := button(hub_body, "CompEntry_" + eid, "", Rect2(cpos, Vector2(398, 102)), _pick_comp_entry.bind(slot_i), 18, PAPER, "obsidian")
		_apply_obsidian_card_button(card_btn, selected_card, selected_card and unlocked, not unlocked and not selected_card)
		if unlocked:
			var gtex: AtlasTexture = Folio.compendium_texture(str(entry.icon))
			var gv := Icons.view(gtex, 60)
			gv.position = Vector2(20, 21)
			card_btn.add_child(gv)
			label(card_btn, str(entry.name), Rect2(96, 18, 280, 32), 19, GOLD if selected_card else PAPER)
			label(card_btn, str(entry.tag), Rect2(96, 54, 280, 26), 14, MUTED)
		else:
			label(card_btn, "？？？ · 未收录", Rect2(24, 18, 240, 32), 18, PAPER if selected_card else DIM)
			label(card_btn, "首次收录赏金  +%d 铜币" % int(entry.reward), Rect2(24, 54, 340, 26), 14, Color("b89867"))

	if entries.is_empty():
		return
	var focus_entry: Dictionary = entries[compendium_selected]
	var focus_unlocked: bool = compendium_cat == "actives" or game.save_data.is_compendium_unlocked(compendium_cat, str(focus_entry.id))
	var detail_rect := Rect2(916, 248, 440, 386)
	hub_body.add_child(ObsidianBackdrop.new(detail_rect, not focus_unlocked, true, 138.0))
	if focus_unlocked:
		var ftex: AtlasTexture = Folio.compendium_texture(str(focus_entry.icon))
		var fv := Icons.view(ftex, 92)
		fv.position = detail_rect.position + Vector2(28, 26)
		hub_body.add_child(fv)
		label(hub_body, str(focus_entry.name), Rect2(detail_rect.position + Vector2(136, 26), Vector2(278, 36)), 23, PAPER)
		label(hub_body, str(focus_entry.tag), Rect2(detail_rect.position + Vector2(136, 66), Vector2(278, 26)), 15, GOLD)
		label(hub_body, "滚轮切换  ·  右键朝指针施放" if compendium_cat == "actives" else "已领赏金 +%d 铜币" % int(focus_entry.reward), Rect2(detail_rect.position + Vector2(136, 94), Vector2(278, 24)), 13, JADE)
		var dtext := label(hub_body, str(focus_entry.desc), Rect2(detail_rect.position + Vector2(28, 160), Vector2(384, 200)), 16, MUTED)
		dtext.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		dtext.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		label(hub_body, "未收录手账条目", Rect2(detail_rect.position + Vector2(28, 32), Vector2(384, 36)), 23, GOLD)
		label(hub_body, "%s   ·   赏金 +%d 铜币" % [str(focus_entry.tag), int(focus_entry.reward)],
			Rect2(detail_rect.position + Vector2(28, 76), Vector2(384, 28)), 15, MUTED)
		var ctext := label(hub_body, "寻访线索：\n" + str(focus_entry.clue),
			Rect2(detail_rect.position + Vector2(28, 162), Vector2(384, 198)), 17, PAPER)
		ctext.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		ctext.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _switch_comp_cat(cat_id: String) -> void:
	compendium_cat = cat_id
	compendium_page = 0
	compendium_selected = 0
	_set_hub_tab(2)

func _turn_comp_page(step: int) -> void:
	var entries: Array[Dictionary] = Folio.compendium_entries(compendium_cat)
	var total_pages: int = maxi(1, ceili(float(entries.size()) / 6.0))
	compendium_page = posmod(compendium_page + step, total_pages)
	compendium_selected = compendium_page * 6
	_set_hub_tab(2)

func _pick_comp_entry(idx: int) -> void:
	compendium_selected = idx
	_set_hub_tab(2)

# 说明和撤退确认只暂时遮住原页面。返回时保留背包选择、缩放和焦点。
func open_sheet(page: Control, retreat: bool):
	previous = page
	return_focus = get_viewport().gui_get_focus_owner()
	previous.hide()
	if retreat:
		name = "RetreatConfirm"
		chrome.add_panel(Rect2(304, 188, 832, 476), true, true, true)
		chrome.add_flourish(Vector2(720, 502), 300.0, 0.80)
		icon(self, "coin", Vector2(681, 232), 78)
		var heading := _carved_heading("结束本局，撤回暗巢？", Rect2(320, 336, 800, 68), 38)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var result := label(self, "带回 %d 铜币。本局的武器和被动不会保留。" % game.run.copper_earned,
			Rect2(320, 420, 800, 44), 19, MUTED)
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button(self, "CancelButton", "返回装备", Rect2(452, 540, 248, 64), dismiss, 21, PAPER, "panel").grab_focus()
		button(self, "ConfirmButton", "结束本局", Rect2(740, 540, 248, 64), game.retreat_to_hub, 21, PAPER, "alert")
	else:
		name = "HelpPage"
		_help()

func dismiss():
	previous.show()
	if is_instance_valid(return_focus) and return_focus.is_visible_in_tree():
		return_focus.grab_focus()
	get_parent().remove_child(self)
	queue_free()

func _input(event: InputEvent):
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if previous != null and (key == KEY_ESCAPE or (key == KEY_E and game.pause_open)):
		get_viewport().set_input_as_handled()
		dismiss()
	elif name == &"HubCanvas" and key == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		game.show_title()
	elif name == &"TitleCanvas" and key in [KEY_ENTER, KEY_KP_ENTER] and get_viewport().gui_get_focus_owner() == null:
		get_viewport().set_input_as_handled()
		game.start_survival()

func _help():
	chrome.add_panel(Rect2(96, 144, 1248, 138))
	chrome.add_panel(Rect2(96, 302, 612, 434))
	chrome.add_panel(Rect2(732, 302, 612, 434))
	chrome.add_flourish(Vector2(402, 372), 240.0, 0.66)
	chrome.add_flourish(Vector2(1038, 372), 240.0, 0.66)
	chrome.add_flourish(Vector2(720, 756), 320.0, 0.78)
	_carved_heading("玩法说明", Rect2(96, 52, 360, 72), 42)
	button(self, "BackButton", "返回装备" if game.pause_open else "返回首页", Rect2(1108, 56, 236, 64), dismiss, 20, PAPER, "panel")
	icon(self, "sui", Vector2(122, 163), 100)
	var classic: bool = game.pause_open and game.run != null and game.run.survival == null
	var hunting: bool = not game.pause_open or game.hunt_panel != null
	var arcade: bool=not game.pause_open or (hunting and game.run.survival!=null and game.run.survival.arcade)
	var mode := "百节蜕神" if arcade else ("猎虫夺器" if hunting else "经典武器")
	label(self, "第一关    四柱神兽" if classic else mode+"    ·    活过 30 分钟", Rect2(252, 166, 1010, 40), 24, GOLD)
	var goal := "每 3 分钟首领来袭。两系武器合计达到 4、7、10 级自动突破，同时启用两组。"
	if hunting: goal = "金牙夺器后开始计时，每 3 分钟迎战首领。同套两件 4 级共生，三件 7 级蜕变，10 级并击败过首领后完全变态。"
	if arcade: goal = "选择猎器直接开战，每 3 分钟迎战首领。两件 5 级相邻可嵌合，再接第三件用晶核完成变态。"
	if classic: goal = "武器会自动攻击。打倒四方的守兽，冲碎镇柱，再回中央击败钳姬。"
	label(self,goal,Rect2(252,214,1050,40),19,PAPER)
	_key_list(124, "战斗", [
		[["WASD"], "/ 左键", "移动，避开敌人和红色预警"],
		[["空格"], "", "冲刺，撞碎岩壁和柱心" if classic else "冲刺，穿过预警区或撞碎岩壁"],
		[["右键"], "", "朝指针施放招式，击杀可回血、补盾"],
		[["滚轮"], "", "切换身上武器的招式，每招独立冷却"],
		[["Q"], "", "盘绕身体，清除附近的敌弹"],
		[["1", "2", "3"], "", "选牌或切换武器，按 X 换回金牙" if hunting else "选强化或新武器，主动 3 级解锁新效果"],
	], 556.0)
	_key_list(760, "探索与装备", [
		[["R"], "", "探宝寻路。三箱升武器，王浆加生命上限"] if classic else [["R","M"], "", "声呐探宝，M 查看已探索的矿道"],
		[["T"], "", "切换追踪的镇柱"] if classic else [["C","Tab"], "", "C 查看串联，在图谱中按 Tab 看秘传"] if arcade else [["C","T"], "", "C 查看组合并指定优先项，T 轮换"],
		[["V"], "", "选武器时试装，按 E 切换进化阶段"] if arcade else [["G"], "", "追踪下一只猎物，T 取消追踪"] if hunting else [["F"], "", "与附近的商人交易"],
		[["E", "Esc"], "", "暂停并查看装备，或继续战斗"],
		[["B"], "", "切换战斗光晕"],
		[["F5"], "", "重新读取难度设置"],
	], 556.0)
	label(self, "装备", Rect2(98, 778, 84, 42), 20, GOLD)
	var tips := "点选武器查看操作。拖动换位，叠放同名武器升级。右键取消，滚轮缩放，拖动空白处移动视图。"
	if hunting: tips = "首猎页按 J 单件试装，P 自由试装，V 完全变态试装。专属和异化每层加 1 级，满阶后右键可暴走。"
	if arcade: tips = "按 E 拖动甲节排出连招。5 级自动异化，6 级成为霸主。嵌合后每件武器都能出招，右键释放终末奥义。"
	label(self, tips, Rect2(190, 778, 1154, 42), 18, MUTED)

func _key_list(x: int, heading: String, rows: Array, col_w := 556.0):
	var h := label(self, heading, Rect2(x, 324, col_w, 36), 22, GOLD)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in rows.size():
		var row: Array = rows[i]
		var caps: Array = row[0]
		var note: String = str(row[1])
		var desc_str: String = str(row[2])
		var y := 392 + i * 52
		var cx := float(x)
		for k_str in caps:
			var ks := str(k_str)
			var kw: float = 34.0 if ks.length() <= 1 else (44.0 if ks.length() == 2 else 58.0)
			var krect := Rect2(cx, float(y + 10), kw, 26.0)
			chrome.add_keycap(krect)
			keycap_text(self, ks, krect, 14)
			cx += kw + 6.0
		if not note.is_empty():
			label(self, note, Rect2(cx + 2.0, float(y), 98.0, 46.0), 15, MUTED)
		label(self, desc_str, Rect2(float(x + 172), float(y), col_w - 172.0, 46.0), 17, PAPER)
