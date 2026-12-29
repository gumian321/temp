extends Control

const Guide = preload("res://scripts/field_guide.gd")
const Progress = preload("res://scripts/rogue/rogue_base_progress.gd")
const MineSave = preload("res://scripts/open_mine/mine_save.gd")
const Boss = preload("res://scripts/rogue/rogue_boss.gd")
const Balance = preload("res://scripts/rogue/rogue_balance.gd")
const ERROR_COLOR = Color("ffad90")

var game
var notice: Label
var mine_to_reset: MineSave

func setup(owner_game, clear_slot: int, message: String, reset_mine: bool = false):
	game = owner_game
	size = Vector2(1440, 900)
	mouse_filter = MOUSE_FILTER_IGNORE
	Guide.page(self)
	if clear_slot > 0 and reset_mine:
		mine_to_reset = game.save_slots.mine_store(clear_slot)
		mine_to_reset.load_world()
		notice = mine_reset_prompt(self, clear_slot, game.show_save_slots, _clear_mine.bind(clear_slot),
			game.save_slots.mine_v5_playtest or game.save_slots.mine_v5_m2 or game.save_slots.mine_v5_m3, _trial_edition())
	elif clear_slot > 0:
		_show_clear(clear_slot)
	else:
		_show_saves(message)

func _show_saves(message: String):
	Guide.label(self, ExpeditionText.text("存档"), Rect2(80, 76, 620, 78), 52)
	Guide.label(self, ExpeditionText.text("想保留旧进度，可以新建存档。"), Rect2(365,91,710,48), 19, Guide.MUTED)
	var create = Guide.button(self, ExpeditionText.text("＋ 新建存档"), Rect2(1106, 86, 254, 58), _create_save, true, 23)
	create.name = "CreateSave"
	Guide.rule(self, Rect2(80, 167, 1280, 1))
	var scroll = ScrollContainer.new()
	scroll.name = "SaveList"
	scroll.position = Vector2(80, 198)
	scroll.size = Vector2(1280, 526)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)
	for slot in game.save_slots.slot_ids():
		var row = _save_row(list, slot)
		if row != null and slot == game.save_slots.active_slot:
			scroll.ensure_control_visible.call_deferred(row)
	Guide.rule(self, Rect2(80, 756, 1280, 1))
	var back = Guide.button(self, ExpeditionText.text("← 返回首页"), Rect2(80, 779, 240, 58), game.show_menu, false, 22)
	back.name = "BackFromSaves"
	notice = Guide.label(self, message, Rect2(350, 786, 1010, 43), 20, Guide.PAPER)
	notice.name = "SaveStatus"
	Guide.UI.focus_if_live.call_deferred(weakref(create))

func _save_row(list: VBoxContainer, slot: int) -> Panel:
	var progress: Progress = game.save_slots.open_slot(slot, false)
	if progress == null: return null
	var active: bool = slot == game.save_slots.active_slot
	var row = Panel.new()
	row.name = "SaveSlot_%d" % slot
	row.custom_minimum_size.y = 94
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var style = Guide.skin(active)
	style.bg_color = Color("272624") if active else Color("20211e")
	row.add_theme_stylebox_override("panel", style)
	list.add_child(row)
	Guide.label(row, ExpeditionText.text("存档 %d") % slot, Rect2(24,8,245,46), 28)
	var explored: bool = game.save_slots.mine_store(slot).has_progress()
	Guide.label(row, ExpeditionText.text("有矿区进度" if explored else "矿区尚未探索"), Rect2(26,53,239,29), 16, Guide.MUTED).name = "MineStatus"
	var edition := _trial_edition()
	var summary = Guide.label(row, ExpeditionText.text("V11 %s · 独立试玩") % edition if not edition.is_empty() else _chapter_summary(progress), Rect2(273, 7, 380, 40), 21,
		Guide.PAPER if progress.readable else ERROR_COLOR)
	summary.name = "SlotSummary"
	if progress.readable and edition.is_empty():
		Guide.label(row, ExpeditionText.text("%d %s  ·  随身 %d 件") % [progress.gold, game.campaign_currency_ui().name, _carried_count(progress.current_loadout())],
			Rect2(273, 48, 380, 33), 17, Guide.MUTED)
	var use = Guide.button(row, ExpeditionText.text("使用中") if active else ExpeditionText.text("切换"), Rect2(669, 22, 146, 50), _switch_save.bind(slot), false, 20)
	use.name = "UseSave_%d" % slot
	use.disabled = active or not progress.readable
	var mine = Guide.button(row, ExpeditionText.text("重开矿区"), Rect2(832,22,196,50), game.show_save_slots.bind(slot, "", true), false, 19)
	mine.name = "ClearMine_%d" % slot
	mine.disabled = not explored
	if not edition.is_empty(): return row
	var clear_button = Guide.button(row, ExpeditionText.text("重置战役"), Rect2(1046,22,198,50), game.show_save_slots.bind(slot), false, 19)
	clear_button.name = "ClearSave_%d" % slot
	return row

func _chapter_summary(progress: Progress) -> String:
	if not progress.readable: return ExpeditionText.text("读取失败")
	var checkpoint = progress.stage_checkpoint.get("stage", -1)
	if checkpoint is int and checkpoint in range(1, Boss.TITLES.size()): return ExpeditionText.text("可继续第 %d 关") % (checkpoint + 1)
	for stage in range(Boss.TITLES.size() - 1, -1, -1):
		for intensity in Balance.CAMPAIGN_INTENSITIES.size():
			if progress.best_stage_score(stage, intensity) > 0: return ExpeditionText.text("已通关第 %d 关") % (stage + 1)
	return ExpeditionText.text("第 1 关待出击")

func _carried_count(loadout: Dictionary) -> int:
	var count = 0
	for key in ["organs", "passives", "reserve"]:
		var items = loadout.get(key, [])
		if items is Array: count += items.size()
	return count

func _show_clear(slot: int):
	notice = _confirmation_card(self, ExpeditionText.text("重置存档 %d 的战役？") % slot,
		ExpeditionText.text("将重置这个存档的关卡进度、评分、装备、%s和基地强化。") % game.campaign_currency_ui().name,
		ExpeditionText.text("确认清空"), game.show_save_slots, _clear_save.bind(slot))

func _trial_edition() -> String:
	if game.save_slots.mine_v11_p4: return "P4"
	if game.save_slots.mine_v11_p3: return "P3"
	if game.save_slots.mine_v11_p2: return "P2"
	return "P1" if game.save_slots.mine_v11_p1 else ""

static func mine_reset_prompt(parent: Control, slot: int, on_cancel: Callable, on_confirm: Callable, playtest := false, trial := "") -> Label:
	var title := "重开存档 %d 的 V5 矿区试玩？" if playtest else "重开存档 %d 的矿区？"
	var detail := "清空本槽的 V5 试玩进度，从井口营地重新开始。" if playtest \
		else "清空两张矿图、委托、装备和物资，从井口营地重新开始。四关战役进度会保留。"
	if not trial.is_empty():
		title = "重开存档 %d 的 V11 " + trial + " 试玩？"
		detail = "清空此槽的矿图、装备和天赋，从井口营地重新开始。"
	return _confirmation_card(parent, ExpeditionText.text(title) % slot, ExpeditionText.text(detail),
		ExpeditionText.text("确认重开"), on_cancel, on_confirm)

static func mine_start_prompt(parent: Control, on_cancel: Callable, on_confirm: Callable, release_playtest: bool):
	var title := "开启 V5 矿区试玩？" if release_playtest else "从头开启 V5 M2 试玩？"
	var detail := "确认后会备份本槽的旧矿区存档，并从井口营地开启独立试玩。" if release_playtest \
		else "旧铜矿采用新布局。确认后会备份 M1 试玩档，并开启独立的 M2 存档。"
	_confirmation_card(parent, ExpeditionText.text(title), ExpeditionText.text(detail),
		ExpeditionText.text("开启试玩"), on_cancel, on_confirm)

static func act1_start_prompt(parent: Control, on_cancel: Callable, on_confirm: Callable):
	_confirmation_card(parent,ExpeditionText.text("开启 V11 第一幕试玩？"),
		ExpeditionText.text("同槽有旧矿区进度。确认后会先校验并备份旧档，再从浅层试掘坑开启独立新档。"),
		ExpeditionText.text("开启试玩"),on_cancel,on_confirm)

static func _confirmation_card(parent: Control, title: String, detail: String, confirm_text: String, on_cancel: Callable, on_confirm: Callable) -> Label:
	var card = Panel.new()
	card.position = Vector2(313, 264)
	card.size = Vector2(814, 340)
	card.add_theme_stylebox_override("panel", Guide.UI.flat_style(Color("20211e"), Guide.FAINT, 0))
	parent.add_child(card)
	Guide.label(card, title, Rect2(40,38,734,74), 35).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Guide.label(card, detail, Rect2(42, 114, 730, 70), 20, Guide.MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Guide.rule(card, Rect2(40, 192, 734, 1))
	var cancel = Guide.button(card, ExpeditionText.text("取消"), Rect2(40, 218, 211, 58), on_cancel, false, 22)
	cancel.name = "CancelSaveClear"
	var confirm = Guide.button(card, confirm_text, Rect2(564, 218, 210, 58), on_confirm, false, 22)
	confirm.name = "ConfirmSaveClear"
	confirm.add_theme_color_override("font_color", ERROR_COLOR)
	var status = Guide.label(card, "", Rect2(40, 289, 734, 32), 18, ERROR_COLOR)
	status.name = "SaveClearStatus"
	Guide.UI.focus_if_live.call_deferred(weakref(cancel))
	return status

func _create_save():
	var slot: int = game.save_slots.create_slot()
	if slot == 0:
		_show_error(ExpeditionText.text("新建存档失败，请重试。"))
		return
	if game.activate_save_slot(slot):
		game.show_save_slots(0, ExpeditionText.text("已新建并切换到存档 %d。") % slot)
	else:
		game.show_save_slots(0, ExpeditionText.text("存档 %d 已新建。请点击「切换」重试。") % slot)

func _switch_save(slot: int):
	if game.activate_save_slot(slot):
		game.show_save_slots(0, ExpeditionText.text("已切换到存档 %d。") % slot)
	else:
		_show_error(ExpeditionText.text("切换失败，请重试。"))

func _clear_save(slot: int):
	if game.clear_save_slot(slot):
		game.show_save_slots(0, ExpeditionText.text("存档 %d 的战役已重置。") % slot)
	else:
		_show_error(ExpeditionText.text("清空失败，请重试。"))

func _clear_mine(slot: int):
	if game.screen != "mine_clear": return
	if mine_to_reset.reset_world():
		game.show_save_slots(0, ExpeditionText.text("存档 %d 的矿区已重置。") % slot)
	else:
		_show_error(ExpeditionText.text(mine_to_reset.problem))

func _show_error(text: String):
	notice.text = text
	notice.add_theme_color_override("font_color", ERROR_COLOR)
