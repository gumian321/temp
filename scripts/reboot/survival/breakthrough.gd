extends "res://scripts/reboot/survival/link_slots.gd"
## 每个流派取当前挂在身上的最强一件。断节、收包和重接只改变生效状态，保留冷却与历史最高阶。
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Draft = preload("res://scripts/reboot/reboot_draft.gd")
const FAMILIES := ["bone", "arc", "water", "fire", "venom", "swarm"]
const GROUPS := ["骨刃", "电弧", "潮汐", "熔火", "疫酸", "标本"]
const NAMES := ["穿甲雷枪","霜电锁链","沸潮甲","赤瘟连爆","噬髓虫群","钉骨囚笼"]
const ACTIONS := ["贯穿整列，剥甲并重创首领", "跳向邻近敌人，连锁减速", "震退近敌、消弹并补盾", "点燃密集虫群，追加余爆", "追咬多只敌人，命中回血", "钉住近敌，钳制包围圈"]
const COLORS := [Color("#ffdc93"),Color("#84ddff"),Color("#94edda"),Color("#ff955c"),Color("#c0e888"),Color("#f9bc94")]
const THRESHOLDS := [4, 7, 10]
const INTERVAL := [2.5, 2.35, 5.1, 2.9, 3.8, 3.0]
var levels := [0,0,0,0,0,0]
var gear := ["","","","","",""]
var icons := ["","","","","",""]
var effects: Array[Dictionary] = []
var embers: Array[Dictionary] = []
static func recipe(i: int) -> String:
	return GROUPS[i] + "＋" + GROUPS[(i+1)%6]

func points(i: int) -> int:
	return levels[i] + levels[(i+1)%6]

func names() -> String:
	var labels := PackedStringArray()
	for i in highest.size():
		if highest[i] > 0:
			labels.append(NAMES[i] + " " + str(highest[i]) + "阶")
	return "、".join(labels)

func refresh(run):
	gear.fill("")
	icons.fill("")
	levels.fill(0)
	for seg in run.centipede.segments:
		var g := FAMILIES.find(seg.family)
		if g >= 0 and int(seg.level) > levels[g]:
			levels[g] = int(seg.level)
			gear[g] = Catalog.weapon_display_name(seg)
			icons[g] = seg.id if seg.evolved=="" else seg.evolved
	for i in 6:
		var tier := 0
		if levels[i] and levels[(i+1)%6]:
			tier = THRESHOLDS.bsearch(points(i), false)
		ranks[i] = tier
		if tier > highest[i]:
			highest[i] = tier
			run.announce("组合突破  ·  %s %d 阶   %s" % [NAMES[i], tier, ACTIONS[i]], 3.6)
			run.add_floater(run.centipede.head - Vector2(0,78), NAMES[i] + "  " + str(tier) + "阶", COLORS[i], true)
			run.play_sfx("levelup")
			run.weapons.bursts.append({"pos":run.centipede.head,"radius":142.0,"color":COLORS[i],"life":0.54,"max_life":0.54})
	peak = 6 - highest.count(0)
	_equip()

func recommended() -> int:
	for i in preferred:
		if ranks[i] < 3: return i
	if active_count() == SLOTS and ranks[equipped[0]] == 3 and ranks[equipped[1]] == 3:
		return equipped[0]
	var choice := 0
	var score := -10
	for i in 6:
		var value := points(i) + (9 if levels[i] and levels[(i+1)%6] else 0)
		if ranks[i] == 3:
			value = -1
		if value > score:
			score = value
			choice = i
	return choice

func progress(i: int) -> String:
	if not levels[i] or not levels[(i+1)%6]:
		if not levels[i] and not levels[(i+1)%6]:
			return "需 " + recipe(i)
		return "缺" + GROUPS[i if not levels[i] else (i+1)%6] + "武器"
	var tier: int = ranks[i]
	return "已满阶" if tier == 3 else "%d / %d 级" % [points(i), THRESHOLDS[tier]]

func cycle(run):
	prioritize(((track if track>=0 else recommended())+1)%6)
	run.announce("关注组合  ·  %s   %s   %s" % [NAMES[track],recipe(track),progress(track)], 2.6)

func hint(g: int, future: int) -> String:
	if g < 0:
		return ""
	var best := -1
	var score := -1
	for i in [g, posmod(g-1,6)]:
		if ranks[i] == 3 or future <= levels[g]:
			continue
		var other: int = (i+1)%6 if i == g else i
		var value: int = (20 if i == track else 0) + (10 if levels[other] else 0) + levels[other] + int(i==recommended())
		if value > score:
			score = value
			best = i
	if best < 0:
		return ""
	var other: int = (best+1)%6 if best == g else best
	if levels[other] == 0:
		return "%s ＋ %s  →  %s" % [GROUPS[g], GROUPS[other], NAMES[best]]
	var sum: int = future + levels[other]
	var threshold: int = THRESHOLDS[ranks[best]]
	return "%s  ·  %s" % [NAMES[best], ("突破至 %d 阶" % (ranks[best]+1)) if sum >= threshold else ("合计 %d / %d 级" % [sum,threshold])]

func draft(run, pool: Array[Dictionary], reroll: bool) -> Array[Dictionary]:
	refresh(run)
	var source := pool.duplicate()
	var draw := Draft.draw(run.centipede, pool, reroll)
	var goal := recommended()
	var best := {}
	var score := 0.0
	for card in source:
		if card.kind != "weapon":
			continue
		var g := FAMILIES.find(card.guide.family)
		var future := int(card.guide.cur_level) + 1
		card.guide.breakthrough = hint(g, future)
		if not g in [goal, (goal+1)%6] or future <= levels[g] or ranks[goal] >= 3:
			continue
		var value := 4.0 - float(levels[g]) * 0.4 + randf()
		if value > score:
			score = value
			best = card
	# 每手留一条可推进的合成路线，保留既有蜕变、濒危治疗和重抽的选择空间。
	if not reroll and not best.is_empty() and not best in draw:
		for i in draw.size():
			var c := draw[i]
			if c.kind not in ["evolve", "heal"] and not c.guide.ready:
				draw[i] = best
				break
	return draw

func step(run, dt: float):
	clock = run.elapsed
	if clock >= next_check:
		refresh(run)
		next_check = clock + 0.15
	for j in range(effects.size()-1,-1,-1):
		if clock >= effects[j].until:
			effects.remove_at(j)
	for j in range(embers.size()-1,-1,-1):
		var pulse := embers[j]
		if clock >= pulse.at:
			embers.remove_at(j)
			if 3 in equipped:
				_area(run, pulse.p, pulse.radius, pulse.damage, 3, ranks[3])
	if run.enemy_mgr.enemies.is_empty() or dt <= 0.0:
		return
	for i in equipped:
		var rank: int = ranks[i]
		if rank == 0 or clock < ready[i]:
			continue
		ready[i] = clock + 0.15
		var head: Vector2 = run.centipede.head
		var target := _target(run, head, 320.0 if i in [2,5] else 540.0, i == 0)
		if target.is_empty():
			continue
		casts += 1
		triggered[i] = int(triggered.get(i,0)) + 1
		ready[i] = clock + float(INTERVAL[i]) * (1.0 - 0.12 * (rank-1))
		var factor: float = run.centipede.stats.damage * (1.0 + 0.12 * run.survival.slain)
		var damage := float([0.0,108.0,245.0,510.0][rank]) * factor
		var pos: Vector2 = target.pos
		match i:
			0:
				var dir := head.direction_to(pos)
				if dir.is_zero_approx(): dir = run.centipede.facing
				var end := head + dir * 640.0
				var wall: Dictionary = run.cave.wall_hit(head,end,1.0)
				if not wall.is_empty(): end = wall.position
				_fx(0,head,end,34.0+rank*7.0,0.35)
				for e in run.enemies_along_segment(head,end,26.0+rank*6.0):
					e.armor_shred = maxf(e.armor_shred,2.0+rank*0.3)
					_strike(run,e,damage*(3.2 if e.tier in ["elite","guardian","boss"] else 1.6),head)
			1:
				var anchor := head
				var used := {}
				for j in 4 + 3*rank:
					if target.is_empty(): break
					used[target.uid] = true
					_fx(1,anchor,target.pos,30.0+rank*3,0.28)
					anchor = target.pos
					target.slow_timer = maxf(target.slow_timer,1.7)
					target.slow_factor = minf(float(target.get("slow_factor",1.0)),0.42)
					_strike(run,target,damage*1.45,anchor)
					target = _target(run,anchor,226.0,false,used)
			2:
				var radius := 156.0+32.0*rank
				run.clear_enemy_bullets_in_radius(head,radius)
				run.centipede.add_temp_shield((3.0 + 3.0*rank) * run.hunt.tide.values.global.shield * 0.01)
				_area(run,head,radius,damage,i,rank)
			3:
				var radius := 120.0+28.0*rank
				_area(run,pos,radius,damage*1.35,i,rank)
				embers.append({"p":pos,"at":clock+0.42,"damage":damage*0.85,"radius":radius*1.25})
			4:
				var bites := 0
				for e in run.enemies_in_radius(head,400.0):
					if not _visible(run,head,e): continue
					_fx(4,e.pos,head,24.0+rank*3,0.48)
					_strike(run,e,damage*1.3,head)
					bites += 1
					if bites >= 3+rank: break
				run.centipede.heal(minf(bites,rank+1) * run.hunt.tide.values.global.sustain * 0.01)
			5:
				_area(run,head,184.0+rank*34.0,damage*1.26,i,rank)

func _visible(run, origin: Vector2, e: Dictionary) -> bool:
	return e.hp > 0.0 and not e.get("away",false) and clock >= e.get("ready_at",-1.0) and run.cave.wall_hit(origin,e.pos,1.0).is_empty()

func _target(run, center: Vector2, reach: float, heavy: bool, used := {}) -> Dictionary:
	var best := INF
	var target := {}
	for e in run.enemy_mgr.enemies:
		var d := center.distance_squared_to(e.pos)
		if d > reach*reach or used.has(e.uid): continue
		if heavy and e.tier in ["guardian","boss","elite"]:
			d *= 0.01 if e.tier != "elite" else 0.08
		elif e.has("carapace"):
			d *= 0.5
		if d < best and _visible(run,center,e):
			target = e
			best = d
	return target

func _area(run, pos: Vector2, radius: float, amount: float, i: int, rank: int):
	_fx(i,pos,pos,radius,0.54)
	for e in run.enemies_in_radius(pos,radius):
		if not _visible(run,pos,e): continue
		if i == 5 and e.tier not in ["boss","guardian"]:
			e.pinned_timer = maxf(float(e.pinned_timer),0.65 + 0.30*rank)
		elif i == 3:
			e.burn_s = maxf(float(e.get("burn_s",0.0)),1.6)
			e.burn_dps = maxf(float(e.get("burn_dps",0.0)),amount*0.14)
		_strike(run,e,amount,pos,380.0 if i == 2 else 0.0)

func _fx(i: int, start: Vector2, end: Vector2, span: float, life: float):
	effects.append({"id":i, "a":start, "b":end, "width":span, "until":clock+life, "life":life})
