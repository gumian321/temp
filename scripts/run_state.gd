extends RefCounted
var achievements
var notifications:Array=[]
var recycled_packs:Array=[]
var achievement_timer=0.0
var collected_scraps=0
var roster_boss_kills=0
var use_mission_detail=OS.get_environment("RBPEW_PROFILE_MISSION_DETAIL")=="1"

const MissionDirector = preload("res://scripts/mission_director.gd")
const MapDirector = preload("res://scripts/map_director.gd")
const RewardDirector = preload("res://scripts/reward_director.gd")
const Balance = preload("res://scripts/progression_balance.gd")
const Pressure = preload("res://scripts/swarm_pressure.gd")
const CRYSTAL_REWARD_FLOORS = [12, 18, 24]
const CRYSTAL_REWARD_INTERVAL = 9.0
const OPENING_SUPPLY_TIMES = [16.0, 32.0, 50.0, 72.0, 96.0]
const ENDLESS_TRANSITION_START = 110.0
var rewards
var map_director
var director
var encounters
var db
var save
var player
var combat
var mission: Dictionary
var objective: Dictionary
var configuration: Dictionary
var mode: Dictionary
var elapsed = 0.0
var duration = 0.0
var heat = 0.0
var scraps = 0
var level = 0
var next_crystal_reward_at := 0.0
var packs = 0
var opened = 0
var finished = false
var won = false
var result: Dictionary = {}
var timers = {"swarm": 2.0, "wave": 4.0, "patrol": 5.0}
var local_spawn_jobs:Array=[]
var fleet_flags: Array = []
var offers: Array = []
var rng = RandomNumberGenerator.new()

func _init(source, persistence, centipede, battle, selected: Dictionary, difficulty: int, defer_map: bool = false):
	db = source
	save = persistence
	player = centipede
	combat = battle
	mission = selected
	if mission.get("isOffsetPlayer",false):
		var offset=Vector2(float(mission.playerYOffset)*48,0)
		if player.terrain!=null:offset=player.terrain.safe_position(offset,player.collision_radius(0))
		player.head=offset
		for i in player.history.size():player.history[i]+=offset
		player.refresh_positions()
		for drone in combat.drones:drone.position=player.parts[drone.owner].position
	objective = mission.MissionsObjectiveList[difficulty]
	configuration = db.asset(objective.objectiveAIConfiguration)
	combat.despawn_radius=float(configuration.get("despawningRadius",100))
	combat.patrol_radius=float(configuration.get("PatrolSpawningRadius",75))
	duration = float(objective.objectiveTime) * 60.0
	var config: Dictionary = db.prefabs.get(objective.objectivePrefab, {})
	for c in config.get("components", []):
		if str(c["class"]).ends_with("ModeManager"):
			mode = c
	var d: Dictionary = db.stores.MissionDataStore.DifficultiesList[difficulty]
	combat.health_modifier = float(d.enemiesHealthModifier)
	combat.damage_modifier = float(d.enemiesDamageModifier)
	rng.seed = 20261012
	director = MissionDirector.new(self)
	map_director = MapDirector.new(self, defer_map)
	rewards = RewardDirector.new(self)
	combat.momentum.enabled = true
	encounters = preload("res://scripts/encounter_director.gd").new(self)
	combat.encounters = encounters
	achievements=preload("res://scripts/achievements.gd").new(db,save,player,combat)

func step(dt: float):
	if finished:
		return
	var mission_mark=Time.get_ticks_usec() if use_mission_detail else 0
	track_character_bosses()
	step_recycled_packs(dt)
	elapsed += dt
	achievement_timer+=dt
	if achievement_timer>=1:achievement_timer=0;achievements.check_build()
	heat = elapsed / maxf(1.0, duration)
	combat.heat = heat
	for key in timers:
		timers[key] -= dt
		if timers[key] <= 0:
			spawn_group(key)
	if use_mission_detail:mission_mark=combat.mark_phase("mission_spawn",mission_mark)
	step_local_spawners(dt)
	prepare_local_spawn()
	if use_mission_detail:mission_mark=combat.mark_phase("mission_local_spawns",mission_mark)
	map_director.step(dt)
	if use_mission_detail:mission_mark=combat.mark_phase("mission_map",mission_mark)
	director.step(dt)
	if use_mission_detail:mission_mark=combat.mark_phase("mission_director",mission_mark)
	encounters.step(dt)
	if use_mission_detail:mission_mark=combat.mark_phase("mission_encounters",mission_mark)
	for drop in combat.loot.duplicate():
		if drop.has("reserved_by"):continue
		if drop.get("delivered",false):
			combat.effects.append({"position":player.head,"radius":20,"life":0.12,"kind":"pickup","particle_type":304})
			scraps += int(drop.value)
			collected_scraps += int(drop.value)
			if drop.pack:
				rewards.enqueue(false,drop)
			combat.loot.erase(drop)
	var body_cost := roundi(float(db.stores.RewardDataStore.ScrapsPerRewardPack) * maxi(1, player.parts.size() - 1 + packs))
	var opening_cost: int = CRYSTAL_REWARD_FLOORS[mini(level, CRYSTAL_REWARD_FLOORS.size() - 1)]
	var cost := maxi(body_cost, opening_cost)
	if scraps >= cost and elapsed >= next_crystal_reward_at:
		scraps -= cost
		level += 1
		next_crystal_reward_at = elapsed + CRYSTAL_REWARD_INTERVAL
		rewards.enqueue(true, {"crystal_cost": cost})
	# Low opening pressure gives fewer crystals. Only supplement supplies the
	# player hasn't already earned, using the same interval as crystal packs.
	if opened < OPENING_SUPPLY_TIMES.size() and packs == 0 and elapsed >= OPENING_SUPPLY_TIMES[opened] and elapsed >= next_crystal_reward_at and player.parts[0].hp > 0:
		next_crystal_reward_at = elapsed + CRYSTAL_REWARD_INTERVAL
		rewards.enqueue(true)
	if player.parts[0].hp <= 0:
		finish(false)
	elif mission.get("isTimeEndCondition", false) and elapsed >= duration:
		finish(bool(mission.isPlayerWinWhenTimerIsOver))
	if use_mission_detail:combat.mark_phase("mission_rewards",mission_mark)

func spawn_fleet(types, radius: float, objective_boss: bool = false, point = null,group:String=""):
	for type in db.packed(types):
		var id: String = db.pool.get(str(type), "")
		var pos: Vector2 = player.head + Vector2.from_angle(rng.randf() * TAU) * radius * 48
		if point is Vector2: pos = point
		if combat.cave_enabled() and map_director.incremental:
			local_spawn_jobs.append({"prefab":id,"point":pos,"owner":0,"objective":objective_boss,"group":group,"target_mission":not bool(configuration.get("IsAIBossSpawnerPlayerTargeting",true)),"placement":{}})
		else:combat.spawn(id, pos, "", objective_boss)

func pending_fleet(group:String)->bool:
	return local_spawn_jobs.any(func(job):return job.get("group","")==group)

func choose(entries: Array, entry_heat: float = -1.0) -> Dictionary:
	var progress := minf(heat, 1.0) if entry_heat < 0.0 else entry_heat
	var list = entries.filter(func(x): return progress >= float(x.get("entryHeatPercent", 0)) and progress <= float(x.get("exitHeatPercent", 1)))
	if list.is_empty():
		return {}
	var total = 0.0
	for x in list:
		total += float(x.get("probablity", 1))
	var number = rng.randf() * total
	for x in list:
		number -= float(x.get("probablity", 1))
		if number <= 0:
			return x
	return list.back()

func opening_enemy_limit() -> int:
	if elapsed < ENDLESS_TRANSITION_START: return Pressure.target(elapsed)
	return -1

func opening_specials_ready() -> bool:
	return elapsed >= 105.0 or (elapsed >= 55.0 and opened >= 2)

func endless_transition() -> float:
	if not mission.get("isEndless", false) or elapsed < ENDLESS_TRANSITION_START: return 1.0
	var end: float = duration * encounters.LATE_HEAT
	return clampf((elapsed - ENDLESS_TRANSITION_START) / maxf(1.0, end - ENDLESS_TRANSITION_START), 0.0, 1.0)

func spawn_group(key: String):
	if director != null and director.boss_pause > 0:
		timers[key] = director.boss_pause
		return
	var enabled_key: String = {"swarm": "IsAISwarmSpawnerActive", "wave": "IsAIWaveSpawnerActive", "patrol": "IsAIPatrolSpawnerActive"}[key]
	if not configuration.get(enabled_key, false):
		timers[key] = 5.0
		return
	var active = combat.enemies.filter(func(e): return (e.group=="ambient_swarm" or e.get("ambient_slot", "") == "swarm") and e.parent==0 and e.hp > 0 and not e.get("despawn", false)).size() if key == "swarm" else 0
	if key=="patrol":active=combat.patrols.size()
	var boss = combat.enemies.any(func(e): return e.kind=="AIBossUnit" and e.active)
	var percent = float(configuration.get({"swarm":"AISwarmSpawnerBossPercent","wave":"AIWaveSpawnerBossPercent","patrol":"AIPatrolSpawnerBossPercent"}[key],1)) if boss else 1.0
	var radius = float(configuration.get({"swarm":"swarmSpawningRadius","wave":"waveSpawningRadius","patrol":"PatrolSpawningRadius"}[key],40))
	var count: int = 0
	var entries: Array = []
	if key=="swarm":
		timers[key] = float(configuration.SwarmingSpawningDelay)
		var limit = int(configuration.MaxSwarmingUnits)
		count = int((clampi(roundi(heat * limit), int(configuration.MinSwarmingUnits), limit) + 2) * percent) - active
		entries = configuration.aISwarmingList
	elif key=="patrol":
		timers[key] = 1.0
		count = int((clampi(roundi(heat*float(configuration.MaxPatrolUnits)),int(configuration.MinPatrolUnits),int(configuration.MaxPatrolUnits))-active)*percent)
		entries = configuration.aIPatrolsList
	else:
		timers[key] = clampf(roundf(heat*float(configuration.MaxWaveTimer)),float(configuration.MinWaveTimer),float(configuration.MaxWaveTimer)) * .85
		count = int((clampi(roundi(heat*float(configuration.MaxWaveCount)),int(configuration.MinWaveCount),int(configuration.MaxWaveCount)) + 1) * percent)
		entries = configuration.aIWaveSwarmList
	var target_mission = not bool(configuration.get({"swarm":"IsAISwarmSpawnerPlayerTargeting","wave":"IsAIWaveSpawnerPlayerTargeting","patrol":"IsAIPatrolSpawnerPlayerTargeting"}[key],true))
	var center = director.target() if target_mission else player.head
	var station_swarm = key == "swarm" and director.station_data.get("ActivateSpawners", false)
	var opening_limit := -1 if target_mission or station_swarm else opening_enemy_limit()
	var transition := 1.0 if target_mission or station_swarm or opening_limit > 0 else endless_transition()
	var limited := opening_limit > 0 or transition < 1.0
	var original_count=maxi(0,count)
	if key=="swarm" and not target_mission and not station_swarm:
		count=maxi(count,Pressure.target(elapsed)-Pressure.local_count(combat,center))
		timers[key]=minf(float(timers[key]),1.4 if elapsed<30.0 else 2.2)
	if count > 0 and (key != "patrol" or limited):
		var limit := opening_limit if opening_limit > 0 else Pressure.MAX_MOBILE
		count = mini(count, limit - encounters.mobile_count())
	if not target_mission and not station_swarm:
		count=mini(count,Pressure.dispatch_limit(elapsed))
		count=mini(count,Pressure.MAX_MOBILE-encounters.mobile_count())
		count=mini(count,Pressure.MAX_WORLD-combat.enemies.size())
	if opening_limit > 0 and key != "swarm":
		# Keep ranged waves and patrols out of the first few fights, then
		# introduce them one at a time while the starting build takes shape.
		if elapsed < 34.0 or (opened == 0 and elapsed < 65.0): count = 0
		elif opening_limit <= 5: count = mini(count, 1)
	var ranged_room := count
	if key == "wave" and count > 0 and transition < 1.0:
		# Preserve the wave's available slots. Fill excess ranged slots with
		# light swarmers while the build can still be cut apart by a few volleys.
		var ranged: int = combat.enemies.filter(func(e): return e.group == "ambient_wave" and e.parent == 0 and e.hp > 0 and not e.get("despawn", false) and not e.get("wave_melee", false)).size()
		var ranged_limit := lerpf(2.0, 18.0, transition)
		ranged_limit = lerpf(ranged_limit, encounters.ENEMY_BUDGET, smoothstep(.7, 1.0, transition))
		ranged_room = maxi(0, roundi(ranged_limit) - ranged)
	var late_kind: String = encounters.late_kind() if count > 0 and key != "patrol" and not target_mission and not station_swarm else ""
	var entry_distances = [640.0, 510.0, 395.0, 310.0, 245.0]
	var occupied: Array[Vector2] = []
	var spawned = 0
	for i in range(maxi(0,count)):
		var wave_melee := ranged_room <= 0
		var fodder:bool = key=="swarm" and i>=original_count and not target_mission and not station_swarm
		var entry = choose(configuration.aISwarmingList, 0.0) if wave_melee or fodder else choose(entries)
		if entry.is_empty(): continue
		var id = entry.AIPrefab if key=="patrol" else db.pool.get(str(int(entry.AIPrefab)),"")
		var angle = rng.randf() * TAU
		if fodder:
			var fronts=2 if elapsed<80.0 else 3
			angle=floorf(elapsed/16.0)*.73+(i%fronts)*TAU/fronts+rng.randf_range(-.24,.24)
		var pos = center + Vector2.from_angle(angle) * radius * 48
		if not late_kind.is_empty():
			var at = center + Vector2.from_angle(angle) * minf(radius * 48.0, 950.0)
			if combat.cave_enabled():
				at = encounters.reachable_entry(center, float(encounters.SPECIAL_RADII[late_kind]) + 1.0, angle, entry_distances, occupied)
			var replaced: bool = at.is_finite() and encounters.spawn_late(late_kind, key, at)
			late_kind = ""
			if replaced:
				occupied.append(at)
				spawned += 1
				continue
		if station_swarm:
			var sources = combat.enemies.filter(func(e): return e.get("station_spawner",false) and e.hp>0)
			if sources.is_empty(): continue
			pos = sources[rng.randi_range(0,sources.size()-1)].position
		elif key != "patrol":
			if combat.cave_enabled():
				var reach = combat.formation_radius(id)
				pos = encounters.reachable_entry(center, reach, angle, entry_distances, occupied)
				if not pos.is_finite(): continue
				occupied.append(pos)
			else:
				pos = center + Vector2.from_angle(angle) * minf(radius * 48.0, 950.0)
		var before = combat.enemies.size()
		combat.spawn(id,pos)
		for index in range(before, combat.enemies.size()):
			var e: Dictionary = combat.enemies[index]
			e.group = "ambient_"+key
			e.target_mission = target_mission
			e.angle = (center-e.position).angle()
			if wave_melee: e.wave_melee = true
			if fodder:Pressure.prepare_fodder(e)
			spawned += 1
		if combat.enemies.size() > before: ranged_room -= 1
	if key == "wave" and spawned == 0: timers[key] = minf(timers[key], 3.0)

func percent_allowed(type: int, value: float) -> bool:
	var next = float(player.stats.get(str(type),0))+value
	var data: Dictionary = db.stores.PlayerDataStore
	return next >= float(data.minStatsPercentage) and next <= float(data.maxStatsPercentage)

func character_module_cap()->int:
	return player.module_cap() if player.has_method("module_cap") else int(db.stores.PlayerDataStore.maxBuiltCores)

func can_reward(r: Dictionary) -> bool:
	if r.is_empty() or not save.available(r.id): return false
	if r.has("mutation_branch"):return preload("res://scripts/mutation_branches.gd").can_choose(player,r)
	if r["class"] == "BlockReward":
		if player.has_method("can_auto_equip"):return player.can_auto_equip(str(r.blockCore))
		if player.get("character_id")!=null and player.get("character_id")!="centipede":return player.pending.is_empty()
		return player.parts.size()+player.pending.size()+(player.detached_module_count() if player.has_method("detached_module_count") else 0)+player.reward_module_count(r)<=character_module_cap()+1
	if "LevelUp" in str(r["class"]): return int(player.levels.get(r.id,0))<int(db.stores.PlayerDataStore.get("levelUpsAllowed",3))
	if r["class"] == "MainCoreTurretReward": return player.hq_weapon != r.core
	if r["class"] == "MainCoreDroneReward": return combat.drones.filter(func(d): return d.owner==0).size()+int(r.dronesCount)<=int(db.stores.PlayerDataStore.maxHQDronesCount)
	if r["class"] == "PercentBasicReward": return percent_allowed(int(r.rewardType),float(r.percent))
	if r["class"] == "CrusedReward": return percent_allowed(int(r.buffRewardType),float(r.buffPercent)) and percent_allowed(int(r.debuffRewardType),float(r.debuffPercent))
	if r["class"] == "CountBasicReward":
		if not player.uses_build_actions() and int(r.rewardType) in [8,9,20]:return false
		match int(r.rewardType):
			8: return player.parts.size()>=3
			9: return player.parts.size()>=2 and player.parts.size()+int(r.rewardCount)<=character_module_cap()+1
			20: return player.parts.size()>=2
			21: return not player.reinforceable_indices().is_empty()
	return true

func roll_rewards() -> Array:
	if packs <= 0: return []
	if not offers.is_empty(): return offers
	offers = rewards.roll()
	return offers

func take_reward(r: Dictionary) -> bool:
	if r not in offers or not can_reward(r):
		return false
	var reinforced_uids: Array = []
	match r["class"]:
		"BlockReward":
			for i in range(player.reward_module_count(r)):
				player.pending.append(r.blockCore)
				if preload("res://scripts/character_roster.gd").is_support(db,str(r.blockCore)):
					for id in save.record_support_module():notifications.append("虫巢解锁："+preload("res://scripts/character_roster.gd").config(id).display_name)
		"CountBasicReward":
			if db.is_reinforcement_reward(r):
				for index in player.reinforceable_indices():
					var part: Dictionary = player.parts[index]
					part.wall = true
					reinforced_uids.append(part.feedback_uid)
			else:
				var key: String = {8: "swap", 9: "duplicate", 20: "move"}.get(int(r.rewardType), "")
				if key != "":
					player.actions[key] += int(r.get("count", r.get("rewardCount", 1)))
		"PercentBasicReward":
			player.change_stat(int(r.rewardType), float(r.get("percent", r.get("rewardPercent", 0))))
		"CrusedReward":
			player.change_stat(int(r.buffRewardType), float(r.buffPercent))
			player.change_stat(int(r.debuffRewardType), float(r.debuffPercent))
		"MainCoreTurretReward":
			player.set_hq_weapon(r.core)
		"MainCoreDroneReward":
			for i in range(int(r.dronesCount)):
				if combat.drones.filter(func(d): return d.owner == 0).size() < int(db.stores.PlayerDataStore.maxHQDronesCount):
					combat.add_drone(0, db.asset(r.drone))
		_:
			player.levels[r.id] = int(player.levels.get(r.id, 0)) + 1
	if mission.get("isEndless", false) and elapsed >= ENDLESS_TRANSITION_START:
		player.supply_growth = mini(player.supply_growth + 1, player.MAX_SUPPLY_GROWTH)
	player.refresh_upgrades()
	for part: Dictionary in player.parts:
		if part.hp > 0.0: part.hp = minf(part.max_hp, part.hp + part.max_hp * .18)
	player.record_reward_feedback(r,combat.drones,reinforced_uids)
	rewards.pacing.record_choice(r)
	# The targeted feedback event owns the acquisition notice exactly once.
	rewards.consume()
	opened += 1
	offers.clear()
	return true

func track_character_bosses():
	while roster_boss_kills<combat.boss_kills:
		roster_boss_kills+=1
		for id in save.record_boss_kill():notifications.append("虫巢解锁："+preload("res://scripts/character_roster.gd").config(id).display_name)

func finish(victory: bool):
	if finished:
		return
	track_character_bosses()
	save.end_character_run()
	finished = true
	won = victory
	var breakdown={1:int(combat.destruction / float(db.stores.RatingDataStore.AIHealthToDestructionRate)),3:combat.boss_score,4:player.built_score,6:opened*250,9:0,10:0,5:0}
	if victory:
		breakdown[9]=int(mode.get("MissionRating",25000))
		breakdown[10]=director.bonus(victory)
	if mode.get("class")=="EndlessModeManager":breakdown[5]=int(elapsed*float(mode.BonusRatingPerSecSurvived))
	var score:int=0
	for value in breakdown.values():score+=int(value)
	var grade = "F"
	var rating_points = 0
	for rating in db.stores.RatingDataStore.LetterRatingsList:
		if score >= int(rating.scoreValue):
			grade = str(rating.title)
			rating_points = int(rating.metaPoints)
			break
	var clear_id = Balance.clear_key(str(mission.id), int(objective.missionDiffeculty))
	var first_clear = int(save.state.statistics.get(clear_id, 0)) == 0
	var payout = Balance.settlement(elapsed, combat.kills, collected_scraps, opened, combat.boss_kills, rating_points, victory, first_clear)
	var meta = int(payout.total)
	result = {"won": won, "score": score, "grade": grade, "meta": meta, "kills": combat.kills, "time": elapsed,"breakdown":breakdown,"reward_breakdown":payout}
	save.state.meta += meta
	if victory: save.state.statistics[clear_id] = 1
	save.state.statistics.stat_ActiveSeconds = int(save.state.statistics.get("stat_ActiveSeconds", 0)) + int(elapsed)
	save.state.statistics.stat_EvolutionPointsEarned = int(save.state.statistics.get("stat_EvolutionPointsEarned", 0)) + meta
	save.state.scores[mission.id] = maxi(int(save.state.scores.get(mission.id, 0)), score)
	if victory and objective.get("objectiveACHID") != null and objective.objectiveACHID not in save.state.achievements:
		save.state.achievements.append(objective.objectiveACHID)
	achievements.finish(self)
	save.save()

func step_local_spawners(dt: float):
	for e in combat.enemies.duplicate():
		var spawner = combat.source_component(e.components,"AISpawner")
		if spawner.is_empty() or e.hp<=0: continue
		var config: Dictionary = {}
		for candidate in configuration.HeatSpawnersList:
			if heat>=float(candidate.selectHeatPercent): config = candidate
		if config.is_empty(): continue
		if e.get("spawn_pending",false):continue
		e.spawn_timer = float(e.get("spawn_timer",config.timeBetweenSpawns))-dt
		if e.spawn_timer>0 or e.position.distance_to(director.target())>float(spawner.disToSpawn)*48: continue
		var count = combat.enemies.filter(func(a): return a.get("spawner_owner",0)==e.uid).size()
		if count>=int(config.maxSpawnCount): continue
		e.spawn_timer = float(config.timeBetweenSpawns)
		var types = db.packed(config.SpawnObjectsList)
		if types.is_empty(): continue
		var prefab:String=db.pool.get(str(types[rng.randi_range(0,types.size()-1)]),"")
		if combat.cave_enabled() and map_director.incremental:
			e.spawn_pending=true
			local_spawn_jobs.append({"prefab":prefab,"point":Vector2(e.position),"owner":e.uid,"cooldown":float(config.timeBetweenSpawns),"range":float(spawner.disToSpawn)*48,"placement":{}})
		else:
			var actor=combat.spawn(prefab,e.position)
			if not actor.is_empty():actor.spawner_owner=e.uid

func prepare_local_spawn():
	if local_spawn_jobs.is_empty():return
	var job:Dictionary=local_spawn_jobs[0]
	var owner:Dictionary={}
	if int(job.owner)>0:
		owner=combat.entity(job.owner)
		if owner.is_empty() or float(owner.hp)<=0:
			local_spawn_jobs.pop_front();return
		if owner.position.distance_to(director.target())>float(job.range):
			owner.spawn_pending=false;owner.spawn_timer=0.0;local_spawn_jobs.pop_front();return
	if not combat.terrain.prepare_placement(job.placement,job.point,combat.formation_radius(job.prefab)):return
	var before=combat.next_uid
	var actor=combat.spawn(job.prefab,job.point,"",job.get("objective",false),job.placement)
	if not str(job.get("group","")).is_empty():
		for e in combat.enemies:
			if e.uid>=before:
				e.group=job.group;e.target_mission=job.get("target_mission",false)
				if job.group=="survival_final":e.heat_speed=true
	if not owner.is_empty():
		if not actor.is_empty():actor.spawner_owner=owner.uid
		owner.spawn_pending=false;owner.spawn_timer=job.cooldown
	local_spawn_jobs.pop_front()

func step_recycled_packs(dt:float):
	for pack in recycled_packs.duplicate():
		pack.age+=dt
		pack.position=Vector2(pack.start).lerp(pack.target,minf(1,pack.age))
		if pack.age>=1.25:combat.spawn_scraps(pack.target,int(pack.count));recycled_packs.erase(pack)
