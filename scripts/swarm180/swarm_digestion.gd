extends RefCounted
## 一口活食是一股实际沿甲节传播的力量。允许连吞，不在伤害判定前偷偷塞满胃囊。

const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const MAX_BOLUSES := 5
const COLORS := {
	"flesh": Color("#ff6f78"),
	"frenzy": Color("#6cebb1"),
	"volley": Color("#c48cff"),
	"chitin": Color("#e5be73"),
	"apex": Color("#ff9e52"),
	"boss_chunk": Color("#ffcf68"),
}

var swallowed_total := 0
var mouth_surge := 0.0
var overdrive_until := -INF
var boluses: Array[Dictionary] = []
var _bolus_serial := 0

func has_overdrive(run) -> bool:
	return run.elapsed < overdrive_until

func classify_enemy(e: Dictionary) -> Dictionary:
	var kind: String = str(e.get("kind", "shard_larva"))
	var tier: String = str(e.get("tier", "fodder"))
	var trait_id := "flesh"
	var family := ""
	if tier == "boss":
		trait_id = "boss_chunk"
		family = "fire" if int(e.get("phase", 1)) >= 2 else "bone"
	elif tier == "elite":
		trait_id = "apex"
		match kind:
			"ram_colossus": family = "bone"
			"reliquary_warden": family = "arc"
			"belljar_matron": family = "venom"
			_: family = "bone"
	else:
		match kind:
			"shard_larva":
				trait_id = "flesh"; family = "bone"
			"dew_slime":
				trait_id = "flesh"; family = "water"
			"vial_hopper":
				trait_id = "flesh"; family = "venom"
			"nail_crawler":
				trait_id = "chitin"; family = "bone"
			"ember_shell":
				trait_id = "chitin"; family = "fire"
			"spore_colony":
				trait_id = "volley"; family = "venom"
			"lantern_moth":
				trait_id = "volley"; family = "fire"
			"pin_mantis":
				trait_id = "frenzy"; family = "arc"
			"shears_stalker":
				trait_id = "frenzy"; family = "bone"
			"furnace_mite":
				trait_id = "frenzy"; family = "fire"
			_:
				trait_id = "flesh"; family = ""
	var tint: Color = COLORS[trait_id]
	var col: Color = e.get("color", tint)
	if not family.is_empty() and Catalog.FAMILIES.has(family):
		col = tint.lerp(Catalog.family_color(family), 0.45)
	return {"trait": trait_id, "family": family, "color": col, "kind": kind}

func _step_boluses(run, dt: float) -> void:
	if boluses.is_empty(): return
	var tracks: int = maxi(1, run.centipede.segments.size())
	for i in range(boluses.size() - 1, -1, -1):
		var bolus: Dictionary = boluses[i]
		bolus.progress = float(bolus.progress) + dt / maxf(0.8, float(bolus.duration))
		var slot := clampi(floori(float(bolus.progress) * float(tracks)), 0, tracks - 1)
		if slot != int(bolus.last_slot):
			bolus.last_slot = slot
			_apply_slot_pulse(run, bolus, slot)
		if float(bolus.progress) >= 1.0:
			boluses.remove_at(i)
			_emit_tail_payload(run, bolus)

func can_swallow_on_contact(_run, e: Dictionary) -> bool:
	return e.hp > 0.0 and e.edible and e.wake <= 0.0

func eat(run, e: Dictionary):
	var info := classify_enemy(e)
	var big: bool = e.tier == "elite"
	var cent = run.centipede
	swallowed_total += 1
	mouth_surge = 0.21
	_bolus_serial += 1
	var meal := {
		"uid":_bolus_serial, "from_at":e.pos, "trait":info.trait, "family":info.family,
		"color":info.color, "kind":e.kind, "live":true, "last_slot":-1, "progress":0.0,
		"duration":0.52 + cent.segments.size() * 0.215, "big":big,
	}
	# 先从活虫中移除。短身体的尾爆可能覆盖嘴边，不能让同一只虫再掉一次晶体。
	run.kill(e, true)
	if boluses.size() >= MAX_BOLUSES:
		_emit_tail_payload(run, boluses.pop_front())
	boluses.append(meal)
	cent.heal((10.0 if big else 1.1) + run.growth.healing)
	run.play_sfx("gulp")
	# Every eighth bite triggers a brief feast. Small insects are worth diving for.
	if swallowed_total % 8 == 0 or big:
		overdrive_until = run.elapsed + 3.15
		run.announce("饕餮  ·  全身急速", Color("#ffcc68"))
		run.play_sfx("feast")
		run.vacuum(235.0)
		run.flash(cent.head, 192, Color("#ffd978"))

func update(dt: float, run):
	mouth_surge = maxf(0.0, mouth_surge - dt)
	_step_boluses(run, dt * run.growth.haste)

func _apply_slot_pulse(run, bolus: Dictionary, slot: int) -> void:
	var seg: Dictionary = run.centipede.segments[slot]
	seg.pulse = 1.0
	seg.digest_buff = {"color":bolus.color, "until":run.elapsed + (1.65 if bolus.big else 0.9)}
	seg.cooldown = maxf(0, float(seg.cooldown) - 0.14)

func _emit_tail_payload(run, bolus: Dictionary) -> void:
	var at: Vector2 = run.centipede.tail_pos
	var radius := 165.0 if bolus.big else 89.0
	var damage: float = (76 if bolus.big else 21) * run.growth.power
	run.weapons._burst("splash" if bolus.trait == "flesh" else "combust", at, radius, 0.25)
	run.blast(at, radius, damage, 100.0)
	if bolus.big:
		run.flash(at, radius, bolus.color)
		run.kick(0.33)
