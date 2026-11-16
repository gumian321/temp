extends RefCounted
## A field report: paper typography, engraved rating seal and a staged tally.
const UI = preload("res://scripts/game_ui.gd")
const Guide = preload("res://scripts/field_guide.gd")
const Motion = preload("res://scripts/ui_motion.gd")

static func text(parent: Control, value: String, rect: Rect2, px: int = 24, color: Color = Guide.PAPER, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label = Guide.label(parent, value, rect, px, color)
	label.horizontal_alignment = align; label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.tooltip_text = value
	return label

static func build(game, rows: Array, expedition: Dictionary = {}) -> Control:
	var root = Control.new(); root.name = "ResultScreen"; root.size = Vector2(1440, 900)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE; game.panel.add_child(root); Guide.page(root)
	var cave_swarm=not expedition.is_empty()
	var result:Dictionary=expedition if cave_swarm else game.run.result
	var grade = str(result.grade)
	var won: bool = bool(expedition.won) if cave_swarm else game.run.won
	var animate:bool=cave_swarm or game.compact_world==null
	root.set_meta("grade", grade)
	text(root, "FIELD NOTES   /   AFTER ACTION", Rect2(74, 24, 700, 30), 15, Guide.MUTED)
	text(root, "CENTIPEDE     /     VOL. 01", Rect2(1000, 24, 368, 30), 15, Guide.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	Guide.rule(root, Rect2(72, 61, 1296, 1))
	var heading = text(root, game.db.ui("EXPEDITION COMPLETE" if won else "EXPEDITION ENDED", "远征完成" if won else "远征结束"), Rect2(78, 94, 1060, 86), 49 if won else 52)
	Motion.tag(heading, 0, Vector2(0, 18), .5)
	text(root, game.db.ui("SURVIVED / 01" if won else "RECORDED / 01", "生还 / 01" if won else "归档 / 01"), Rect2(1136, 131, 228, 32), 18, Guide.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
	Guide.rule(root, Rect2(72, 200, 1296, 1))
	Guide.rule(root, Rect2(536, 230, 1, 514), Color(Guide.PAPER, .16))

	var seal = RankSeal.new(); seal.name = "RankSeal"; seal.position = Vector2(78, 224); seal.size = Vector2(428, 280)
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE; Motion.skip(seal); root.add_child(seal)
	if animate:
		var drawing = Motion.animation(seal)
		drawing.tween_property(seal, "progress", 1.0, .9).set_delay(.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:seal.progress=1.0
	var badge = Control.new(); badge.name = "RankBadge"; badge.position = seal.position; badge.size = seal.size
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE; badge.tooltip_text = grade; badge.set_meta("grade", grade); root.add_child(badge)
	var px = 118
	var face = UI.font()
	while face.get_string_size(grade, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 362 and px > 40: px -= 1
	var widths: Array[float] = []; var total = 0.0
	for key in grade:
		var width = face.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px * .68) if key in ["+", "-"] else px).x
		widths.append(width); total += width
	var x = (badge.size.x - total) * .5
	for i in grade.length():
		var key = grade[i]
		var glyph = text(badge, key, Rect2(x, 48, widths[i], 168), int(px * .68) if key in ["+", "-"] else px)
		glyph.name = "Glyph" + str(i); glyph.set_meta("glyph", key); x += widths[i]
	Motion.tag(badge, 3.1, Vector2.ZERO, .6)
	if animate:
		badge.pivot_offset = badge.size * .5; badge.scale = Vector2.ONE * .96
		Motion.animation(badge).tween_property(badge, "scale", Vector2.ONE, .6).set_delay(.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	text(root, "战斗结果" if cave_swarm else game.db.ui("FIELD RATING", "战斗评级"), Rect2(80, 510, 424, 36), 17, Guide.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	Guide.rule(root, Rect2(104, 565, 376, 1), Color(Guide.PAPER, .15))
	Motion.tag(text(root, "击败敌虫" if cave_swarm else game.db.ui("TOTAL SCORE", "总评分"), Rect2(80, 584, 424, 32), 18, Guide.MUTED), 4, Vector2.ZERO)
	var score = text(root, str(result.score), Rect2(76, 618, 430, 76), 54); score.name = "Score"
	Motion.tag(score, 4, Vector2.ZERO)
	if animate:Motion.count(score, int(result.score), "", .28, .92)
	var seconds = int(result.get("time", 0))
	var summary= "用时 %02d:%02d" % [seconds/60, seconds%60] if cave_swarm else game.db.ui("TIME %02d:%02d   /   DEFEATED %d", "用时 %02d:%02d   /   击败 %d") % [seconds / 60, seconds % 60, int(result.get("kills", 0))]
	text(root, summary, Rect2(80, 707, 424, 32), 18, Guide.MUTED).name = "RunSummary"

	var gold = result.get("gold", false)
	var reward_title = ("本局剩余金币" if gold else "本局剩余矿石") if cave_swarm else game.db.ui("EVOLUTION POINTS EARNED", "获得进化点")
	if expedition.get("bank_gold", false): reward_title = "可带回基地的金币"
	text(root, reward_title, Rect2(584, 230, 760, 32), 18, Guide.MUTED)
	UI.icon(root, ("gold_coin" if gold else "scrap") if cave_swarm else "currency", Vector2(584, 281), 40)
	var prefix="" if cave_swarm else "+"
	var reward = text(root, prefix + str(result.meta), Rect2(643, 267, 370, 70), 50)
	reward.name = "MetaReward"; Motion.tag(reward, 5, Vector2(0, 10))
	if animate:Motion.count(reward, int(result.meta), prefix, .4, .8)
	var payout: Dictionary = result.get("reward_breakdown", {})
	var note = text(root, "" if cave_swarm else game.db.ui("SURVIVAL / COMBAT / CLEAR", "存活 / 战斗 / 通关"), Rect2(1018, 299, 342, 30), 16, Guide.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	note.name = "RewardSummary"
	if expedition.get("bank_gold", false): note.text = "返回基地或重新出击时存入"
	if not payout.is_empty():
		var detail = game.db.ui("Survival +%d · Combat +%d · Bosses +%d\nRating +%d · Victory +%d · First clear +%d\nTime budget %d · Earned %d", "存活 +%d · 战斗 +%d · 首领 +%d\n评级 +%d · 通关 +%d · 首通 +%d\n本局收益上限 %d · 实得 %d") % [payout.time, payout.combat, payout.bosses, payout.rating, payout.victory, payout.first_clear, payout.cap, payout.total]
		reward.tooltip_text = detail; reward.mouse_filter = Control.MOUSE_FILTER_STOP
		note.tooltip_text = detail; note.mouse_filter = Control.MOUSE_FILTER_STOP
		if payout.capped: note.text = game.db.ui("TIME BUDGET REACHED · DETAILS", "已达本局收益上限 · 明细")
	Guide.rule(root, Rect2(584, 359, 778, 1))
	text(root, "远征明细" if cave_swarm else game.db.ui("SCORE BREAKDOWN", "评分明细"), Rect2(584, 377, 600, 34), 18, Guide.MUTED)
	text(root, "数量" if cave_swarm else game.db.ui("POINTS", "积分"), Rect2(1212, 377, 148, 34), 16, Guide.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	var pitch = minf(47, 306.0 / maxf(rows.size(), 1))
	var row_px = 21 if rows.size() <= 7 else 17
	for i in rows.size():
		var row = Control.new(); row.name = "Breakdown" + str(i)
		row.position = Vector2(584, 426 + i * pitch); row.size = Vector2(778, pitch)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(row)
		row.set_meta("value", int(rows[i].value)); row.set_meta("title", str(rows[i].title))
		text(row, str(rows[i].title), Rect2(0, 0, 518, pitch - 5), row_px).name = "Title"
		text(row, str(rows[i].value), Rect2(534, 0, 244, pitch - 5), row_px, Guide.PAPER, HORIZONTAL_ALIGNMENT_RIGHT).name = "Value"
		Guide.rule(row, Rect2(0, pitch - 1, 778, 1), Color(Guide.PAPER, .13))
		Motion.tag(row, 6 + i * .65, Vector2(0, 9), .38)
	if rows.is_empty(): text(root, game.db.ui("NO SCORE THIS RUN", "本次未获得评分"), Rect2(584, 448, 778, 50), 24, Guide.MUTED)
	Guide.rule(root, Rect2(72, 769, 1296, 1))
	var base = Guide.button(root, game.db.ui("←  BASE", "←  返回基地"), Rect2(80, 790, 266, 62), game.show_menu, false, 23)
	base.name = "BaseButton"; Motion.tag(base, 10, Vector2(0, 8))
	if cave_swarm:
		if won:
			var endless=Guide.button(root,"继续无尽虫潮",Rect2(788, 790, 256, 62),game.continue_endless,false,22)
			endless.name="EndlessButton";Motion.tag(endless,10.4,Vector2(0,8))
	else:
		var evolve = Guide.button(root, game.db.ui("EVOLVE", "继续进化"), Rect2(788, 790, 256, 62), game.show_lab, false, 24)
		evolve.name = "EvolveButton"; Motion.tag(evolve, 10.4, Vector2(0, 8))
	var again = Guide.button(root, game.db.ui("DEPLOY  →", "再次出击  →"), Rect2(1072, 790, 290, 62), game.begin_run, true, 25)
	again.name = "AgainButton"; Motion.tag(again, 10.8, Vector2(0, 8))
	return root

class RankSeal extends Control:
	var progress = 0.0:
		set(value): progress = value; queue_redraw()
	func _draw():
		if progress <= .001: return
		var at = size * .5
		var tint = Color(Guide.PAPER, .25)
		draw_arc(at, 124, -PI * .5, -PI * .5 + TAU * progress, 96, tint, 1, true)
		draw_arc(at, 115, .38, .38 + PI * .72 * progress, 40, Color(Guide.PAPER, .12), 1, true)
		draw_arc(at, 115, PI + .38, PI + .38 + PI * .72 * progress, 40, Color(Guide.PAPER, .12), 1, true)
		for i in int(48 * progress):
			var axis = Vector2.from_angle(i * TAU / 48 - PI * .5)
			draw_line(at + axis * 130, at + axis * (138 if i % 4 == 0 else 133), Color(Guide.PAPER, .32 if i % 4 == 0 else .14), 1, true)
		for side in [-1, 1]:
			var point = at + Vector2(side * 185, 0)
			draw_line(point - Vector2(10, 0), point + Vector2(10, 0), tint, 1)
			draw_line(point - Vector2(0, 4), point + Vector2(0, 4), tint, 1)
		draw_circle(at + Vector2(0, -124), 3, Color(Guide.ACCENT, progress))
