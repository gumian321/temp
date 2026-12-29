extends RefCounted
## 咬穿后的短促孵化。每批虫都从可见的卵壳爬出，只走真实开口，沿途可以拦截。
const BROOD := [
	"nail_crawler", "shard_larva", "shard_larva", "nail_crawler", "nail_crawler",
	"shard_larva", "shears_stalker", "shard_larva", "ember_shell", "shard_larva",
]
const EGGS := [Vector2(-86, -26), Vector2(92, -2), Vector2(-82, 79), Vector2(68, 87), Vector2(1, 39)]
const SPLIT := [0.46, 0.54, 0.76, 0.91, 1.10]
const CLOSE_AT := 3.65
const RESERVE := 76.0

static func start(run, room: Dictionary, inward: Vector2, side: Vector2, rng: RandomNumberGenerator):
	var tide = run.hunt.tide
	var density := float(tide.values.global.density) * 0.01
	var total: int = (22 if room.scale < 0.90 else 30) + rng.randi_range(0, 4) + mini(6, int(tide.wave) / 2)
	room.quota = tide.buildup_limit(clampi(roundi(total*density),0,48),run.elapsed)
	room.stagger = tide.quiet_until
	room.core = room.pos + inward * 105.0 * room.scale
	for i in EGGS.size():
		var offset: Vector2 = EGGS[i]
		var p: Vector2 = room.pos + (side * offset.x + inward * offset.y) * room.scale
		var n := floori(float(room.quota) * (i + 1) / EGGS.size()) - floori(float(room.quota) * i / EGGS.size())
		room.pieces.append({"pos":p, "index":i, "phase":rng.randf_range(0, TAU), "count":n, "sent":0,
			"when":run.elapsed + SPLIT[i], "start":rng.randi_range(0, BROOD.size() - 1)})
	if room.quota > 0:
		# 暂让普通补兵给破壳让位，避免同时从视野外再叠一次包围。
		run.enemy_mgr.spawn_timer = maxf(run.enemy_mgr.spawn_timer, 1.48)

static func step(run, room: Dictionary):
	if room.nectar.is_finite():
		return
	var t: float = run.elapsed
	var age: float = t - room.when
	var mgr = run.enemy_mgr
	if mgr.tide.values.global.density <= 0 or run.hunt.engaged:
		room.quota = int(room.hatched)
	if age >= CLOSE_AT or room.hatched >= room.quota:
		if age >= 1.64:
			room.nectar = room.core
		return
	if t < room.stagger:
		return
	var progress: float = mgr.tide.buildup_scale(t)
	var left := 1+floori(7*progress)
	var count := 0
	for pod: Dictionary in room.pieces:
		if t < pod.when or pod.sent >= pod.count:
			continue
		var due := mini(pod.count, 2 + int((t - pod.when) * 24.0))
		while pod.sent < due and left > 0:
			if mgr.enemies.size() >= mgr.MAX_ENEMIES:
				break
			if not _hatch(run, room, pod):
				break
			left -= 1
			count += 1
			pod.sent += 1
	if count > 0:
		if count == room.hatched:
			run.play_sfx("swarm")
			run.shake(0.29)
		room.stagger = t + lerpf(0.55,0.031,progress)
	elif age > SPLIT[0]:
		room.stagger = t + 0.053

static func _landing(run, pod: Dictionary, order: int, radius: float) -> Vector2:
	var head: Vector2 = run.centipede.head
	var start: Vector2 = pod.pos
	for j in 13:
		var angle := float(pod.phase) + 2.39996 * (order + j)
		var candidate := start + Vector2.from_angle(angle) * (19.0 + j * 3.5)
		if head.distance_squared_to(candidate) < maxf(RESERVE, radius + 44.0) ** 2:
			continue
		if run.cave.wall_blocked(candidate, radius + 1.0):
			continue
		return candidate
	return Vector2.INF

static func _hatch(run, room: Dictionary, pod: Dictionary) -> bool:
	var mgr = run.enemy_mgr
	var kind: String = BROOD[(int(pod.start) + int(pod.sent)) % BROOD.size()]
	var radius := float(mgr.tide.values.foes[kind].radius)
	var p := _landing(run, pod, int(pod.sent), radius)
	if not p.is_finite() and run.elapsed >= room.pieces[-1].when + 0.05:
		# 压在卵上能截断第一涌。其余卵都裂开后，余虫从旁边的卵口绕出。
		for j in range(1, room.pieces.size()):
			var other: Dictionary = room.pieces[(pod.index + j) % room.pieces.size()]
			p = _landing(run, other, int(room.hatched), radius)
			if p.is_finite():
				break
	if not p.is_finite():
		return false
	var gate: Vector2 = room.entrance
	var to_gate := p.direction_to(gate)
	var outward := Vector2(room.pos).direction_to(gate)
	var lane := (int(room.hatched) % 5 - 2) * 15.0
	var exit := gate + outward * 36.0 + outward.orthogonal() * lane
	if run.cave.wall_blocked(exit, radius):
		exit = gate
	# 面前有开阔矿道时冲出洞口再包抄。窄弯仍先走过玩家实际咬开的洞颈。
	var fan := gate + outward * 78.0 + outward.orthogonal() * (lane * 2.3)
	if run.cave.wall_hit(p, fan, radius).is_empty():
		exit = fan
	var spawn_scale: float = mgr._health_scale(run)
	mgr.spawn_enemy(kind, p, spawn_scale, {"brood_id": room.id, "brood_pos": room.pos,
		"brood_exit":exit, "brood_until":run.elapsed + 2.05, "angle":to_gate.angle(),
		"frenzy_timer":2.3, "skill_cd":0.82 + pod.sent * 0.08,
		"suspended_until":run.elapsed + 0.08})
	room.hatched += 1
	return true
