extends RefCounted
## 右键与自动攻击共用已装配武器，独立计时。冷却以战斗时钟和武器 ID 记录。
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Flight = preload("res://scripts/reboot/reboot_active_flight.gd")
const Cast = preload("res://scripts/reboot/reboot_active_cast.gd")
var selected_id := ""
var ready_at := {}
var durations := {}
var casts := 0
var last_axis := Vector2.RIGHT
var last_cast := -10.0
var changed_at := -10.0
var denied_at := -10.0
var recovered_at := -10.0
var flight := Flight.new()
var pending: Array[Dictionary] = []
var storms: Array[Dictionary] = []

func reset():
	selected_id = ""
	ready_at.clear()
	durations.clear()
	casts = 0
	last_axis = Vector2.RIGHT
	last_cast = -10.0
	changed_at = -10.0
	denied_at = -10.0
	recovered_at = -10.0
	flight.shots.clear()
	pending.clear()
	storms.clear()

func selected(cent) -> Dictionary:
	var equipped: Array = cent.active_segments()
	if equipped.is_empty():
		selected_id = ""
		return {}
	for seg: Dictionary in equipped:
		if seg.id == selected_id:
			return seg
	selected_id = equipped[0].id
	return equipped[0]

func cycle(cent, direction: int, now: float) -> bool:
	var current := selected(cent)
	if current.is_empty() or direction == 0:
		return false
	var equipped: Array = cent.active_segments()
	var index := equipped.find(current)
	selected_id = equipped[posmod(index + direction, equipped.size())].id
	changed_at = now
	denied_at = -10.0
	return true

func remaining(id: String, now: float) -> float:
	return maxf(0.0, float(ready_at.get(id, 0.0)) - now)

func stats(run, seg: Dictionary, rank: int) -> Dictionary:
	var tuning: Dictionary = run.skill_config("active_" + str(seg.id))
	var result := Catalog.active_stats(seg, rank, tuning)
	result.damage *= float(run.centipede.stats.damage) * (1.0 + 0.01 * run.centipede.treasure.cannon)
	return result

func cast(run, pointer: Vector2) -> bool:
	if not run.active or run.paused or run.victory or run.defeated or run.centipede.hp <= 0.0 or not pointer.is_finite():
		return false
	var cent = run.centipede
	var seg := selected(cent)
	if seg.is_empty() or remaining(selected_id, run.elapsed) > 0.0:
		denied_at = run.elapsed
		return false
	var rank: int = cent.active_rank(selected_id)
	var data := stats(run, seg, rank)
	var start: Vector2 = cent.head
	var aim := start.direction_to(pointer)
	if aim.is_zero_approx():
		aim = cent.facing
		pointer = start + aim * data.reach
	var destination := start.move_toward(pointer, data.reach)
	data.merge({"id":selected_id, "master":rank >= 3, "evo":not str(seg.evolved).is_empty(),
		"area":minf(1.6, float(cent.stats.area)), "start":start, "axis":aim,
		"target":Flight.limit_point(run, start, destination)})
	last_cast = run.elapsed
	last_axis = aim
	denied_at = -10.0
	ready_at[selected_id] = last_cast + data.cooldown
	durations[selected_id] = data.cooldown
	casts += 1
	seg.pulse = 1.0
	Cast.fire(run, self, data)
	run.last_attack_origin = Vector2.INF
	return true

func step(dt: float, run):
	for i in range(pending.size() - 1, -1, -1):
		var event := pending[i]
		if event.at <= run.elapsed:
			pending.remove_at(i)
			Cast.volley(run, self, event.data, event.index)
	for i in range(storms.size() - 1, -1, -1):
		var storm := storms[i]
		Cast.storm_step(run, storm, dt)
		if storm.left <= 0:
			storms.remove_at(i)
	flight.step(dt, run)

func recover(run):
	var gap := 2.5
	if run.survival != null:
		gap += 1.5*smoothstep(180.0,990.0,run.hunt.tide.age(run.elapsed))
	if run.elapsed < recovered_at + gap:
		return
	recovered_at = run.elapsed
	var sustain := 1.0
	var shield := 1.0
	if run.hunt != null:
		sustain = 0.01 * float(run.hunt.tide.values.global.sustain)
		shield = 0.01 * float(run.hunt.tide.values.global.shield)
	var cent = run.centipede
	cent.heal(5.0 * sustain * (1.0 + 0.6 * float(cent.passives.get("molt_heart", 0))))
	cent.add_temp_shield(8.0 * shield)
