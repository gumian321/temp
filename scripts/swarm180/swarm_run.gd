extends RefCounted
## 一局只持有这一组对象。不读写 user://，也不经过基地、矿区、图鉴或战役进度。
const Centipede = preload("res://scripts/reboot/reboot_centipede.gd")
const Motion = preload("res://scripts/swarm180/swarm_motion.gd")
const Director = preload("res://scripts/swarm180/swarm_director.gd")
const Growth = preload("res://scripts/swarm180/swarm_growth.gd")
const Meals = preload("res://scripts/swarm180/swarm_digestion.gd")
const Weapons = preload("res://scripts/swarm180/swarm_weapons.gd")

const DURATION := 180.0
const GEM_LIMIT := 245
const COSTS := [13,19,35,49,69,88,117,144,166,191,218,244,279,313,348,382]
signal visual_event(kind: String, payload: Dictionary)
signal sound(kind: String)
signal choose
signal finished

var centipede := Centipede.new()
var growth: Growth
var enemy_mgr := Director.new()
var digestion := Meals.new()
var weapons := Weapons.new()
var elapsed := 0.0
var level := 1
var xp := 0
var xp_next: int = COSTS[0]
var xp_earned := 0
var kills := 0
var hits := 0
var elites := 0
var chests_opened := 0
var active := true
var victory := false
var paused := false
var chain := 0
var chain_until := 0.0
var best_chain := 0
var last_thump := -2.0
var last_bite_text: Dictionary = {}
var magnet_until := -1.0
var last_grow := -2.0
var last_pickup := -2.0
var last_wound := -2.0
var announcement := ""
var announcement_tint := Color.WHITE
var announcement_until := 0.0
var gems: Array[Dictionary] = []
var chests: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var numbers: Array[Dictionary] = []
var run_seed: int
var rng := RandomNumberGenerator.new()

func _init(seed_value: int = 0):
	run_seed = seed_value if seed_value != 0 else Time.get_ticks_usec()
	rng.seed = run_seed ^ 6534
	growth = Growth.new(run_seed)
	centipede.motion = Motion.new()
	centipede.body_spacing = 52.0
	centipede.setup(Vector2.ZERO,"pincer_cleave",{})
	centipede.stats.speed = 257.0
	centipede.stats.regen = 0.31
	centipede.stats.magnet = 164.0
	centipede.hp = 100.0
	centipede.max_hp = 100.0
	centipede.segments[0].cooldown = 0.66
	enemy_mgr.open(run_seed)

func play_sfx(kind: String):
	sound.emit(kind)

func kick(power: float):
	visual_event.emit("shake",{"direction":centipede.facing, "strength":power})

func announce(s: String, color: Color, duration := 1.65):
	announcement = s
	announcement_tint = color
	announcement_until = elapsed+duration

func flash(p: Vector2, radius: float, tint: Color):
	effects.append({"pos":p,"radius":radius,"tint":tint,"life":0.38,"burst":true})

func _number(at: Vector2, value: String, tint: Color, large := false):
	if numbers.size() > 37:
		var oldest: Dictionary = numbers.pop_front()
		if is_same(oldest,last_bite_text): last_bite_text = {}
	numbers.append({"pos":at + Vector2(rng.randf_range(-7,7),-18), "text":value,
		"tint":tint, "life":0.61 if large else 0.42, "large":large})

func strike(e: Dictionary, damage: float, push: Vector2):
	if e.hp <= 0 or e.wake>0:
		return
	var heavy: bool = e.tier in ["elite","boss"]
	var amount: float = damage * (1.5 if e.state=="stun" else 1.0)
	e.hp -= amount
	e.flash = 1.0
	if not heavy:
		e.push = push
	if e.hp > 0.0 and e.hp<=e.eat_at:
		e.edible = true
	var lethal: bool = e.hp<=0.0
	if push.length_squared()>0.0 or lethal or heavy:
		_number(e.pos, str(roundi(amount)), Color("#ffd671" if amount >= 36 else "#fff6dd"))
	if lethal:
		kill(e,false)
	else:
		weapons._spark("spark",e.pos,22.0)
		play_sfx("pip")

func blast(at: Vector2, radius: float, damage: float, push: float):
	for e in enemy_mgr.enemies:
		if e.hp <= 0.0 or e.wake>0.0: continue
		var d: Vector2 = e.pos - at
		var r: float = e.radius + radius
		if d.length_squared() <= r*r:
			strike(e,damage,d.normalized()*push)

func kill(e: Dictionary, swallowed: bool):
	if e.get("resolved",false): return
	e.resolved = true
	e.hp = 0.0
	kills += 1
	var elite: bool = e.tier in ["elite","boss"]
	var at := Motion.confine(e.pos, 26.0)
	chain = chain+1 if chain_until > elapsed else 1
	chain_until = elapsed + 0.54
	best_chain = maxi(best_chain,chain)
	if swallowed:
		_gain(e.xp*2)
		# Combine a rapid mouthful into a single readable number.
		if last_bite_text.get("life",0.0)>0.37 and Vector2(last_bite_text.pos).distance_squared_to(at)<140*140:
			last_bite_text.amount += e.xp*2
			last_bite_text.text = "吞 +%d" % last_bite_text.amount
			last_bite_text.life = 0.61
			last_bite_text.pos = at + Vector2(18,-44)
		else:
			_number(at + Vector2(18,-26),"吞 +%d" % (e.xp*2),Color("#ffe396"),true)
			last_bite_text = numbers.back()
			last_bite_text.amount = e.xp*2
	else:
		_drop(at, e.xp)
		effects.append({"pos":at,"life":0.30, "tint":e.color, "radius":e.radius,
			"angle":float(e.angle),"burst":false})
		play_sfx("crack")
	if elite:
		elites += 1
		kick(0.90)
		flash(at,245.0,Color("#ffb162"))
		play_sfx("shell")
		if e.tier=="boss": enemy_mgr.boss_defeated = true
		announce("虫王宝匣  ·  吸晶狂潮", Color("#ffcf68"), 2.4)
		chests.append({"pos":at})

func _drop(at: Vector2, value: int):
	# Distant jewels coalesce without destroying any XP, even after a long kite.
	if gems.size()>=GEM_LIMIT:
		var other: Dictionary = gems.pop_front()
		var nearest := 0
		var best := INF
		for j in gems.size():
			var d2 := Vector2(gems[j].pos).distance_squared_to(other.pos)
			if d2 < best:
				best = d2
				nearest = j
		gems[nearest].xp += other.xp
	gems.append({"pos":at, "xp":value, "age":0.0, "v":Vector2.from_angle(rng.randf()*TAU)*105.0,
		"taken":false,"phase":rng.randf()*TAU})

func vacuum(radius: float):
	for g in gems:
		if centipede.head.distance_squared_to(g.pos) <= radius*radius:
			g.taken = true

func _gain(value: int):
	xp += value
	xp_earned += value
	last_pickup = elapsed

func _collect(dt: float):
	var head := centipede.head
	for i in range(chests.size()-1,-1,-1):
		var at: Vector2 = chests[i].pos
		if head.distance_squared_to(at) <= 80*80:
			chests.remove_at(i)
			chests_opened += 1
			centipede.heal(25)
			magnet_until = elapsed + 6.0
			digestion.overdrive_until = elapsed + 5.0
			flash(head,255.0,Color("#ffd478"))
			play_sfx("feast")
			announce("宝匣开启  ·  恢复生命，火力全开", Color("#ffd37e"), 2.0)
	var rad: float = centipede.stats.magnet + (380.0 if elapsed < magnet_until else 0.0)
	var count := 0
	for i in range(gems.size()-1,-1,-1):
		var g := gems[i]
		var p: Vector2 = g.pos
		var delta := head-p
		var d2 := delta.length_squared()
		g.age += dt
		var caught := d2<=rad*rad
		if not caught and not g.taken and d2 < 535*535:
			for body_pos in centipede.segment_positions:
				if p.distance_squared_to(body_pos) <= 98*98:
					caught = true
					break
		if not g.taken and caught:
			g.taken = true
			g.v = -delta.normalized()*82.0
		if g.taken:
			if d2<=26.0*26.0:
				_gain(g.xp)
				gems.remove_at(i)
				count += 1
				continue
			g.v = Vector2(g.v).lerp(delta.normalized()*minf(1680,720+sqrt(d2)),1.0-exp(-15.0*dt))
			g.pos = p + Vector2(g.v).limit_length(sqrt(d2)/dt)*dt
		elif g.age<0.27:
			g.v *= exp(-12.0*dt)
			g.pos = p + g.v*dt
	if count>0: play_sfx("gem")

func _touch():
	var head := centipede.head
	for e in enemy_mgr.near(head):
		if e.hp <= 0 or e.wake > 0.0: continue
		var dir: Vector2 = head - e.pos
		var d2 := dir.length_squared()
		if digestion.can_swallow_on_contact(self,e):
			var reach: float = e.radius + 35.0
			if d2<=reach*reach:
				digestion.eat(self,e)
		elif centipede.invuln_timer <= 0 and d2 <= (e.radius+15.5)*(e.radius+15.5):
			wound(e.damage,dir.normalized())
			if e.tier not in ["boss","elite"]: e.push = -dir.normalized()*270.0
			if centipede.hp<=0: return

func wound(damage: float, direction: Vector2):
	var dmg := centipede.take_damage(damage)
	if dmg <= 0.0: return
	hits += 1
	last_wound = elapsed
	centipede.invuln_timer = 0.73
	_number(centipede.head-Vector2(0,26),"−%d"%roundi(dmg),Color("#ff7272"),true)
	visual_event.emit("hurt",{"strength":0.88, "direction":direction})
	play_sfx("hurt")

func pick(index: int) -> bool:
	if not active or index<0 or index>=growth.choices.size(): return false
	var choice := growth.choices[index]
	growth.apply(centipede,choice)
	if choice.grow:
		last_grow = elapsed
		flash(centipede.tail_pos,96,choice.color)
	if choice.evo:
		announce("蜕变  ·  "+choice.name,choice.color)
		flash(centipede.head,245,choice.color)
		kick(0.55)
	play_sfx("feast" if choice.evo else "shell")
	paused = false
	return true

func _level():
	if xp<xp_next: return
	xp -= xp_next
	level += 1
	xp_next = COSTS[level-1] if level<=COSTS.size() else 382+(level-COSTS.size())*33
	growth.draft(centipede)
	paused = true
	play_sfx("grow")
	choose.emit()

func step(dt: float,intent: Vector2):
	if not active or paused or dt<=0: return
	dt = minf(dt, DURATION-elapsed)
	elapsed += dt
	for list in [effects,numbers]:
		for i in range(list.size()-1,-1,-1):
			list[i].life -= dt
			if list[i].life<=0.0: list.remove_at(i)
	var before := kills
	centipede.step(dt,intent.limit_length(),null)
	enemy_mgr.update(dt,self)
	if centipede.hp>0: _touch()
	if centipede.hp>0:
		digestion.update(dt,self)
		weapons.update(dt,self)
		_collect(dt)
		var simultaneous := kills-before
		if simultaneous>=4 and elapsed-last_thump>0.22:
			last_thump = elapsed
			kick(minf(1.15,0.45+0.075*simultaneous))
			if simultaneous>=8: play_sfx("shell")
	if elapsed >= DURATION-0.000001 or centipede.hp<=0:
		victory = centipede.hp>0
		if victory: elapsed = DURATION
		active = false
		play_sfx("feast" if victory else "shell")
		finished.emit()
		return
	_level()
