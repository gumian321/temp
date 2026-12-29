extends "res://scripts/reboot/reboot_weapons.gd"
## 弹道与击中反馈沿用正篇画稿。射程和攻速按一间洞厅、三个阶数单独设置。
const PERIOD := {"pincer_cleave":0.89, "spine_lance":0.91, "arc_chain":1.25, "fireball":1.22, "acid_trail":0.52}
const HURT := {"pincer_cleave":23.0, "spine_lance":22.0, "arc_chain":17.0, "fireball":32.0, "acid_trail":11.0, "arc_orb":16.0}
const REACH := {"pincer_cleave":133.0, "spine_lance":403.0, "arc_chain":299.0, "fireball":389.0}

func _weapon_origin(cent, index: int) -> Vector2:
	if index == 0 and cent.segments[index].id == "pincer_cleave":
		return cent.head
	return super._weapon_origin(cent, index)

func update(dt: float, run):
	var cent = run.centipede
	_decay_visuals(dt, cent)
	var speed: float = run.growth.haste * (1.62 if run.digestion.has_overdrive(run) else 1.0)
	orb_angle += dt * speed * 4.25
	for i in cent.segments.size():
		var seg: Dictionary = cent.segments[i]
		var rank := int(seg.level)
		var fed: bool = seg.get("digest_buff", {}).get("until", -1.0) > run.elapsed
		var dmg: float = HURT[seg.id] * run.growth.power * (1.0 + 0.17 * (rank - 1)) * (1.34 if fed else 1.0)
		var at := _weapon_origin(cent, i)
		if seg.id == "arc_orb":
			_orbit(run, seg, i, at, rank, dmg, dt, speed)
			continue
		seg.cooldown -= dt * speed
		if seg.cooldown > 0:
			continue
		if seg.id == "acid_trail":
			_drop_acid(at, rank, dmg)
		else:
			var reach: float = REACH[seg.id] + 27.0 * (rank - 1)
			var foe: Dictionary = run.enemy_mgr.closest(at, reach, {}, true)
			if foe.is_empty():
				seg.cooldown = 0.05
				continue
			var axis := at.direction_to(foe.pos)
			if axis == Vector2.ZERO:
				axis = cent.facing
			match seg.id:
				"pincer_cleave": _cut(run, seg, at, axis, reach, rank, dmg)
				"arc_chain": _chain(run, seg, at, foe, rank, dmg)
				"spine_lance":
					var count := 4 if rank == 3 else rank
					for n in count:
						_fire(at, axis.rotated((n - (count-1)*0.5) * 0.14), false, rank, dmg)
					run.play_sfx("needle")
				"fireball":
					_fire(at, axis, true, rank, dmg)
					run.play_sfx("sweep")
		seg.pulse = 1.0
		seg.cooldown = PERIOD[seg.id] * (1.0 - 0.105 * (rank - 1))
	_move_shots(run, dt)
	_update_acid(run, dt)

func _cut(run, seg: Dictionary, at: Vector2, axis: Vector2, reach: float, rank: int, dmg: float):
	var width := 3.25 if rank == 3 else 2.16
	for side in (1 if rank == 1 else 2):
		slash_arcs.append({"owner":seg, "pos":at, "angle":axis.angle() + PI * side, "radius":reach,
			"arc":width, "art":("cleave_e" if rank == 3 else "cleave"), "life":0.245, "max_life":0.245})
	for e in run.enemy_mgr.enemies:
		if e.hp <= 0.0 or e.wake > 0.0:
			continue
		var d: Vector2 = e.pos - at
		if d.length_squared() > (reach + e.radius) * (reach + e.radius):
			continue
		var dot := axis.dot(d.normalized())
		if rank == 3 or dot > 0.47 or (rank == 2 and dot < -0.47) or d.length_squared() < 36.0*36.0:
			run.strike(e, dmg, d.normalized() * 155.0)
	run.play_sfx("sweep")

func _chain(run, seg: Dictionary, at: Vector2, foe: Dictionary, rank: int, dmg: float):
	var points := [at]
	var visited := {}
	var head := at
	for j in [3,5,8][rank-1]:
		if foe.is_empty():
			break
		visited[foe.uid] = true
		var p: Vector2 = foe.pos
		points.append(p)
		run.strike(foe, dmg, head.direction_to(p)*54.0)
		head = p
		foe = run.enemy_mgr.closest(head, 104.0 + 17.0 * rank, visited)
	beams.append({"owner":seg,"pts":points,"art":("bolt_e" if rank==3 else "bolt"),"life":0.225,"max_life":0.225})
	if rank == 3:
		run.blast(head, 86.0, dmg, 94)
		_burst("thunder", head, 86, 0.3, true)
	run.play_sfx("crack")

func _fire(at: Vector2, dir: Vector2, flame: bool, rank: int, dmg: float, fragment := false):
	var kind := "fireball" if flame else "lance"
	var life := (0.28 if fragment else 0.79) if flame else (0.59 + rank * 0.07)
	projectiles.append({"pos":at,"vel":dir * (540.0 if flame else 845.0),"life":life,"kind":kind,
		"art":kind+("_e" if rank==3 else ""),"radius":(10 if fragment else 17) if flame else 10,
		"pierce":(9 if rank==3 else 2 + rank),"rank":rank, "damage":dmg,"hit":{},
		"split":0 if fragment else (2 if flame and rank==3 else 1)})

func _explode(run, p: Dictionary):
	var radius: float = 55.0 if p.split == 0 else 72.0 + 18.0 * (p.rank - 1)
	run.blast(p.pos, radius, p.damage, 112.0)
	_burst(("flare_e" if p.rank==3 else "flare"),p.pos,radius,0.34,p.rank==3)
	if p.split == 2:
		for angle in [-0.78,0.78]:
			_fire(p.pos, Vector2(p.vel).normalized().rotated(angle), true, 3, p.damage * 0.62, true)

func _move_shots(run, dt: float):
	for i in range(projectiles.size()-1,-1,-1):
		var p := projectiles[i]
		var flame: bool = p.kind == "fireball"
		p.life -= dt
		p.pos += p.vel * dt
		for e in run.enemy_mgr.near(p.pos):
			if e.hp <= 0 or e.wake > 0 or p.hit.has(e.uid):
				continue
			var radius: float = e.radius + p.radius
			if Vector2(e.pos).distance_squared_to(p.pos) > radius*radius:
				continue
			if flame:
				p.life = 0.0
				break
			run.strike(e, p.damage, p.vel * 0.11)
			p.hit[e.uid] = true
			p.pierce -= 1
			if p.pierce <= 0:
				p.life = 0
				break
		if p.life <= 0.0:
			if flame:
				_explode(run,p)
			projectiles.remove_at(i)

func _drop_acid(at: Vector2, rank: int, dmg: float):
	var life := 2.0 + rank * 0.4
	pools.append({"pos":at,"radius":49.0 + 20.0*rank, "evolved":rank==3,
		"rank":rank, "damage":dmg, "life":life, "max_life":life, "tick":0.0})
	if pools.size() > 36:
		pools.pop_front()

func _update_acid(run, dt: float):
	for i in range(pools.size()-1,-1,-1):
		var pool := pools[i]
		pool.life -= dt
		if pool.life <= 0.0:
			pools.remove_at(i)
			continue
		pool.tick -= dt
		if pool.tick > 0.0:
			continue
		pool.tick += 0.19
		for e in run.enemy_mgr.enemies:
			if e.hp <= 0.0 or e.wake > 0.0 or e.acid_until > run.elapsed:
				continue
			var r: float = pool.radius + e.radius
			if Vector2(e.pos).distance_squared_to(pool.pos) < r*r:
				e.acid_until = run.elapsed + 0.155
				if pool.rank >= 2:
					e.slow_timer = 0.51
				run.strike(e, pool.damage, Vector2.ZERO)

func _orbit(run, seg: Dictionary, idx: int, at: Vector2, rank: int, dmg: float, dt: float, speed: float):
	var count := rank+1
	var radius := 80.0 + rank*11.0
	var orbs: Array[Vector2] = []
	for j in count:
		var axis := Vector2.from_angle(orb_angle * (0.86 + rank*0.16) + idx + TAU * j / count)
		var center := at + axis * radius
		orbs.append(center)
		for e in run.enemy_mgr.near(center):
			if e.hp <= 0 or e.wake > 0 or e.orb_until > run.elapsed:
				continue
			var r: float = e.radius + 23.0
			if center.distance_squared_to(e.pos) < r*r:
				e.orb_until = run.elapsed + 0.15
				run.strike(e,dmg,axis*85.0)
	seg.orb_positions = orbs
	if rank == 3:
		seg.cooldown -= dt * speed
		if seg.cooldown <= 0.0:
			seg.cooldown += 1.6
			run.blast(at,146,dmg*1.4,115)
			_burst("shock",at,146,0.23,true)
