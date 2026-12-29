extends RefCounted
## Player-only attack shapes. Fusion's existing damage budget is shared by lanes.
const Feedback = preload("res://scripts/weapon_feedback.gd")
const MAX_PENDING = 512
const MAX_ARC_TARGETS = 24
static var profiles: Dictionary = {}
var battle_ref: WeakRef
var pending: Array = []
var use_unique_nearest=OS.get_environment("RBPEW_LEGACY_UNIQUE_NEAREST")!="1"

func _init(battle):
	battle_ref = weakref(battle)
	load_profiles()

static func load_profiles():
	if profiles.is_empty():
		profiles = JSON.parse_string(FileAccess.get_file_as_string("res://data/combat_evolution.json"))

static func value(family: String, field: String, tier: int, fallback = 1):
	load_profiles()
	var entries: Array = profiles.get(family, {}).get(field, [])
	return entries[clampi(tier - 1, 0, entries.size() - 1)] if not entries.is_empty() else fallback

static func tier_of(player, index: int) -> int:
	return clampi(int(player.parts[index].get("fusion_level", 1)), 1, 4) if index >= 0 and index < player.parts.size() else 1

func battle(): return battle_ref.get_ref()

func source_index(source: String) -> int:
	if not source.begins_with("player:"): return -1
	var index = int(source.get_slice(":", 1))
	return index if index >= 0 and index < battle().player.parts.size() and battle().player.parts[index].hp > 0 else -1

func owner_index(uid: int, core_id: String = "") -> int:
	for i in battle().player.parts.size():
		var part: Dictionary = battle().player.parts[i]
		if int(part.get("feedback_uid", -1)) == uid and part.hp > 0:
			if core_id.is_empty() or str(battle().player.effective_core(i).get("id", "")) == core_id: return i
	return -1

func enqueue(job: Dictionary):
	# An exceptional queue overflow resolves the real attack now instead of dropping damage.
	if pending.size() >= MAX_PENDING: dispatch(job)
	else: pending.append(job)

func fire(core: Dictionary, at: Vector2, direction: Vector2, friendly: bool, chips: Dictionary, boost: float, single: bool, barrel: int, scale_value: float, source: String) -> bool:
	if not friendly or core.get("evolution_resolved", false): return false
	var index = source_index(source)
	if index < 0: return false
	var tier = tier_of(battle().player, index)
	var family = Feedback.family(core)
	if family == "tesla":
		fire_lightning(core, at, direction, chips, boost, index, tier)
		return true
	if tier == 1 or not profiles.has(family) or family == "flame": return false
	var count = int(value(family, "lanes", tier))
	var core_copy = core.duplicate()
	core_copy.evolution_resolved = true
	core_copy.evolution_tier = tier
	core_copy.evolution_area = float(value(family, "area", tier, 1.0))
	core_copy.evolution_echo = int(value(family, "echo", tier, 0))
	core_copy.evolution_echo_share = float(value(family, "echo_share", tier, 0.0))
	var share = (1.0 - core_copy.evolution_echo_share) / count
	var owner = int(battle().player.parts[index].get("feedback_uid", 0))
	var dir = direction.normalized() if not direction.is_zero_approx() else Vector2.RIGHT
	var primary_targets: Dictionary = {}
	for lane in count:
		# Alternating center / left / right preserves an accurate central stream.
		var slot = 0 if lane == 0 else ((lane + 1) / 2) * (-1 if lane % 2 == 1 else 1)
		var unit = float(slot) / maxf(1.0, ceilf(float(count - 1) / 2.0))
		var heading = dir.rotated(unit * float(value(family, "spread", tier, 0.0)))
		var offset = dir.orthogonal() * unit * float(value(family, "offset", tier, 0.0))
		var lane_core = core_copy.duplicate()
		if family in ["rail", "rocket", "parasite"]:
			var target = pick_target(at, reach_for(core, index), primary_targets)
			if not target.is_empty():
				primary_targets[target.uid] = true
				lane_core.evolution_target_uid = target.uid
		var job = {"kind":"shot", "timer":lane * float(value(family, "delay", tier, 0.0)), "owner":owner, "core_id":str(core.get("id", "")), "core":lane_core, "direction":heading, "offset":offset, "chips":chips.duplicate(), "boost":maxf(0, 1 + boost) * share - 1.0, "single":single, "barrel":barrel, "scale":scale_value, "origin":at}
		if lane == 0: dispatch(job)
		else: enqueue(job)
	return true

func reach_for(core: Dictionary, index: int) -> float:
	var player = battle().player
	return battle().db.range_units(core.get("turretRange", 1)) * 48.0 * maxf(0.1, 1.0 + float(player.stats.get("17" if index == 0 else "3", 0.0)) + player.upgrade_bonus(core.get("id", ""), "RangePercent"))

func target_valid(target: Dictionary) -> bool:
	return not target.is_empty() and target.get("hp", 0) > 0 and target.get("damageable", false) and target.get("role", "") != "friendly" and not target.get("despawn", false) and not target.get("cloaked", false) and float(target.get("warp", 0)) <= 0

func pick_target(at: Vector2, reach: float, excluded: Dictionary) -> Dictionary:
	var candidates: Array = []
	var nearest:Dictionary={};var shortest=INF;var tied=false
	for target in battle().target_candidates(at, reach):
		if not target_valid(target) or excluded.has(target.uid):continue
		var distance=at.distance_squared_to(target.position)
		if distance>=reach*reach:continue
		candidates.append(target)
		if distance<shortest:nearest=target;shortest=distance;tied=false
		elif distance==shortest:tied=true
	# A unique nearest candidate is exactly the first item of the old sort.
	# Preserve its original tie ordering and obstructed-target search as fallback.
	if use_unique_nearest and not nearest.is_empty() and not tied and (not battle().cave_enabled() or battle().terrain.ray_clear(at,battle().target_position(nearest))):return nearest
	candidates.sort_custom(func(a, b): return at.distance_squared_to(a.position) < at.distance_squared_to(b.position))
	for target in candidates:
		if not battle().cave_enabled() or battle().terrain.ray_clear(at, battle().target_position(target)): return target
	return {}

func fire_lightning(core: Dictionary, at: Vector2, direction: Vector2, chips: Dictionary, boost: float, index: int, tier: int):
	var roots: Array = []
	var visited: Dictionary = {}
	for i in int(value("tesla", "lanes", tier)):
		var target = pick_target(at, reach_for(core, index), visited)
		if target.is_empty(): break
		visited[target.uid] = true
		roots.append(target)
	if roots.is_empty(): return
	var data: Dictionary = battle().db.asset(core.coreProjectile)
	var multiplier = maxf(0, 1 + boost) * (1 + battle().special.chip("MammothDamagePercentBoost", int(chips.get(5, 0)))) * battle().momentum.damage_multiplier() / roots.size()
	var owner = int(battle().player.parts[index].get("feedback_uid", 0))
	var context = {"owner":owner, "core_id":str(core.get("id", "")), "tier":tier, "visited":visited, "budget":mini(MAX_ARC_TARGETS, int(value("tesla", "targets", tier)) + int(battle().special.chip("chainTargetJumpCount", int(chips.get(4, 0)))) + int(battle().special.chip("PiercingTargetCount", int(chips.get(3, 0))))), "depth":int(value("tesla", "depth", tier)), "reach":maxf(float(value("tesla", "jump_range", tier)), battle().special.chip("chainTargetRange", maxi(1, int(chips.get(4, 0)))) * 48.0), "data":data, "chips":chips.duplicate(), "damage":float(data.projectileDamage.hullDamage) * multiplier, "shield_damage":float(data.projectileDamage.shieldDamage) * multiplier}
	context.depth=mini(MAX_ARC_TARGETS,int(context.depth)+int(battle().special.chip("chainTargetJumpCount",int(chips.get(4,0))))+int(battle().special.chip("PiercingTargetCount",int(chips.get(3,0)))))
	battle().mark_organ_attack("player:" + str(index), core)
	battle().shot_serial += 1
	var sound = Feedback.shot_sound("tesla", battle().shot_serial)
	sound.type = int(battle().db.asset(core.get("coreTurret", "")).get("fireAudioClipType", 3))
	sound.position = at
	battle().audio_events.append(sound)
	for target in roots:
		strike(context, at, target, 0, false)

func strike(context: Dictionary, at: Vector2, target: Dictionary, depth: int, side: bool):
	var index = owner_index(int(context.owner), str(context.core_id))
	if index < 0 or not target_valid(target): return
	if battle().cave_enabled() and not battle().terrain.ray_clear(at, battle().target_position(target)): return
	var direction = at.direction_to(target.position)
	var damage_scale = pow(0.78, depth) * (0.7 if side else 1.0)
	var shot = {"position":at, "previous":at, "origin":at, "velocity":direction * 900.0, "direction":direction, "data":context.data, "damage":context.damage * damage_scale, "shield_damage":context.shield_damage * damage_scale, "friendly":true, "chips":context.chips, "pierce":1, "hit":[], "radius":0.0, "fx_family":"tesla", "insect_attack":"tendril", "control_source":"player:" + str(index), "control_source_token":battle().control_token(index), "evolution_direct":true}
	battle().statistics.stat_BulletsFired = int(battle().statistics.get("stat_BulletsFired", 0)) + 1
	var contact = battle().visual_contact(target, shot)
	battle().hit_enemy(target, shot)
	var end: Vector2 = shot.get("trail_contact", contact.position)
	battle().effects.append(Feedback.decorate({"kind":"chain", "position":at, "end":end, "radius":0, "life":0.24 + context.tier * 0.025, "beam_scale":(0.65 if side else 1.0) * (1.0 + (context.tier - 1) * 0.22), "evolution_tier":context.tier}, "tesla", true))
	if shot.has("trail_contact") or side or depth + 1 >= int(context.depth): return
	var branches = 2 if depth == 1 and int(value("tesla", "forks", context.tier, 0)) > 0 else 1
	for branch in branches:
		if context.visited.size() >= int(context.budget): break
		var next = pick_target(target.position, float(context.reach), context.visited)
		if next.is_empty(): break
		context.visited[next.uid] = true
		enqueue({"kind":"arc", "timer":float(value("tesla", "delay", context.tier)), "context":context, "origin":Vector2(target.position), "target":int(next.uid), "depth":depth + 1, "side":branch > 0})

func queue_echo(shot: Dictionary, at: Vector2, area: float):
	var count = int(shot.get("evolution_echo", 0))
	if count <= 0 or shot.get("evolution_echo_fired", false): return
	shot.evolution_echo_fired = true
	var share = float(shot.get("evolution_echo_share", 0.0))
	for i in count:
		var position = at + Vector2.from_angle(float(i) * TAU / count + float(battle().shot_serial) * 0.7) * area * 0.32
		if battle().cave_enabled() and not battle().terrain.ray_clear(at, position): position = at
		enqueue({"kind":"blast", "timer":0.12 + i * 0.10, "origin":position, "radius":maxf(30.0, area * (0.68 + i * 0.10)), "damage":float(shot.damage) * share / maxf(0.01, 1.0 - share) / count, "shield_damage":float(shot.shield_damage) * share / maxf(0.01, 1.0 - share) / count, "family":str(shot.fx_family)})

func dispatch(job: Dictionary):
	if job.kind == "shot":
		var index = owner_index(int(job.owner), str(job.core_id))
		if index < 0 or battle().player.parts[index].stun > 0: return
		var at = battle().player.weapon_origin(index) + Vector2(job.offset)
		# Keep a side barrel on its own side of a cave wall.
		if battle().cave_enabled() and not battle().terrain.ray_clear(battle().player.weapon_origin(index), at): at = battle().player.weapon_origin(index)
		battle().fire(job.core, at, job.direction, true, job.chips, job.boost, job.single, int(job.barrel), float(job.scale), "player:" + str(index))
	elif job.kind == "arc":
		strike(job.context, job.origin, battle().entity(int(job.target)), int(job.depth), bool(job.side))
	elif job.kind == "blast":
		var data = {"class":"BasicProjectile"}
		for target in battle().area_candidates(job.origin, float(job.radius)):
			if not target_valid(target) or Vector2(job.origin).distance_squared_to(target.position) > job.radius * job.radius: continue
			if battle().cave_enabled() and not battle().terrain.ray_clear(job.origin, battle().target_position(target)): continue
			var direction = Vector2(job.origin).direction_to(target.position)
			battle().hit_enemy(target, {"position":job.origin, "previous":job.origin, "origin":job.origin, "data":data, "damage":job.damage, "shield_damage":job.shield_damage, "friendly":true, "chips":{}, "hit":[], "pierce":1, "radius":0.0, "velocity":direction, "fx_family":job.family})
		battle().explosion(job.origin, job.radius, 0.45, job.family, true)

func step(dt: float, weapons_enabled: bool):
	if dt <= 0: return
	# New propagation jobs start on the next tick; this keeps every arc visible.
	var ready: Array = []
	for job in pending:
		if job.kind != "blast" and not weapons_enabled: continue
		job.timer -= dt
		if job.timer <= 0: ready.append(job)
	for job in ready:
		pending.erase(job)
		dispatch(job)

static func description(family: String, tier: int, chinese: bool = true) -> String:
	var names = {
		"gatling":["%d路针流", "%d needle streams"], "shotgun":["%d段扇形弹群", "%d spread volleys"],
		"cannon":["%d联爆弹", "%d linked shells"], "flak":["%d路集群弹", "%d cluster streams"],
		"rail":["%d束脉冲", "%d pulse beams"], "emp":["%d路丝束", "%d silk streams"],
		"flame":["%d股喷流", "%d flame streams"], "rocket":["%d组追踪弹", "%d homing groups"],
		"nuke":["%d枚重卵", "%d heavy eggs"], "sonic":["%d重冲击波", "%d shock waves"],
		"blackhole":["%d臂引力场", "%d vortex arms"], "toxin":["%d枚毒泡", "%d venom bubbles"],
		"boneblade":["%d路回旋刃", "%d returning blades"], "parasite":["%d荚分投", "%d brood pods"]}
	if family == "tesla": return ("%d条主链 · 最多%d目标" if chinese else "%d main arcs · up to %d targets") % [int(value(family,"lanes",tier)),int(value(family,"targets",tier))]
	if family == "mine": return ("爆卵容量 ×%.1f" if chinese else "Egg capacity x%.1f") % float(value(family,"capacity",tier))
	if family == "drone": return ("猎蜂数量 +%d" if chinese else "+%d attack wasps") % int(value(family,"extra",tier,0))
	if not names.has(family): return ""
	var text = str(names[family][0 if chinese else 1]) % int(value(family,"lanes",tier))
	var echoes = int(value(family,"echo",tier,0))
	if echoes > 0: text += (" · %d次延迟爆破" if chinese else " · %d aftershocks") % echoes
	return text
