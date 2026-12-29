extends RefCounted
## 密封空腔与真实凿痕相交才会漏风。远射只能打穿壳，虫头到达缺口时才塌开。
## 宝库的抛落物独立记账，共用五种掉落的绘制批次，避免与满场经验互相挤掉。
const Layout = preload("res://scripts/reboot/reboot_hollow_layout.gd")
const Brood = preload("res://scripts/reboot/reboot_hollow_brood.gd")
const Treasure = preload("res://scripts/reboot/reboot_treasure.gd")
const GOLD := Color("#ffd887")
const RUST := Color("#ff8464")
const ECHO := Color("#e8dcc4")
const REPORT_LIFE := 2.52
const REVEAL := 0.20
var rooms: Array[Dictionary] = []
var candidates := {}
var pending: Array[Dictionary] = []
var opened: Array[Dictionary] = []
var drops: Array[Dictionary] = []
var caches := 0
var hives := 0
var boxes := 0
var hearts := 0
var last := {}
var _recent_cut := {}
var _rng := RandomNumberGenerator.new()
var _last_step := 0.0

func occupied(p: Vector2) -> bool:
	for room in rooms:
		if p.distance_squared_to(room.pos) < (220.0 + 228.0 * float(room.scale)) ** 2:
			return true
		if p.distance_squared_to(room.mouth) < 244.0 ** 2:
			return true
	return false

func reset(cave):
	rooms.clear()
	candidates.clear()
	pending.clear()
	opened.clear()
	drops.clear()
	last = {}
	_recent_cut = {}
	caches = 0
	hives = 0
	boxes = 0
	hearts = 0
	_last_step = 0.0
	Layout.populate(cave, rooms)
	for room in rooms:
		var p: Vector2 = room.pos
		var pad: Vector2 = Vector2.ONE * (float(room.depth) + cave.CELL)
		var low: Vector2i = cave.chunk_id(Vector2i(((p - pad) / cave.CELL).floor()))
		var high: Vector2i = cave.chunk_id(Vector2i(((p + pad) / cave.CELL).floor()))
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var key := Vector2i(x, y)
				if not candidates.has(key):
					candidates[key] = []
				candidates[key].append(room)

func clear_arena():
	# 破四柱扩场不能免费拆库，也不能让一窝虫在首领出场时无预警地孵化。
	for room in rooms:
		if not room.opened and Vector2(room.pos).length_squared() < 900.0 ** 2:
			room.retired = true
	for i in range(pending.size() - 1, -1, -1):
		if pending[i].retired:
			pending.remove_at(i)

func excavated(cave, cells: Array, seconds: float):
	if candidates.is_empty():
		return
	for block: Dictionary in cells:
		var cell: Vector2i = block.cell
		var key: Vector2i = cave.chunk_id(cell)
		if not candidates.has(key):
			continue
		var pos: Vector2 = cave.cell_center(cell)
		for room: Dictionary in candidates[key]:
			if room.opened or room.retired:
				continue
			var gap := pos.distance_to(room.pos)
			if gap < float(room.gap):
				room.hit = seconds
				room.gap = gap
				room.face = pos
				_recent_cut = room
			if gap <= Layout.INNER_RADIUS * float(room.scale):
				if room.cracks.is_empty():
					pending.append(room)
				room.cracks.append(pos)

func step(run):
	var t: float = run.elapsed
	var head: Vector2 = run.centipede.head
	if not _recent_cut.is_empty():
		var at_mouth: bool = (run.centipede.is_dashing() or run.centipede.was_dashing) and head.distance_squared_to(_recent_cut.mouth) < 105.0 ** 2
		if at_mouth or head.distance_squared_to(_recent_cut.face) < 146.0 ** 2:
			run.next_choice_at = maxf(run.next_choice_at, _recent_cut.hit + 0.64)
		_recent_cut = {}
	for i in range(pending.size() - 1, -1, -1):
		var room := pending[i]
		if head.distance_squared_to(room.pos) > (Layout.INNER_RADIUS * room.scale + Layout.REACH) ** 2:
			continue
		var at := _entry(run.cave, head, room.cracks)
		if not at.is_finite():
			continue
		pending.remove_at(i)
		room.cracks = PackedVector2Array()
		_open(run, room, at, head)
		break
	for room in opened:
		if room.finished:
			continue
		if room.hive:
			Brood.step(run, room)
			if last.get("nest", -1) == room.id and t - last.when < REPORT_LIFE:
				if room.nectar.is_finite():
					last.text = "冲进巢底取王浆"
				elif room.hatched > 0:
					last.text = "让开洞口，等虫群冲出"
			if room.nectar.is_finite() and head.distance_squared_to(room.nectar) <= 63.0 ** 2 and run.cave.wall_hit(head, room.nectar, 0).is_empty():
				_feed(run, room)
		elif t >= room.when + REVEAL and head.distance_squared_to(room.pos) < 258.0 ** 2:
			_open_boxes(run, room, head)
	if not drops.is_empty():
		_collect(run, head, t)

static func _entry(cave, head: Vector2, cracks: PackedVector2Array) -> Vector2:
	var best := Vector2.INF
	var nearest := Layout.REACH * Layout.REACH
	for p in cracks:
		var d := head.distance_squared_to(p)
		if d <= nearest and cave.wall_hit(head, p, 0.0).is_empty():
			nearest = d
			best = p
	return best

func _open(run, room: Dictionary, entry: Vector2, head: Vector2):
	room.opened = true
	room.when = run.elapsed
	opened.append(room)
	Layout.breach(run.cave, room, entry, head)
	var inward := Vector2(room.entrance).direction_to(room.pos)
	var side := inward.orthogonal()
	_rng.seed = room.seed
	run.shake(0.52)
	run.play_sfx("rock")
	if room.hive:
		hives += 1
		if run.has_method("_unlock_compendium"):
			run._unlock_compendium("discoveries", "hive")
		Brood.start(run, room, inward, side, _rng)
		if room.quota > 0:
			_report(run, "虫巢王浆  ·  生命上限 +%d" % Treasure.NECTAR, "卵要裂了，快让开！", RUST)
			last.nest = room.id
			# 最晚一批虫破壳前不打断闪避和反冲。只推迟下一次选牌，经验照常入账。
			run.next_choice_at = maxf(run.next_choice_at, run.elapsed + Brood.CLOSE_AT + 0.35)
		else:
			_report(run, "王浆  ·  生命上限 +%d" % Treasure.NECTAR, "到巢底领取", GOLD)
	else:
		caches += 1
		if run.has_method("_unlock_compendium"):
			run._unlock_compendium("discoveries", "cache")
		_stock(run, room, inward, side)
		_vault_report(run, room)

func _vault_report(run, room: Dictionary):
	_report(run, "开箱 %d/3  ·  %s" % [room.taken, Treasure.vault_hint(run.centipede)],
		"靠近开箱，第三箱直接强化", GOLD)

func _report(run, title: String, subtitle: String, tint: Color):
	var appeared: float = run.elapsed
	if not last.is_empty() and run.elapsed - last.when < 2.15:
		appeared = last.appeared
	last = {"title": title, "text": subtitle, "tint": tint, "when": run.elapsed, "appeared": appeared}
	run.next_choice_at = maxf(run.next_choice_at, run.elapsed + REPORT_LIFE)

func _stock(run, room: Dictionary, axis: Vector2, side: Vector2):
	var p: Vector2 = room.pos
	var scale: float = room.scale
	# 三处窖藏错开摆在不同凹室。大箱在深处，普通吸附只能捡到散落的财物。
	for offset in [Vector2(-106, -20), Vector2(108, -4), Vector2(-6, 100)]:
		var at: Vector2 = p + (side * offset.x + axis * offset.y) * scale
		room.pieces.append({"pos": at, "opened": false, "when": -100.0, "phase": _rng.randf_range(0, 5)})
	var count := 21 if scale < 0.9 else 33
	var placed := PackedVector2Array()
	# 排布疏密不一的金币堆，在开口处留一小串伸进洞里的晶石。
	for i in count:
		var aim := p
		for attempt in 20:
			var delta := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * Vector2(180, 138) * scale
			aim = p + delta
			if i < 4:
				aim = p - axis * (125.0 - 33.0 * i) * scale + side * sin(i * 2.8) * 12.0
			var free := true
			for box in room.pieces:
				if aim.distance_squared_to(box.pos) < (41.0 * scale) ** 2:
					free = false
			for other in placed:
				if aim.distance_squared_to(other) < 22.0 ** 2:
					free = false
			if free or i < 4:
				break
		placed.append(aim)
		var crystal := i % 7 == 3
		var start: Vector2 = aim.lerp(p, 0.17)
		_drop(run, start, aim, 0 if crystal else _rng.randi_range(1, 2), 13 if crystal else 0, 0.07 + 0.012 * i, false)

func _drop(run, start: Vector2, end: Vector2, copper: int, xp: int, delay: float, chase: bool):
	var value := roundi(float(copper) * float(run.centipede.stats.get("copper_bonus", 1.0)))
	drops.append({"pos": start, "from": start, "to": end, "copper": value, "xp": xp, "heal": 0,
		"born": run.elapsed + delay, "bob": _rng.randf_range(0, TAU), "go": chase, "settled": false,
		"duration": _rng.randf_range(0.28, 0.47), "lift": _rng.randf_range(20, 54) if chase else _rng.randf_range(6, 20)})

func _open_boxes(run, room: Dictionary, head: Vector2):
	for i in room.pieces.size():
		var box: Dictionary = room.pieces[i]
		var p: Vector2 = box.pos
		if box.opened or head.distance_squared_to(p) > (55.0 if room.scale < 0.9 else 67.0) ** 2:
			continue
		if not run.cave.wall_hit(head, p, 0.0).is_empty():
			continue
		box.opened = true
		box.when = run.elapsed
		room.taken += 1
		boxes += 1
		run.play_sfx("chest")
		_rng.seed = int(room.seed) ^ (137 * (i + 1))
		# 宝箱掀盖时，宝物从箱口跃出再飞向虫头，奖励随拾取结算。
		for k in (12 if i == 2 else 8):
			var angle := _rng.randf_range(0, TAU)
			var aim := p + Vector2.from_angle(angle) * _rng.randf_range(46, 100)
			if run.cave.wall_blocked(aim, 10.0):
				aim = p.lerp(room.pos, 0.7) + Vector2.from_angle(angle) * 31.0
			_drop(run, p + Vector2(0, -12), aim, 0 if k == 0 else 2, 19 if k == 0 else 0, 0.18 + k * 0.019, true)
		if room.taken >= room.pieces.size():
			run.rerolls_left += 1
			room.finished = true
			room.paid_at = run.elapsed
			var award: String = run.centipede.treasure.open_vault(run)
			var imp: Dictionary = run.centipede.treasure.improved
			if not imp.is_empty() and not str(imp.get("evolved", "")).is_empty() and run.has_method("_unlock_compendium"):
				run._unlock_compendium("evolutions", str(imp.evolved))
			_report(run, award, "三箱开齐  ·  额外重投 +1", GOLD)
		else:
			_vault_report(run, room)
		break

func _collect(run, head: Vector2, t: float):
	var mag := float(run.centipede.stats.get("magnet", 120.0))
	var reach := clampf(mag * 0.72, 82.0, 170.0)
	var seg_reach := 88.0 * (mag / 120.0)
	var seg_reach2 := seg_reach * seg_reach
	var seg_positions: Array = run.centipede.segment_positions
	var xp_gain := 0
	var collected := false
	var dt := clampf(t - float(_last_step), 0.0, 0.12)
	_last_step = t
	for i in range(drops.size() - 1, -1, -1):
		var g := drops[i]
		var age: float = t - g.born
		if age < 0.0:
			continue
		g.bob += dt * 5.6
		if not g.settled:
			var u := clampf(age / g.duration, 0, 1)
			g.pos = Vector2(g.from).lerp(g.to, u) - Vector2(0, 4.0 * u * (1 - u) * g.lift)
			if u < 1.0:
				continue
			g.settled = true
		var anchor := head
		var best_d2 := head.distance_squared_to(g.pos)
		if not g.go:
			var caught: bool = best_d2 <= reach * reach and run.cave.wall_hit(head, g.pos, 0.0).is_empty()
			if not caught:
				for sp: Vector2 in seg_positions:
					var sd2 := sp.distance_squared_to(g.pos)
					if sd2 <= seg_reach2 and run.cave.wall_hit(sp, g.pos, 0.0).is_empty():
						caught = true
						anchor = sp
						best_d2 = sd2
						break
			if not caught:
				continue
			g.go = true
		else:
			for sp: Vector2 in seg_positions:
				var sd2 := sp.distance_squared_to(g.pos)
				if sd2 < best_d2:
					best_d2 = sd2
					anchor = sp
		g.pos = Vector2(g.pos).move_toward(anchor, 758.0 * dt)
		if anchor.distance_squared_to(g.pos) < 26.0 ** 2 or head.distance_squared_to(g.pos) < 26.0 ** 2:
			run.copper_earned += int(g.copper)
			xp_gain += int(g.xp)
			drops.remove_at(i)
			collected = true
	if collected:
		run.play_sfx("gem")
	if xp_gain > 0:
		run.gain_xp(xp_gain * float(run.centipede.stats.get("xp_gain", 1.0)))

func _feed(run, room: Dictionary):
	var cent = run.centipede
	var benefit: String = cent.treasure.grant(cent, "life", Treasure.NECTAR)
	var before: float = cent.hp
	var shield: float = cent.temp_shield
	cent.heal(30.0)
	cent.add_temp_shield(30.0 - (cent.hp - before), 0.65)
	cent.dash_charges = cent.dash_max_charges
	cent.dash_recharge_timer = 0.0
	room.finished = true
	room.paid_at = run.elapsed
	hearts += 1
	run.play_sfx("gulp")
	var gains := PackedStringArray(["夺得王浆"])
	var recovered := roundi(cent.hp - before)
	var guarded := roundi(cent.temp_shield - shield)
	if recovered > 0:
		gains.append("回血 +%d" % recovered)
	if guarded > 0:
		gains.append("护盾 +%d" % guarded)
	gains.append("冲刺回满")
	_report(run, benefit, "  ·  ".join(gains), GOLD)
