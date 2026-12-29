extends RefCounted

const ID := "vigil_mine"
const BURST := "sentry_pod_airburst"
const EJECT_TIME := .26
const RELOAD_TIME := .62
const CLOSE_TIME := .16
const FLASH_TIME := .43

var grade: int
var origin: Vector2
var site: Vector2
var launched_at: float
var landed_at: float
var armed_at: float
var triggered_at := INF
var burst_at := -INF
var muzzle := Vector3.INF


func _init(run, level: int, start: Vector2, goal: Vector2, axis: Vector2) -> void:
	grade = level
	origin = start
	# Place the pod on the near shoulder of its target so the unfolded base stays visible.
	var distance := origin.distance_to(goal)
	site = goal - axis * minf(36.0, distance * .27)
	var hand := 1.0 if int(run.metric.casts.get(ID, 0)) % 2 == 0 else -1.0
	var shoulder := site + axis.orthogonal() * hand * minf(21.0, distance * .15)
	if run.line_clear(origin, shoulder) and run.line_clear(shoulder, goal): site = shoulder
	launched_at = run.elapsed
	landed_at = launched_at + clampf(.28 + origin.distance_to(site) / 780.0, .32, .65)
	armed_at = landed_at + .32 - mini(grade - 1, 3) * .033


func travel(clock: float) -> float:
	return clampf((clock - launched_at) / (landed_at - launched_at), 0.0, 1.0)


func toss_height() -> float:
	return 30.0 + minf(origin.distance_to(site) * .14, 55.0) + grade * .8


func burst_height() -> float:
	return 51.0 + grade * 3.0


func senses_enemy(run, blast_radius: float) -> bool:
	for enemy in run.nearby(site, blast_radius * .75, 66.0):
		if run.line_clear(site, enemy.pos): return true
	return not run._target_nest(site, blast_radius * .80).is_empty()


func ejection(clock: float) -> float:
	# A brief compression, then a quick rise that eases into the flash at the apex.
	var t := clampf((clock - triggered_at - .045) / (EJECT_TIME - .045), 0.0, 1.0)
	return 1.0 - (1.0 - t) * (1.0 - t)
