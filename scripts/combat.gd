extends RefCounted

const SpecialSystems = preload("res://scripts/special_systems.gd")
const SoftInsect = preload("res://scripts/soft_insect.gd")
const Feedback = preload("res://scripts/weapon_feedback.gd")
const NativeMath=preload("res://scripts/combat_math_accelerator.gd")
var use_native_target_rank=OS.get_environment("RBPEW_LEGACY_NATIVE_TARGET_RANK")!="1"
const RANK_MODES={"FurthestRadarConfiguration":1,"BiggestTargetRadarConfiguration":2,"SmallestTargetRadarConfiguration":3}
const Evolution = preload("res://scripts/combat_evolution.gd")
var evolution
var contact_feedback_index=preload("res://scripts/contact_feedback_index.gd").new()
var use_contact_feedback_index=OS.get_environment("RBPEW_LEGACY_CONTACT_INDEX")!="1"
var use_shared_hit_contact=OS.get_environment("RBPEW_LEGACY_SHARED_HIT_CONTACT")!="1"
var next_contact_visual_id=1
const Mineral = preload("res://scripts/mineral_erosion.gd")
const DeathSplatter = preload("res://scripts/enemy_death_splatter.gd")
var death_splatters:Array=[]
const ViscousMotion = preload("res://scripts/viscous_projectile_motion.gd")
const ProjectileTrails = preload("res://scripts/projectile_trails.gd")
const InsectControls = preload("res://scripts/insect_controls.gd")
const Knockback = preload("res://scripts/knockback.gd")
var insect_control_system = InsectControls.new()
var insect_controls: Array = insect_control_system.active
const SegmentFeedback = preload("res://scripts/segment_feedback.gd")
var segment_sound_cooldown = 0.0
var shot_serial = 0
var next_control_source_token = 1
var special
var mutation_weapons
const CharacterAbilities = preload("res://scripts/character_abilities.gd")
var character_abilities
var barrages: Array = []
var db
var player
var terrain
var formation_radii:Dictionary={}
var enemies: Array = []
const SpatialIndex = preload("res://scripts/combat_spatial_index.gd")
var spatial = SpatialIndex.new()
var player_hulls=preload("res://scripts/player_hull_index.gd").new()
var use_player_hull_index=OS.get_environment("RBPEW_LEGACY_PLAYER_HULL")!="1"
var use_ranked_shields=OS.get_environment("RBPEW_LEGACY_SHIELD_RAYS")!="1"
var use_player_equipment_cache=OS.get_environment("RBPEW_LEGACY_EQUIPMENT_CACHE")!="1"
var cached_player_shields:Array=[]
var player_shield_cache_active=false
var spatial_active = false
var use_incremental_refresh=true
var use_parent_pose_fastpath=OS.get_environment("RBPEW_LEGACY_PARENT_POSE")!="1"
var use_uid_mutation_hints=OS.get_environment("RBPEW_LEGACY_UID_HINTS")!="1"
var use_stationary_root_fastpath=OS.get_environment("RBPEW_LEGACY_STATIONARY_ROOT")!="1"
var use_attached_only_reconcile=OS.get_environment("RBPEW_LEGACY_ATTACHED_RECONCILE")!="1"
var use_enemy_gun_inputs=OS.get_environment("RBPEW_LEGACY_ENEMY_GUN_INPUTS")!="1"
var use_enemy_core_frame=OS.get_environment("RBPEW_ENEMY_CORE_FRAME")!="0" and OS.get_environment("RBPEW_LEGACY_ENEMY_CORE_FRAME")!="1"
var enemy_core_frame:Dictionary={}
var enemy_drone_frame_counts:Dictionary={}
var enemy_drone_frame_active=false
var use_ai_component_frame=OS.get_environment("RBPEW_ENABLE_AI_COMPONENT_FRAME")!="0" and OS.get_environment("RBPEW_LEGACY_AI_COMPONENT_FRAME")!="1"
var ai_component_frame:Dictionary={}
const FarMotion=preload("res://scripts/far_motion_budget.gd")
# The full-rate path wins on the current late-game workload once pending
# navigation is serviced correctly; keep remote cohorts as an opt-in experiment.
var use_far_motion=OS.get_environment("RBPEW_ENABLE_FAR_MOTION")=="1" and OS.get_environment("RBPEW_LEGACY_FAR_MOTION")!="1"
var far_motion=FarMotion.new()
var far_motion_camera=Vector2.INF
var far_motion_view_size=Vector2.ZERO
var far_motion_zoom=1.0

func configure_motion_view(at:Vector2,size:Vector2,scale_value:float):
	far_motion_camera=at;far_motion_view_size=size;far_motion_zoom=scale_value

var use_absent_knockback=OS.get_environment("RBPEW_LEGACY_ABSENT_KNOCKBACK")!="1"
var use_contact_bounds=OS.get_environment("RBPEW_ENABLE_CONTACT_BOUNDS")!="0" and OS.get_environment("RBPEW_LEGACY_CONTACT_BOUNDS")!="1"
var contact_bounds=Rect2()
var contact_bounds_ready=false
var contact_bounds_valid=false
var contact_bounds_has_parts=false
var contact_bounds_checks=0
var contact_bounds_rejections=0
var contact_bounds_builds=0
var ai_component_frame_active=false
var ai_component_frame_hits=0
class EnemyCoreFrame extends RefCounted:
	var core:Dictionary
	var rotation:float
	var error:float
	var reach:float
	var kind:int
	func _init(data:Dictionary,source):
		core=data
		rotation=deg_to_rad(float(data.get("turretRotateSpeed",360)))
		error=deg_to_rad(float(data.get("turretErrorAngle",2)))
		reach=source.range_units(data.get("turretRange",1))*48
		var core_class=data.get("class")
		kind=1 if core_class=="DroneCore" else (2 if core_class=="ShieldCore" else (3 if source.asset(data.get("coreProjectile","")).get("class")=="ContinuousProjectile" else 0))
var patrols: Dictionary = {}
var despawn_radius=100.0
var patrol_radius=75.0
var bullets: Array = []
var projectile_trails: Array = []
var effects: Array = []
var viscous_contact_count = 0
var loot: Array = []
var loot_rng=RandomNumberGenerator.new()
var scrap_removal_timer=0.0
var fodder_scrap_credit=0.0
var drones: Array = []
const COLLECTOR_HALF_TURN_SECONDS = 0.10
var enemy_drones:Array=[]
var kills = 0
var destruction = 0.0
var boss_kills = 0
var boss_score = 0
var next_drone_uid=1
var statistics:Dictionary={}
var rng = RandomNumberGenerator.new()
var health_modifier = 1.0
var damage_modifier = 1.0
var next_uid = 1
var hit_count = 0
var audio_events: Array = []
var destroyed: Array = []
var heat = 0.0
var mission_target = Vector2.ZERO
var momentum = preload("res://scripts/combat_momentum.gd").new()
var encounters

func _init(source, centipede):
	db = source
	player = centipede
	evolution = Evolution.new(self)
	terrain = player.terrain
	player.parts_removing.connect(remap_part_owners)
	character_abilities = CharacterAbilities.new(self)
	for part in player.parts:
		next_control_source_token=maxi(next_control_source_token,int(part.get("insect_source_token",0))+1)
	rng.seed = 20261012
	loot_rng.seed=20321
	special = SpecialSystems.new(self)
	mutation_weapons=preload("res://scripts/mutation_weapons.gd").new(self)
	for id in db.stores.PlayerDataStore.playerDronesList:
		add_drone(0, db.asset(id))

func source_component(components: Array, type: String) -> Dictionary:
	for c in components:
		if c["class"] == type: return c
	return {}

func enemy_kamikaze_component(actor:Dictionary)->Dictionary:
	var components:Array=actor.components
	if not ai_component_frame_active:return source_component(components,"KamikazeTrigger")
	var key=actor.source_id
	var cached=ai_component_frame.get(key)
	if cached!=null and is_same(cached[0],components):
		ai_component_frame_hits+=1
		return cached[1]
	var component=source_component(components,"KamikazeTrigger")
	ai_component_frame[key]=[components,component]
	return component

func reset_contact_bounds():
	contact_bounds_ready=false;contact_bounds_valid=false;contact_bounds_has_parts=false

func could_contact_player(actor:Dictionary)->bool:
	if not use_contact_bounds:return true
	contact_bounds_checks+=1
	if not contact_bounds_ready:
		contact_bounds_ready=true;contact_bounds_valid=true;contact_bounds_has_parts=false;contact_bounds_builds+=1
		# Player geometry is fixed during this synchronous AI loop. Damage can
		# only remove live hulls; retaining those old hulls stays conservative.
		for i in player.parts.size():
			var part:Dictionary=player.parts[i]
			if not part.hp>0:continue
			var at:Vector2=part.position;var radius:float=player.collision_radius(i)
			if not is_finite(at.x) or not is_finite(at.y) or absf(at.x)>32768 or absf(at.y)>32768 or not is_finite(radius) or radius<0 or radius>512:
				contact_bounds_valid=false;break
			var hull=Rect2(at,Vector2.ZERO).grow(radius)
			contact_bounds=contact_bounds.merge(hull) if contact_bounds_has_parts else hull
			contact_bounds_has_parts=true
	if not contact_bounds_valid:return true
	if not contact_bounds_has_parts:contact_bounds_rejections+=1;return false
	var at:Vector2=actor.position;var radius:float=actor.radius
	if not is_finite(at.x) or not is_finite(at.y) or absf(at.x)>32768 or absf(at.y)>32768 or not is_finite(radius) or radius<0 or radius>512:return true
	# Leave several float32 ULPs at the supported coordinate limit, including
	# Rect2's half-open upper edge. Only this rejection skips the narrow loop.
	var possible=contact_bounds.grow(radius+4.0).has_point(at)
	if not possible:contact_bounds_rejections+=1
	return possible

func entity(uid: int) -> Dictionary:
	# The UID hint remains useful between ticks, but external removals/reorders
	# can invalidate its array slot. Validate it before using the cached index.
	var index: int = spatial.by_uid.get(uid, -1)
	if index>=0 and index<enemies.size() and int(enemies[index].uid)==uid:return enemies[index]
	if not use_uid_mutation_hints:
		if spatial_active:return {}
		for e in enemies:
			if e.uid == uid:return e
		return {}
	if spatial_active:
		# A missing UID in an intact frame index is absent. A known UID in a
		# stale slot, or an external array replacement/removal, needs a real scan.
		if index<0 and is_same(spatial.actors,enemies) and spatial.by_uid.size()==enemies.size():return {}
		spatial_active=false
	for i in enemies.size():
		var e:Dictionary=enemies[i]
		if int(e.uid)==uid:
			spatial.by_uid[uid]=i
			return e
	return {}

func reindex_entity_hints():
	if not use_uid_mutation_hints:return
	# Only callers that actually change the layout invoke this. Position cells
	# remain frame-local and must not be queried after their indices shift.
	spatial_active=false
	spatial.by_uid.clear()
	for i in enemies.size():spatial.by_uid[enemies[i].uid]=i

func spawn_actor(prefab: String, blueprint: Dictionary, at: Vector2, role: String = "", objective: bool = false, known_safe: bool = false, radius_override: float = 0.0) -> Dictionary:
	var source: Dictionary = db.prefabs.get(prefab, {})
	var unit: Dictionary = blueprint.unit
	var movement: Dictionary = {}
	for c in blueprint.components:
		if str(c["class"]).ends_with("Movement"): movement = c
	var hp = float(unit.get("maxHealth", unit.get("objectHealth", 100))) * health_modifier
	var radius = radius_override if radius_override > 0.0 else maxf(14.0, float(unit.get("formationSize", 1)) * 15.0)
	if terrain!=null and not known_safe: at=terrain.safe_position(at,radius)
	var e = {"uid": next_uid, "prefab": prefab, "source_id": blueprint.id, "name": source.get("name", blueprint.name), "kind": unit["class"], "unit": unit, "movement": movement, "position": at, "origin": at, "hp": hp, "max_hp": hp, "angle": 0.0, "cooldown": 0.0, "stun": 0.0, "guns": [], "parts": [], "radius": radius, "role": role, "objective": objective, "age": 0.0, "warp": 0.0, "parent": 0, "offset": Vector2.ZERO, "render": load("res://scripts/render_state.gd").instantiate(blueprint.render,next_uid), "slots": blueprint.slots, "components": blueprint.components, "group": "", "damageable": unit["class"] not in ["AIBossUnit", "AIStation"], "boost_left": 0.0, "boost_cooldown": 0.0, "active": false, "range_modifier": 0.0, "damage_modifier": damage_modifier, "heat_speed": false, "target": Vector2.ZERO, "mission_controlled": false}
	next_uid += 1
	if terrain!=null: e.ground_previous=at
	for slot in blueprint.slots:
		var core_id = slot.get("core")
		if slot.get("GetCoreFromDataStore",false):
			var choices: Array = []
			for entry in db.stores.AIDataStore.aICoreList:
				if minf(heat,1) >= float(entry.entryHeatPercent) and minf(heat,1) <= float(entry.exitHeatPercent):
					for i in range(int(entry.probablity)): choices.append(entry.aICore)
			if not choices.is_empty(): core_id = choices[rng.randi_range(0,choices.size()-1)]
		if core_id is String:
			e.guns.append({"id": core_id, "cooldown": rng.randf(), "angle": 0.0, "offset": Vector2(slot.x, slot.y) * 48.0})
	var ranges: Array=[]
	for gun in e.guns:
		var core=db.asset(gun.id)
		if core.has("coreProjectile"):ranges.append(db.range_units(core.get("turretRange",1)))
	e.stop_distance=float(unit.get("stoppingdDis",0))*48
	e.action_distance=e.stop_distance*1.5
	if unit.get("calculateDistances",false) and not ranges.is_empty():e.stop_distance=float(ranges.min())*48*0.8;e.action_distance=float(ranges.min())*48
	if str(e.name) in ["AI_Tank", "AI_Tank_Shielded", "AI_Tank_Wide"]: e.bite_left = 0.0
	enemies.append(e)
	if use_uid_mutation_hints:spatial.by_uid[e.uid]=enemies.size()-1
	if spatial_active: spatial.rebuild(enemies, db)
	return e

func formation_radius(prefab:String)->float:
	if formation_radii.has(prefab):return formation_radii[prefab]
	var radius=0.0
	var definitions:Array=db.entities.get(prefab,[])
	for blueprint in definitions:
		radius=maxf(radius,Vector2(blueprint.x,blueprint.y).length()*48+maxf(14,float(blueprint.unit.get("formationSize",1))*15))
		# A composite parent's collision circle also encloses its attached parts.
		# Prepare that exact conservative circle before committing the prefab.
		var ground=maxf(14,float(blueprint.unit.get("formationSize",1))*15)
		for child in definitions:
			if child.parent_unit==blueprint.id:
				ground=maxf(ground,Vector2(child.x-blueprint.x,child.y-blueprint.y).length()*48+maxf(14,float(child.unit.get("formationSize",1))*15))
		radius=maxf(radius,Vector2(blueprint.x,blueprint.y).length()*48+ground)
	# World-space offsets are Vector2 floats; leave subpixel room for their
	# rounding at distant map coordinates without changing collision radii.
	formation_radii[prefab]=radius+.5
	return formation_radii[prefab]

func spawn(prefab: String, at: Vector2, role: String = "", objective: bool = false, placement:Dictionary={}) -> Dictionary:
	var definitions: Array = db.entities.get(prefab, [])
	var formation_safe = false
	if terrain!=null:
		# Move the whole prefab together, preserving boss/guard/formation offsets.
		var reach=formation_radius(prefab)
		if cave_enabled() and not placement.is_empty() and int(placement.get("revision",-1))==terrain.revision:
			at=placement.point
			formation_safe=not placement.get("split",false) and float(placement.get("radius",0))>=reach
		else:
			at=terrain.safe_position(at,reach)
			formation_safe=not terrain.blocked(at,reach)
	var spawned = {}
	var first = {}
	for blueprint in definitions:
		var e = spawn_actor(prefab, blueprint, at + Vector2(blueprint.x, blueprint.y) * 48.0, role, objective, formation_safe)
		spawned[blueprint.id] = e
		if blueprint.parent_unit == "0" and first.is_empty(): first = e
	for blueprint in definitions:
		if not spawned.has(blueprint.id): continue
		var e: Dictionary = spawned[blueprint.id]
		if spawned.has(blueprint.parent_unit):
			var parent: Dictionary = spawned[blueprint.parent_unit]
			e.parent = parent.uid
			e.offset = e.position - parent.position
			parent.parts.append(e.uid)
			if parent.kind == "AIBossUnit":
				e.range_modifier = float(parent.unit.get("bossRangeModifer", 0))
				e.damage_modifier = float(parent.unit.get("bossDamageModifer", 1)) * damage_modifier
	for e in spawned.values():
		if e.kind != "AIBossUnit": continue
		var selected = {}
		e.hp = 0.0
		for uid in e.parts:
			var part = entity(uid)
			var type = int(part.unit.aIBossPartType)
			if not selected.has(type):
				var choices: Array = db.kind("AIBossPart").filter(func(v): return int(v.bossThreatLevel) == int(e.unit.aIThreatLevel) and int(v.aIBossPartType) == type)
				if not choices.is_empty(): selected[type] = choices[rng.randi_range(0, choices.size() - 1)]
			if selected.has(type):
				part.guns.clear()
				for i in range(selected[type].coresList.size()):
					var slot = part.slots[i] if i < part.slots.size() else {"x": 0, "y": 0}
					part.guns.append({"id": selected[type].coresList[i], "cooldown": rng.randf(), "angle": 0.0, "offset": Vector2(slot.x, slot.y) * 48.0})
			e.hp += part.hp
		e.max_hp = e.hp
	var patrol=db.component(prefab,"AIPatrolManager")
	if not patrol.is_empty() and not first.is_empty():
		var members=spawned.values().filter(func(e):return e.kind=="AIPatrolUnit")
		var offsets:Array=members.map(func(e):return Vector2(e.position)-at)
		var outer=offsets.filter(func(offset):return offset.length()>1)
		var radius=0.0
		for offset in outer:radius+=offset.length()
		if not outer.is_empty():radius/=outer.size()
		var ring=preload("res://scripts/radial_formation.gd").ring(outer.size(),radius)
		var ring_index=0
		var slow=1000.0
		for e in members:
			if e.position.distance_to(at)>1:
				e.position=at+ring[ring_index];e.origin=e.position;ring_index+=1
			e.patrol=first.uid;e.patrol_offset=e.position-at
			slow=minf(slow,float(e.movement.get("enginePower",2)))
		patrols[first.uid]={"members":members.map(func(e):return e.uid),"position":at,"target":player.head+Vector2.from_angle(rng.randf()*TAU)*rng.randf()*patrol_radius*48,"chase":0.0,"speed":0.0,"max_speed":slow*0.5*48,"wait":0.0,"data":patrol,"movement":db.component(prefab,"AIPatrolMovement")}
	# Boss loadouts and patrol formation positions are finalized after spawn_actor.
	if terrain!=null:
		for e in spawned.values():
			var radius = float(e.radius)
			for uid in e.parts:
				var child = entity(uid)
				if not child.is_empty(): radius=maxf(radius,Vector2(child.offset).length()+float(child.radius))
			e.ground_radius=radius
			if not formation_safe or Vector2(e.position).distance_to(at)+radius>formation_radius(prefab)+.001:e.position=terrain.safe_position(e.position,radius)
			e.origin=e.position
			e.ground_previous=e.position
	if spatial_active: spatial.rebuild(enemies, db)
	return first

func nearest(at: Vector2, reach: float = INF) -> Dictionary:
	if spatial_active: return spatial.nearest(at, reach)
	var result = {}
	var best = reach * reach
	for e in enemies:
		if e.hp <= 0 or not e.damageable or e.role == "friendly":
			continue
		var distance = at.distance_squared_to(e.position)
		if distance < best:
			best = distance
			result = e
	return result

func refresh_spatial():
	if terrain!=null:
		for e in enemies: constrain_actor(e)
	spatial.rebuild(enemies, db)
	spatial_active = true

func refresh_spatial_positions():
	# AI and tethers already move through spatial_moved. Reconcile attached
	# parts after parent pulls without rebuilding every shield/UID bucket again.
	if not spatial_active or not is_same(spatial.actors,enemies) or spatial.by_uid.size()!=enemies.size():
		refresh_spatial();return
	for e in enemies:
		constrain_actor(e)
		spatial.moved(e)

func reconcile_attached_spatial():
	# Combat's root movement, encounter movement and late tethers all use
	# spatial_moved immediately. Only descendants need to inherit a late pull.
	# Keep refresh_spatial_positions as the full public reconciliation API.
	if not spatial_active or not is_same(spatial.actors,enemies) or spatial.by_uid.size()!=enemies.size():
		refresh_spatial();return
	for e in enemies:
		if int(e.get("parent",0))==0:continue
		constrain_actor(e)
		spatial.moved(e)

func spatial_moved(e: Dictionary):
	constrain_actor(e)
	if spatial_active: spatial.moved(e)

func constrain_actor(e: Dictionary):
	if terrain==null: return
	if int(e.get("parent",0))==0:
		var radius=float(e.get("ground_radius",e.radius))
		if not e.has("ground_checked_radius") or e.ground_checked_radius!=radius or e.get("ground_previous")!=e.position:
			e.position=terrain.move(e.get("ground_previous",e.position),e.position,radius)
			e.ground_checked_radius=radius
	else:
		# Attached boss/station pieces inherit the parent's protected footprint;
		# an area pull must not temporarily detach them into the pit.
		var owner=entity(int(e.parent))
		if not owner.is_empty():e.position=owner.position+Vector2(e.offset).rotated(owner.angle)
	e.ground_previous=e.position

func move_actor(e: Dictionary, desired: Vector2):
	e.ground_previous=e.position
	e.position=desired
	spatial_moved(e)

func ground_direction(e: Dictionary, target: Vector2) -> Vector2:
	if terrain == null: return Vector2(e.position).direction_to(target)
	var radius = float(e.get("ground_radius", e.radius))
	if e.get("role", "") != "friendly" and e.kind != "TraderUnit" and cave_enabled():
		return terrain.chase_direction(e.position, target, radius, e)
	return terrain.direction(e.position, target, radius, e)

func ground_step(e: Dictionary, direction: Vector2, distance: float) -> Vector2:
	# A short or coarse route can end inside this tick's stride. Landing on
	# the waypoint leaves the next turn inside the swept, verified corridor.
	var path: PackedVector2Array = e.get("cave_chase_path", e.get("cave_path", PackedVector2Array()))
	var waypoint: Vector2 = path[0] if not path.is_empty() else e.get("cave_leg_to", Vector2.INF)
	if waypoint.is_finite():
		var offset = waypoint - Vector2(e.position)
		if offset.normalized().is_equal_approx(direction): distance = minf(distance, offset.length())
	return direction * distance

func enemy_sight(e: Dictionary, target: Vector2) -> bool:
	if not cave_enabled(): return true
	var at: Vector2 = e.position
	var sight: Dictionary = e.get("enemy_sight", {})
	if not sight.is_empty() and (sight.clear or sight.revision == terrain.revision):
		if at == sight.at and target == sight.target: return sight.clear
		if float(e.age) < sight.until and at.distance_squared_to(sight.at) <= 12.0 * 12.0 and target.distance_squared_to(sight.target) <= 12.0 * 12.0:
			return sight.clear
	sight = {"at": at, "target": target, "until": float(e.age) + .15, "revision": terrain.revision, "clear": terrain.ray_clear(at, target)}
	e.enemy_sight = sight
	return sight.clear

func retreat_direction(e: Dictionary, target: Vector2) -> Vector2:
	var at: Vector2 = e.position
	var away = target.direction_to(at)
	if terrain == null or away.is_zero_approx(): return away
	var radius = float(e.get("ground_radius", e.radius))
	for angle in [0.0, .95, -.95, PI / 2, -PI / 2]:
		var direction = away.rotated(angle)
		if terrain.clear_segment(at, at + direction * 38.0, radius): return direction
	return Vector2.ZERO

func step_enemy_bite(e: Dictionary, dt: float):
	e.bite_left = maxf(0.0, float(e.bite_left) - dt)
	if e.bite_left > 0.0 or e.role == "friendly" or (use_contact_bounds and not could_contact_player(e)): return
	var at: Vector2 = e.position
	for i in player.parts.size():
		var part: Dictionary = player.parts[i]
		if part.hp <= 0 or part.get("cloaked", false): continue
		if at.distance_to(part.position) >= float(e.radius) + player.collision_radius(i) or not enemy_sight(e, part.position): continue
		hurt_player(i, 8.0 * e.damage_modifier, 6.0 * e.damage_modifier)
		e.bite_left = 1.2
		break

func check_ground_progress(e: Dictionary, start: Vector2, intended: Vector2, dt: float):
	if not cave_enabled() or dt <= 0: return
	var displacement = intended - start
	if displacement.length_squared() < .01 or (Vector2(e.position) - start).dot(displacement) >= displacement.length_squared() * .2:
		e.erase("cave_blocked_time")
		return
	e.cave_blocked_time = float(e.get("cave_blocked_time", 0.0)) + dt
	if e.cave_blocked_time < .35: return
	e.erase("cave_blocked_time")
	e.cave_chase_probe_at = 0.0
	terrain.reject_chase_route(e)

func cave_enabled() -> bool:
	return terrain != null and terrain.has_method("wall_hit") and terrain.enabled

func area_candidates(at: Vector2, reach: float) -> Array:
	return spatial.query(at-Vector2.ONE*absf(reach), at+Vector2.ONE*absf(reach)) if spatial_active and is_finite(reach) else enemies

func shield_candidates() -> Array:
	return spatial.shield_actors if spatial_active else enemies

func target_candidates(at: Vector2, reach: float) -> Array:
	return area_candidates(at, reach)

func projectile_candidates(b: Dictionary) -> Array:
	if not spatial_active: return enemies
	var margin = Vector2.ONE * (float(b.radius) + spatial.max_radius)
	return spatial.query(Vector2(b.previous).min(b.position)-margin, Vector2(b.previous).max(b.position)+margin)

func target_position(e: Dictionary) -> Vector2:
	return Mineral.aim_position(e,db) if e.get("kind","")=="Asteroid" else Vector2(e.position)

func projectile_hits(e: Dictionary, b: Dictionary) -> bool:
	if e.kind!="Asteroid":
		return Geometry2D.get_closest_point_to_segment(e.position,b.previous,b.position).distance_to(e.position)<e.radius+b.radius
	var reach=Mineral.bounds_radius(e,db)+float(b.radius)
	if Geometry2D.get_closest_point_to_segment(e.position,b.previous,b.position).distance_squared_to(e.position)>reach*reach: return false
	var contact=Mineral.sweep(e,b.previous,b.position,b.radius,db)
	if contact.is_empty(): return false
	b.mineral_contact={"uid":e.uid,"contact":contact}
	return true

func mineral_contact(e: Dictionary, b: Dictionary) -> Dictionary:
	if b.get("mineral_contact",{}).get("uid",-1)==e.uid: return b.mineral_contact.contact
	var contact=Mineral.contact(e,b,db)
	b.mineral_contact={"uid":e.uid,"contact":contact}
	return contact

func erode_mineral(e: Dictionary, b: Dictionary):
	if e.kind!="Asteroid": return
	var contact=mineral_contact(e,b)
	var removed=Mineral.erode(e,contact.position,db)
	b.erase("mineral_contact")
	if removed<=0: return
	# Stone chips are neutral; the original colored weapon impact stays intact.
	if effects.filter(func(f):return f.kind=="stone_chips").size()<32:
		effects.append({"kind":"stone_chips","position":contact.position,"direction":contact.normal,"life":.38,"seed":int(e.uid)*19+int(e.mineral.revision)*7,"size":clampf(sqrt(float(removed))*Mineral.pixel_scale(e,db)*.24,1.0,3.5)})

func target_for(core: Dictionary, at: Vector2, reach: float) -> Dictionary:
	var config:Dictionary=db.asset(core.get("radarConfiguration",""))
	var radar:String=config.get("class","ClosetTargetRadarConfiguration")
	if use_native_target_rank and (use_ranked_shields or not cave_enabled()) and radar not in ["RandomRadarConfiguration","LowestHealthTargetRadarConfiguration","StunnedRadarConfiguration"]:
		var ranked=NativeMath.compute(7,[target_candidates(at,reach),at,reach,int(RANK_MODES.get(radar,0)),db.catalog,bool(config.get("priortizeShield",true))])
		if ranked.size()==2:
			var visibility:Dictionary={}
			if not ranked[1].is_empty():
				var protected=native_ranked_visible(ranked[1],at,radar,visibility)
				if protected.visible:return protected.target
			return native_ranked_visible(ranked[0],at,radar,visibility).target
	var candidates:Array=[]
	var shielded:Array=[]
	var reach_squared=reach*reach
	for e in target_candidates(at,reach):
		if e.hp<=0 or not e.damageable or e.role=="friendly" or float(e.get("warp",0))>0 or e.get("cloaked",false) or at.distance_squared_to(e.position)>=reach_squared:continue
		candidates.append(e)
		if config.get("priortizeShield",true) and e.stun<=0:
			for gun in e.guns:
				var shield=db.asset(gun.id)
				if shield.get("class")=="ShieldCore" and float(gun.get("shield",shield.maxShieldHealth))>0:shielded.append(e);break
	if candidates.is_empty():return {}
	if radar=="RandomRadarConfiguration":
		if cave_enabled(): candidates = candidates.filter(func(e): return terrain.ray_clear(at, target_position(e)))
		return candidates[rng.randi_range(0,candidates.size()-1)] if not candidates.is_empty() else {}
	if use_ranked_shields and cave_enabled() and radar not in ["LowestHealthTargetRadarConfiguration","StunnedRadarConfiguration"]:
		var visibility:Dictionary={}
		if not shielded.is_empty():
			var prioritized=ranked_visible_target(shielded,at,radar,visibility)
			if prioritized.visible:return prioritized.target
		return ranked_visible_target(candidates,at,radar,visibility).target
	if cave_enabled() and not shielded.is_empty(): shielded = shielded.filter(func(e): return terrain.ray_clear(at, target_position(e)))
	if not shielded.is_empty():candidates=shielded
	# Test walls in target-priority order. The old scan raycast every temporary
	# "best so far", even though only the winning visible target was needed.
	# Explicit source indices preserve ties; random/repair/stunned keep their
	# distinct selection and RNG semantics below.
	if cave_enabled() and radar not in ["LowestHealthTargetRadarConfiguration","StunnedRadarConfiguration"]:
		var ranked:Array=[]
		var largest=radar in ["BiggestTargetRadarConfiguration","FurthestRadarConfiguration"]
		for i in candidates.size():
			var e:Dictionary=candidates[i]
			var value= float(e.max_hp) if radar in ["BiggestTargetRadarConfiguration","SmallestTargetRadarConfiguration"] else at.distance_squared_to(e.position)
			if largest and value<=0:continue
			ranked.append([ -value if largest else value,i,e])
		ranked.sort_custom(func(a,b):return a[0]<b[0] if a[0]!=b[0] else a[1]<b[1])
		for item in ranked:
			if not shielded.is_empty() or terrain.ray_clear(at,target_position(item[2])):return item[2]
		return {}
	var result:Dictionary={}
	var best=0.0 if radar in ["BiggestTargetRadarConfiguration","FurthestRadarConfiguration"] else (1.0 if radar=="LowestHealthTargetRadarConfiguration" else INF)
	for e in candidates:
		var value=at.distance_squared_to(e.position)
		match radar:
			"BiggestTargetRadarConfiguration","SmallestTargetRadarConfiguration":value=e.max_hp
			"LowestHealthTargetRadarConfiguration":
				if e.get("repair_owner",0)!=0:continue
				value=float(e.hp)/float(e.max_hp)
			"StunnedRadarConfiguration":
				if (e.kind.begins_with("AI") or e.kind=="TraderUnit") and (not cave_enabled() or terrain.ray_clear(at, target_position(e))):result=e
				continue
		if (value>best if radar in ["BiggestTargetRadarConfiguration","FurthestRadarConfiguration"] else value<best):
			if cave_enabled() and not terrain.ray_clear(at, target_position(e)): continue
			best=value;result=e
	return result

func native_ranked_visible(candidates:Array,at:Vector2,radar:String,visibility:Dictionary)->Dictionary:
	var largest=radar in ["BiggestTargetRadarConfiguration","FurthestRadarConfiguration"]
	var any_visible=false
	var walls=cave_enabled()
	for actor in candidates:
		if walls and not visibility.has(actor.uid):visibility[actor.uid]=terrain.ray_clear(at,target_position(actor))
		if not walls or visibility[actor.uid]:
			any_visible=true
			var value:float=float(actor.max_hp) if radar in ["BiggestTargetRadarConfiguration","SmallestTargetRadarConfiguration"] else at.distance_squared_to(actor.position)
			if value>0 if largest else value<INF:return {"visible":true,"target":actor}
	return {"visible":any_visible,"target":{}}

func ranked_visible_target(candidates:Array,at:Vector2,radar:String,visibility:Dictionary)->Dictionary:
	var ranked:Array=[]
	var largest=radar in ["BiggestTargetRadarConfiguration","FurthestRadarConfiguration"]
	for i in candidates.size():
		var e:Dictionary=candidates[i]
		var value:float=float(e.max_hp) if radar in ["BiggestTargetRadarConfiguration","SmallestTargetRadarConfiguration"] else at.distance_squared_to(e.position)
		ranked.append([-value if largest else value,i,e,value>0 if largest else value<INF])
	ranked.sort_custom(func(a,b):return a[0]<b[0] if a[0]!=b[0] else a[1]<b[1])
	var any_visible=false
	for item in ranked:
		var e:Dictionary=item[2]
		if not visibility.has(e.uid):visibility[e.uid]=terrain.ray_clear(at,target_position(e))
		if visibility[e.uid]:
			any_visible=true
			if item[3]:return {"visible":true,"target":e}
	return {"visible":any_visible,"target":{}}

func control_token(index: int) -> int:
	var part: Dictionary = player.parts[index]
	if not part.has("insect_source_token"):
		part.insect_source_token = next_control_source_token
		next_control_source_token += 1
	return int(part.insect_source_token)

func fire(core: Dictionary, at: Vector2, direction: Vector2, friendly: bool, chips: Dictionary = {}, damage_boost: float = 0.0, single: bool = false, barrel_index: int = 0, visual_scale: float = 1.0, control_source: String = ""):
	if evolution.fire(core,at,direction,friendly,chips,damage_boost,single,barrel_index,visual_scale,control_source): return
	var sound = db.asset(core.get("coreTurret", "")).get("fireAudioClipType",0)
	var projectile: Dictionary = db.asset(core.get("coreProjectile", ""))
	if projectile.is_empty():
		return
	mark_organ_attack(control_source,core)
	if friendly and core.has("mutation_weapon"):
		mutation_weapons.fire(core,at,direction,chips,damage_boost,control_source)
		return
	var source_token = 0
	if control_source.begins_with("player:"):
		var source_index = int(control_source.get_slice(":",1))
		if source_index >= 0 and source_index < player.parts.size():
			var source_part: Dictionary = player.parts[source_index]
			if not source_part.has("insect_source_token"):
				source_part.insect_source_token=next_control_source_token
				next_control_source_token+=1
			source_token=int(source_part.insect_source_token)
	var family = Feedback.family(projectile)
	shot_serial += 1
	var sound_event = Feedback.shot_sound(family,shot_serial)
	sound_event.type = int(sound); sound_event.position = at
	audio_events.append(sound_event)
	var count = int(core.get("barrageProjectileCount", 1)) if not single else 1
	if count>1 and float(core.get("barrageInterval",0))>0:
		var owner_index = evolution.source_index(control_source)
		barrages.append({"core":core,"at":at,"direction":direction,"friendly":friendly,"chips":chips,"boost":damage_boost,"count":count-1,"barrel_index":1,"timer":float(core.barrageInterval),"visual_scale":visual_scale,"control_source":control_source,"owner_uid":int(player.parts[owner_index].get("feedback_uid",0)) if owner_index>=0 else 0,"owner_core":str(core.get("id","")),"source_offset":at-player.weapon_origin(owner_index) if owner_index>=0 else Vector2.ZERO})
		count=1
	var barrel_prefab: String = db.asset(core.get("coreTurret", "")).get("turretsBarrels", "")
	var barrel_refs: Array = db.component(barrel_prefab,"TurretBarrelsController").get("barrels",[])
	var transforms: Dictionary = db.prefab_transforms.get(barrel_prefab,{})
	for i in range(count):
		if friendly:statistics.stat_BulletsFired=int(statistics.get("stat_BulletsFired",0))+1
		var barrel: Dictionary = {}
		if not barrel_refs.is_empty():barrel=transforms.get(str(int(barrel_refs[(barrel_index+i)%barrel_refs.size()].fileID)),{})
		var dir = direction.rotated(float(barrel.get("angle",0)))
		var muzzle = at + Vector2(float(barrel.get("x",0)),float(barrel.get("y",0))).rotated(direction.angle()+PI/2)*48*visual_scale
		effects.append(Feedback.decorate({"position":muzzle,"direction":dir,"radius":clampf(float(projectile.get("projectileDamage",{}).get("hullDamage",1))*0.15,2,10),"life":0.14,"kind":"muzzle","visual_scale":visual_scale},family,friendly))
		var damage: Dictionary = projectile.get("projectileDamage", {"hullDamage": 1, "shieldDamage": 1})
		var multiplier = (1.0 + damage_boost) * (1.0 + special.chip("MammothDamagePercentBoost", int(chips.get(5,0))))
		if friendly and not control_source.begins_with("enemy:"): multiplier *= momentum.damage_multiplier()
		var b = {"position": muzzle, "previous": muzzle, "velocity": dir * float(projectile.get("projectileSpeed", 20)) * 48.0, "life": maxf(0.1, float(projectile.get("projectileLifeTime", 2))), "data": projectile, "friendly": friendly, "damage": float(damage.hullDamage) * multiplier, "shield_damage": float(damage.shieldDamage) * multiplier, "pierce": int(projectile.get("targetPiercingCount", 1)) + int(special.chip("PiercingTargetCount",int(chips.get(3,0)))), "chips": chips, "hit": [], "age":0.0, "direction":dir, "homing_speed":0.0,"rot_speed":0.0, "radius": 4.0 * (1.0 + float(chips.get(5, 0)) * 0.5)}
		b.fx_family = family; b.origin = muzzle
		b.evolution_tier = int(core.get("evolution_tier",1))
		b.radius *= 1.0 + (b.evolution_tier-1)*0.12
		if float(core.get("evolution_area",1.0)) != 1.0:
			b.data = projectile.duplicate()
			b.data.projectileEffectArea = float(projectile.get("projectileEffectArea",0)) * float(core.evolution_area)
		b.evolution_echo = int(core.get("evolution_echo",0))
		b.evolution_echo_share = float(core.get("evolution_echo_share",0.0))
		b.evolution_target_uid = int(core.get("evolution_target_uid",0))
		ViscousMotion.initialize(b, shot_serial + i)
		b.insect_attack = InsectControls.attack_for(db.asset(core.get("coreTurret","")))
		b.control_source = control_source
		b.control_source_token = source_token
		if int(projectile.get("projectilePrefab",0)) in [45,46]:
			var target = entity(int(core.get("evolution_target_uid",0))) if friendly and core.has("evolution_target_uid") else (nearest(at,db.range_units(core.get("turretRange",4))*48) if friendly else {})
			if friendly and cave_enabled() and not target.is_empty() and not terrain.ray_clear(muzzle,target_position(target)): target={}
			if not target.is_empty():
				effects.append(Feedback.decorate({"position":muzzle,"end":visual_contact(target,b).position,"life":0.25 if family=="rail" else 0.32,"radius":0,"kind":"chain"},family,friendly))
				b.pierce = 1
				b.chips = chips.duplicate()
				b.line_jumps = int(projectile.targetPiercingCount)-1+int(special.chip("PiercingTargetCount",int(chips.get(3,0))))
				hit_enemy(target,b)
			elif not friendly:
				# Preserve the existing instantaneous hit; show Tesla's missing beam.
				if family=="tesla":
					effects.append(Feedback.decorate({"position":muzzle,"end":player_visual_contact(0,b).position,"life":0.32,"radius":0,"kind":"chain"},family,false))
				hurt_player(0,b.damage,b.shield_damage,b)
		else: bullets.append(b)

var phase_times:Dictionary={}
var diagnostic_times:Dictionary={}
var diagnostic_profile=false
var profile_enabled=OS.get_environment("RBPEW_PROFILE")=="1"
var use_ai_detail_profile=OS.get_environment("RBPEW_PROFILE_AI_DETAIL")=="1"
func mark_phase(label:String,started:int)->int:
	var now=Time.get_ticks_usec()
	if profile_enabled:phase_times[label]=int(phase_times.get(label,0))+now-started
	if diagnostic_profile:diagnostic_times[label]=int(diagnostic_times.get(label,0))+now-started
	return now

func request_skill(aim: Vector2) -> bool:
	return character_abilities.request_skill(aim)

func step(dt: float, aim: Vector2, shooting: bool, player_weapons_enabled: bool = true):
	if cave_enabled():
		terrain.begin_navigation_frame(dt)
	spatial_active = false
	var preparation_started=Time.get_ticks_usec() if profile_enabled or diagnostic_profile else 0
	momentum.step(dt)
	character_abilities.update(dt)
	var player_push=Knockback.take_displacement(player.parts[0],dt)
	if not player_push.is_zero_approx():
		player.move_head(player.head+player_push)
		player.refresh_positions()
	refresh_spatial()
	if profile_enabled or diagnostic_profile:mark_phase("spatial_prepare",preparation_started)
	player.step_feedback(dt)
	segment_sound_cooldown=maxf(0,segment_sound_cooldown-dt)
	step_scraps(dt)
	player.begin_support_tick()
	if use_player_equipment_cache:
		cached_player_shields.clear()
		for i in player.parts.size():
			if player.effective_core(i).get("class")=="ShieldCore":cached_player_shields.append(i)
		player_shield_cache_active=true
	var measured=Time.get_ticks_usec()
	step_patrols(dt)
	special.step(dt)
	evolution.step(dt,player_weapons_enabled)
	measured=mark_phase("patrol_special",measured)
	for salvo in barrages.duplicate():
		if str(salvo.get("control_source", "")).begins_with("player:") and not player_weapons_enabled:continue
		if int(salvo.get("owner_uid",0))>0:
			var owner_index=evolution.owner_index(int(salvo.owner_uid),str(salvo.get("owner_core","")))
			if owner_index<0:barrages.erase(salvo);continue
			if player.parts[owner_index].stun>0:continue
			salvo.control_source="player:"+str(owner_index)
			salvo.at=player.weapon_origin(owner_index)+Vector2(salvo.get("source_offset",Vector2.ZERO))
			if cave_enabled() and not terrain.ray_clear(player.weapon_origin(owner_index),salvo.at):salvo.at=player.weapon_origin(owner_index)
		salvo.timer -= dt
		if salvo.timer<=0:
			fire(salvo.core,salvo.at,salvo.direction,salvo.friendly,salvo.chips,salvo.boost,true,salvo.barrel_index,float(salvo.get("visual_scale",1)),str(salvo.get("control_source","")))
			salvo.barrel_index+=1
			salvo.count-=1
			salvo.timer+=float(salvo.core.barrageInterval)
			if salvo.count<=0: barrages.erase(salvo)
	# The index is updated by special movement and remains valid for targeting.
	for i in range(player.parts.size()):
		var p: Dictionary = player.parts[i]
		p.organ_pulse=maxf(0,float(p.get("organ_pulse",0))-dt)
		p.recoil=maxf(0.0,float(p.get("recoil",0))-dt*42.0)
		SegmentFeedback.step_hit(p,dt)
		p.fx_cooldown=maxf(0.0,float(p.get("fx_cooldown",0))-dt)
		p.cooldown -= dt * momentum.rate_multiplier()
		p.stun = maxf(0, p.stun - dt)
		if p.hp <= 0 or p.stun > 0:
			continue
		var c: Dictionary = player.effective_core(i)
		if c.has("coreProjectile"):
			var chips: Dictionary = player.chips(i)
			var emitter: Vector2 = player.weapon_origin(i)
			var reach = db.range_units(c.get("turretRange", 1)) * 48.0 * (1.0 + player.stats.get("17" if i == 0 else "3", 0.0) + player.upgrade_bonus(c.id, "RangePercent"))
			var target = character_abilities.focus_target(p.position, reach, target_for(c, p.position, reach))
			var dir: Vector2 = (aim - emitter).normalized()
			# HQ defaults to its normal radar; held input temporarily overrides it.
			# The manual-aim chip still requires explicit input for adjacent guns.
			var manual: bool = shooting if i == 0 else chips.has(6)
			if not manual:
				dir = Vector2.from_angle(p.angle) if target.is_empty() else (target_position(target) - emitter).normalized()
			p.angle = rotate_toward(p.angle,dir.angle(),deg_to_rad(float(c.get("turretRotateSpeed",360)))*dt)
			if db.asset(c.coreProjectile).get("class")=="ContinuousProjectile":
				if player_weapons_enabled and ((manual and shooting) or (not manual and not target.is_empty())):
					p.organ_pulse=0.18
					player.pulse_chip_sources(i)
					special.continuous(c,emitter,Vector2.from_angle(p.angle),true,chips,player.attack_boost(i,c),dt,"player:"+str(i),player.stats.get("17" if i == 0 else "3",0.0)+player.upgrade_bonus(c.id,"RangePercent"))
				continue
			if player_weapons_enabled and p.cooldown <= 0 and ((manual and shooting) or (not manual and not target.is_empty())) and absf(angle_difference(p.angle,dir.angle()))<deg_to_rad(float(c.get("turretErrorAngle",2))):
				var rate = float(c.get("turretRateOfFire", 1)) * (1.0 + player.stats.get("13" if i == 0 else "2", 0.0) + player.upgrade_bonus(c.id, "RateOfFirePercent"))
				p.cooldown = 1.0 / maxf(rate, 0.01)
				fire(c, emitter, dir, true, chips, player.attack_boost(i,c), false, int(p.get("barrel_index",0)),player.weapon_visual_scale(i),"player:"+str(i))
				p.organ_pulse=0.18
				player.pulse_chip_sources(i)
				p.barrel_index=int(p.get("barrel_index",0))+1
				p.recoil=float(Feedback.profile(Feedback.family(c)).recoil)
		elif c["class"] == "ShieldCore":
			p.shield_delay -= dt
			if p.shield_delay <= 0:
				var capacity=float(c.maxShieldHealth)*(1+player.upgrade_bonus(c.id,"ShieldHealthPercent"))
				if p.get("shield_broken",false):
					p.shield=capacity/2;p.shield_broken=false;audio_events.append({"type":50,"position":p.position})
					player.pulse_feedback(i,"shield_recharge",0.7)
					player.emit_feedback("shield_recharge",[p.feedback_uid])
				else:
					if p.shield < capacity: player.pulse_feedback(i,"shield_recharge")
					p.shield = minf(capacity, p.shield + float(c.shieldRechargeRate)*(1+player.upgrade_bonus(c.id,"ShieldRechargeRatePercent")) * dt)
		elif c["class"] == "RepairCore":
			for neighbor_index in player.adjacent_part_indices(i, true):
				var other: Dictionary = player.parts[neighbor_index]
				if other.hp > 0:
					if other.hp < other.max_hp:
						player.pulse_feedback(i,"repair")
						player.pulse_feedback(neighbor_index,"healed")
					other.hp = minf(other.max_hp, other.hp + float(c.get("repairAmountPerSec", 4)) * dt)
		elif c["class"] == "DroneCore":
			ensure_drones(i, c)
	measured=mark_phase("player_weapons",measured)
	# This synchronous loop does not write catalog metadata. Rebuild inputs each
	# tick so replaced cores, changed projectile classes and live tuning apply
	# immediately, without adding cached fields to saved actor/gun dictionaries.
	enemy_core_frame.clear()
	enemy_drone_frame_counts.clear()
	enemy_drone_frame_active=use_enemy_core_frame
	ai_component_frame.clear()
	ai_component_frame_active=use_ai_component_frame
	reset_contact_bounds()
	var motion_prepare_started=Time.get_ticks_usec() if use_ai_detail_profile and (profile_enabled or diagnostic_profile) else 0
	if use_far_motion:
		var protected_hulls=Rect2();var has_hull=false
		for i in player.parts.size():
			var part:Dictionary=player.parts[i]
			if float(part.hp)<=0:continue
			var hull=Rect2(Vector2(part.position),Vector2.ZERO).grow(player.collision_radius(i))
			protected_hulls=protected_hulls.merge(hull) if has_hull else hull
			has_hull=true
		far_motion.begin_frame(far_motion_camera,far_motion_view_size,far_motion_zoom,enemies,db,dt,player.head,protected_hulls)
	if use_ai_detail_profile and (profile_enabled or diagnostic_profile):mark_phase("enemy_motion_prepare",motion_prepare_started)
	for e:Dictionary in enemies:
		for gun:Dictionary in e.guns: gun.organ_pulse=maxf(0,float(gun.get("organ_pulse",0))-dt)
		e.feedback_left=maxf(0,float(e.get("feedback_left",0))-dt)
		e.fx_cooldown=maxf(0,float(e.get("fx_cooldown",0))-dt)
		if e.kind == "AIBossUnit":
			e.hp = 0.0
			for uid in e.parts:
				e.hp += maxf(0, entity(uid).get("hp", 0))
		if e.hp <= 0:
			continue
		e.age += dt
		var soft_started=Time.get_ticks_usec() if profile_enabled or diagnostic_profile else 0
		SoftInsect.step(e,dt)
		if profile_enabled or diagnostic_profile:mark_phase("enemy_soft_body",soft_started)
		e.warp = maxf(0, e.warp - dt)
		e.stun = maxf(0, e.stun - dt)
		if not use_absent_knockback or e.has("knockback_velocity"):
			if Knockback.movable(e):
				var push=Knockback.take_displacement(e,dt)
				if not push.is_zero_approx():
					e.position+=push
					spatial_moved(e)
			else:e.erase("knockback_velocity")
		if e.stun > 0 or e.warp > 0:
			continue
		if e.get("despawn", false): continue
		if encounters != null and encounters.move_actor(e, dt): continue
		var movement_start: Vector2 = e.position
		var target: Vector2 = player.head if not e.get("target_mission", false) else mission_target
		if e.role == "friendly":
			var foe = nearest(e.position, 1400)
			if not foe.is_empty(): target = target_position(foe)
		var delta: Vector2 = target - e.position
		if e.unit.get("isDisableIfFar", false):
			var distance_sq = delta.length_squared()
			var remote_ambient = distance_sq > 1800.0 * 1800.0 and e.age > 8.0 and e.group in ["ambient_swarm", "ambient_wave"]
			if remote_ambient or distance_sq > despawn_radius * despawn_radius * 48.0 * 48.0:
				e.despawn = true
				continue
		# Attached boss guns have zero independent drive. The general movement
		# pipeline ultimately constrains them to this same parent pose again;
		# retain feedback and weapons but avoid its root navigation/drive work.
		var attached_parent=entity(int(e.parent)) if use_parent_pose_fastpath and terrain!=null and e.kind=="AIBossPartController" and e.parent!=0 else null
		if use_stationary_root_fastpath and e.parent==0 and e.mission_controlled and e.kind in ["AIStation","AIStationPartController","AIGuardUnitController","Asteroid","ContainerObject","SpawnerStation"] and not e.has("patrol"):
			# These mission roots have zero drive and never steer. Keep their
			# exact collision/index update; feedback and guns still run every tick.
			var stationary_started=Time.get_ticks_usec() if profile_enabled or diagnostic_profile else 0
			spatial_moved(e)
			if profile_enabled or diagnostic_profile:mark_phase("enemy_collision",stationary_started)
		elif attached_parent!=null and not attached_parent.is_empty():
			var attached_started=Time.get_ticks_usec() if profile_enabled or diagnostic_profile else 0
			e.position=attached_parent.position+Vector2(e.offset).rotated(attached_parent.angle)
			e.angle=attached_parent.angle
			delta=target-e.position
			e.ground_previous=e.position
			if spatial_active:spatial.moved(e)
			if profile_enabled or diagnostic_profile:mark_phase("enemy_collision",attached_started)
		else:
			var speed = float(e.movement.get("enginePower", 2)) * 48.0
			var stop = float(e.stop_distance)
			if e.has("bite_left"): stop = float(e.radius) + player.collision_radius(0) - 4.0
			if e.has("patrol") and patrols.has(e.patrol):
				delta=Vector2(patrols[e.patrol].position)+Vector2(e.patrol_offset)-Vector2(e.position)
				stop=24.0
			if e.kind == "TraderUnit":
				delta = -delta if e.role != "friendly" else Vector2.RIGHT
			var target_distance:float=delta.length()
			if e.kind == "AIFollowingUnit": stop = float(e.movement.get("stoppingdDis", 0)) * 48.0
			var retreating = e.kind == "AIFollowingUnit" and target_distance < float(e.movement.get("runningAwayDistance", 0)) * 48.0
			# Navigation changes movement intent only; retain the real target for guns.
			var navigation_delta = delta

			if e.kind in ["AIStation", "AIStationPartController", "AIGuardUnitController", "AIBossPartController", "Asteroid", "ContainerObject", "SpawnerStation"] or e.mission_controlled:
				speed = 0
			if e.kind == "AIBossUnit":
				e.active = target_distance < float(e.unit.get("bossActionRadiuos", 30)) * 48.0
				var boost = source_component(e.components, "AIBossBoostSystem")
				e.boost_cooldown -= dt
				e.boost_left -= dt
				if e.boost_left > 0:
					speed = (float(e.movement.enginePower) + float(e.movement.get("boostEnginePower", 5))) * 48.0
				elif e.boost_left > -dt:
					e.boost_cooldown = float(boost.get("boostTimerDelay", 10))
				elif e.active and e.boost_cooldown <= 0 and target_distance > float(boost.get("boostActivationRadious", 7.5)) * 48 and absf(angle_difference(e.angle, delta.angle())) < deg_to_rad(float(boost.get("boostActivationAngle", 25))):
					e.boost_left = float(boost.get("boostDuration", 3))
				elif e.heat_speed:
					var factor = maxf(1.0, heat) if e.active else heat
					speed *= factor * (float(e.movement.get("speedAfterTimerModifier", 2)) if factor > 1 else 1.0)
			# Remote root movement is scheduled only outside conservative view and weapon bounds.
			# Feedback, ages, boost clocks, weapons, projectiles and attached poses stay per tick.
			var motion_budget_started=Time.get_ticks_usec() if use_ai_detail_profile and (profile_enabled or diagnostic_profile) else 0
			var drive_dt=far_motion.consume(e,dt,speed) if use_far_motion else dt
			if use_ai_detail_profile and (profile_enabled or diagnostic_profile):mark_phase("enemy_motion_budget",motion_budget_started)
			if not use_far_motion or drive_dt!=0 or dt<=0:
				if speed>0 and e.parent==0 and not e.mission_controlled:
					var navigation_started=Time.get_ticks_usec() if profile_enabled or diagnostic_profile else 0
					if not e.guns.is_empty() and not e.has("patrol") and (target_distance <= stop or retreating) and not enemy_sight(e, target):
						stop = 0.0
						retreating = false
					var drive_target = target if not e.has("patrol") and e.kind != "TraderUnit" else movement_start + delta
					if e.has("patrol") and patrols.has(e.patrol) and terrain != null and target_distance < 144.0 and terrain.blocked(drive_target, float(e.get("ground_radius", e.radius))):
						drive_target = patrols[e.patrol].position
						target_distance = movement_start.distance_to(drive_target)
					var drive_direction = delta.normalized()
					if retreating:
						drive_direction = retreat_direction(e, target)
					elif target_distance > stop:
						drive_direction = ground_direction(e, drive_target)
					navigation_delta = drive_direction * target_distance
					if profile_enabled or diagnostic_profile:mark_phase("enemy_navigation",navigation_started)
				if e.parent != 0:
					var parent = entity(e.parent)
					if not parent.is_empty():
						e.position = parent.position + Vector2(e.offset).rotated(parent.angle)
						e.angle = parent.angle
						delta = target - e.position
						target_distance=delta.length()
				# A missing route is a wait state, including while cave A* is prepared
				# across frames. Vector2.ZERO.angle() is 0, not a valid steering heading.
				var has_direction = not navigation_delta.is_zero_approx()
				var path_direction = navigation_delta.normalized()
				# The body can turn gradually, but ground drive must use the
				# heading the clearance planner actually checked.
				var following_detour = e.has("cave_chase_path") or (e.has("cave_path") and not e.cave_path.is_empty()) or (e.get("cave_pursuit", false) and e.get("cave_visible", false))
				if e.kind=="AIFollowingUnit" and has_direction:
					var modifier = float(e.movement.get("movingBackSpeedPercent", 0.6)) if retreating else (1.0 if target_distance > stop else 0.0)
					var travel = speed * modifier * drive_dt
					e.position += ground_step(e, path_direction, travel) if following_detour and not retreating else path_direction * travel
					speed=0
				if e.kind=="AIPatrolUnit" and not has_direction:
					e.moving_speed=0.0;e.rotation_speed=0.0
				elif e.kind=="AIPatrolUnit" and target_distance>stop:
					var engine=float(e.movement.get("enginePower",2))
					var error=absf(rad_to_deg(angle_difference(e.angle,navigation_delta.angle())))
					var max_rotation=engine*25
					var desired_speed=0.0 if error>60 else (1-error/60)*engine*48
					var desired_rotation=max_rotation if error>60 else error/60*max_rotation
					e.moving_speed=lerpf(float(e.get("moving_speed",0)),desired_speed,minf(1,engine/2*drive_dt))
					e.rotation_speed=lerpf(float(e.get("rotation_speed",0)),desired_rotation,minf(1,max_rotation/8*drive_dt))
					var travel = e.moving_speed * drive_dt
					e.position += ground_step(e, path_direction, travel) if following_detour else Vector2.from_angle(e.angle) * travel
					e.angle=rotate_toward(e.angle,navigation_delta.angle(),deg_to_rad(e.rotation_speed)*drive_dt)
				else:
					if has_direction and target_distance>stop:
						var travel = speed * drive_dt
						e.position += ground_step(e, path_direction, travel) if following_detour and e.boost_left <= 0 else Vector2.from_angle(e.angle) * travel
					if has_direction and e.boost_left<=0 and not e.mission_controlled and e.parent==0:
						var rotation_speed=float(e.movement.get("enginePower",2))*float(e.movement.get("rotEngineModifier",12))
						if e.kind=="AIBossUnit" and e.heat_speed:rotation_speed*=maxf(1,heat) if e.active else heat
						e.angle=rotate_toward(e.angle,(delta if retreating else navigation_delta).angle(),deg_to_rad(rotation_speed)*drive_dt)
				e.position = movement_start + (Vector2(e.position)-movement_start)*insect_control_system.movement_factor(e,dt)
				var intended: Vector2 = e.position
				var collision_started=Time.get_ticks_usec() if profile_enabled or diagnostic_profile else 0
				spatial_moved(e)
				if not retreating: check_ground_progress(e, movement_start, intended, drive_dt)
				if profile_enabled or diagnostic_profile:mark_phase("enemy_collision",collision_started)
		var kamikaze=enemy_kamikaze_component(e)
		if not kamikaze.is_empty() and (not use_contact_bounds or could_contact_player(e)):
			for i in range(player.parts.size()):
				if player.parts[i].hp>0 and not player.parts[i].get("cloaked",false) and e.position.distance_to(player.parts[i].position)<e.radius+player.collision_radius(i):
					# Resolve contact and splash together during death cleanup. The
					# contact hull can lie outside a small blast's center radius.
					e.kamikaze_contact=i;e.hp=0;e.self_destructed=true;break
		if e.hp<=0:continue
		if e.has("bite_left"): step_enemy_bite(e, dt)
		if e.unit.get("UseActionDistance",false) and e.position.distance_to(target)>e.action_distance:continue
		if e.has("patrol") and not e.guns.is_empty(): delta = target - Vector2(e.position)

		var weapons_started=Time.get_ticks_usec() if profile_enabled or diagnostic_profile else 0
		if use_enemy_core_frame and not e.guns.is_empty():
			var weapon_angle=delta.angle()
			var weapon_delta_length:float=-1.0
			var weapon_target_distance:float=-1.0
			for gun:Dictionary in e.guns:
				var inputs:EnemyCoreFrame=enemy_core_frame.get(gun.id)
				if inputs==null:
					inputs=EnemyCoreFrame.new(db.asset(gun.id),db)
					enemy_core_frame[gun.id]=inputs
				var core:Dictionary=inputs.core
				gun.angle=rotate_toward(gun.angle,weapon_angle,inputs.rotation*dt)
				gun.cooldown-=dt
				if inputs.kind==1:
					ensure_enemy_drones(e,gun,core);continue
				if inputs.kind==2:
					gun.shield_delay=float(gun.get("shield_delay",0))-dt
					if gun.shield_delay<=0:
						if gun.get("shield_broken",false):gun.shield=float(core.maxShieldHealth)/2;gun.shield_broken=false
						else:gun.shield=minf(float(core.maxShieldHealth),float(gun.get("shield",core.maxShieldHealth))+float(core.shieldRechargeRate)*dt)
					continue
				if inputs.kind==3:
					if weapon_delta_length<0:weapon_delta_length=delta.length()
					if not weapon_delta_length<inputs.reach:continue
				else:
					if gun.cooldown>0:continue
					if weapon_target_distance<0:weapon_target_distance=e.position.distance_to(target)
					if not weapon_target_distance<inputs.reach*(1.0+e.range_modifier):continue
				if absf(angle_difference(gun.angle,weapon_angle))>=inputs.error:continue
				if not enemy_sight(e, target): continue
				if inputs.kind==3:
					gun.organ_pulse=0.18
					special.continuous(core,e.position,delta.normalized(),e.role=="friendly",{},e.damage_modifier-1,dt,"enemy:"+str(e.uid)+":"+str(e.guns.find(gun)))
				else:
					fire(core,e.position+Vector2(gun.get("offset",Vector2.ZERO)).rotated(e.angle),Vector2.from_angle(gun.angle),e.role=="friendly",{},e.damage_modifier-1.0,false,int(gun.get("barrel_index",0)),1.0,"enemy:"+str(e.uid)+":"+str(e.guns.find(gun)))
					gun.organ_pulse=0.18
					gun.barrel_index=int(gun.get("barrel_index",0))+1
					gun.cooldown=1.0/maxf(0.1,float(core.get("turretRateOfFire",1)))
		elif use_enemy_gun_inputs and not e.guns.is_empty():
			var weapon_angle=delta.angle()
			var weapon_delta_length:float=-1.0
			var weapon_target_distance:float=-1.0
			for gun:Dictionary in e.guns:
				var core:Dictionary=db.asset(gun.id)
				gun.angle=rotate_toward(gun.angle,weapon_angle,deg_to_rad(float(core.get("turretRotateSpeed",360)))*dt)
				gun.cooldown-=dt
				var core_class=core.get("class")
				if core_class=="DroneCore":
					ensure_enemy_drones(e,gun,core);continue
				if core_class=="ShieldCore":
					gun.shield_delay=float(gun.get("shield_delay",0))-dt
					if gun.shield_delay<=0:
						if gun.get("shield_broken",false):gun.shield=float(core.maxShieldHealth)/2;gun.shield_broken=false
						else:gun.shield=minf(float(core.maxShieldHealth),float(gun.get("shield",core.maxShieldHealth))+float(core.shieldRechargeRate)*dt)
					continue
				if absf(angle_difference(gun.angle,weapon_angle))>=deg_to_rad(float(core.get("turretErrorAngle",2))):continue
				if db.asset(core.get("coreProjectile","")).get("class")=="ContinuousProjectile":
					if weapon_delta_length<0:weapon_delta_length=delta.length()
					if weapon_delta_length<db.range_units(core.get("turretRange",1))*48 and enemy_sight(e, target):
						gun.organ_pulse=0.18
						special.continuous(core,e.position,delta.normalized(),e.role=="friendly",{},e.damage_modifier-1,dt,"enemy:"+str(e.uid)+":"+str(e.guns.find(gun)))
					continue
				if gun.cooldown<=0:
					# Collision can adjust e.position after delta was formed. Keep
					# this distinct distance expression for ordinary projectile guns.
					if weapon_target_distance<0:weapon_target_distance=e.position.distance_to(target)
					if weapon_target_distance<db.range_units(core.get("turretRange",1))*48*(1.0+e.range_modifier) and enemy_sight(e, target):
						fire(core,e.position+Vector2(gun.get("offset",Vector2.ZERO)).rotated(e.angle),Vector2.from_angle(gun.angle),e.role=="friendly",{},e.damage_modifier-1.0,false,int(gun.get("barrel_index",0)),1.0,"enemy:"+str(e.uid)+":"+str(e.guns.find(gun)))
						gun.organ_pulse=0.18
						gun.barrel_index=int(gun.get("barrel_index",0))+1
						gun.cooldown=1.0/maxf(0.1,float(core.get("turretRateOfFire",1)))
		else:
			for gun:Dictionary in e.guns:
				gun.angle = rotate_toward(gun.angle,delta.angle(),deg_to_rad(float(db.asset(gun.id).get("turretRotateSpeed",360)))*dt)
				gun.cooldown -= dt
				var core: Dictionary = db.asset(gun.id)
				if core.get("class")=="DroneCore":
					ensure_enemy_drones(e,gun,core);continue
				if core.get("class")=="ShieldCore":
					gun.shield_delay = float(gun.get("shield_delay",0))-dt
					if gun.shield_delay<=0:
						if gun.get("shield_broken",false):gun.shield=float(core.maxShieldHealth)/2;gun.shield_broken=false
						else:gun.shield = minf(float(core.maxShieldHealth),float(gun.get("shield",core.maxShieldHealth))+float(core.shieldRechargeRate)*dt)
					continue
				if absf(angle_difference(gun.angle,delta.angle()))>=deg_to_rad(float(core.get("turretErrorAngle",2))):continue
				if db.asset(core.get("coreProjectile","")).get("class")=="ContinuousProjectile":
					if delta.length()<db.range_units(core.get("turretRange",1))*48 and enemy_sight(e, target):
						gun.organ_pulse=0.18
						special.continuous(core,e.position,delta.normalized(),e.role=="friendly",{},e.damage_modifier-1,dt,"enemy:"+str(e.uid)+":"+str(e.guns.find(gun)))
					continue
				if gun.cooldown <= 0 and e.position.distance_to(target) < db.range_units(core.get("turretRange", 1)) * 48 * (1.0 + e.range_modifier) and enemy_sight(e, target):
					fire(core, e.position + Vector2(gun.get("offset", Vector2.ZERO)).rotated(e.angle), Vector2.from_angle(gun.angle), e.role == "friendly", {}, e.damage_modifier - 1.0, false, int(gun.get("barrel_index",0)),1.0,"enemy:"+str(e.uid)+":"+str(e.guns.find(gun)))
					gun.organ_pulse=0.18
					gun.barrel_index=int(gun.get("barrel_index",0))+1
					gun.cooldown = 1.0 / maxf(0.1, float(core.get("turretRateOfFire", 1)))
		if profile_enabled or diagnostic_profile:mark_phase("enemy_weapons",weapons_started)
	measured=mark_phase("enemy_ai",measured)
	enemy_drone_frame_active=false
	ai_component_frame_active=false
	if not use_incremental_refresh:spatial_active=false
	insect_control_system.advance(dt,self)
	var reconcile_started=Time.get_ticks_usec() if profile_enabled or diagnostic_profile else 0
	if use_incremental_refresh:
		if use_attached_only_reconcile:reconcile_attached_spatial()
		else:refresh_spatial_positions()
	else:refresh_spatial()
	if profile_enabled or diagnostic_profile:mark_phase("spatial_reconcile",reconcile_started)
	step_drones(dt)
	step_enemy_drones(dt)
	mutation_weapons.step(dt)
	ProjectileTrails.advance_actors(drones,dt)
	ProjectileTrails.advance_actors(enemy_drones,dt)
	measured=mark_phase("drones",measured)
	# Projectile hits queue impulses; displacement resumes on the next combat tick.
	var indexed_hulls=false
	if use_player_hull_index and player.parts.size()>4:
		var incoming=0
		for shot in bullets:
			if not shot.friendly:incoming+=1
			if incoming>=3:indexed_hulls=true;break
		if indexed_hulls:player_hulls.rebuild(player)
	for b in bullets:
		b.erase("trail_contact")
		b.life -= dt
		b.previous = b.position
		b.age += dt
		if b.data["class"] in ["HomingProjectile", "AreaHomingProjectile"]:
			b.homing_speed = lerpf(b.homing_speed,float(b.data.maxMovingSpeed)*48,minf(1,float(b.data.acceleration)*dt))
			if b.age>=float(b.data.projectileTargetDelay):
				var target = entity(int(b.get("evolution_target_uid",0))) if b.friendly and int(b.get("evolution_target_uid",0))>0 else {}
				if target.is_empty() or (b.friendly and not evolution.target_valid(target)):target=nearest(b.position) if b.friendly else {"position":player.head}
				if not target.is_empty():
					b.rot_speed = lerpf(b.rot_speed,float(b.data.maxRotSpeed),minf(1,float(b.data.rotAcceleration)*dt))
					b.direction = Vector2.from_angle(rotate_toward(Vector2(b.direction).angle(),(target_position(target)-Vector2(b.position)).angle(),deg_to_rad(b.rot_speed)*dt))
			b.velocity = Vector2(b.direction)*b.homing_speed
		if b.data["class"]=="SonicBasicProjectile": b.radius = minf(1,b.age)*float(b.data.sonicWaveLength)*24

		ViscousMotion.advance(b, dt)
		var rock_hit: Dictionary = {}
		if cave_enabled():
			rock_hit = terrain.wall_hit(b.previous, b.position, maxf(0, float(b.radius)))
			if not rock_hit.is_empty(): b.position = rock_hit.position
		if b.friendly:
			for e in projectile_candidates(b):
				if e.hp <= 0 or e.warp>0 or not e.damageable or e.role == "friendly" or e.uid in b.hit:
					continue
				if projectile_hits(e,b):
					b.trail_contact=(mineral_contact(e,b) if e.kind=="Asteroid" else Feedback.surface_contact(e.position,e.radius,b)).position
					hit_enemy(e, b)
					b.hit.append(e.uid)
					b.pierce -= 1
					if b.pierce <= 0:
						b.life = 0
						break
		else:
			for ally in (spatial.allies if spatial_active else enemies):
				if ally.role != "friendly" or ally.hp <= 0 or ally.warp > 0: continue
				if Geometry2D.get_closest_point_to_segment(ally.position, b.previous, b.position).distance_to(ally.position) < ally.radius + b.radius:
					b.trail_contact=Feedback.surface_contact(ally.position,ally.radius,b).position
					hit_enemy(ally, b)
					b.life = 0
					break
			if b.life <= 0: continue
			for i in (player_hulls.candidates(b.previous,b.position) if indexed_hulls else range(player.parts.size())):
				var p: Dictionary = player.parts[i]
				var radius:float=player_hulls.radii[i] if indexed_hulls else player.collision_radius(i)
				if p.hp > 0 and not p.get("cloaked",false) and Geometry2D.get_closest_point_to_segment(p.position, b.previous, b.position).distance_to(p.position) < radius:
					b.trail_contact=player_visual_contact(i,b).position
					hit_player(i,b)
					b.life = 0
					break
		if not rock_hit.is_empty():
			b.life = 0
			if effects.size() < 160: effects.append({"kind":"stone_chips","position":rock_hit.position,"direction":rock_hit.normal,"life":0.2,"seed":int(b.get("id",0)),"size":1.0})
	spatial_active=false
	measured=mark_phase("projectiles",measured)
	ProjectileTrails.advance(bullets, projectile_trails, dt)
	bullets = bullets.filter(func(b): return b.life > 0)
	for e in enemies:
		if e.hp <= 0:
			momentum.on_kill(e, self)
			if encounters != null: encounters.on_death(e)
			var kamikaze=source_component(e.components,"KamikazeTrigger")
			if not kamikaze.is_empty():
				for i in range(player.parts.size()):
					if i==int(e.get("kamikaze_contact",-1)) or player.parts[i].position.distance_to(e.position)<float(kamikaze.explosionArea)*48:hurt_player(i,float(kamikaze.explosionDamage.hullDamage),float(kamikaze.explosionDamage.shieldDamage))
			destroyed.append({"uid": e.uid, "kind": e.kind, "group": e.group, "parent": e.parent, "objective": e.objective, "position": e.position, "unit": e.unit})
			kills += 1
			var stat_key={"Asteroid":"stat_AsteroidsDestroyed","ContainerObject":"stat_ContainersDestroyed","AISwarmingUnit":"stat_ShipsDestroyed","AIFollowingUnit":"stat_ShipsDestroyed"}.get(e.kind,"")
			if stat_key!="":statistics[stat_key]=int(statistics.get(stat_key,0))+1
			if e.damageable: destruction += e.max_hp
			if e.kind == "AIBossUnit":
				boss_kills += 1
				statistics.stat_BossesKilled=boss_kills
				var key={3:"stat_EndBossKilled",4:"stat_MiniBossKilled",6:"stat_MidBossKilled"}.get(int(e.unit.get("aIThreatLevel",3)),"stat_EndBossKilled")
				statistics[key]=int(statistics.get(key,0))+1
				boss_score += int(e.unit.get("bossRating",5000))
				for pack in e.unit.get("rewardPacksList",[]):loot.append({"position":e.position,"value":0,"pack":true,"pack_ids":[pack],"rarity":3})
			if e.parent != 0:
				var parent = entity(e.parent)
				if not parent.is_empty():
					var warp = source_component(parent.components, "AIWarpManager")
					var remaining = parent.parts.filter(func(uid): return entity(uid).get("hp", 0) > 0).size()
					if warp.get("activateWarping", false) and remaining in db.packed(warp.get("PartsCountWarp")):
						var destination = player.head + Vector2.from_angle(rng.randf() * TAU) * float(warp.get("warpRadius", 50)) * 48
						parent.position = terrain.safe_position(destination,float(parent.get("ground_radius",parent.radius))) if terrain!=null else destination
						parent.ground_previous=parent.position
						parent.warp = 0.5
						for uid in parent.parts:
							var child = entity(uid)
							if not child.is_empty(): child.warp = 0.5
			var scrap_count=int(e.unit.get("scrapsCount",e.unit.get("totalScrapsOnDestroy",0)))
			if e.get("swarm_fodder",false):
				fodder_scrap_credit+=float(e.get("swarm_scrap_value",0.0))
				scrap_count=floori(fodder_scrap_credit)
				fodder_scrap_credit-=scrap_count
			spawn_scraps(e.position,scrap_count)
			if e.kind == "ContainerObject": loot.append({"position": e.position,"value":0,"pack":true,"rarity":int(e.unit.containerRarity)})
			if e.kind == "SpawnerStation":
				for i in range(int(e.unit.packsDropCount)): loot.append({"position":e.position,"value":0,"pack":true,"pack_ids":e.unit.stationRewardPacksList})
			if DeathSplatter.eligible(e):
				death_splatters.append(DeathSplatter.make_effect(e))
				audio_events.append({"type":-1,"position":e.position,"feedback":"impact","strength":1.5,"flesh":true,"flesh_strength":1.3})
			else:
				explosion(e.position,float(e.unit.get("explosionSize",e.radius/24.0))*48.0,0.65,str(e.get("last_fx","impact")),bool(e.get("last_friendly",true)))
	var previous_enemy_count=enemies.size()
	enemies = enemies.filter(func(e): return e.hp > 0 and not e.get("despawn",false))
	if enemies.size()!=previous_enemy_count:reindex_entity_hints()
	for burst in death_splatters:burst.life-=dt
	death_splatters=death_splatters.filter(func(burst):return burst.life>0)
	if death_splatters.size()>DeathSplatter.MAX_BURSTS:
		death_splatters=death_splatters.slice(death_splatters.size()-DeathSplatter.MAX_BURSTS)
	viscous_contact_count = 0
	for effect in effects:
		# A contact born during this tick must reach the renderer even on a slow frame.
		var fresh=bool(effect.get("fresh_contact",false))
		if fresh:effect.erase("fresh_contact")
		else:effect.life -= dt
		if effect.kind in ["viscous_contact", "egg_burst"]:
			if not fresh:ViscousMotion.advance_contact(effect, dt)
			if effect.life > 0: viscous_contact_count += 1
	effects = effects.filter(func(e): return e.life > 0)
	# Destruction severs the centipede; fusion still uses normal remove_parts.
	var removed: Array = []
	for i in range(1,player.parts.size()):
		if player.parts[i].hp<=0:
			special.process_destroyed_part(i)
			removed.append(i)
	if player.has_method("remove_destroyed_parts"): player.remove_destroyed_parts(removed)
	else: player.remove_parts(removed)

	player.end_support_tick()
	player_shield_cache_active=false
	mark_phase("cleanup",measured)

func explosion(at: Vector2, radius: float, lifetime: float = 0.35, family: String = "impact", friendly: bool = true):
	# ParticlesSystem.cs selects a different recording for tiny / small / big blasts.
	var size=radius/48.0
	audio_events.append({"type":20 if size<=1.0 else (21 if size<=2.0 else 22),"position":at,"pitch":0.82 if family=="nuke" else 0.95,"feedback":family,"strength":clampf(radius/110.0,0.6,1.5)})
	effects.append(Feedback.decorate({"position":at,"radius":radius,"life":maxf(lifetime,1.15 if family=="nuke" else 0.65),"kind":"explosion"},family,friendly))

func impact_feedback(e: Dictionary, b: Dictionary, shielded: bool = false, contact_center: Variant = null, contact_radius: float = -1.0):
	var family = Feedback.shot_family(b)
	if not shielded:
		var death_direction=Vector2(b.get("velocity",b.get("direction",Vector2.RIGHT)))
		if family=="mine":death_direction=Vector2(b.position).direction_to(e.position)
		if death_direction.length_squared()>0.0001:e.last_death_direction=death_direction.normalized()
	e.last_fx=family; e.last_friendly=bool(b.get("friendly",true))
	var power=maxf(0.0,float(b.get("shield_damage",0) if shielded else b.get("damage",0)))
	# Coalesce only this family's nearby contacts. Another weapon cannot hide a
	# larva impact, and refreshed contacts follow the latest actual collision.
	var coalesce=float(e.get("fx_cooldown",0))>0
	e.fx_cooldown=0.12 if family=="flame" else 0.055
	e.fx_power=power
	var style=Feedback.profile(family)
	var center=Vector2(e.position) if contact_center==null else Vector2(contact_center)
	var radius=float(e.get("radius",20)) if contact_radius<0 else contact_radius
	var contact=Feedback.shield_contact(center,radius,b) if shielded else Feedback.surface_contact(center,radius,b)
	if not shielded and e.get("kind","")=="Asteroid": contact=mineral_contact(e,b)
	var size=Feedback.impact_size(power)
	if not shielded:
		e.feedback_left=0.065
		e.feedback_kick=Vector2(contact.direction)*minf(4,size*0.15)
		if e.get("kind","")=="Asteroid": e.feedback_kick=Vector2.ZERO
	var target_id=int(e.get("uid",e.get("feedback_uid",0)))
	var effect=Feedback.decorate({"position":contact.position,"direction":contact.direction,"normal":contact.normal,"damage":power,"radius":size,"life":0.34 if family in ["rocket","drone","parasite"] else 0.24,"kind":"shield_hit" if shielded else "hit","particle_type":0,"hit_pause":style.pause,"target_id":target_id,"fresh_contact":true},family,bool(b.get("friendly",true)))
	# Hard cap only presentation. Do not consume the gameplay random stream.
	var count=0
	var replacement=-1
	var oldest=-1
	var shortest=INF
	if use_contact_feedback_index:
		contact_feedback_index.prepare(effects)
		count=contact_feedback_index.contacts.size()
		replacement=contact_feedback_index.matching(effects,effect,coalesce,0.12 if family=="flame" else 0.065,contact.position,size)
		if replacement<0 and count>=48:oldest=contact_feedback_index.oldest(effects)
	else:
		for i in effects.size():
			var old:Dictionary=effects[i]
			if old.kind not in ["hit","shield_hit"]:continue
			count+=1
			if float(old.life)<shortest:shortest=float(old.life);oldest=i
			var contact_age=float(old.get("fx_duration",old.life))-float(old.life)
			var same_burst=contact_age<(0.12 if family=="flame" else 0.065)
			if coalesce and same_burst and old.kind==effect.kind and old.get("target_id",-1)==target_id and old.get("fx_family","")==family and old.get("friendly",true)==effect.friendly and Vector2(old.position).distance_squared_to(contact.position)<=maxf(8,size)*maxf(8,size):replacement=i
	if replacement<0 and not shielded and ViscousMotion.add_contact(effects,e,contact,family,bool(b.get("friendly",true)),size,ViscousMotion.MAX_CONTACTS-viscous_contact_count):
		viscous_contact_count += 1
	if replacement>=0:
		var previous:Dictionary=effects[replacement]
		effect.visual_id=int(previous.get("visual_id",0))
		if effect.visual_id<=0:effect.visual_id=next_contact_visual_id;next_contact_visual_id+=1
		effect.radius=maxf(size,float(previous.radius))
		# A volley can share a burst, but must not pin its fragments at age zero.
		effect.life=previous.life;effect.fx_duration=previous.fx_duration
		if not previous.get("fresh_contact",false):effect.erase("fresh_contact")
		effects[replacement]=effect
	elif count<48:
		effect.visual_id=next_contact_visual_id;next_contact_visual_id+=1;effects.append(effect)
	elif oldest>=0:
		effect.visual_id=next_contact_visual_id;next_contact_visual_id+=1
		effects.remove_at(oldest);effects.append(effect)
		contact_feedback_index.invalidate()
	audio_events.append({"type":-1,"position":contact.position,"feedback":"emp" if shielded else family,"strength":clampf(size/18.0,0.3,1.0),"flesh":not shielded and SoftInsect.Brood.eligible(e),"flesh_strength":clampf(.6+style.weight*.25,.7,1.1)})
	return contact

func hit_enemy(e: Dictionary, b: Dictionary):
	if e.has("patrol") and patrols.has(e.patrol):patrols[e.patrol].chase=float(patrols[e.patrol].data.get("ChaseDuration",3))
	var bypass_shields=bool(b.get("friendly",false)) and b.data.get("class","")=="ContinuousProjectile"
	for other in ([] if bypass_shields else shield_candidates()):
		if other.hp<=0 or other.stun>0 or (other.role=="friendly")!=(e.role=="friendly"): continue
		for gun in other.guns:
			var shield = db.asset(gun.id)
			if shield.get("class")!="ShieldCore" or float(gun.get("shield",shield.maxShieldHealth))<=0: continue
			if other.position.distance_to(e.position)<float(shield.ShieldRange)*48:
				gun.feedback_shield_contact=Vector2(Feedback.shield_contact(other.position,float(shield.ShieldRange)*48,b).position)
				b.trail_contact=gun.feedback_shield_contact
				gun.feedback_shield_hit_serial=int(gun.get("feedback_shield_hit_serial",0))+1
				gun.shield = maxf(0,float(gun.get("shield",shield.maxShieldHealth))-float(b.shield_damage))
				gun.shield_delay = float(shield.shieldRechargeDelay)
				if gun.shield<=0:gun.shield_broken=true;gun.shield_delay=float(shield.maxShieldHealth)/2/float(shield.shieldRechargeRate)
				impact_feedback(e,b,true,other.position,float(shield.ShieldRange)*48)
				SoftInsect.impact(e,Vector2(Feedback.surface_contact(e.position,e.radius,b).position),Vector2(b.get("velocity",Vector2.RIGHT)),float(b.shield_damage)*.2,"shield")
				b.pierce=1
				return
	if b.data["class"]=="BlackHoleProjectile":
		impact_feedback(e,b)
		special.add_black_hole(b)
		return
	var hit_contact=impact_feedback(e,b)
	e.hp -= b.damage
	erode_mineral(e,b)
	insect_control_system.attach(e,b)
	var impact_point=Vector2(hit_contact.position) if use_shared_hit_contact and hit_contact is Dictionary else Vector2(Feedback.surface_contact(e.position,e.radius,b).position)
	SoftInsect.impact(e,impact_point,Vector2(b.get("velocity",Vector2.RIGHT)),float(b.damage),Feedback.shot_family(b))
	if e.kind in ["Asteroid", "ContainerObject"]:
		var scraps = roundi((1.0-maxf(0,e.hp)/e.max_hp)*float(e.unit.get("totalScraps",0)))
		var difference = scraps-int(e.get("spawned_scraps",0))
		if difference > 0:spawn_scraps(e.position,difference)
		e.spawned_scraps = scraps
	hit_count += 1
	var typ: String = b.data["class"]
	if typ == "EMPBasicProjectile" and b.get("insect_attack", "") != "silk":
		e.stun = float(b.data.get("stunDuration", 1.5)) if e.unit.get("canBeStunned", true) else 0.0
		if e.stun>0:effects.append(Feedback.decorate({"position":e.position,"radius":20,"life":0.1,"kind":"emp","particle_type":302,"duration":e.stun,"follow":e},"emp",bool(b.friendly)))
	if typ == "SonicBasicProjectile":
		push_enemy(e,Vector2(b.velocity),float(b.data.get("pushBackForce",5)))
	var area = float(b.data.get("projectileEffectArea", 0)) * 48.0 * (1+special.chip("MammothAreaPercentBoost",int(b.chips.get(5,0))))
	if b.chips.has(2):
		area = maxf(area, special.chip("ExplosionEffectArea",int(b.chips[2]))*48)
	if area > 0:
		for other in area_candidates(e.position, area):
			if other.uid != e.uid and other.damageable and (other.role != "friendly" if b.friendly else other.role == "friendly") and other.position.distance_to(e.position) < area and (not b.friendly or not cave_enabled() or terrain.ray_clear(e.position,target_position(other))):
				other.hp -= b.damage * (special.chip("ExplosionDamagePercent",int(b.chips[2])) if b.chips.has(2) and not b.data.has("projectileEffectArea") else 1.0)
				SoftInsect.impact(other,Vector2(e.position),(Vector2(other.position)-Vector2(e.position)).normalized(),float(b.damage),Feedback.shot_family(b))
				var splash=b.duplicate()
				splash.previous=e.position;splash.position=e.position;splash.radius=0.0
				splash.velocity=Vector2(e.position).direction_to(other.position)
				splash.damage=float(b.damage)*(special.chip("ExplosionDamagePercent",int(b.chips[2])) if b.chips.has(2) and not b.data.has("projectileEffectArea") else 1.0)
				impact_feedback(other,splash)
				erode_mineral(other,splash)
		explosion(e.position,area,0.35,Feedback.shot_family(b),bool(b.friendly))
		if bool(b.friendly):evolution.queue_echo(b,e.position,area)
	if typ == "BlackHoleProjectile":
		for other in enemies:
			if other.position.distance_to(e.position) < area * 2:
				other.position = Vector2(other.position).lerp(e.position, 0.5)
				spatial_moved(other)
	if int(b.get("pierce",1))>1: return
	var jumps = 0 if b.get("evolution_direct",false) else int(b.get("chain_remaining",special.chip("chainTargetJumpCount",int(b.chips.get(4,0)))))+int(b.get("line_jumps",0))
	if jumps>0:
		var reach = special.chip("chainTargetRange",maxi(1,int(b.chips.get(4,0))))*48
		var candidates = area_candidates(e.position, reach).filter(func(other): return other.hp>0 and other.damageable and other.uid!=e.uid and other.uid not in b.get("hit",[]) and (other.role!="friendly" if b.friendly else other.role=="friendly") and other.position.distance_to(e.position)<reach)
		candidates.sort_custom(func(left,right): return left.position.distance_squared_to(e.position)<right.position.distance_squared_to(e.position))
		if bool(b.friendly) and cave_enabled():candidates=candidates.filter(func(other):return terrain.ray_clear(e.position,target_position(other)))
		if not candidates.is_empty():
			var other: Dictionary = candidates[0]
			var clone: Dictionary = b.duplicate(true)
			clone.hit = b.get("hit",[]).duplicate()
			clone.hit.append(e.uid)
			clone.chain_remaining = jumps-1
			clone.line_jumps = 0
			clone.pierce = 1
			clone.position = e.position
			clone.origin = e.position
			clone.previous = e.position
			clone.velocity = (Vector2(other.position)-Vector2(e.position)).normalized()*maxf(480,Vector2(b.velocity).length())
			clone.direction = Vector2(clone.velocity).normalized()
			clone.age = 0.0
			clone.life = maxf(0.2,float(b.data.get("projectileLifeTime",1)))
			ViscousMotion.initialize(clone, shot_serial)
			if int(b.data.get("projectilePrefab",0)) in [45,46]:
				effects.append(Feedback.decorate({"position":e.position,"end":visual_contact(other,clone).position,"life":0.28 if str(b.get("fx_family",""))=="tesla" else 0.20,"radius":0,"kind":"chain"},Feedback.shot_family(b),bool(b.friendly)))
				hit_enemy(other,clone)
			else: bullets.append(clone)
	if b.chips.has(1):
		var count = rng.randi_range(1,int(special.chip("shrapnelProjectileCount",int(b.chips[1]))))
		var shard: Dictionary = db.asset(db.stores.ChipsDataStore.shrapnelProjectile)
		for j in range(count):
			var clone: Dictionary = b.duplicate(true)
			clone.chips = {}
			clone.data = shard
			clone.fx_family = "flak"
			clone.insect_attack = ""
			clone.origin = e.position
			clone.position = e.position
			clone.previous = e.position
			clone.velocity = Vector2.from_angle(TAU*j/count)*float(shard.projectileSpeed)*48
			clone.direction = Vector2(clone.velocity).normalized()
			clone.age = 0.0
			clone.damage *= special.chip("shrapnelDamagePercent",int(b.chips[1]))
			clone.shield_damage *= special.chip("shrapnelDamagePercent",int(b.chips[1]))
			clone.life = float(shard.projectileLifeTime)
			clone.hit = [e.uid]
			clone.pierce = 1
			clone.radius = 3.0
			ViscousMotion.initialize(clone, shot_serial)
			bullets.append(clone)

func push_enemy(enemy: Dictionary, direction: Vector2, force: float):
	if Knockback.movable(enemy):
		Knockback.add_impulse(enemy,direction,force)
		SoftInsect.begin_push(enemy)

func hit_player(index:int,b:Dictionary):
	var p:Dictionary=player.parts[index]
	if b.data["class"]=="BlackHoleProjectile":impact_feedback(p,b);special.add_black_hole(b);return
	var previous_hp=float(p.hp)
	hurt_player(index,b.damage,b.shield_damage,b)
	if b.data["class"]=="EMPBasicProjectile":p.stun=maxf(p.stun,float(b.data.stunDuration))
	if b.data["class"]=="SonicBasicProjectile" and index==0 and p.hp<previous_hp:
		Knockback.add_impulse(p,Vector2(b.velocity),float(b.data.get("pushBackForce",5)))
	var radius=float(b.data.get("projectileEffectArea",0))*48
	if radius>0:
		for i in range(player.parts.size()):
			if i!=index and player.parts[i].position.distance_to(p.position)<radius:hurt_player(i,b.damage,b.shield_damage)
		explosion(p.position,radius,0.35,Feedback.shot_family(b),bool(b.friendly))

func hurt_player(index: int, damage: float, shield_damage: float, shot: Dictionary = {}):
	if index<0 or index>=player.parts.size():return
	var p: Dictionary = player.parts[index]
	if p.hp<=0:return
	if p.get("cloaked",false): return
	for i in (cached_player_shields if player_shield_cache_active else range(player.parts.size())):
		var shield:Dictionary=player.parts[i]
		var c: Dictionary = player.effective_core(i)
		if c["class"] == "ShieldCore" and shield.hp>0 and shield.stun<=0 and shield.shield > 0 and shield.position.distance_to(p.position) < shield_range(i):
			# Presentation-only contact on the actual protecting membrane. The shader
			# must ripple where the shot arrived, including hits on another module.
			var shield_center=Vector2(shield.position)
			var shield_reach=shield_range(i)
			if not shot.is_empty():
				var contact=Feedback.shield_contact(shield_center,shield_reach,shot)
				shield.feedback_shield_contact=Vector2(contact.position)
				impact_feedback(p,shot,true,shield.position,shield_reach)
			else:
				var outward=shield_center.direction_to(Vector2(p.position))
				if outward.length_squared()<0.0001:outward=Vector2.RIGHT
				shield.feedback_shield_contact=shield_center+outward*shield_reach
			shield.feedback_shield_hit_serial=int(shield.get("feedback_shield_hit_serial",0))+1
			player.pulse_feedback(i,"shield_hit",0.25)
			player.pulse_chip_sources(i)
			shield.shield = maxf(0, shield.shield - shield_damage)
			if shield.shield<=0:
				shield.shield_broken=true
				player.pulse_feedback(i,"shield_break",0.7)
				player.emit_feedback("shield_break",[shield.feedback_uid])
				audio_events.append({"type":52,"position":shield.position})
				shield.shield_delay=float(c.maxShieldHealth)*(1+player.upgrade_bonus(c.id,"ShieldHealthPercent"))/2.0/(float(c.shieldRechargeRate)*(1+player.upgrade_bonus(c.id,"ShieldRechargeRatePercent")))
			else:
				shield.shield_delay = float(c.shieldRechargeDelay)*(1+player.upgrade_bonus(c.id,"ShieldRechargeDelayPercent"))
				audio_events.append({"type":51,"position":shield.position})
			return
	damage = character_abilities.absorb_front(damage, shot)
	if damage<=0:return
	var previous_hp=float(p.hp)
	p.hp -= damage
	var hit_direction=Vector2(shot.get("velocity",Vector2.ZERO))
	if hit_direction.length_squared()<0.0001:
		hit_direction=Vector2(shot.get("position",p.position)).direction_to(p.position)
	if hit_direction.length_squared()<0.0001:hit_direction=-Vector2.from_angle(float(p.get("body_angle",p.angle)))
	SegmentFeedback.record_hit(p,previous_hp,hit_direction)
	if not shot.is_empty():
		var contact_shot=shot.duplicate()
		contact_shot.radius=0.0 # Player collision tests use the hull radius without bullet expansion.
		impact_feedback(p,contact_shot,false,p.position,player.collision_radius(index))
	if p.hp<=0:segment_destroyed(index)

func segment_destroyed(index: int):
	if index<=0 or index>=player.parts.size():return
	var part: Dictionary = player.parts[index]
	if part.hp>0 or part.get("break_feedback",false):return
	part.break_feedback=true
	var snapshot = SegmentFeedback.snapshot(player,index)
	var existing = effects.filter(func(effect):return effect.kind=="segment_break")
	if existing.size()>=SegmentFeedback.MAX_DEBRIS:
		effects.erase(existing[0]);contact_feedback_index.invalidate()
	effects.append(snapshot)
	if segment_sound_cooldown<=0:
		audio_events.append({"type":21,"position":snapshot.position,"pitch":0.82,"strength":1.0,"feedback":"segment_break"})
		segment_sound_cooldown=0.08

func shield_range(index:int)->float:
	var c:Dictionary=player.effective_core(index)
	return float(c.ShieldRange)*48*(1+player.upgrade_bonus(c.id,"ShieldRangePercent"))*(1+special.chip("MammothAreaPercentBoost",int(player.chips(index).get(5,0))))

func ensure_drones(owner: int, core: Dictionary):
	var count = drones.filter(func(d): return d.owner == owner).size()
	var attack=db.asset(core.coreDrone).get("class")=="ProjectileDrone"
	var extra=int(Evolution.value("drone","extra",Evolution.tier_of(player,owner),0)) if attack else 0
	for i in range(count, mini(int(core.get("maxDronesCount", 7))+extra, int(core.DroneCount) + int(player.upgrade_bonus(core.id, "addDronesCount"))+extra)):
		add_drone(owner, db.asset(core.coreDrone))

func release_drone_target(d:Dictionary):
	var target:Dictionary=d.get("target",{})
	if not target.is_empty():
		if target.get("reserved_by",-1)==d.uid:target.erase("reserved_by");target.erase("carried")
		if target.get("repair_owner",-1)==d.uid:target.erase("repair_owner")
	d.target={};d.carrying=false;d.mode="return"
	d.erase("pickup_turn_elapsed")

func step_drones(dt: float):
	for d in drones:
		if d.owner>=player.parts.size():release_drone_target(d);continue
		var home:Dictionary=player.parts[d.owner]
		var data:Dictionary=d.data
		var collector=data["class"]=="Drone"
		if home.hp<=0 or (home.stun>0 and not collector):
			release_drone_target(d)
			if collector:dock_drone(d,home.position)
			continue
		var reach=db.range_units(data.get("droneRange",1))*48*(1+player.upgrade_bonus(data.id,"rangePercent"))
		var efficiency=1+player.upgrade_bonus(data.id,"efficiencyPercent")
		d.ping-=dt;d.cooldown-=dt*momentum.rate_multiplier()
		if not d.target.is_empty():
			var valid=loot.has(d.target) and not d.target.get("delivered",false) and d.target.get("reserved_by",-1)==d.uid if d.mode in ["pickup","carry"] else float(d.target.get("hp",0))>0
			if d.mode=="repair":valid=valid and d.target.hp<d.target.max_hp
			if d.mode=="attack":valid=valid and d.target.position.distance_to(home.position)<reach
			if not valid:release_drone_target(d)
		if d.target.is_empty() and d.ping<=0 and (not collector or (d.docked and home.stun<=0)):
			d.ping=float(data.get("droneTargetPingDelay",2))
			var candidates:Array=[]
			if data["class"]=="EngineerDrone":
				candidates=player.parts.filter(func(p):return p.hp>0 and p.hp<p.max_hp and not p.has("repair_owner") and p.position.distance_to(home.position)<reach)
				candidates.sort_custom(func(a,b):return a.hp/a.max_hp<b.hp/b.max_hp)
				d.mode="repair"
			elif data["class"]=="ProjectileDrone":
				var target=nearest(home.position,reach)
				var best=INF
				for other in target_candidates(home.position,reach):
					if not evolution.target_valid(other) or home.position.distance_squared_to(other.position)>reach*reach:continue
					var assigned=drones.filter(func(ally):return ally.mode=="attack" and ally.get("target",{}).get("uid",-1)==other.uid).size()
					var score=home.position.distance_squared_to(other.position)+assigned*18000.0
					if score<best and (not cave_enabled() or terrain.ray_clear(d.position,target_position(other))):best=score;target=other
				if not target.is_empty():candidates=[target]
				d.mode="attack"
			else:
				candidates=loot.filter(func(drop):return not drop.get("delivered",false) and not drop.has("reserved_by") and float(drop.get("scatter_left",0))<=0 and drop.position.distance_to(home.position)<reach)
				candidates.sort_custom(func(a,b):return bool(a.pack) if bool(a.pack)!=bool(b.pack) else a.position.distance_squared_to(d.position)<b.position.distance_squared_to(d.position))
				d.mode="pickup"
			if not candidates.is_empty():
				if d.docked:home.organ_pulse=0.18
				d.target=candidates[0];d.docked=false
				if d.mode=="repair":d.target.repair_owner=d.uid
				if d.mode=="pickup":d.target.reserved_by=d.uid
			else:d.mode="return"
		var target:Vector2=home.position if d.target.is_empty() or d.carrying else d.target.position
		if d.mode=="attack" and not d.target.is_empty(): target=target_position(d.target)
		var delta:Vector2=target-d.position
		var action_distance=float(data.droneCoreStopDistance if d.mode in ["return","carry"] else data.droneActionRange)*48
		if delta.length()<action_distance:
			match d.mode:
				"pickup":
					d.carrying=true;d.target.carried=true;d.mode="carry"
					d.target.position=d.position
					d.pickup_turn_elapsed = 0.0
					# Recompute the destination this tick, not after flying past the crystal.
					target=home.position;delta=target-d.position
				"carry":
					d.target.delivered=true;d.target.erase("reserved_by");d.target.erase("carried");d.target={};d.carrying=false;d.mode="return"
					audio_events.append({"type":int(data.droneActionAudioType),"position":home.position})
					dock_drone(d,home.position)
					continue
				"repair":
					if d.target.hp < d.target.max_hp:
						player.pulse_feedback(d.owner,"repair")
						player.pulse_feedback(player.parts.find(d.target),"healed")
					d.position=d.target.position;d.target.hp=minf(d.target.max_hp,d.target.hp+float(data.droneRepairAmountPerSec)*efficiency*dt)
					continue
				"attack":
					if d.cooldown<=0:
						var bay=player.effective_core(d.owner)
						var normal_count=mini(int(bay.get("maxDronesCount",7)),int(bay.get("DroneCount",1))+int(player.upgrade_bonus(bay.get("id",""),"addDronesCount")))
						var extra=int(Evolution.value("drone","extra",Evolution.tier_of(player,d.owner),0))
						var share=float(normal_count)/maxf(1.0,normal_count+extra)
						fire({"coreProjectile":data.droneProjectile},d.position,delta.normalized(),true,player.chips(d.owner),(efficiency+float(player.stats.get("15",0)))*player.fusion_multiplier(d.owner)*share-1)
						d.cooldown=1/maxf(0.1,float(data.droneRateOfFire)*(efficiency+float(player.stats.get("2",0))))
						audio_events.append({"type":int(data.droneActionAudioType),"position":d.position})
				"return":dock_drone(d,home.position);continue
		if d.docked:d.position=home.position;continue
		var speed_modifier=1+player.upgrade_bonus(data.id,"enginePowerPercent")
		var goal_speed=float(data.maxMovingSpeed)*48*speed_modifier
		# A collector must still be able to overtake a moving bay at close
		# range. Its clamped step prevents overshoot without slowing it down.
		if not collector and delta.length()<float(data.slowingDownDis)*48:goal_speed/=5
		d.speed=lerpf(d.speed,goal_speed,minf(1,float(data.acceleration)*speed_modifier*dt))
		if collector:
			# Smooth the loaded pose while arrival uses the live destination.
			if not delta.is_zero_approx():
				step_collector_heading(d, delta.angle(), dt)
			d.position=Vector2(d.position).move_toward(target,d.speed*dt)
		else:
			d.rot_speed=lerpf(d.rot_speed,float(data.maxRotSpeed)*speed_modifier,minf(1,float(data.rotAcceleration)*dt))
			d.angle=rotate_toward(d.angle,delta.angle(),deg_to_rad(d.rot_speed)*dt)
			d.position+=Vector2.from_angle(d.angle)*d.speed*dt
		if d.carrying:d.target.position=d.position

func step_collector_heading(d: Dictionary, heading: float, dt: float):
	if not d.has("pickup_turn_elapsed"):
		d.angle = rotate_toward(d.angle, heading, PI * dt / COLLECTOR_HALF_TURN_SECONDS) if d.carrying else heading
		return
	var elapsed: float = d.pickup_turn_elapsed
	var next_elapsed = elapsed + dt
	var progress = smoothstep(0.0, COLLECTOR_HALF_TURN_SECONDS, next_elapsed)
	if progress >= 1.0:
		d.angle = heading
		d.erase("pickup_turn_elapsed")
		return
	# Apply this frame's share of the remaining turn toward the live bay.
	var previous = smoothstep(0.0, COLLECTOR_HALF_TURN_SECONDS, elapsed)
	d.angle = lerp_angle(d.angle, heading, (progress - previous) / (1.0 - previous))
	d.pickup_turn_elapsed = next_elapsed

func dock_drone(d: Dictionary, at: Vector2):
	d.docked = true
	d.position = at
	d.speed = 0.0
	d.erase("pickup_turn_elapsed")

func add_drone(owner: int, data: Dictionary):
	var uid=next_drone_uid;next_drone_uid+=1
	drones.append({"uid":uid,"owner":owner,"data":data,"position":player.parts[owner].position,"cooldown":0.0,"phase":rng.randf()*TAU,"target":{},"carrying":false,"docked":true,"mode":"return","ping":float(data.get("droneTargetPingDelay",2)),"speed":0.0,"angle":0.0,"rot_speed":0.0})

func ensure_enemy_drones(owner:Dictionary,gun:Dictionary,core:Dictionary):
	if not gun.has("drone_bay"):gun.drone_bay=next_drone_uid;next_drone_uid+=1
	var count:int
	if enemy_drone_frame_active:
		if enemy_drone_frame_counts.is_empty():
			for drone in enemy_drones:enemy_drone_frame_counts[drone.bay]=int(enemy_drone_frame_counts.get(drone.bay,0))+1
		count=int(enemy_drone_frame_counts.get(gun.drone_bay,0))
	else:count=enemy_drones.filter(func(d):return d.bay==gun.drone_bay).size()
	for i in range(count,mini(int(core.DroneCount),int(core.maxDronesCount))):
		enemy_drones.append({"owner":owner.uid,"bay":gun.drone_bay,"data":db.asset(core.coreDrone),"position":owner.position,"angle":owner.angle,"speed":0.0,"rot_speed":0.0,"cooldown":0.0,"ping":0.0,"target":{},"docked":true,"friendly":owner.role=="friendly"})
		if enemy_drone_frame_active:enemy_drone_frame_counts[gun.drone_bay]=i+1

func step_enemy_drones(dt:float):
	enemy_drones=enemy_drones.filter(func(d):return entity(d.owner).get("hp",0)>0 and not entity(d.owner).get("despawn",false))
	for d in enemy_drones:
		var owner:Dictionary=entity(d.owner);var data:Dictionary=d.data
		if owner.stun>0:continue
		var reach=db.range_units(data.droneRange)*48
		d.cooldown-=dt;d.ping-=dt
		if not d.target.is_empty() and (d.target.get("hp",0)<=0 or d.target.position.distance_to(owner.position)>reach or d.target.get("cloaked",false)):d.target={}
		if d.target.is_empty() and d.ping<=0:
			d.ping=float(data.droneTargetPingDelay)
			var candidates:Array=area_candidates(owner.position,reach).filter(func(e):return e.hp>0 and e.damageable and e.role!="friendly") if d.friendly else player.parts.filter(func(p):return p.hp>0 and not p.get("cloaked",false))
			if not d.friendly:candidates.append_array((spatial.allies if spatial_active else enemies).filter(func(e):return e.hp>0 and e.role=="friendly" and e.damageable))
			candidates=candidates.filter(func(target):return target.position.distance_to(owner.position)<reach)
			candidates.sort_custom(func(a,b):return a.position.distance_squared_to(d.position)<b.position.distance_squared_to(d.position))
			if not candidates.is_empty():d.target=candidates[0];d.docked=false
		var target:Vector2=owner.position if d.target.is_empty() else target_position(d.target)
		var delta=target-d.position
		if d.target.is_empty() and delta.length()<float(data.droneCoreStopDistance)*48:d.position=owner.position;d.docked=true;d.speed=0;continue
		if not d.target.is_empty() and delta.length()<float(data.droneActionRange)*48 and d.cooldown<=0:
			fire({"coreProjectile":data.droneProjectile},d.position,delta.normalized(),d.friendly,{},owner.damage_modifier-1)
			d.cooldown=1/maxf(0.1,float(data.droneRateOfFire));audio_events.append({"type":int(data.droneActionAudioType),"position":d.position})
		var goal_speed=float(data.maxMovingSpeed)*48
		if delta.length()<float(data.slowingDownDis)*48:goal_speed/=5
		d.speed=lerpf(d.speed,goal_speed,minf(1,float(data.acceleration)*dt))
		d.rot_speed=lerpf(d.rot_speed,float(data.maxRotSpeed),minf(1,float(data.rotAcceleration)*dt))
		d.angle=rotate_toward(d.angle,delta.angle(),deg_to_rad(d.rot_speed)*dt)
		d.position+=Vector2.from_angle(d.angle)*d.speed*dt

func step_patrols(dt:float):
	for key in patrols.keys():
		var group:Dictionary=patrols[key]
		var members: Array=group.members.filter(func(uid):return not entity(uid).is_empty())
		if members.is_empty():patrols.erase(key);continue
		if group.position.distance_to(player.head)>despawn_radius*48:
			for uid in members:entity(uid).despawn=true
			patrols.erase(key);continue
		var distance:float=group.position.distance_to(player.head)
		if distance<float(group.data.get("squadDetectionRange",10))*48:group.chase=float(group.data.get("ChaseDuration",3))
		else:group.chase=maxf(0,group.chase-dt)
		var target:Vector2=player.head if group.chase>0 else group.target
		if group.wait>0 and group.chase<=0:
			group.wait-=dt
			if group.wait<=0:group.target=player.head+Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*patrol_radius*48
			continue
		var delta:Vector2=target-Vector2(group.position)
		if delta.length()<24 and group.chase<=0:group.wait=float(group.movement.get("waitingTime",3));continue
		group.speed=lerpf(group.speed,group.max_speed,minf(1,group.max_speed/48/10*dt))
		var direction=delta.normalized()
		if terrain!=null:direction=terrain.direction(group.position,target,30.0,group)
		var desired=Vector2(group.position)+direction*group.speed*dt
		var start: Vector2 = group.position
		group.position=terrain.move(start,desired,30.0) if terrain!=null else desired
		check_ground_progress(group, start, desired, dt)
		if terrain != null and group.chase <= 0 and start.distance_squared_to(group.position) < .01:
			group.blocked_wander = float(group.get("blocked_wander", 0.0)) + dt
			if group.blocked_wander >= 2.5:
				group.target = start + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(240.0, 660.0)
				group.blocked_wander = 0.0
		else:
			group.erase("blocked_wander")

func spawn_scraps(at:Vector2,count:int):
	if count<=0 or loot.filter(func(d):return not d.pack and not d.has('reserved_by')).size()>=250:return
	# Bundle the same reward value into readable 1/5/20-energy crystals.
	var values:Array[int]=[]
	var remaining=count
	for value in [20,5,1]:
		while remaining>=value:
			values.append(value);remaining-=value
	for i in values.size():
		var angle=loot_rng.randf_range(float(i)/values.size()*TAU,float(i+1)/values.size()*TAU)
		loot.append({'position':at,'value':values[i],'pack':false,'scatter_left':0.5,'scatter_from':at,'scatter_to':at+Vector2.from_angle(angle)*loot_rng.randf_range(0.5,2)*48})
func step_scraps(dt:float):
	for drop in loot:
		if float(drop.get('scatter_left',0))>0:
			drop.scatter_left=maxf(0,float(drop.scatter_left)-dt)
			drop.position=Vector2(drop.scatter_from).lerp(drop.scatter_to,1-float(drop.scatter_left)/0.5)
	scrap_removal_timer+=dt
	if scrap_removal_timer<0.25:return
	scrap_removal_timer=0
	var scraps=loot.filter(func(d):return not d.pack and not d.has('reserved_by') and float(d.get('scatter_left',0))<=0)
	if scraps.size()<=40:return
	var removed=0
	for drop in scraps:
		if drop.position.distance_to(player.head)>75*48:loot.erase(drop);removed+=1
		if removed>5:break


func visual_contact(e: Dictionary, shot: Dictionary) -> Dictionary:
	for other in shield_candidates():
		if other.hp<=0 or other.stun>0 or (other.role=="friendly")!=(e.role=="friendly"):continue
		for gun in other.guns:
			var shield=db.asset(gun.id)
			if shield.get("class")=="ShieldCore" and float(gun.get("shield",shield.maxShieldHealth))>0 and other.position.distance_to(e.position)<float(shield.ShieldRange)*48:
				return Feedback.shield_contact(other.position,float(shield.ShieldRange)*48,shot)
	return mineral_contact(e,shot) if e.kind=="Asteroid" else Feedback.surface_contact(e.position,e.radius,shot)

func player_visual_contact(index: int, shot: Dictionary) -> Dictionary:
	var p:Dictionary=player.parts[index]
	for i in player.parts.size():
		var shield:Dictionary=player.parts[i]
		var core=player.effective_core(i)
		if core.get("class")=="ShieldCore" and shield.hp>0 and shield.stun<=0 and shield.shield>0 and shield.position.distance_to(p.position)<shield_range(i):
			return Feedback.shield_contact(shield.position,shield_range(i),shot)
	return Feedback.surface_contact(p.position,player.collision_radius(index),shot,0.0)

func replace_character_module(index: int, id: String) -> bool:
	if not player.has_method("replace_module") or not player.compact_body() or index <= 0 or index >= player.parts.size() or db.asset(id).is_empty(): return false
	for drone in drones:
		if drone.owner == index: release_drone_target(drone)
	drones = drones.filter(func(d): return d.owner != index)
	special.mines = special.mines.filter(func(m): return not m.anchored or m.owner != index)
	return player.replace_module(index, id)

# Called before compaction for both destroyed and fused segments.
func remap_part_owners(removed: Array):
	var lost: Array = removed.map(func(i): return player.parts[i])
	for drone in drones:
		if drone.get("target",{}) in lost: release_drone_target(drone)
	for drone in enemy_drones:
		if drone.get("target",{}) in lost: drone.target={}
	for d in drones:
		if d.owner in removed: release_drone_target(d)
	drones = drones.filter(func(d): return d.owner not in removed)
	for d in drones: d.owner -= removed.filter(func(i): return i < d.owner).size()
	special.mines = special.mines.filter(func(m): return not m.anchored or m.owner not in removed)
	for m in special.mines:
		m.owner = -1 if m.owner in removed else m.owner - removed.filter(func(i): return i < m.owner).size()
	var retained: Array = []
	for salvo in barrages:
		var source = str(salvo.get("control_source", ""))
		if source.begins_with("player:"):
			var index = int(source.get_slice(":", 1))
			if index in removed: continue
			salvo.control_source = "player:" + str(index - removed.filter(func(i): return i < index).size())
		retained.append(salvo)
	barrages = retained

# Resolve every emitted shot, including delayed barrage rounds, to its organ.
func mark_organ_attack(source:String,core:Dictionary):
	if source.begins_with("player:"):
		var index=int(source.get_slice(":",1))
		if index<0 or index>=player.parts.size():return
		var part:Dictionary=player.parts[index]
		part.organ_pulse=0.18
		part.organ_shots=int(part.get("organ_shots",0))+1
		part.recoil=float(Feedback.profile(Feedback.family(core)).recoil)
	elif source.begins_with("enemy:"):
		var actor=entity(int(source.get_slice(":",1)))
		var index=int(source.get_slice(":",2))
		if not actor.is_empty() and index>=0 and index<actor.guns.size():actor.guns[index].organ_pulse=0.18
