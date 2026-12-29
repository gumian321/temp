extends Control

const Guide = preload("res://scripts/field_guide.gd")
const Progress = preload("res://scripts/rogue/rogue_base_progress.gd")
const Boss = preload("res://scripts/rogue/rogue_boss.gd")
const Balance = preload("res://scripts/rogue/rogue_balance.gd")
const ERROR_COLOR = Color("ffad90")

var game
var notice: Label

func setup(owner_game, clear_slot: int, message: String):
	game = owner_game
	size = Vector2(1440, 900)
	mouse_filter = MOUSE_FILTER_IGNORE
	Guide.page(self)
	if clear_slot > 0:
		_show_clear(clear_slot)
	else:
		_show_saves(message)

func _show_saves(message: String):
	Guide.label(self, ExpeditionText.text("存档"), Rect2(80, 76, 620, 78), 52)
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
	Guide.label(row, ExpeditionText.text("存档 %d") % slot, Rect2(24, 21, 245, 52), 28)
	var summary = Guide.label(row, _chapter_summary(progress), Rect2(273, 22, 290, 50), 21,
		Guide.PAPER if progress.readable else ERROR_COLOR)
	summary.name = "SlotSummary"
	if progress.readable:
		Guide.label(row, ExpeditionText.text("%d %s  ·  随身 %d 件") % [progress.gold, game.campaign_currency_ui().name, _carried_count(progress.current_loadout())],
			Rect2(570, 22, 316, 50), 19, Guide.MUTED)
	var use = Guide.button(row, ExpeditionText.text("使用中") if active else ExpeditionText.text("切换"), Rect2(895, 22, 154, 50), _switch_save.bind(slot), false, 20)
	use.name = "UseSave_%d" % slot
	use.disabled = active or not progress.readable
	var clear_button = Guide.button(row, ExpeditionText.text("清空"), Rect2(1071, 22, 157, 50), game.show_save_slots.bind(slot), false, 20)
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
	var card = Panel.new()
	card.position = Vector2(313, 264)
	card.size = Vector2(814, 340)
	card.add_theme_stylebox_override("panel", Guide.UI.flat_style(Color("20211e"), Guide.FAINT, 0))
	add_child(card)
	Guide.label(card, ExpeditionText.text("清空存档 %d？") % slot, Rect2(40, 38, 734, 74), 42)
	Guide.label(card, ExpeditionText.text("将重置这个存档的关卡进度、评分、装备、%s和基地强化。") % game.campaign_currency_ui().name,
		Rect2(42, 114, 730, 70), 20, Guide.MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Guide.rule(card, Rect2(40, 192, 734, 1))
	var cancel = Guide.button(card, ExpeditionText.text("取消"), Rect2(40, 218, 211, 58), game.show_save_slots, false, 22)
	cancel.name = "CancelSaveClear"
	var confirm = Guide.button(card, ExpeditionText.text("确认清空"), Rect2(564, 218, 210, 58), _clear_save.bind(slot), false, 22)
	confirm.name = "ConfirmSaveClear"
	confirm.add_theme_color_override("font_color", ERROR_COLOR)
	notice = Guide.label(card, "", Rect2(40, 289, 734, 32), 18, ERROR_COLOR)
	notice.name = "SaveClearStatus"
	Guide.UI.focus_if_live.call_deferred(weakref(cancel))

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
		game.show_save_slots(0, ExpeditionText.text("存档 %d 已清空。") % slot)
	else:
		_show_error(ExpeditionText.text("清空失败，请重试。"))

func _show_error(text: String):
	notice.text = text
	notice.add_theme_color_override("font_color", ERROR_COLOR)
