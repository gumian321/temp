extends "res://scripts/reboot/reboot_menu.gd"
## 只在暂停时查看本局战况和已收到的通讯。极简暗黑骨刻墨绘风（与实战 HUD 统一）：深渊黑曜面板 + 极细骨白发丝边 + 骨枝分隔纹。
const StoryNotes = preload("res://scripts/reboot/reboot_story.gd")
var messages: Array[Dictionary] = []
var note_at := 0
var speaker: Label
var line: Label
var page_number: Label
var portrait: TextureRect

func open(page: Control):
	name = "FieldNotes"
	previous = page
	return_focus = get_viewport().gui_get_focus_owner()
	previous.hide()
	var r = game.run
	var rooms = r.discoveries.hollows

	chrome.add_panel(Rect2(76, 126, 1288, 186))
	chrome.add_panel(Rect2(76, 328, 1288, 186))

	_carved_heading("本局记录", Rect2(78, 38, 320, 68), 39)
	button(self, "CloseNotes", "返回装备", Rect2(1132, 40, 232, 64), dismiss, 20, PAPER, "panel").grab_focus()

	label(self, "探宝所得", Rect2(108, 148, 240, 34), 21, GOLD)
	var benefit: String = r.centipede.treasure.summary()
	if benefit.is_empty():
		benefit = "按 R 看岩层线索，空格冲开裂缝。挖到的强化会保留到本局结束。"
	label(self, benefit, Rect2(108, 194, 1224, 38), 19, PAPER)
	var counts := "矿脉 %d     宝库 %d     宝箱 %d     虫巢 %d     王浆 %d" % [r.discoveries.found, rooms.caches, rooms.boxes, rooms.hives, rooms.hearts]
	label(self, counts, Rect2(108, 244, 1216, 34), 17, MUTED)

	label(self, "战斗与招式", Rect2(108, 350, 435, 34), 21, GOLD)
	var seg: Dictionary = r.actives.selected(r.centipede)
	var stats := "击杀 %d     主动施放 %d 次     已装配 %d 招" % [r.kills, r.actives.casts, r.centipede.active_segments().size()]
	label(self, stats, Rect2(108, 396, 1224, 38), 19, PAPER)
	var tip := "滚轮切换招式，朝指针按右键施放。"
	if not seg.is_empty():
		tip = "当前右键   %s Lv.%d    %s" % [Catalog.active_name(seg), r.centipede.active_rank(seg.id), Catalog.active_desc(seg)]
	label(self, tip, Rect2(108, 446, 1216, 34), 17, MUTED)

	for key in r.flags:
		if str(key).begins_with("story:"):
			for entry in StoryNotes.beat(str(key).trim_prefix("story:")):
				messages.append(entry)
	if messages.is_empty():
		return

	chrome.add_panel(Rect2(76, 530, 1288, 306), true, false, false)
	chrome.add_flourish(Vector2(720, 612), 340.0, 0.72)
	label(self, "洞窟通讯", Rect2(108, 554, 226, 38), 21, GOLD)

	portrait = icon(self, "sui", Vector2(110, 638), 112)
	speaker = label(self, "", Rect2(252, 634, 956, 38), 20, PAPER)
	line = label(self, "", Rect2(252, 682, 1072, 118), 19, PAPER)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	page_number = label(self, "", Rect2(1096, 553, 112, 42), 18, MUTED)
	page_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button(self, "Earlier", "上一条", Rect2(952, 548, 140, 50), _show_line.bind(-1), 18)
	button(self, "Later", "下一条", Rect2(1208, 548, 140, 50), _show_line.bind(1), 18)
	note_at = messages.size() - 1
	_show_line(0)

func _show_line(step: int):
	note_at = posmod(note_at + step, messages.size())
	var info := StoryNotes.speaker(messages[note_at].speaker)
	speaker.text = "%s  ·  %s" % [str(info.name), str(info.title)]
	speaker.add_theme_color_override("font_color", Color(info.color))
	portrait.texture = Icons.texture(info.portrait)
	line.text = messages[note_at].line
	page_number.text = "%d / %d" % [note_at + 1, messages.size()]
