extends "res://scripts/reboot/reboot_weapons.gd"
## 一次施放可产生多个方向、弹体、延迟命中。ctx 共享首次命中标志和命中表。
const Book = preload("res://scripts/reboot/hunt/hunt_data.gd")
const Kit = preload("res://scripts/reboot/hunt/hunt_kit.gd")
const U := 58.0
const BITE := 44.0
const BITE_REACH := 2.32 * U
const TONES := ["cleave","cleave","rock","pin","blade","fireball","coil","pin","jet","arc","laser",
	"rock","pin","coil","blade","blade","jet","rock","pin","pin","cleave",
	"rock","jet","cleave","arc","gem","coil","blade","fireball","pin","cleave"]
var host: WeakRef
var run:
	get: return host.get_ref()
var kit: Kit
var cent
var t: float:
	get: return float(run.elapsed)
var auto := {}
var ready := {}
var expiry := {}
var casts := {}
var manual_index := 0
var last: Dictionary = {}
var last_organ := 0
var beats := []
var metrics := {}
var sweep_result := {}
var stats := {}
var fx: Array[Dictionary] = []
var tasks: Array[Dictionary] = []
var motions: Array[Dictionary] = []
var rush: Dictionary = {}
var samples: Array[Dictionary] = []
var straight := 0.0
var axis := 0.0
var spool := 0.0
var drip := 0.0
var tail_run := 0.0
var fold := 0.0
var hook_turn := 0.0
var bend := 0.0
var scoop := 0.0
var chased := false
var bite_count := 0
var repeat := {}
var last_pos := Vector2.ZERO
var last_spool := Vector2.ZERO
var last_wax := Vector2.ZERO
var last_hammer := Vector2.ZERO
var fan_mount := -1
var hammer_mount := -1
var cross_weapon := 0
var dashed := false
var coiled := false
var dash_credit := 0.0
var last_bite := -5.0
var last_follow := -5.0
var last_sound := -5.0

func bind(r):
	host = weakref(r)
	cent = r.centipede
	kit = r.kit
	last_pos = cent.head
	sync_mounts()
	axis = cent.facing.angle()
	expiry.N10 = t + kit.val("N10")

func sync_mounts():
	last_spool = origin(7)
	last_wax = origin(8)
	last_hammer = origin(5)
	# 刚换节时只清掉这一件过去的朝向，避免把搬动误判成一次急转。
	if fan_mount!=anchor_index(4):
		fan_mount=anchor_index(4)
		fold=0.0
		for row in samples: row.w=heading(4)
	if hammer_mount!=anchor_index(5):
		hammer_mount=anchor_index(5)
		hook_turn=0.0
		for row in samples: row.tail=heading(5)

func anchor_index(n: int) -> int:
	if n<=0 or n not in kit.live: return -1
	return kit.mount_index(n)

func origin(n: int) -> Vector2:
	var i := anchor_index(n)
	if i>=0 and i<cent.segment_positions.size(): return cent.segment_positions[i]
	return cent.head

func heading(n: int) -> float:
	var i := anchor_index(n)
	if i>=0 and i<cent.segment_angles.size(): return cent.segment_angles[i]
	return cent.facing.angle()

func live(e: Dictionary) -> bool:
	return not e.is_empty() and e.hp > 0.0 and not e.get("away", false) and t >= float(e.get("ready_at", -1.0))

func heavy(e: Dictionary) -> bool:
	return e.has("shrine") or e.tier in ["elite", "boss"]

func clear_line(a: Vector2, b: Vector2, radius := 0.0) -> bool:
	return run.cave.wall_hit(a,b,radius).is_empty()

func clip(a: Vector2, b: Vector2, radius := 0.0) -> Vector2:
	var wall: Dictionary = run.cave.wall_hit(a,b,radius)
	if wall.is_empty():
		return b
	return a.lerp(b, maxf(0.0, float(wall.time) - 0.003))

static func gap(p: Vector2, a: Vector2, b: Vector2) -> float:
	if a.is_equal_approx(b):
		return p.distance_to(b)
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))

func around(p: Vector2, radius: float, sort_hits := false, sight := true) -> Array:
	var hits := []
	for e: Dictionary in run.enemy_mgr.enemies:
		if p.distance_squared_to(e.pos) > (radius + e.radius) ** 2 or not live(e):
			continue
		if not sight or clear_line(p, e.pos):
			hits.append(e)
	if sort_hits and hits.size() > 1:
		hits.sort_custom(func(a,b): return p.distance_squared_to(a.pos) < p.distance_squared_to(b.pos))
	return hits

func cone(p: Vector2, a: float, radius: float, half: float) -> Array:
	var l := []
	for e in around(p,radius,true):
		var arc := asin(clampf(float(e.radius) / maxf(p.distance_to(e.pos),1.0),0,1))
		if absf(angle_difference(a,p.angle_to_point(e.pos))) < half + arc or p.distance_to(e.pos) < e.radius:
			l.append(e)
	return l

func along(p: Vector2, q: Vector2, width: float) -> Array:
	var l := []
	var center := (p + q) * 0.5
	var extent := p.distance_to(q) * 0.5 + width
	for e: Dictionary in run.enemy_mgr.enemies:
		if center.distance_squared_to(e.pos) > (extent + e.radius) ** 2 or not live(e):
			continue
		if gap(e.pos,p,q) <= e.radius + width and clear_line(p,e.pos):
			l.append(e)
	if l.size() > 1:
		var dir := p.direction_to(q)
		l.sort_custom(func(a,b): return dir.dot(a.pos) - a.radius < dir.dot(b.pos) - b.radius)
	return l

func act(n: int, manual := false, echo := false) -> Dictionary:
	var ctx := {"n":n, "manual":manual, "echo":echo, "hit":{}, "landed":false, "time":t}
	if manual:
		manual_index += 1
		ctx.seq = manual_index
		# 飞锤、挂电和冷焰在下一招出手后才可能命中。只共享收据，不形成施放链。
		ctx.prior = last
		last = {"n":n,"landed":false}
		ctx.receipt = last
		if n:
			last_organ = n
	if not metrics.has(n):
		metrics[n] = {"auto":0.0, "manual":0.0, "uses":0, "hits":0, "kills":0}
	if manual:
		metrics[n].uses += 1
	return ctx

func cast_pose(c: Dictionary, target: Vector2, duration: float) -> Dictionary:
	var p := origin(c.n)
	var v := {"start":t, "life":duration, "p":p, "target":target, "a":p.angle_to_point(target), "manual":c.manual}
	casts[c.n] = v
	return v

func flash(kind: String, pos: Vector2, life: float, data := {}):
	var effect := {"kind":kind, "p":pos, "born":t, "life":life}
	effect.merge(data,true)
	fx.append(effect)
	if fx.size() > 176:
		fx.pop_front()

func impact(pos: Vector2, radius: float, a: float, style: String, shake := 0.45, second := false):
	var life: float = {"star":0.53,"echo":0.53,"cold":0.55,"anchor":0.48}.get(style,0.56)
	flash("crater", pos, life, {"r":radius, "a":a, "style":style, "variant":"second" if second else style})
	run.shake(shake)
	run.play_sfx("rock")
	run.trigger_hitstop(0.039)

func later(delay: float, kind: String, c: Dictionary, data := {}):
	data.at = t + delay
	data.kind = kind
	data.c = c
	tasks.append(data)

func slow(e: Dictionary, pct: float, time: float):
	e.slow_timer = maxf(e.slow_timer, time)
	e.slow_factor = minf(float(e.get("slow_factor",1.0)), 1.0 - pct)

func push(e: Dictionary, dir: Vector2, dist: float, duration: float) -> float:
	if heavy(e) or not live(e) or dist < 0.1:
		return 0.0
	var p: Vector2 = e.pos
	var target := clip(p, p + dir * dist, maxf(6.0, e.radius - 1.0))
	e.suspended_until = maxf(e.get("suspended_until", 0.0), t + duration)
	motions.append({"e":e,"from":p,"to":target,"start":t,"span":duration})
	return p.distance_to(target)

func tempo(n: int, record := true, view: Kit = null) -> float:
	if view == null: view = kit
	var time := 1.0 - (view.add("N07",1) / 100.0 if chased else 0.0)
	if chased and record: kit.proc("N07")
	if n>0 and view.focus and n!=view.focus and view.focus in view.live:
		time *= 1.0 + view.add("R02",1) / 100.0
	elif not n:
		time *= 1.0 + view.add("R01",1) / 100.0
	return maxf(0.35, time / float(cent.stats.haste))

func cooldown(n: int, view: Kit = null) -> float:
	var base := float(run.hunt.tide.values.gear[n].cooldown)
	if n == 0: return base
	if view == null: view = kit
	return (base + view.add("R04",2)) * (1.0 + (view.add("R05",1) + view.add("R06")) * 0.01)

func left(n: int) -> float:
	return maxf(0.0, float(ready.get(n,0.0)) - t)

func cut(n: int, time: float, key: String):
	var reduction := minf(left(n), time)
	if reduction < 0.001:
		return
	ready[n] -= reduction
	kit.proc(key)
	run.add_floater(origin(n) - Vector2(0,42), "−%s 秒" % Book.number(reduction), Color("#92ecdf"))

func echoes(n: int) -> bool:
	if not kit.level("R05"):
		return false
	repeat[n] = int(repeat.get(n, 0)) + 1
	if repeat[n] < kit.val("R05"):
		return false
	repeat[n] = 0
	kit.proc("R05")
	return true

func _first_manual(c: Dictionary) -> float:
	var n: int = c.n
	var extra := 0.0
	if n and kit.level("R06"):
		extra = kit.add("R06",1)
		kit.proc("R06")
	elif n == 0:
		cut(0,left(0) * kit.add("R01") * 0.01,"R01")
	var prior: Dictionary = c.prior
	if prior.get("landed", false) and prior.n != n and kit.level("N13") and t >= expiry.get("N13",0.0) and left(prior.n) > 0.0:
		cut(prior.n, kit.add("N13"), "N13")
		expiry.N13 = t + kit.val("N13",1)
	if kit.level("R04"):
		if not beats.is_empty() and beats.back().seq!=c.seq-1: beats.clear()
		while not beats.is_empty() and t-beats.front().at>kit.val("R04"): beats.pop_front()
		if not n: beats.clear()
		else:
			while beats.any(func(beat): return beat.n==n): beats.pop_front()
			beats.append({"seq":c.seq,"at":t,"n":n})
			if beats.size()==3:
				extra += kit.add("R04",1)
				kit.proc("R04")
				run.add_floater(origin(n)+Vector2(0,-74),"三拍合击",Color("#b4e7ff"),true)
				beats.clear()

	return extra

func hit(e: Dictionary, c: Dictionary, power: float, stun := -1.0, direct := true):
	if not run.active or not live(e):
		return
	var n: int = c.n
	var p := origin(n)
	var now := t
	var hard: bool = heavy(e) or e.get("armored",false) or e.front_armor > 0.0 or e.state in ["windup","charge","warning"] or e.get("guard",0) > 0
	var armor := 1.0
	var force := power * 0.64 if stun < 0 else stun
	if not c.echo:
		if n == 0:
			power += kit.add("B01")
			kit.proc("B01")
			if hard and kit.level("B05"):
				power += kit.add("B05",1)
				force *= 1.0 + kit.add("B05") * 0.01
				armor = 1.3
				kit.proc("B05")
			if not c.manual:
				power *= 1 + 0.05 * kit.level("F1")
		if direct and kit.level("N10") and now >= expiry.get("N10",0.0):
			power += kit.add("N10",1)
			expiry.N10 = now + kit.val("N10")
			kit.proc("N10")
		if direct and n <= 6 and now < expiry.get("N02",0.0):
			power += kit.add("N02",1)
			expiry.N02 = 0.0
			kit.proc("N02")
		if kit.level("N12") and (e.slow_timer > 0.0 or e.pinned_timer > 0.0 or e.get("suspended_until",-1.0) > now) and now >= e.get("clipped",-1.0):
			power += kit.add("N12",1)
			e.clipped = now + kit.val("N12")
			kit.proc("N12")
		if direct and not c.landed and c.manual:
			power += _first_manual(c)
		if kit.level("R08") and n and direct:
			if now<expiry.get("R08",0.0) and cross_weapon!=n:
				power += kit.add("R08",1)
				expiry.R08 = 0.0
				kit.proc("R08")
			else:
				cross_weapon = n
				expiry.R08 = now + kit.val("R08")
				power *= 1.0 - kit.add("R08",2) * 0.01
		if not c.manual and n and n==kit.focus and n in kit.live:
			power *= 1.0 + kit.add("R02") * 0.01
			kit.proc("R02")
	if direct:
		c.landed = true
		if c.manual: c.receipt.landed = true
	var before: float = e.hp
	var guard_broken := false
	if e.tier in ["guardian","boss"] and not e.has("sturdy"):
		e.guard = 23.0 if e.tier=="boss" else 11.0+2*run.hunt.broken
		e.sturdy = e.guard
		e.stagger = -1.0
	if e.get("guard",0.0) > 0.0 and now >= e.get("stagger",0.0) and now>=e.get("guard_back",0.0):
		e.sturdy = maxf(0.0, e.sturdy - force)
		if e.sturdy <= 0.0:
			e.sturdy = e.guard
			e.stagger = now + (1.2 if heavy(e) else 1.5)
			# 高速多段猎器只要命中就能继续伤害，首领起身后留出一次完整施法时间。
			if e.has("poise_window"): e.guard_back=e.stagger+e.poise_window
			e.armor_shred = 1.5
			e.armored = false
			if e.tier=="guardian":
				e.cast_at = maxf(e.cast_at,e.stagger+0.35)
			elif e.tier=="boss" and e.state=="stalk":
				e.state = "stun"
				e.state_timer = 1.2
			elif e.has("prey"):
				e.state = "stun"
				e.erase("guard_axis")
				e.erase("counter_start")
				e.wind = 0.0
				e.attack_at = e.stagger + 0.7
			guard_broken = true
	var source := "arc" if n == 9 else "graft_%d" % n
	if n==30 and c.get("swallow",false): source="graft_swallow"
	if c.get("adult",false):
		source="breakthrough"
		p=c.impact_pos
	run.last_attack_origin = p
	var amount := BITE * power * float(cent.stats.damage) * (1.0 + minf(0.60,(run.level - 1) * 0.034))
	amount *= float(c.damage_scale) if c.has("damage_scale") else float(run.hunt.tide.values.gear[n].damage)*0.01
	if c.manual:
		amount *= 1.0 + float(cent.treasure.cannon)*0.01
	var killed: bool = run.damage_enemy(e,amount,source,0.0,armor,true,c.manual and direct)
	if guard_broken and not killed:
		flash("chip",e.pos,0.34,{"a":p.angle_to_point(e.pos)})
	var m: Dictionary = metrics[n]
	m.hits += 1
	m["manual" if c.manual else "auto"] += before - maxf(0.0, e.hp)
	if killed:
		m.kills += 1
		c.kills = int(c.get("kills",0))+1
		# 一次挥击只占一行。多段、大范围命中沿用同一计数，避免每个目标弹出独立提示。
		if n and c.kills>=3 and (now-sweep_result.get("at",-10.0)>0.57 or c.kills>=sweep_result.get("count",0)):
			sweep_result={"n":n,"count":c.kills,"at":now}
			if c.kills==3 and now>=expiry.get("sweep",0.0):
				expiry.sweep=now+0.86
				run.shake(0.21)
				run.play_sfx("cleave")
	flash("flint", e.pos, 0.22, {"a":p.angle_to_point(e.pos),"n":n, "strong":c.manual})
	if c.manual and direct and now - last_sound > 0.15:
		run.play_sfx("blade" if n < 7 else "arc")
		last_sound = now

func bite(manual: bool, aim: Vector2) -> bool:
	var p: Vector2 = cent.head
	var a := p.angle_to_point(aim) if manual else heading(0)
	var reach := BITE_REACH if manual else 76.0 + kit.add("B02") * U
	var victims := cone(p,a,reach,0.71 if manual else 0.69)
	if scoop != 0:
		var side := deg_to_rad(kit.val("B04",1))
		for e in cone(p,a+scoop*(0.69+side*0.5),reach,side*0.5):
			if not victims.has(e):
				victims.append(e)
		if not victims.is_empty():
			kit.proc("B04")
			flash("slice",p,0.38,{"a":a+scoop*0.91,"r":reach+14,"style":"amber"})
			scoop = 0
	if not manual and victims.is_empty():
		return false
	var c := act(0,manual)
	last_bite = t
	cast_pose(c,clip(p,p+Vector2.from_angle(a)*reach),0.41 if manual else 0.32)
	var follow := 0.0
	if manual:
		follow = kit.add("B06")
		flash("slice",p,0.32,{"a":a,"r":reach,"style":"amber"})
	else:
		auto[0] = t + Book.CADENCE[0] * tempo(0)
		bite_count += 1
		if kit.level("B03") and bite_count >= kit.val("B03"):
			bite_count = 0
			follow = kit.add("B03",1)
		run.play_sfx("needle")
	for e in victims:
		if not manual and p.distance_to(e.pos) > 76.0 + e.radius:
			kit.proc("B02")
		hit(e,c,2.65 if manual else 1.0,2.8 if manual else 0.75)
		# 金牙只让甲身受力。连咬也不会接管猎物的位置或暂停它的 AI。
		if e.has("prey") and e.hp>0:
			e.bitten_at = t
			e.bite_axis = Vector2.from_angle(a) if p.is_equal_approx(e.pos) else p.direction_to(e.pos)
		if e.hp > 0 and follow > 0:
			later(0.105,"bite",c,{"e":e,"extra":follow,"a":a})
	if not victims.is_empty() and manual:
		run.trigger_hitstop(0.04)
		run.shake(0.3)
	return true
