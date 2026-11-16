extends RefCounted
const Catalog=preload("res://scripts/rogue/rogue_catalog.gd")
const Boss=preload("res://scripts/rogue/rogue_boss.gd")
const Cave = preload("res://scripts/cave_world.gd")
const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const IronjawSwarm = preload("res://scripts/rogue/rogue_ironjaw_swarm.gd")
const SkillRange = preload("res://scripts/rogue/rogue_range.gd")
const SwarmRange = preload("res://scripts/rogue/rogue_swarm_range.gd")
const Body = preload("res://scripts/rogue/rogue_body.gd")
const Source = preload("res://scripts/rogue/rogue_source.gd")
const Balance = preload("res://scripts/rogue/rogue_balance.gd")
const Trajectory = preload("res://scripts/rogue/rogue_trajectory.gd")
const BaseProgress = preload("res://scripts/rogue/rogue_base_progress.gd")
enum LinkRequirement { READY, MISSING_PART, ADJACENCY, RANK, UNAVAILABLE }
const LINK_MIN_RANK = 2

const CELL=88.0
const MAX_ENEMIES=650
const REROLL_ORE_COST = 8
const RESERVE_CAPACITY = 4
const ORGAN_PICKUP_RADIUS = 58.0
const PORTAL_RADIUS = 46.0
const PORTAL_OPEN_DELAY = 1.05
const SALVE_GLOW_TIME = .55
# Ongoing modifiers with at least one recipient. Pickup and dash procs have their own feedback.
const AURA_ORDER = ["carapace", "haste", "conductor", "critical", "hemorrhage",
	"infection", "mire", "mark", "swarm", "vitality", "stride", "magnet"]
const MYSTERY_DROP = "mystery"
const COMMON_ORGAN_CHANCE = .06
const SWARM_ORGAN_CHANCE = .035
const MAX_COMMON_ORGAN_DROPS = 5
const FIRST_COMMON_ORGAN_CHANCE = .025
const FIRST_SWARM_ORGAN_CHANCE = .012
const FIRST_COMMON_ORGAN_INTERVAL = 16.0
const FIRST_COMMON_ORGAN_LIMIT = 2
const FIRST_SUPPORT_ORGANS = ["salve", "haste", "stride"]
const FIRST_REWARD_COINS = 4
const ORGAN_UPGRADE_COSTS = [6, 10, 15]
const GOLD_UPGRADE_COSTS = [6, 16, 30]
const SHOP_REACH = 144.0
const SHOP_HEAL_PRICE = 5
const SHOP_HEAL_FRACTION = .35
const ORDINARY_COIN_INTERVAL = 4
const SWARM_COIN_LIMIT = 8
const COIN_PICKUP_DELAY = .18
const GUARD_START = 85.0
const HEAL_PICKUP_RADIUS = 60.0
const HEAL_DROP_INTERVAL = 26.0
const RECOVERY_OFFER_INTERVAL = 100.0
const REGEN_DELAY = 5.0
const MARK_HEAL_INTERVAL = 4.0
const HUNTER_RUSH_INTERVAL = 2.0
const SHOOTER_SPREAD = .22
const ENEMY_ARRIVAL_TIME = .75
const WAVE_ENEMY_TYPES = ["grunt", "runner", "shooter", "guard", "elite"]
const ARENA_GUARDS = [
	[],
	[[10, 5, 3, 1, 0], [12, 5, 3, 2, 0]],
	[[10, 6, 4, 2, 0], [11, 6, 5, 2, 0], [10, 5, 4, 3, 1]],
	[[12, 6, 4, 2, 0], [12, 7, 5, 3, 0], [12, 6, 5, 3, 1]]
]
const ENEMY_TYPES = {
	"grunt": {"hp": 20.0, "speed": 78.0, "radius": 15.0, "damage": 9.0, "species": "grub"},
	"runner": {"hp": 14.0, "speed": 144.0, "radius": 15.0, "damage": 9.0, "species": "mantis"},
	"shooter": {"hp": 27.0, "speed": 66.0, "radius": 15.0, "damage": 9.0, "species": "moth"},
	"elite": {"hp": 170.0, "speed": 68.0, "radius": 24.0, "damage": 18.0, "species": "beetle"},
	"guard": {"hp": 138.0, "speed": 85.0, "radius": 22.0, "damage": 14.0, "species": "beetle"},
}
const HEAD_VOLLEYS = [Vector2i(1, 0), Vector2i(3, 0), Vector2i(3, 2), Vector2i(5, 2)]
const HEAD_INTERVALS = [.64, .61, .59, .56]
const HEAD_PIERCE = [0, 0, 1, 1]
const HEAD_DAMAGE = [1.0, .72, .56, .45]
const HEAD_BUILD_DAMAGE_BONUS = [.35, .70, 1.4, 4.0]
const HEAD_TRAILS = [26.0, 37.0, 49.0, 62.0]
const HEAD_SCALES = [.74, .83, .93, 1.04]
const PROJECTILE_SCALES = [1.0, 1.43, 1.93, 2.55]
const CLEAVE_REACH = [154.0, 178.0, 202.0, 226.0]
const MAX_PENDING_BITES = 8
const LEGACY_HEAD_VOLLEYS = [Vector2i(1, 0), Vector2i(3, 0), Vector2i(7, 4), Vector2i(11, 8)]
const LEGACY_HEAD_INTERVALS = [.44, .38, .30, .25]
const LEGACY_HEAD_PIERCE = [0, 1, 2, 4]
const LEGACY_HEAD_DAMAGE = [1.0, .86, .70, .63]
const LEGACY_HEAD_TRAILS = [48.0, 60.0, 78.0, 96.0]
const HEAD_IMPACT = [1.0, 1.25, 1.58, 1.95]
const HEAD_SPREAD = [.0, .142, .117, .098]
const HEAD_GLOW = [Color("ffe7ab"), Color("ffcd8b"), Color("ffb777"), Color("ffa250")]
const ACTIVE_CADENCE = {"chain":.85,"lance":.60,"pool":1.8,"spore":1.65,"nest":1.35,"hunter":.65,
	"orb":.24,"blade":.21,"shell":1.60,"cleave":.88,"prism":1.06}
const PRISM_FAMILIES = ["storm", "blade", "plague"]
const HOMING_RETARGET_INTERVAL = .10
const DAMAGE_NUMBER_LIFETIME = .60
const MAX_DAMAGE_NUMBERS = 128
const MAX_SMOKE_PUFFS = 400
const MAX_IMPACT_TRAILS = 192
const MAX_HIT_EFFECTS = 96
const IMPACT_TRAIL_TIME = .14
const MAX_TARGET_RADIUS = 66.0
const ORGAN_HIT_RADIUS = 17.0
const ORGAN_HIT_GRACE = .50
const STARTING_HEALTH = 100.0
const DASH_RECOVERY_TIME = 4.0
const ARC_SPEED = 1400.0
const HUNTER_SPEED = 960.0
const ACID_SPEED = 550.0
const NEST_HIT_RADIUS = 30.0
const PRACTICE_RESPAWN_DELAY = .30
const SMOKE_STYLES = {
	"core": {"gap": 64.0, "size": 20.0, "life": .52, "stride": 3},
	"lance": {"gap": 61.0, "size": 25.0, "life": .55, "stride": 2},
	"shell": {"gap": 41.0, "size": 37.0, "life": .68, "stride": 1},
	"spore": {"gap": 32.0, "size": 34.0, "life": .58, "stride": 1},
	"acid": {"gap": 43.0, "size": 24.0, "life": .49, "stride": 1},
	"thorn": {"gap": 46.0, "size": 36.0, "life": .85, "stride": 2},
	"echo": {"gap": 48.0, "size": 25.0, "life": .62, "stride": 2},
}
var rng=RandomNumberGenerator.new()
var cave
var body
var currency = 0
var coin_pickup = 0
var state="running"
var pos=Vector2.ZERO
var facing=Vector2.RIGHT
var view=Vector2(1440,900)
var view_center = Vector2.INF
var head_aim = Vector2.ZERO
var head_weapon_angle = 0.0
var elapsed=0.0
var hp = STARTING_HEALTH
var max_hp = STARTING_HEALTH
var _base_health_bonus = 0
var _base_damage_scale = 1.0
var _base_dash_scale = 1.0
var _base_coin_range = 0
var _base_repair_scale = 1.0
var level=1
var xp=0.0
var next_xp = Balance.experience_required(1)
var kills=0
var damage_done=0.0
var damage_taken=0.0
var build:Dictionary={}
var contracts:Dictionary={}
var banished:Dictionary={}
var choices:Array=[]
var guaranteed_card = ""
var rerolls=4
var skips=2
var banishes=3
var power=1.0
var power_picks = 0
var enemies:Array=[]
var shots:Array=[]
var enemy_shots:Array=[]
var impact_trails: Array[Dictionary] = []
var zones:Array=[]
var loot:Array=[]
var effects:Array=[]
var damage_numbers: Array[Dictionary] = []
var cat_gunner_feedback = false
var smoke: Array[Dictionary] = []
var _shot_serial = 0
var warnings:Array=[]
var nests:Array=[]
var grid:Dictionary={}
var cooldown:Dictionary={}
var boss:Dictionary={}
var boss_index=0
var boss_kills=0
var arena_center=Vector2.ZERO
var arena_radius=610.0
var next_elite=55.0
var next_guard_attack = 0.0
var next_shooter_attack = 0.0
var next_heal_drop = 0.0
var next_recovery_offer = 0.0
var next_mark_heal = 0.0
var next_hunter_rush = 0.0
var last_damage_at = -INF
var uid=0
var pressure=0.0
var target_density=28
var on_screen=0
var spawn_credit=0.0
var dash_left=0.0
var body_dodge_until = 0.0
var dash_cd=0.0
var dash_axis=Vector2.RIGHT
var invulnerable=0.0
var hit_flash=0.0
var orbit_clock=0.0
var announcement=""
var announcement_left=0.0
var pending_rewards=0
var reward_reasons:Array=[]
var choice_reason="level"
var endless=false
var final_boss_defeated = false
var next_endless_boss = INF
var metric={"spawned":0,"outside_spawns":0,"casts":{},"boss_patterns":{},"dash_count":0,"picked":[],"max_enemies":0,"max_shots":0,"deaths":0}
var _ticking = false
var _family_points: Dictionary = {}
var expedition = false
var ground_loot = false
var gear_drops: Array[Dictionary] = []
var reserve: Array[Dictionary] = []
var picked_gear: Array[Dictionary] = []
var gear_pickup_blocked = false
var mystery_source = ""
var starter_organ = ""
var pickup_count = 0
var loot_rng = RandomNumberGenerator.new()
var prism_rng = RandomNumberGenerator.new()
var last_prism = -1
var split_pools_unlocked = false
var split_pools = false
var preview = false
var preview_disabled_link = ""
var training = false
var training_formation = "single"
var training_head = false
var training_head_stage = -1
var practice_respawns: Array[Dictionary] = []
var stage = 0
var stage_started_at = 0.0
var stage_room = Vector2.ZERO
var stage_exit = Vector2.ZERO
var stage_cleared = false
var portal_opens_at = INF
var portal_armed = false
var stage_waves: Dictionary = {}
var defeated_side_bosses: Dictionary = {}
var first_gear_sources: Dictionary = {}
var first_gear_copies: Dictionary = {}
var first_support_organ = ""
var next_first_common_organ_at = 0.0
var ordinary_coin_kills = 0
var swarm_coin_kills = 0
var swarm_coins_dropped = 0
var shop_heal_used = false
var shop_upgrade_used = false
var campaign_swarm: IronjawSwarm
var boss_available_at = 0.0
var links: Dictionary = {}
var active_auras: Dictionary = {}
var _part_auras: Dictionary = {}
var link_preferences: Dictionary = {}
var link_events: Dictionary = {}
var combo_serial = 0
var combo_contacts: Dictionary = {}
var lance_axis = Vector2.RIGHT
var traps: Array = []
var cleave_bites: Array[Dictionary] = []
var carried_spore = 0.0
var reserved_thorn = 0.0
var fused_hunter_turn = 0
var hit_effects: Array[Dictionary] = []

func start(seed_value: int, character: String = "centipede", in_cave: bool = true, source = null,
		play_expedition: bool = false, practice: bool = false, base: BaseProgress = null):
	rng.seed = seed_value
	loot_rng.seed = seed_value ^ 0x4306AFD
	prism_rng.seed = seed_value ^ 0x51A7E23
	training = practice and in_cave
	expedition = (play_expedition or training) and in_cave
	ground_loot = expedition
	if in_cave:
		cave = SkillRange.new() if training else (Ironjaw.new() if expedition else Cave.new())
		cave.reset_cave(true, seed_value)
		body = Body.new(character, cave, Source.new() if source == null else source)
	if training:
		preview = true
		return
	if expedition:
		campaign_swarm = IronjawSwarm.new(cave.swarm_legs(), true)
		stage_room = Ironjaw.world(Ironjaw.ARENA)
		stage_exit = Ironjaw.world(Ironjaw.EXIT)
		body.sealed_x = Ironjaw.world(Ironjaw.GATE).x - body.collision_radius(0)
		starter_organ = Catalog.ACTIVES[loot_rng.randi_range(0, Catalog.ACTIVES.size() - 1)]
		first_support_organ = FIRST_SUPPORT_ORGANS[loot_rng.randi_range(0, FIRST_SUPPORT_ORGANS.size() - 1)]
		var starting_rank = 1
		if base != null:
			_apply_base_upgrades(base)
			if base.selected_starter in base.specializations:
				starter_organ = base.selected_starter
				starting_rank = BaseProgress.STARTER_RANK
		_drop_first_organ(Vector2(102, 0), "starter", starting_rank)
		announce("靠近拾取起手体节 · 按 E 打开装备", 7.0)
		return
	announce("击杀或挖矿积累经验 · 首次升级获得攻击器官", 4.0)

func _apply_base_upgrades(base: BaseProgress):
	_base_health_bonus = base.upgrade_value("health")
	_base_damage_scale = 1.0 - base.upgrade_value("defense") / 100.0
	_base_dash_scale = 1.0 - base.upgrade_value("dash") / 100.0
	_base_coin_range = base.upgrade_value("coin_range")
	_base_repair_scale = 1.0 + base.upgrade_value("crystal_repair") / 100.0
	_update_max_health()
	hp = max_hp

func set_training_loadout(preset: String, rank: int, formation: String, linked: bool, head_weapon: bool, full_build: bool = false, replace_targets: bool = true):
	if training and (formation == "swarm") != (training_formation == "swarm"):
		var range_seed: int = cave.seed_value
		cave = SwarmRange.new() if formation == "swarm" else SkillRange.new()
		cave.reset_cave(true, range_seed)
		body.arrive(cave)
		pos = body.head
		facing = body.facing
		dash_left = 0.0
		replace_targets = true
	_reset_practice_loadout()
	training_formation = formation
	training_head = head_weapon or preset == "core"
	training_head_stage = rank - 1 if preset == "core" else -1
	var recipe: Dictionary = Catalog.LINKS.get(preset, {})
	if full_build:
		for id in ["chain", "orb", "shell", "lance", "haste"]: equip_card(id, rank)
	elif not recipe.is_empty():
		if not linked: preview_disabled_link = preset
		for id in recipe.parts: equip_card(id, rank)
		if linked: select_link(preset)
	elif preset in Catalog.FUSED:
		var pair = Catalog.fusion_parts(preset)
		for id in pair: equip_card(id, Catalog.MAX_LEVEL)
		_fuse_linked_parts(pair[0])
	elif preset != "core":
		equip_card(preset, rank)
	if training and replace_targets:
		boss.clear()
		enemies.clear()
		enemy_shots.clear()
		warnings.clear()
		practice_respawns.clear()
		zones.clear()
		_spawn_training_targets()
	_rebuild_grid()

func _reset_practice_loadout():
	if body.parts.size() > 1: body.remove_parts(range(1, body.parts.size()))
	build.clear()
	links.clear()
	link_preferences.clear()
	preview_disabled_link = ""
	_update_max_health()
	shots.clear()
	impact_trails.clear()
	zones = zones.filter(func(zone): return zone.hostile)
	traps.clear()
	cleave_bites.clear()
	effects.clear()
	hit_effects.clear()
	damage_numbers.clear()
	smoke.clear()
	for enemy in enemies:
		enemy.erase("hit_effect")
		enemy.erase("damage_number")
		for status in ["poison", "bleed", "conduct", "mark", "flash"]: enemy[status] = 0.0
		for status in ["corrosion", "pool_slow", "bone_until", "blade_guard", "prism_frozen_until"]: enemy.erase(status)
	carried_spore = 0.0
	reserved_thorn = 0.0
	lance_axis = facing
	orbit_clock = 0.0
	fused_hunter_turn = 0
	cooldown.clear()
	combo_contacts.clear()
	link_events.clear()
	metric.casts.clear()

func _spawn_training_targets():
	match training_formation:
		"swarm": cave.seed_swarm(self)
		"boss": spawn_practice_target("boss", SkillRange.BOSS)
		"pack":
			for point in SkillRange.PACK: spawn_practice_target("grunt", point, 480.0)
		_: spawn_practice_target("elite", SkillRange.SINGLE, 2200.0)

func spawn_practice_target(kind: String, point: Vector2, health: float = 0.0):
	if kind == "boss":
		_spawn_boss(0, point)
		boss.emerging = 0.0
		return
	var enemy = spawn_enemy(kind, false, 0.0, true, point)
	enemy.hp = health
	enemy.max_hp = health
	enemy.speed = 0.0
	enemy.damage = 0.0
	enemy.emerging = 0.0
	enemy.practice_anchor = point

func lv(id:String)->int:return int(build.get(id,0))
func tier(family: String) -> int:
	if expedition: return 0
	return mini(3, _points(family) / 2)

func _points(family: String) -> int:
	if not _ticking: return Catalog.points(build, family)
	if not _family_points.has(family): _family_points[family] = Catalog.points(build, family)
	return _family_points[family]

func actor_by_id(id:int)->Dictionary:
	for enemy in enemies:
		if enemy.uid==id:return enemy
	return {}

func announce(text:String, duration:float=2.4):
	announcement=text;announcement_left=duration

func tick(dt:float, move:Vector2, dash:bool=false, aim:Vector2=Vector2.ZERO):
	picked_gear.clear()
	gear_pickup_blocked = false
	coin_pickup = 0
	if state!="running" or dt<=0:return
	_ticking = true
	head_aim = aim
	elapsed+=dt
	invulnerable=maxf(0,invulnerable-dt);dash_cd=maxf(0,dash_cd-dt)
	hit_flash=maxf(0,hit_flash-dt);announcement_left=maxf(0,announcement_left-dt)
	var axis=move.limit_length(1)
	if dash and dash_cd<=0:
		dash_axis=facing if axis.is_zero_approx() else axis.normalized()
		dash_left=.20;invulnerable=maxf(invulnerable,.27)
		body_dodge_until = elapsed + .24
		var recovery = DASH_RECOVERY_TIME - lv("stride") * .35 - lv("static") * .1
		if contracts.has("vow_overclock"): recovery += 1.0
		dash_cd = maxf(1.5, recovery * _base_dash_scale)
		metric.dash_count+=1
		emit_fx("dash",pos,pos-dash_axis*150,48,Color("e4e1d2"),.35)
		if lv("static")>0:_cast_chain(1+lv("static"),3+lv("static"),17+lv("static")*7)
		if lv("swarm")>=4:_cast_nest(8)
	_move_body(dt, axis)
	if cave != null: cave.begin_navigation_frame(dt)
	var vitality = lv("vitality")
	if vitality >= 2 and elapsed - last_damage_at >= REGEN_DELAY:
		_recover((vitality - 1) * .15 * dt)
	_update_director(dt)
	if state == "victory":
		_family_points.clear()
		_ticking = false
		return
	_move_enemies(dt)
	_rebuild_grid()
	if body_takes_damage():
		_check_organ_contacts()
		_sever_destroyed_organs()
	if not cleave_bites.is_empty(): _update_cleave_bites()
	_update_status(dt)
	_update_nests(dt)
	_update_attacks(dt)
	_update_shots(dt)
	_update_zones(dt)
	if not traps.is_empty(): _update_traps(dt)
	_update_warnings(dt)
	if body_takes_damage(): _sever_destroyed_organs()
	_cleanup_deaths()
	_update_loot(dt)
	if ground_loot and hp > 0.0: _pickup_gear()
	for i in range(effects.size()-1,-1,-1):
		effects[i].life-=dt
		if effects[i].life<=0:effects.remove_at(i)
	for i in range(damage_numbers.size() - 1, -1, -1):
		damage_numbers[i].life -= dt
		if damage_numbers[i].life <= 0: damage_numbers.remove_at(i)
	for i in range(hit_effects.size() - 1, -1, -1):
		hit_effects[i].life -= dt
		if hit_effects[i].life <= 0: hit_effects.remove_at(i)
	for i in range(smoke.size() - 1, -1, -1):
		if smoke[i].born + smoke[i].life <= elapsed: smoke.remove_at(i)
	while not impact_trails.is_empty() and impact_trails[0].expires <= elapsed:
		impact_trails.pop_front()
	metric.max_enemies=maxi(metric.max_enemies,enemies.size())
	metric.max_shots=maxi(metric.max_shots,shots.size()+enemy_shots.size())
	if hp<=0:state="dead";announce("虫潮吞没了母巢",100)
	elif ground_loot:
		if not uses_gold():
			while xp >= next_xp: _level_up()
		if not expedition and final_boss_defeated and not endless: state = "victory"
	elif pending_rewards>0:
		pending_rewards-=1;open_choice(reward_reasons.pop_front() if not reward_reasons.is_empty() else "elite")
	elif xp>=next_xp:_level_up()
	_family_points.clear()
	_ticking = false

func _move_body(dt: float, axis: Vector2):
	var dashing = dash_left > 0
	var movement_factor = (1 + lv("stride") * .1) * (.85 if contracts.has("vow_domain") else 1.0)
	if body != null and first_ironjaw_stage() and not boss.is_empty():
		for zone in zones:
			if zone.get("boss_hazard", "") != "silk": continue
			if pos.distance_squared_to(zone.pos) < float(zone.radius) * float(zone.radius) and line_clear(zone.pos, pos):
				movement_factor *= .72
				break
	if dashing:
		axis = dash_axis
		dash_left = maxf(0, dash_left - dt)
	if body == null:
		if not axis.is_zero_approx(): facing = axis.normalized()
		pos += axis * (850.0 if dashing else 245.0 * movement_factor) * dt
		if not boss.is_empty(): pos = arena_center + (pos - arena_center).limit_length(arena_radius)
		return
	body.arena_center = arena_center if not boss.is_empty() and not boss.has("plates") else Vector2.INF
	body.arena_radius = arena_radius
	var attached: int = body.parts.size()
	var salvaging: bool = not body.detached_fragments.is_empty()
	body.advance(dt, axis, movement_factor, dashing)
	pos = body.head
	facing = body.facing
	if salvaging and body.parts.size() != attached:
		_sync_attached_organs()
		announce("断节已接回", 2.3)
	var gold_run = uses_gold()
	for drop in cave.loot_events:
		if gold_run: add_loot(drop.position, drop.value, "coin", 1, "mine")
		else: add_loot(drop.position, drop.value, "ore")
	cave.loot_events.clear()
	for bite in cave.events:
		emit_fx("mining", bite.position, Vector2.ZERO, 35 if bite.broken else 21, Color("e9c997"), .28)
	cave.events.clear()

func view_rect() -> Rect2:
	return Rect2((pos if view_center == Vector2.INF else view_center) - view * .5, view)

func stage_time() -> float:
	return maxf(0.0, elapsed - stage_started_at)

func first_ironjaw_stage() -> bool:
	return stage == 0 and uses_gold() and not endless

func uses_gold() -> bool:
	return expedition and cave is Ironjaw and not preview and not training

func has_campaign_goal() -> bool:
	return uses_gold() and not endless

func has_stage_portal() -> bool:
	return has_campaign_goal() and stage_cleared and portal_opens_at < INF

func campaign_goal_position() -> Vector2:
	if has_stage_portal(): return stage_exit
	return boss.pos if boss.has("plates") else stage_room

func campaign_goal_name() -> String:
	if has_stage_portal(): return "黑洞 · 结算" if stage == 3 else "黑洞 · 下一关"
	return Boss.TITLES[stage]

func has_shop() -> bool:
	return uses_gold() and not endless

func major_player_withdrawn() -> bool:
	return boss.has("plates") and pos.distance_squared_to(arena_center) > pow(arena_radius + 72.0, 2.0)

func shop_in_reach() -> Vector2:
	if not has_shop() or (not boss.is_empty() and not major_player_withdrawn()): return Vector2.INF
	for at in cave.shop_positions():
		if pos.distance_squared_to(at) < SHOP_REACH * SHOP_REACH and line_clear(pos, at): return at
	return Vector2.INF

func can_buy_shop_heal() -> bool:
	return (state == "paused" and not shop_heal_used and currency >= SHOP_HEAL_PRICE
		and (hp < max_hp or _organs_need_repair()) and shop_in_reach() != Vector2.INF)

func buy_shop_heal() -> bool:
	if not can_buy_shop_heal(): return false
	currency -= SHOP_HEAL_PRICE
	shop_heal_used = true
	_recover(max_hp * SHOP_HEAL_FRACTION)
	_repair_organs(max_hp * SHOP_HEAL_FRACTION)
	return true

func _update_director(dt:float):
	while not practice_respawns.is_empty() and elapsed >= practice_respawns[0].ready_at:
		var target = practice_respawns.pop_front()
		spawn_practice_target(target.kind, target.anchor, target.health)
	if training:
		if training_formation == "swarm": cave.reinforce_swarm(self, dt)
		return
	if expedition and not endless:
		_update_expedition(dt)
		return
	var rect=view_rect()
	var fringe = rect.grow(150)
	var arrival_area = rect.grow(300)
	var nearby=0.0
	var incoming = 0
	var guards = 0
	var close_approaches = 0
	var approach = Balance.pressure_ramp(elapsed)
	on_screen=0
	for enemy in enemies:
		if enemy.hp<=0 or enemy.kind=="boss":continue
		if enemy.kind == "guard": guards += 1
		if arrival_area.has_point(enemy.pos): incoming += 1
		if approach > 0.0 and pos.distance_squared_to(enemy.pos) < 310.0 * 310.0:
			close_approaches += 1
		if rect.has_point(enemy.pos):on_screen+=1;nearby+=1
		elif fringe.has_point(enemy.pos):nearby+=.5
	var surge = Balance.surge_multiplier(elapsed)
	target_density = int(Balance.swarm_limit(elapsed) * surge)
	var rate = Balance.spawn_rate(elapsed) * surge
	# Cleared space refills sooner, while the time-based cap still bounds a full cave.
	if cave != null and boss.is_empty() and on_screen < 30:
		rate *= 1.0 + (1.0 - float(on_screen) / 30.0) * approach * .40
	if not boss.is_empty():
		target_density = roundi(target_density * .72)
		rate *= Balance.boss_reinforcement_fraction(elapsed)
	pressure=clampf(nearby/maxf(1,target_density)*100,0,100)
	if dt > 0.0 and elapsed <= dt: spawn_credit += 16.0
	# Time sets the supply rate. Nearby arrivals count toward the density cap.
	spawn_credit = minf(maxi(0, target_density - incoming), spawn_credit + rate * dt)
	var guard_limit = 0 if elapsed < GUARD_START else mini(12, 1 + floori((elapsed - GUARD_START) / 105.0))
	if not boss.is_empty(): guard_limit = mini(guard_limit, 2)
	var remaining = mini(floori(spawn_credit), 18)
	var allow_close_lane = close_approaches < 18
	while remaining > 0 and enemies.size() < MAX_ENEMIES:
		var enemy = spawn_enemy("", guards < guard_limit, approach, allow_close_lane)
		if enemy.is_empty():
			spawn_credit = minf(spawn_credit, 2.0)
			break
		spawn_credit -= 1
		remaining -= 1
		if enemy.kind == "guard": guards += 1
		if allow_close_lane and approach > 0.0 and pos.distance_squared_to(enemy.pos) < 310.0 * 310.0:
			close_approaches += 1
			allow_close_lane = close_approaches < 18
	if elapsed>=next_elite and enemies.size()<MAX_ENEMIES:
		next_elite=elapsed+68;spawn_enemy("elite");announce("裂甲精英进入洞穴",2)
	if boss.is_empty() and boss_index<Boss.SCHEDULE.size() and elapsed>=Boss.SCHEDULE[boss_index]:
		_spawn_boss(boss_index)
		boss_index += 1
	elif endless and boss.is_empty() and elapsed>=next_endless_boss:
		_spawn_boss(rng.randi_range(0,3))
		next_endless_boss = elapsed + 100.0

func _update_expedition(dt: float):
	if has_stage_portal() and boss.is_empty() and _try_stage_portal(): return
	if stage == 0:
		_update_first_ironjaw(dt)
		return
	if stage_cleared:
		if campaign_swarm != null: campaign_swarm.update(self, dt)
		if not has_campaign_goal() and pos.distance_squared_to(stage_exit) < 58.0 * 58.0 and line_clear(pos, stage_exit):
			if stage == 3: state = "victory"
			else: _enter_next_stage()
		return
	if not boss.is_empty():
		if campaign_swarm != null and not preview: campaign_swarm.update(self, dt)
		return
	if stage > 0:
		if not stage_waves.has("arena"):
			var relay = {"id": "rest", "title": "虫群洞", "reach": 238.0, "radius": 223.0,
				"waves": [[9 + stage, 4, 2, 0, 0], [10 + stage, 5, 2, int(stage >= 2), 0]], "reward": "cache"}
			_update_room_encounter(relay, Ironjaw.STAGE_RESTS[stage])
		var guards = {"id": "arena", "title": "首领前厅", "reach": 285.0, "radius": 244.0, "waves": ARENA_GUARDS[stage], "reward": "cache"}
		_update_room_encounter(guards, stage_room)
	if campaign_swarm != null and not preview: campaign_swarm.update(self, dt)
	if not encounter_cleared("arena") or elapsed < boss_available_at: return
	if pos.distance_squared_to(stage_room) >= 270.0 * 270.0 or not line_clear(pos, stage_room): return
	_spawn_boss(stage, stage_room)
	boss_index = stage + 1

func _try_stage_portal() -> bool:
	if pos.distance_squared_to(stage_exit) >= PORTAL_RADIUS * PORTAL_RADIUS or not line_clear(pos, stage_exit):
		portal_armed = true
		return false
	if not portal_armed or elapsed < portal_opens_at: return false
	for item in gear_drops:
		if item.id != MYSTERY_DROP: continue
		if pos.distance_squared_to(item.pos) > ORGAN_PICKUP_RADIUS * ORGAN_PICKUP_RADIUS or not line_clear(pos, item.pos): continue
		# The reward can open in this same tick. Enter on the next approach.
		portal_armed = false
		return false
	if stage == 3: state = "victory"
	else: _enter_next_stage()
	return true

func _update_first_ironjaw(dt: float):
	if preview: return
	cave.refresh_shortcuts(body.collision_radius(0))
	if not boss.is_empty():
		campaign_swarm.update(self, dt)
		if major_player_withdrawn():
			for encounter in Ironjaw.ENCOUNTERS:
				_update_room_encounter(encounter, Ironjaw.world(encounter.at))
		return
	var gate = Ironjaw.world(Ironjaw.GATE)
	if body.sealed_x < INF and pos.distance_squared_to(gate) < 360.0 * 360.0:
		if not defeated_side_bosses.is_empty() or encounter_cleared("merge"): _open_ironjaw_gate()
	for encounter in Ironjaw.ENCOUNTERS:
		_update_room_encounter(encounter, Ironjaw.world(encounter.at))
	campaign_swarm.update(self, dt)
	for spec in Ironjaw.SIDE_BOSSES:
		if defeated_side_bosses.has(spec.id): continue
		var center = Ironjaw.world(spec.at)
		if pos.distance_squared_to(center) >= 318.0 * 318.0 or not line_clear(pos, center): continue
		if spec.id == "stone" and not encounter_cleared("main"): continue
		_spawn_ironjaw_side_boss(spec, center)
		return
	if not stage_cleared and body.sealed_x == INF:
		if pos.distance_squared_to(stage_room) < 300.0 * 300.0 and line_clear(pos, stage_room):
			_spawn_boss(0, stage_room)
			boss_index = 1

func _open_ironjaw_gate():
	if body.sealed_x == INF: return
	body.sealed_x = INF
	var at = Ironjaw.world(Ironjaw.GATE)
	emit_fx("ring", at, Vector2.ZERO, 71.0, Color("f6ba81"), .68)

func _spawn_ironjaw_side_boss(spec: Dictionary, center: Vector2):
	uid += 1
	arena_center = center
	arena_radius = spec.radius
	boss = Boss.create(spec.form, center, 120.0, uid)
	boss.ironjaw_role = spec.id
	boss.title = spec.title
	boss.hp = spec.hp
	boss.max_hp = spec.hp
	boss.radius = 45.0 if spec.id == "husk" else 39.0
	boss.damage = 10.0 if spec.id == "husk" else 7.5
	boss.attack_scale = .49 if spec.id == "husk" else .39
	boss.recover = 0.0
	boss.emerging = Boss.ARRIVAL_TIME
	if spec.id == "mine": boss.species = "beetle"
	enemies.append(boss)
	_recover(max_hp * .12)
	campaign_swarm.trim_to_arena(self)

func encounter_cleared(id: String) -> bool:
	return stage_waves.get(id, {}).get("cleared", false)

func _update_room_encounter(spec: Dictionary, center: Vector2):
	var id: String = spec.id
	var status: Dictionary = stage_waves.get(id, {})
	if status.get("cleared", false): return
	var last_wave: int = spec.waves.size()
	if not status.is_empty() and status.wave == last_wave and status.alive == 0:
		status.cleared = true
		if id == "arena":
			boss_available_at = elapsed + 3.0
			campaign_swarm.pause_until = boss_available_at
			announce("前厅守卫已清除 · 拾取战利品，按 E 整备", 4.0)
		if spec.has("reward"):
			_drop_organ_reward(center, spec.reward)
			_recover(max_hp * .18)
		elif first_ironjaw_stage():
			_recover(max_hp * (.12 if id == "entrance" else .06))
		return
	var distance = pos.distance_squared_to(center)
	if status.is_empty():
		if distance > pow(float(spec.reach), 2.0) or not line_clear(pos, center): return
		status = {"wave": 0, "alive": 0, "next": elapsed, "cleared": false, "elite_loot": spec.get("elite_loot", "")}
		stage_waves[id] = status
	elif distance > pow(float(spec.reach) + 195.0, 2.0):
		return
	var outpost = id == "entrance"
	var holdouts = 2 if outpost else 5
	if status.wave >= last_wave or status.alive > holdouts or elapsed < status.next: return
	var wave: int = status.wave
	status.alive += _spawn_room_pack(center, float(spec.radius), spec.waves[wave], id)
	status.wave += 1
	status.next = elapsed + (3.2 if outpost else 2.6)
	announce("%s · 第 %d / %d 波" % [spec.title, status.wave, last_wave], 3.3)

func _spawn_room_pack(center: Vector2, reach: float, counts: Array, encounter: String = "") -> int:
	var phase = rng.randf_range(0, TAU)
	var spawned = 0
	for kind_index in counts.size():
		var kind: String = WAVE_ENEMY_TYPES[kind_index]
		var radius: float = ENEMY_TYPES[kind].radius
		for i in int(counts[kind_index]):
			if enemies.size() >= MAX_ENEMIES: return spawned
			var angle = phase + (spawned + i) * 2.39996323
			var at = Vector2.INF
			for attempt in 5:
				var axis = Vector2.from_angle(angle + attempt * 1.256637)
				var desired = center + axis * reach * (0.62 + (spawned % 4) * .12)
				var candidate = clip_to_cave(center, desired, radius + 3.0)
				if candidate.distance_squared_to(pos) < 124.0 * 124.0 or cave.wall_blocked(candidate, radius): continue
				at = candidate
				break
			if at == Vector2.INF:
				at = cave.safe_position(center, radius)
				if cave.wall_blocked(at, radius): continue
			var enemy = spawn_enemy(kind, false, 0.0, true, at)
			if not encounter.is_empty(): enemy.room_enemy = encounter
			if kind == "shooter" and i == 0 and encounter not in ["", "entrance"]:
				enemy.room_salvo = true
				enemy.shoot_cd = .65 + float(enemy.shoot_cd) * .23
			if first_ironjaw_stage():
				enemy.hp = ENEMY_TYPES[kind].hp * (1.32 if kind in ["elite", "guard"] else 1.10)
				enemy.max_hp = enemy.hp
				enemy.damage = ENEMY_TYPES[kind].damage * .78
				enemy.speed = ENEMY_TYPES[kind].speed
				if kind == "guard":
					enemy.charge_damage = 13.0
					enemy.charge_speed = 560.0
				if kind == "elite" and stage_waves.has(encounter):
					enemy.gear_source = stage_waves[encounter].get("elite_loot", "")
			spawned += 1
	return spawned

func _enter_next_stage():
	stage += 1
	stage_started_at = elapsed
	stage_cleared = false
	portal_opens_at = INF
	portal_armed = false
	stage_waves.clear()
	defeated_side_bosses.clear()
	first_gear_sources.clear()
	first_gear_copies.clear()
	ordinary_coin_kills = 0
	swarm_coin_kills = 0
	swarm_coins_dropped = 0
	shop_heal_used = false
	shop_upgrade_used = false
	boss_available_at = 0.0
	var next_cave = Ironjaw.new(stage)
	next_cave.reset_cave(true, rng.seed + stage * 709)
	stage_room = Ironjaw.STAGE_ARENAS[stage]
	stage_exit = Ironjaw.STAGE_ROUTES[stage][-1]
	cave = next_cave
	campaign_swarm = IronjawSwarm.new(cave.swarm_legs())
	for group in body.detached_fragments:
		for part in group.parts: cooldown.erase(part.id)
	body.fragment_recovery.clear()
	body.arrive(cave)
	pos = body.head
	facing = body.facing
	view_center = Vector2.INF
	dash_left = 0.0
	spawn_credit = 0.0
	enemies.clear()
	practice_respawns.clear()
	nests.clear()
	grid.clear()
	shots.clear()
	enemy_shots.clear()
	zones.clear()
	traps.clear()
	cleave_bites.clear()
	carried_spore = 0.0
	reserved_thorn = 0.0
	for drop in loot:
		if not drop.pull: continue
		if drop.kind == "coin": _collect_coin(drop)
		elif drop.kind == "xp" and not uses_gold(): xp += drop.value * (1.0 + lv("magnet") * .05)
	loot.clear()
	gear_drops.clear()
	effects.clear()
	warnings.clear()
	smoke.clear()
	impact_trails.clear()
	hit_effects.clear()
	damage_numbers.clear()
	_recover(max_hp * .25)
	_repair_organs(14.0)
	announce("第 %d 关 · 沿地图前往 %s" % [stage + 1, Boss.TITLES[stage]], 5)

func _spawn_boss(kind: int, fixed_center: Vector2 = Vector2.INF):
	uid += 1
	arena_center = pos if fixed_center == Vector2.INF else fixed_center
	arena_radius = 490.0 if expedition and not endless else 610.0
	var at = entrance(26.0, true) if fixed_center == Vector2.INF else fixed_center
	boss = Boss.create(kind, at, Boss.SCHEDULE[kind] if expedition and not endless else elapsed, uid, endless)
	if expedition and not endless:
		var health = Boss.MAJOR_HEALTH[kind] if has_campaign_goal() else [2520.0, 7800.0, 14000.0, 24400.0][kind]
		boss.hp = health
		boss.max_hp = health
		boss.emerging = Boss.ARRIVAL_TIME if cave != null else 0.0
		if has_campaign_goal():
			boss.plates = Boss.MAJOR_PLATES
			boss.visual_extent = [190.0, 194.0, 227.0, 277.0][kind]
			boss.damage *= .65
		if first_ironjaw_stage():
			boss.ironjaw_role = "king"
			boss.title = Boss.TITLES[0]
			arena_radius = 675.0
	enemies.append(boss)
	announce(Boss.TITLES[kind] + " · 即将进入战场", 4)

func edge_position(margin:float=70)->Vector2:
	var half=view*.5+Vector2.ONE*margin
	var side=rng.randi_range(0,3)
	if side<2:return pos+Vector2((-1 if side==0 else 1)*half.x,rng.randf_range(-half.y,half.y))
	return pos+Vector2(rng.randf_range(-half.x,half.x),(-1 if side==2 else 1)*half.y)

func entrance(radius: float, for_boss: bool = false) -> Vector2:
	if cave == null: return edge_position(100 if for_boss else 70)
	var phase = rng.randf_range(0.0, TAU)
	var best = pos
	var distance = 390.0 if for_boss else rng.randf_range(380.0, 620.0)
	for i in (10 if for_boss else 5):
		var end = pos + Vector2.from_angle(phase + i * TAU / (10 if for_boss else 5)) * distance
		var candidate = clip_to_cave(pos, end, radius)
		if cave.wall_blocked(candidate, radius): continue
		if candidate.distance_squared_to(pos) > best.distance_squared_to(pos): best = candidate
		if best.distance_squared_to(pos) >= 260.0 * 260.0: return best
	if best.distance_squared_to(pos) >= 110.0 * 110.0: return best
	return cave.safe_position(pos + Vector2.from_angle(phase) * 210.0, radius)

func _swarm_entrance(radius: float, ramp: float, allow_close_lane: bool) -> Vector2:
	# Pick a cave lane before placing the enemy, so waves do not all form at one wall.
	var angle = uid * 2.39996323 + floorf(elapsed / 8.0) * .72
	var reach = lerpf(480.0, 335.0, ramp) + (uid % 7) * 15.0
	var minimum = lerpf(260.0, 275.0, ramp) if boss.is_empty() else 315.0
	if not allow_close_lane:
		minimum = maxf(minimum, 310.0)
	var fallback = Vector2.INF
	var best = 0.0
	for offset in [0.0, .9, -.9, 2.0, -2.0, PI]:
		var end = pos + Vector2.from_angle(angle + offset) * reach
		var candidate = clip_to_cave(pos, end, radius)
		var distance = candidate.distance_squared_to(pos)
		if distance <= best or cave.wall_blocked(candidate, radius): continue
		if distance >= minimum * minimum: return candidate
		if not allow_close_lane: continue
		fallback = candidate
		best = distance
	var fallback_range = lerpf(185.0, 150.0, ramp) if boss.is_empty() else 185.0
	return fallback if best >= fallback_range * fallback_range else Vector2.INF

func clip_to_cave(start: Vector2, finish: Vector2, radius: float = 0.0) -> Vector2:
	if cave == null: return finish
	var hit: Dictionary = cave.wall_hit(start, finish, radius)
	return finish if hit.is_empty() else Vector2(hit.position).move_toward(start, 2.0)

func line_clear(start: Vector2, finish: Vector2) -> bool:
	return cave == null or cave.ray_clear(start, finish)

func enemy_footprint(enemy: Dictionary) -> float:
	return 26.0 if enemy.kind == "boss" else float(enemy.radius)

func move_actor(enemy: Dictionary, direction: Vector2, speed: float, dt: float):
	var start: Vector2 = enemy.pos
	var motion = (direction * speed + Vector2(enemy.knock)) * dt
	if cave == null:
		enemy.pos = start + motion
		return
	if motion.is_zero_approx(): return
	var radius = enemy_footprint(enemy)
	var finish: Vector2 = cave.move(start, start + motion, radius)
	if direction.dot(start.direction_to(pos)) > .5 and (finish - start).dot(direction) < speed * dt * .4:
		if not enemy.has("navigation"): enemy.navigation = {}
		var path: Vector2 = cave.chase_direction(start, pos, radius, enemy.navigation)
		if not path.is_zero_approx(): finish = cave.move(start, start + path * speed * dt, radius)
	if enemy.has("plates"):
		var leash = arena_radius - (150.0 if enemy.get("ironjaw_role", "") == "king" else 65.0)
		var limit = arena_center + (finish - arena_center).limit_length(leash)
		if not limit.is_equal_approx(finish): finish = cave.move(start, limit, radius)
	enemy.pos = finish

func spawn_enemy(force_kind: String = "", allow_guard: bool = false, approach: float = 0.0, allow_close_lane: bool = true, fixed_at: Vector2 = Vector2.INF) -> Dictionary:
	var roll=rng.randf()
	var late = maxf(0.0, elapsed - 300.0)
	var pressure_scale = minf(late / 900.0, 1.0)
	var ramp = Balance.pressure_ramp(elapsed)
	var kind = force_kind
	if kind.is_empty():
		if allow_guard and elapsed >= GUARD_START and roll >= .24 and roll < .43: kind = "guard"
		elif elapsed > 30 and roll < .16 + .06 * ramp + .03 * pressure_scale: kind = "runner"
		elif elapsed >= 70 and roll > .89 - .05 * ramp - .025 * pressure_scale: kind = "shooter"
		else: kind = "grunt"
	var stats: Dictionary = ENEMY_TYPES.get(kind, ENEMY_TYPES.grunt)
	var base_hp: float = stats.hp * Balance.enemy_health_scale(elapsed, kind == "elite")
	var speed: float = stats.speed + minf(24.0, elapsed * .025) + 10.0 * pressure_scale + ramp * 8.0
	var radius: float = stats.radius
	var damage_scale = Balance.enemy_damage_scale(elapsed)
	var damage: float = (stats.damage + 8.0 * pressure_scale) * damage_scale
	var at = fixed_at
	if at == Vector2.INF:
		at = _swarm_entrance(radius, approach, allow_close_lane) if cave != null and approach > 0.0 else entrance(radius)
	if at == Vector2.INF: return {}
	uid += 1
	var enemy={"uid":uid,"pos":at,"hp":base_hp,"max_hp":base_hp,"radius":radius,"speed":speed,"damage":damage,"kind":kind,"species":stats.species,"angle":0.0,"flash":0.0,"poison":0.0,"bleed":0.0,"conduct":0.0,"mark":0.0,"dot_clock":0.0,"knock":Vector2.ZERO,"shoot_cd":rng.randf_range(1.2,3.2),"dead":false,"emerging":ENEMY_ARRIVAL_TIME if cave != null else 0.0}
	if kind == "guard":
		enemy.merge({"attack_clock": enemy.shoot_cd * .23, "windup": false, "recover": 0.0,
			"charge": 0.0, "charge_dir": Vector2.ZERO, "charge_hit": false,
			"charge_speed": 560.0 + 100.0 * pressure_scale, "charge_damage": damage + 7.0 * damage_scale, "charge_recovery": 1.40})
	enemies.append(enemy)
	metric.spawned+=1
	if not view_rect().has_point(at):metric.outside_spawns+=1
	return enemy

func _move_enemies(dt:float):
	var attack_area = view_rect().grow(-28)
	var shooter_range = minf(view.x, view.y) * .65
	var recycle_distance = view.length() * 1.5
	var swarming = training and training_formation == "swarm"
	if swarming: cave.update_spacing(enemies, elapsed)
	elif campaign_swarm != null and not preview and not endless: campaign_swarm.spacing.update(enemies, elapsed)
	for enemy in enemies:
		if enemy.hp<=0:continue
		var in_campaign_swarm = enemy.has("swarm_source")
		enemy.flash=maxf(0,enemy.flash-dt)
		if enemy.get("emerging", 0.0) > 0:
			enemy.emerging -= dt
			if not swarming and not in_campaign_swarm: continue
		if enemy.has("practice_anchor"):
			enemy.angle = Vector2(enemy.pos).angle_to_point(pos)
			enemy.pos = enemy.practice_anchor
			enemy.knock = Vector2.ZERO
			continue
		if enemy.kind=="boss":
			Boss.step(self,enemy,dt)
			if (not enemy.get("burrowed", false) and not (enemy.has("plates") and enemy.recover > 0.0)
					and pos.distance_to(enemy.pos) < enemy.radius + 12 and line_clear(enemy.pos, pos)):
				hurt(enemy.damage)
			continue
		if enemy.get("prism_frozen_until", 0.0) > elapsed: continue
		var toward:Vector2=pos-enemy.pos
		var distance = toward.length()
		if enemy.kind == "guard" and _step_guard(enemy, toward, distance, attack_area, dt): continue
		var direction=toward.normalized()
		enemy.angle=direction.angle()
		var movement=direction
		if in_campaign_swarm or swarming:
			movement = campaign_swarm.steer(self, enemy, direction, distance) if in_campaign_swarm else cave.steer(enemy, direction, distance)
			if movement.length_squared() > .02: enemy.angle = movement.angle()
		if enemy.kind=="shooter" and distance<310:movement=direction*(-.45 if distance<220 else 0.0)
		var slow = 1.0
		if expedition and enemy.get("pool_slow", 0.0) > elapsed: slow = maxf(.42, .70 - lv("mire") * .04)
		elif not expedition and enemy.poison > 0 and tier("plague") > 0: slow = .63
		move_actor(enemy, movement, enemy.speed * slow, dt)
		enemy.knock=Vector2(enemy.knock).move_toward(Vector2.ZERO,dt*580)
		if not training and invulnerable <= 0.0 and distance<enemy.radius+14 and line_clear(enemy.pos, pos):hurt(enemy.damage)
		if enemy.kind=="shooter":
			enemy.shoot_cd-=dt
			if enemy.shoot_cd <= 0 and elapsed >= next_shooter_attack and distance < shooter_range:
				# Only visible shooters with a clear line may start an attack.
				if attack_area.has_point(enemy.pos) and line_clear(enemy.pos, pos):
					var divisor = 2 if elapsed >= 720.0 else 3
					var room_salvo: bool = enemy.get("room_salvo", false)
					var count = 3 if room_salvo or (elapsed >= 480.0 and int(enemy.uid) % divisor == 0) else 1
					warn("shot", enemy.pos, pos, 18.0, .76 if count > 1 else .70, enemy.uid, 0.0, count)
					enemy.shoot_cd = 2.65 if room_salvo else 3.2
					var interval = lerpf(.60, .34, minf(elapsed / Balance.FULL_PRESSURE_TIME, 1.0))
					next_shooter_attack = elapsed + (interval if boss.is_empty() else .74)
		if distance>recycle_distance and not in_campaign_swarm and not enemy.has("room_enemy"):
			# Recycle living stragglers outside the current viewport; no drops or kills.
			enemy.pos=entrance(enemy_footprint(enemy))
			enemy.erase("navigation")
			enemy.emerging = ENEMY_ARRIVAL_TIME if cave != null else 0.0

func _step_guard(enemy: Dictionary, toward: Vector2, distance: float, attack_area: Rect2, dt: float) -> bool:
	enemy.recover = maxf(0.0, enemy.recover - dt)
	if Boss.advance_charge(self, enemy, dt) or enemy.windup or enemy.recover > 0.0: return true
	enemy.attack_clock -= dt
	if enemy.attack_clock > 0.0 or elapsed < next_guard_attack or distance < 54.0 or distance > 420.0: return false
	var at: Vector2 = enemy.pos
	if not attack_area.has_point(at) or not line_clear(at, pos): return false
	var direction = toward.normalized()
	var end = clip_to_cave(at, pos + direction * 65.0, enemy_footprint(enemy))
	if at.distance_to(end) < distance - 12.0: return false
	enemy.angle = direction.angle()
	enemy.knock = Vector2.ZERO
	enemy.windup = true
	var intensity = clampf((elapsed - GUARD_START) / 900.0, 0.0, 1.0)
	enemy.attack_clock = lerpf(4.6, 3.1, intensity)
	next_guard_attack = elapsed + (lerpf(.86, .52, intensity) if boss.is_empty() else 1.95)
	warn("charge", at, end, 62.0, .82, enemy.uid)
	return true

func _rebuild_grid():
	grid.clear()
	for enemy in enemies:
		if enemy.hp<=0:continue
		if enemy.has("hit_effect"):
			var hit: Dictionary = enemy.hit_effect
			hit.pos = Vector2(enemy.pos) + Vector2(hit.offset)
		var key=Vector2i(floori(enemy.pos.x/CELL),floori(enemy.pos.y/CELL))
		if not grid.has(key):grid[key]=[]
		grid[key].append(enemy)

func nearby(at:Vector2, radius:float, cell_padding: float = 0.0)->Array:
	var result=[]
	var bounds = radius + cell_padding
	var low=Vector2i(floori((at.x-bounds)/CELL),floori((at.y-bounds)/CELL))
	var high=Vector2i(floori((at.x+bounds)/CELL),floori((at.y+bounds)/CELL))
	for x in range(low.x,high.x+1):
		for y in range(low.y,high.y+1):
			for enemy in grid.get(Vector2i(x,y),[]):
				var reach = radius + float(enemy.radius)
				if enemy.hp>0 and at.distance_squared_to(enemy.pos)<reach*reach:result.append(enemy)
	return result

func target(at:Vector2, radius:float=650, excluded:Dictionary={}, priority:bool=false, away_from: Vector2=Vector2.ZERO)->Dictionary:
	var best={}
	var score=INF
	var visible_area=view_rect()
	var exclude_forward = not away_from.is_zero_approx()
	var favor_encounters = campaign_swarm != null and not preview and not endless
	for enemy in nearby(at,radius):
		if excluded.has(enemy.uid):continue
		if not visible_area.has_point(enemy.pos):continue
		var distance = at.distance_squared_to(enemy.pos)
		if exclude_forward and (Vector2(enemy.pos) - at).dot(away_from) > sqrt(distance) * .35: continue
		if priority and enemy.kind in ["boss","elite"]:distance*=.03
		elif favor_encounters and (enemy.has("room_enemy") or enemy.kind == "boss"): distance *= .14
		if distance<score and line_clear(at,enemy.pos):best=enemy;score=distance
	return best

func _target_nest(at: Vector2, radius: float) -> Dictionary:
	var best = {}
	var distance = radius * radius
	for core in nests:
		if core.hp <= 0.0: continue
		var distance_sq = at.distance_squared_to(core.pos)
		if distance_sq < distance and line_clear(at, core.pos):
			best = core
			distance = distance_sq
	return best

func _update_status(dt:float):
	for enemy in enemies:
		if enemy.hp<=0:continue
		enemy.conduct=maxf(0,enemy.conduct-dt);enemy.mark=maxf(0,enemy.mark-dt)
		enemy.dot_clock-=dt
		if enemy.dot_clock<=0:
			enemy.dot_clock=.4
			var damage=0.0
			if enemy.poison>0:damage+=6+_points("plague")*1.5
			if enemy.bleed>0:damage+=5+_points("blade")*1.4
			if damage>0:deal(enemy,damage*.4,"dot",false)
		enemy.poison=maxf(0,enemy.poison-dt);enemy.bleed=maxf(0,enemy.bleed-dt)

func deal(enemy:Dictionary, amount:float, family:String, apply_status:bool=true) -> float:
	if enemy.is_empty() or enemy.hp<=0:return 0.0
	var damage=amount*power
	var crit=.06+lv("critical")*.12+(.20 if enemy.bleed>0 and tier("blade")>=2 else 0.0)
	var critical = family != "dot" and rng.randf() < crit
	if critical:damage*=2.6 if lv("critical")==4 else 2.0
	if enemy.bleed>0:damage*=1+lv("hemorrhage")*.1
	if enemy.conduct > 0 and family == "storm": damage *= 1.35 if enemy.kind == "boss" else 1.2
	if enemy.mark>0:damage*=1.25
	if family=="plague":damage*=1+int(enemy.get("corrosion",0))*.06
	if enemy.kind == "boss": damage *= Boss.damage_multiplier(enemy)
	if enemy.kind == "guard": damage *= 1.30 if enemy.recover > 0 and enemy.charge <= 0 else .62
	if family=="brood" and enemy.kind in ["boss","elite"]:damage*=1+lv("mark")*.25
	if enemy.has("plates"):
		var available = maxf(0.0, float(enemy.hp) - Boss.plate_floor(enemy))
		damage = minf(damage, available)
		if damage <= 0.0: return 0.0
		if damage == available:
			enemy.plates = int(enemy.plates) - 1
			enemy.plate_broken = true
			emit_fx("ring", enemy.pos, Vector2.ZERO, 87.0, Color("ffd393"), .38)
			if int(enemy.plates) in [1, 3, 5]:
				var toward = Vector2(enemy.pos).direction_to(pos)
				add_loot(clip_to_cave(enemy.pos, Vector2(enemy.pos) + toward * 132.0), 12.0, "heal")
			if enemy.plates > 0 and not enemy.get("spare_shed", false):
				var first = first_ironjaw_stage()
				var needs_weapon = _needs_weapon_drop() if first else Catalog.count_slots(build, "active") == 0
				if needs_weapon:
					var spare = Catalog.ACTIVES.filter(_can_drop_organ)
					if first: spare = _first_spare_weapons(spare)
					if not spare.is_empty():
						var toward = Vector2(enemy.pos).direction_to(pos)
						_drop_gear(clip_to_cave(enemy.pos, Vector2(enemy.pos) + toward * 172.0),
							spare[loot_rng.randi_range(0, spare.size() - 1)])
						enemy.spare_shed = true
	enemy.hp-=damage;damage_done+=damage;enemy.flash=.10
	_record_damage_number(enemy, damage, family, critical)
	if apply_status:
		if family=="storm" and (expedition or tier("storm")>0):enemy.conduct=3.0+lv("conductor")*.7
		if family=="plague":
			enemy.poison=3.0+lv("infection")*.5
			if lv("mire")>=3:enemy.corrosion=mini(3,int(enemy.get("corrosion",0))+1)
		if family=="blade" and (tier("blade")>0 or lv("hemorrhage")>0):enemy.bleed=4.0
		if family=="brood" and tier("brood")>=2:enemy.mark=3.0
	if enemy.bleed>0 and (tier("blade")>=3 or lv("hemorrhage")>=3) and enemy.kind!="boss" and enemy.hp<enemy.max_hp*.18:enemy.hp=0
	return damage

func _record_damage_number(enemy: Dictionary, damage: float, family: String, critical: bool):
	if damage <= 0 or not view_rect().has_point(enemy.pos): return
	var recent: Dictionary = enemy.get("damage_number", {})
	var merge_time = .08 if cat_gunner_feedback else .12
	if not recent.is_empty() and recent.life > DAMAGE_NUMBER_LIFETIME - merge_time:
		recent.value += damage
		recent.critical = recent.critical or critical
		if family != "dot": recent.family = family
		return
	if damage_numbers.size() >= MAX_DAMAGE_NUMBERS: return
	var offset = Vector2(sin(enemy.uid * 2.4 + elapsed * 9.0) * 22.0, -enemy.radius * .7)
	var number = {"pos": enemy.pos + offset, "value": damage, "family": family, "critical": critical, "life": DAMAGE_NUMBER_LIFETIME}
	enemy.damage_number = number
	damage_numbers.append(number)

func head_volley_stage() -> int:
	if training_head_stage >= 0: return training_head_stage
	var ranks = 0
	for id in Catalog.ACTIVES: ranks += lv(id)
	if expedition:
		for id in Catalog.FUSED:
			if lv(id) > 0: ranks += 2 * Catalog.MAX_LEVEL
		if ranks >= 13: return 3
		if ranks >= 7: return 2
		if ranks >= 3: return 1
		return 0
	if elapsed >= 480.0 and ranks >= 8: return 3
	if elapsed >= 300.0 and ranks >= 5: return 2
	if elapsed >= 120.0 and ranks >= 3: return 1
	return 0

func _cast_head(direction: Vector2, stage: int):
	var fan: Vector2i = HEAD_VOLLEYS[stage] if expedition else LEGACY_HEAD_VOLLEYS[stage]
	var bonus: float = HEAD_BUILD_DAMAGE_BONUS[stage] if uses_gold() else minf(level * .35, 4.0)
	var damage = ((12.0 + bonus) * HEAD_DAMAGE[stage] if expedition
		else (24.0 + minf(level * 1.4, 25.0)) * LEGACY_HEAD_DAMAGE[stage])
	_fire_head_fan(direction, fan.x, damage, stage, true)
	if fan.y > 0:
		var victim = target(pos, 540, {}, false, direction)
		var second_axis = -direction if victim.is_empty() else pos.direction_to(victim.pos)
		if second_axis.is_zero_approx(): second_axis = -direction
		_fire_head_fan(second_axis, fan.y, damage, stage, false)

func _fire_head_fan(axis: Vector2, count: int, damage: float, stage: int, lead: bool):
	if cat_gunner_feedback: _cat_muzzle(pos, axis, 12.0 + stage * 3.0 if expedition else 15.0 + stage * 7.0, HEAD_GLOW[stage])
	for i in count:
		var from_middle = i - (count - 1) * .5
		var direction = axis.rotated(from_middle * (HEAD_SPREAD[stage] if expedition else .17))
		var heavy = expedition and lead and stage == 3 and is_zero_approx(from_middle)
		var speed = 590.0 + stage * 24.0
		if expedition: speed = 558.0 if heavy else 590.0 + 29.0 * stage - 7.0 * absf(from_middle)
		var pierce: int = HEAD_PIERCE[stage] if expedition else LEGACY_HEAD_PIERCE[stage]
		var trail: float = HEAD_TRAILS[stage] if expedition else LEGACY_HEAD_TRAILS[stage]
		var shot = projectile(pos, direction * speed, damage * (2.2 if heavy else 1.0), "neutral",
			0 if heavy else pierce, 1.2, false, "core", trail * (1.22 if heavy else 1.0))
		shot.head_stage = stage
		if expedition: shot.visual_scale = HEAD_SCALES[stage]
		shot.impact_scale = (HEAD_SCALES[stage] if expedition else HEAD_IMPACT[stage]) * (1.20 if heavy else 1.0)
		if heavy:
			shot.heavy = true
			shot.blast_radius = 38.0
			shot.blast_damage = damage * .76

func _update_attacks(dt:float):
	orbit_clock+=dt
	var haste=(1+lv("haste")*.12)*(1.35 if contracts.has("vow_overclock") else 1.0)
	cooldown.core = maxf(0.0, float(cooldown.get("core", 0.0)) - dt * haste)
	if cooldown.core <= 0.0 and (not (training or preview) or training_head):
		var direction = head_aim
		if direction.is_zero_approx():
			var victim = _target_nest(pos, 280)
			if victim.is_empty(): victim = target(pos, 480)
			if not victim.is_empty(): direction = _shot_direction(pos, victim.pos)
		if not direction.is_zero_approx():
			head_weapon_angle = direction.angle()
			var stage = head_volley_stage()
			_cast_head(direction.normalized(), stage)
			cooldown.core = HEAD_INTERVALS[stage] if expedition else LEGACY_HEAD_INTERVALS[stage]
			metric.casts.core = int(metric.casts.get("core", 0)) + 1
	for id in Catalog.ACTIVES:
		if lv(id)<=0:continue
		cooldown[id]=float(cooldown.get(id,0))-dt*haste
		if cooldown[id]>0:continue
		var l=lv(id)
		var cadence: float = ACTIVE_CADENCE[id]
		if id == "cleave" and l >= 3: cadence *= .83
		if id == "shell" and l >= 3: cadence *= .86
		cooldown[id]=cadence
		if id == "cleave" and not _cast_cleave(l):
			cooldown[id] = .12
			continue
		metric.casts[id]=int(metric.casts.get(id,0))+1
		match id:
			"chain":_cast_chain(1 if l<3 else l-1,[3,5,6,8][l-1],10+l*6,cast_origin(id),links.get("chain", ""))
			"lance":_cast_lance([2,3,5,7][l-1],l)
			"pool": _cast_pool(l)
			"spore":
				var origin = cast_origin(id)
				if cat_gunner_feedback: _cat_muzzle(origin, facing, 21.0 + l * 2.0, Color("dca4ff"))
				var count: int = [3,5,7,9][l-1]
				var recipe: String = links.get(id, "")
				if recipe == "orb_spore":
					carried_spore = 14 + l * 6
					count -= 1
				var volley = _next_combo() if recipe in ["pool_spore", "spore_nest"] else 0
				for i in count:
					var direction=facing.rotated((i-(2+l*2)*.5)*.3)
					var shot = projectile(origin,direction*260,14+l*6,"plague",0,4,true,"spore")
					_set_shot_rank(shot, l)
					if volley > 0:
						shot.recipe = recipe
						shot.volley = volley
			"nest":_cast_nest([4,6,8,12][l-1]+lv("swarm")*2+(6 if contracts.has("vow_hunt") else 0), true)
			"hunter":_cast_hunters(l)
			"orb", "blade":_cast_orbits(id,l)
			"shell": _cast_shell(l)
			"prism": _cast_prism(l)
	if expedition:
		for id in Catalog.FUSED:
			if lv(id) == 0: continue
			cooldown[id] = float(cooldown.get(id, 0)) - dt * haste
			if cooldown[id] > 0: continue
			var interval = _cast_fusion(id)
			cooldown[id] = interval if interval > 0 else .18
			if interval > 0: metric.casts[id] = int(metric.casts.get(id, 0)) + 1

func _cast_shell(rank: int):
	var origin = cast_origin("shell")
	var victim = target(origin, 600.0, {}, true)
	if victim.is_empty(): return
	var aim = _shot_direction(origin, victim.pos)
	var count = 2 if rank == 4 else 1
	var volley = _next_combo() if links.get("shell", "") == "shell_lance" else 0
	if cat_gunner_feedback: _cat_muzzle(origin, aim, 23.0 + rank * 4.0, Color("ffc181"))
	for i in count:
		var direction = aim.rotated((i - (count - 1) * .5) * .12)
		var shot = projectile(origin, direction * 640.0, 28.0 + rank * 12.0, "neutral", 0, 1.14, false, "shell", 115.0)
		_set_shot_rank(shot, rank)
		shot.impact_scale = 1.47 + rank * .13
		shot.blast_radius = 62.0 + rank * 12.0
		shot.blast_damage = 13.0 + rank * 7.0
		if volley > 0:
			shot.recipe = "shell_lance"
			shot.volley = volley

func _cast_cleave(rank: int) -> bool:
	var reach: float = CLEAVE_REACH[rank - 1]
	var victim = target(pos, reach)
	if victim.is_empty(): return false
	# The front pincers attack. The organ can be mounted several segments behind them.
	var axis = _shot_direction(pos, victim.pos)
	var origin = clip_to_cave(pos, pos.move_toward(victim.pos, 17.0))
	var width = 1.14 if rank == 4 else .84 + rank * .035
	var damage = 20.0 + rank * 13.0
	emit_fx("cleave_sweep", origin, clip_to_cave(origin, origin + axis * reach), reach, Color.WHITE, .30)
	_sweep_cleave(origin, axis, reach, width, damage)
	if rank == 4:
		var cross = axis.rotated(.30)
		emit_fx("cleave_cross", origin, clip_to_cave(origin, origin + cross * reach * .88), reach, Color.WHITE, .32)
	if links.get("cleave", "") == "cleave_blade":
		var bite_radius = 69.0 + lv("blade") * 10.0
		emit_fx("jaw_open", victim.pos, victim.pos + axis, bite_radius, Color.WHITE, .16)
		if cleave_bites.size() == MAX_PENDING_BITES: cleave_bites.pop_front()
		cleave_bites.append({"pos": victim.pos, "axis": axis, "at": elapsed + .16,
			"radius": bite_radius, "damage": 25.0 + lv("blade") * 15.0})
	return true

func _sweep_cleave(origin: Vector2, axis: Vector2, reach: float, half_angle: float, damage: float):
	var threshold = cos(half_angle)
	for victim in nearby(origin, reach):
		var delta: Vector2 = victim.pos - origin
		if delta.length_squared() >= 25.0 and delta.normalized().dot(axis) < threshold: continue
		if not line_clear(origin, victim.pos): continue
		var dealt = deal(victim, damage, "blade")
		victim.bleed = maxf(float(victim.bleed), 3.0)
		_impact_on(victim, victim.pos, axis.angle(), dealt, Catalog.COLORS.blade, 1.18)

func _update_cleave_bites():
	while not cleave_bites.is_empty() and cleave_bites[0].at <= elapsed:
		var bite = cleave_bites.pop_front()
		emit_fx("jaw_snap", bite.pos, bite.pos + bite.axis, bite.radius, Color.WHITE, .31)
		link_events["cleave_blade"] = int(link_events.get("cleave_blade", 0)) + 1
		for victim in nearby(bite.pos, bite.radius):
			if not line_clear(bite.pos, victim.pos): continue
			var dealt = deal(victim, bite.damage, "blade")
			victim.bleed = maxf(float(victim.bleed), 4.0)
			if victim.kind in ["grunt", "runner", "shooter"]: victim.knock += Vector2(victim.pos).direction_to(bite.pos) * 145.0
			_impact_on(victim, victim.pos, Vector2(bite.axis).angle(), dealt, Catalog.COLORS.blade, 1.38)

func _cast_prism(rank: int):
	var origin = cast_origin("prism")
	var victim = target(origin, 600.0)
	if victim.is_empty(): return
	var chosen = prism_rng.randi_range(0, 2)
	if chosen == last_prism: chosen = (chosen + 1 + prism_rng.randi_range(0, 1)) % 3
	last_prism = chosen
	var aim = _shot_direction(origin, victim.pos)
	var family: String = PRISM_FAMILIES[chosen]
	if links.get("prism", "") == "prism_orb":
		var ward = _prism_ward_in_range(origin, victim.pos)
		if ward != Vector2.INF:
			var bolt = _launch_guided(ward, victim, 660.0, 35.0 + rank * 17.0, family, "prism_bolt", 630.0, 150.0)
			bolt.prism_rank = rank
			bolt.impact_scale = 1.40 + rank * .20
			_set_shot_rank(bolt, rank)
			_link_fx("prism_orb", origin, ward, family)
			return
	var count: int = [3, 4, 5, 7][rank - 1]
	if cat_gunner_feedback: _cat_muzzle(origin, aim, 18.0 + rank * 3.0, Catalog.COLORS[family])
	for i in count:
		_fire_prism_round(origin, aim.rotated((i - (count - 1) * .5) * .135), family, rank)

func _prism_ward_in_range(origin: Vector2, at: Vector2) -> Vector2:
	for ward in orbit_positions("orb"):
		if line_clear(ward, at) and line_clear(origin, ward): return ward
	return Vector2.INF

func _fire_prism_round(origin: Vector2, direction: Vector2, family: String, rank: int):
	var visual: String = {"storm": "prism_arc", "blade": "prism_needle", "plague": "prism_spore"}[family]
	var shot = projectile(origin, direction * (710.0 if family == "storm" else 560.0), 10.0 + rank * 5.0, family,
		1 + int(rank >= 3) if family == "blade" else 0, 1.8, family != "blade", visual, 82.0)
	_set_shot_rank(shot, rank)
	if family == "plague":
		shot.blast_radius = 36.0 + rank * 3.5
		shot.blast_damage = 5.0 + rank * 3.0

func cast_origin(id: String) -> Vector2:
	if body == null: return pos
	var index: int = body.module_index(id)
	if index <= 0: return pos
	var at: Vector2 = body.parts[index].position
	# A spider's extended socket can overlap a ledge while the body turns.
	if cave.wall_blocked(at, 2): return clip_to_cave(pos, at, 2)
	return at

func _cast_chain(branches:int, jumps:int, damage:float, origin:Vector2=Vector2.INF, recipe: String = ""):
	if origin == Vector2.INF: origin = pos
	var targets = {}
	var first: Dictionary = {}
	var conductor = lv("conductor")
	var volley = _next_combo() if recipe == "chain_pool" else 0
	for branch in branches + (1 if tier("storm") >= 2 else 0):
		var victim = target(origin, 600, targets)
		if victim.is_empty(): break
		if first.is_empty(): first = victim
		targets[victim.uid] = true
		var count = jumps + (1 if victim.conduct > 0 and conductor > 0 else 0)
		var arc = _launch_arc(origin, victim, damage, 600.0)
		arc.chain = {"left": count - 1, "increment": damage * (.04 + conductor * .04) if conductor > 0 else 0.0,
			"burst": damage * .7 if lv("chain") == 4 else 0.0, "targets": targets}
		if recipe == "chain_pool":
			arc.recipe = recipe
			arc.volley = volley
	if recipe == "chain_orb" and not first.is_empty():
		_cast_relay_arc(origin, first, targets, jumps, damage)

func _cast_relay_arc(origin: Vector2, first: Dictionary, targets: Dictionary, jumps: int, damage: float):
	var positions = orbit_positions("orb")
	positions.sort_custom(func(a, b): return Vector2(a).distance_squared_to(origin) > Vector2(b).distance_squared_to(origin))
	var relay_origin = Vector2.INF
	var victim: Dictionary = {}
	for at in positions:
		if not line_clear(origin, at): continue
		victim = target(at, 460, targets)
		if not victim.is_empty():
			relay_origin = at
			break
		if relay_origin == Vector2.INF and Vector2(at).distance_to(first.pos) <= 460.0 and line_clear(at, first.pos):
			relay_origin = at
	if relay_origin == Vector2.INF: return
	var solo = victim.is_empty()
	if solo: victim = first
	targets[victim.uid] = true
	var relay = _launch_arc(relay_origin, victim, damage * (.55 if solo else .78), 460)
	relay.visual = "relay_arc"
	relay.chain = {"left": 0 if solo else maxi(1, jumps / 2), "increment": 0.0, "burst": 0.0, "targets": {victim.uid: true}}
	_link_fx("chain_orb", origin, relay_origin, "storm")

func _launch_arc(at: Vector2, victim: Dictionary, damage: float, reach: float, visited: Dictionary = {}) -> Dictionary:
	var arc = _launch_guided(at, victim, ARC_SPEED, damage, "storm", "arc", reach, 105.0)
	_set_shot_rank(arc, maxi(lv("chain"), lv("orb")))
	arc.hit = visited
	return arc

func _cast_pool(rank: int, organ: String = "pool") -> bool:
	var origin = cast_origin(organ)
	var used = {}
	var deep = organ == "plague_fused"
	var split = deep and split_pools
	var count = (2 if split else 1) if deep else rank
	var volley = _next_combo() if deep else 0
	var first_landing = Vector2.INF
	for i in count:
		var victim = target(origin, 650, used)
		var landing: Vector2
		if victim.is_empty():
			if not split or i == 0: break
			var side = origin.direction_to(first_landing).orthogonal() * 105.0
			landing = clip_to_cave(first_landing, first_landing + side, 8.0)
			if landing.distance_to(first_landing) < 48.0:
				landing = clip_to_cave(first_landing, first_landing - side, 8.0)
		else:
			used[victim.uid] = true
			landing = victim.pos
		if landing.distance_squared_to(origin) < 1.0: landing = origin + facing * 18.0
		if i == 0: first_landing = landing
		var direction = _shot_direction(origin, landing)
		var seed_shot = projectile(origin, direction * ACID_SPEED, 0.0, "plague", 0, 1.6, false, "acid", 76.0)
		_set_shot_rank(seed_shot, rank)
		seed_shot.goal = landing
		seed_shot.pool_rank = rank
		seed_shot.deep = deep
		seed_shot.split_pool = split
		seed_shot.pool_volley = volley
		if cat_gunner_feedback: _cat_muzzle(origin, direction, 13.0 + rank * 2.0, Catalog.COLORS.plague)
	return not used.is_empty()

func _cast_lance(count:int, rank:int):
	var origin = cast_origin("lance")
	var victim=target(origin)
	var aim=facing if victim.is_empty() else _shot_direction(origin, victim.pos)
	lance_axis = aim
	var recipe: String = links.get("lance", "")
	var volley = _next_combo() if recipe == "lance_blade" else 0
	if cat_gunner_feedback: _cat_muzzle(origin, aim, 17.0 + rank * 4.0, Color("ffefd0"))
	for layer in (2 if rank==4 else 1):
		for i in count:
			var direction=aim.rotated((i-(count-1)*.5)*.13+layer*.05)
			var shot = projectile(origin,direction*(590-layer*55),12+rank*7,"blade",[2,2,4,6][rank-1]+(1 if tier("blade")>0 else 0),2,false,"lance")
			_set_shot_rank(shot, rank)
			if recipe == "lance_blade":
				shot.recipe = recipe
				shot.volley = volley
			if recipe == "orb_lance" and i == 0 and layer == 0:
				for at in orbit_positions("orb"):
					if at.distance_to(origin) < 24 or not line_clear(origin, at): continue
					var flank = target(at, 450, {} if victim.is_empty() else {victim.uid: true})
					if flank.is_empty(): continue
					shot.goal = at
					shot.velocity = origin.direction_to(at) * 590
					shot.relay_target = flank
					break

func _cast_nest(count:int, linked: bool = false):
	var origin = cast_origin("nest")
	var victim=target(origin,750,{},true)
	var aim=facing if victim.is_empty() else _shot_direction(origin, victim.pos)
	var recipe: String = links.get("nest", "") if linked else ""
	if recipe in ["hunter_nest", "spore_nest"]:
		reserved_thorn = 15 + lv("nest") * 7
		count -= 1
	elif recipe == "lance_nest" and not victim.is_empty():
		var direction = lance_axis.normalized()
		var carried = mini(3, count)
		for i in carried:
			var at = clip_to_cave(origin, origin - direction * (10.0 + i * 18.0))
			var splinter = projectile(at, direction * (490 + i * 28), 15 + lv("nest") * 7, "brood", 2, 1.6, false, "thorn")
			_set_shot_rank(splinter, lv("nest"))
		count -= carried
		_link_fx(recipe, origin, clip_to_cave(origin, origin + direction * 160), "brood")
	if cat_gunner_feedback: _cat_muzzle(origin, aim, 23.0 + lv("nest") * 3.0, Color("ffbd7b"))
	for i in count:
		var muzzle = clip_to_cave(origin, origin + Vector2.from_angle(i*2.4)*28)
		var thorn = projectile(muzzle,aim.rotated((i-(count-1)*.5)*.12)*420,15+lv("nest")*7,"brood",1 if lv("nest")>=3 else 0,3,true,"thorn")
		_set_shot_rank(thorn, lv("nest"))

func _cast_hunters(rank:int):
	var used={}
	var recipe: String = links.get("hunter", "")
	var volley = _next_combo() if recipe == "chain_hunter" else 0
	for at in hunter_positions(hunter_count(rank)):
		var victim: Dictionary = {}
		var returning = false
		if recipe == "blade_hunter" and used.is_empty():
			for enemy in nearby(pos, 155):
				if enemy.hp > 0 and enemy.get("blade_guard", 0.0) > elapsed and line_clear(at, enemy.pos):
					victim = enemy
					returning = true
					break
		if victim.is_empty(): victim=target(at,660,used,true)
		if victim.is_empty():victim=target(at,660,{},true)
		if victim.is_empty():continue
		used[victim.uid]=true
		var shot = _launch_guided(at, victim, HUNTER_SPEED, 12 + rank * 8, "brood", "hunter", 660.0, 84.0)
		_set_shot_rank(shot, rank)
		if recipe in ["hunter_nest", "chain_hunter", "blade_hunter"]:
			shot.recipe = recipe
			shot.returning_hunter = returning
			if volley > 0: shot.volley = volley
			if returning: victim.blade_guard = 0.0

func hunter_count(rank: int) -> int:
	return [2, 3, 5, 7][rank - 1] + lv("swarm") + (3 if contracts.has("vow_hunt") else 0)

func hunter_positions(number: int) -> Array:
	var origin = cast_origin("hunter")
	var positions = []
	for i in number:
		positions.append(clip_to_cave(origin, origin + Vector2.from_angle(i * TAU / number + elapsed * .8) * 82.0))
	return positions

func orbit_positions(id:String)->Array:
	var l=lv(id)
	if l<=0:return []
	var number=([2,3,4,6] if id=="orb" else [3,4,6,8])[l-1]
	var radius=(100 if id=="orb" else 72)+l*6
	var origin = cast_origin(id)
	var result=[]
	for i in number:
		var at = origin + Vector2.from_angle(i*TAU/number+orbit_clock*(2.0 if id=="orb" else -3.3))*radius
		result.append(clip_to_cave(origin, at))
	return result

func _cast_orbits(id:String, rank:int):
	var reach = 25.0 + rank * 2.0
	var recipe: String = links.get(id, "")
	var ward = id == "orb"
	var family = "storm" if ward else "blade"
	var dragged = false
	for at in orbit_positions(id):
		var contact = Vector2.INF
		if recipe == "blade_pool" and not dragged and body != null and body.velocity.length_squared() > 70.0 * 70.0:
			dragged = _drag_poison(at)
		for core in nests:
			if Vector2(at).distance_to(core.pos) <= reach + NEST_HIT_RADIUS and line_clear(at, core.pos):
				core.hp -= 5 + rank * 4
				if ward and not contact.is_finite(): contact = core.pos
		for enemy in nearby(at, reach):
			if not line_clear(at, enemy.pos): continue
			var dealt = deal(enemy, 5 + rank * 4, family)
			if cat_gunner_feedback: _impact_on(enemy, enemy.pos, at.angle_to_point(enemy.pos), dealt, Catalog.COLORS[family], .92)
			if ward:
				enemy.conduct = 3.0
				if dealt > 0.0 and not contact.is_finite(): contact = enemy.pos
			else:enemy.bleed=4.0
			if recipe == "lance_blade" and enemy.get("bone_until", 0.0) > elapsed:
				enemy.bone_until = 0.0
				if _consume_combo(enemy.get("bone_volley", 0)):
					for side in 6:
						var axis = Vector2.from_angle(side * TAU / 6 + orbit_clock)
						projectile(enemy.pos, axis * 365, 12 + rank * 5, "blade", 0, .56, false, "lance").hit[enemy.uid] = true
					_link_fx(recipe, at, enemy.pos, "blade")
			elif recipe == "blade_hunter" and enemy.kind not in ["elite", "boss"]:
				enemy.blade_guard = elapsed + .80
			elif recipe == "orb_spore" and carried_spore > 0.0:
				blast(at, 56.0 + lv("spore") * 7.0, carried_spore, "plague")
				carried_spore = 0.0
				_link_fx(recipe, at, enemy.pos, "plague")
			if ward and rank >= 3:
				var next=target(enemy.pos,130,{enemy.uid:true})
				if not next.is_empty(): _launch_arc(enemy.pos, next, 10.0, 130.0, {enemy.uid: true})
		if contact.is_finite():
			emit_fx("ward_contact", at, contact, 28.0, Catalog.COLORS.storm, .20)
	if rank==4 and int(orbit_clock*5)%10==0:
		for i in 6:projectile(cast_origin(id),Vector2.from_angle(i*TAU/6)*430,24,"storm" if id=="orb" else "blade",2,2,false,"thorn" if id=="orb" else "lance")

func _next_combo() -> int:
	combo_serial += 1
	if combo_serial % 128 == 0:
		for key in combo_contacts.keys():
			if key < combo_serial - 1024: combo_contacts.erase(key)
	return combo_serial

func _consume_combo(volley: int) -> bool:
	if volley <= 0 or combo_contacts.has(volley): return false
	combo_contacts[volley] = true
	return true

func _link_fx(recipe: String, at: Vector2, finish: Vector2, family: String):
	link_events[recipe] = int(link_events.get(recipe, 0)) + 1
	match recipe:
		"chain_hunter": emit_fx("hunter_lightning", finish, at, 58, Catalog.COLORS.storm, .60)
		"chain_orb": emit_fx("storm_network", at, finish, 45, Catalog.COLORS.storm, .55)
		"storm_fused": emit_fx("storm_beam", at, finish, 58, Catalog.COLORS.storm, .33)
		"prism_orb": emit_fx("prism_relay", at, finish, 45, Catalog.COLORS[family], .46)
		"shell_lance": emit_fx("shell_shatter", at, finish, 73, Color.WHITE, .38)
		"pool_spore": emit_fx("poison_eruption", at, finish, 68, Color.WHITE, .62)
		_: emit_fx("link", at, finish, 42, Catalog.COLORS[family], .34)

func _drag_poison(at: Vector2) -> bool:
	for zone in zones:
		if zone.hostile or not zone.get("main_pool", false) or zone.life < .40: continue
		if at.distance_to(zone.pos) > zone.radius + 18 or not line_clear(at, zone.pos): continue
		if float(zone.get("next_drag", 0.0)) > elapsed: continue
		zone.next_drag = elapsed + .52
		zone.life -= .28
		var end = clip_to_cave(at, at - body.velocity.normalized() * 110)
		for i in 3: add_pool(at.lerp(end, i / 2.0), 1, 1.3)
		_link_fx("blade_pool", at, end, "plague")
		return true
	return false

func _cast_fusion(id: String) -> float:
	if id == "plague_fused": return 2.8 if _cast_pool(4, id) else 0.0
	var at = cast_origin(id)
	var victim = target(at, 700, {}, true)
	if victim.is_empty(): return 0.0
	var axis = _shot_direction(at, victim.pos)
	match id:
		"storm_fused":
			var end = clip_to_cave(at, at + axis * minf(710, at.distance_to(victim.pos) + 120))
			for enemy in nearby((at + end) * .5, at.distance_to(end) * .5 + 58):
				var closest = Geometry2D.get_closest_point_to_segment(enemy.pos, at, end)
				if closest.distance_to(enemy.pos) > enemy.radius + 13 or not line_clear(closest, enemy.pos): continue
				var extra = 1.0 + lv("conductor") * .09 if enemy.conduct > 0 else 1.0
				var dealt = deal(enemy, (175.0 if enemy.uid == victim.uid else 71.0) * extra, "storm")
				_impact_on(enemy, enemy.pos, axis.angle(), dealt, Catalog.COLORS.storm, 1.38)
			_link_fx(id, at, end, "storm")
			return .98
		"blade_fused":
			for side in [-1, 0, 1]:
				var direction = axis.rotated(side * .065)
				var end = clip_to_cave(at, at + direction * 585)
				var shot = projectile(at, direction * 615, 56, "blade", 7, 1.1, false, "lance")
				_set_shot_rank(shot, Catalog.MAX_LEVEL)
				shot.goal = end
				shot.return_to = at
			return .84
		"brood_fused":
			var offset = Vector2.from_angle(fused_hunter_turn * 2.39996323) * 73
			fused_hunter_turn += 1
			var source = clip_to_cave(at, at + offset)
			var shot = _launch_guided(source, victim, HUNTER_SPEED, 66 + lv("swarm") * 8, "brood", "hunter", 700, 90)
			_set_shot_rank(shot, Catalog.MAX_LEVEL)
			shot.fused_hunter = true
			return maxf(.20, .42 - lv("swarm") * .03 - (.05 if contracts.has("vow_hunt") else 0.0))
	return 0.0

func _shot_direction(at: Vector2, aim: Vector2) -> Vector2:
	var direction = at.direction_to(aim)
	return facing if direction.is_zero_approx() else direction

func _launch_guided(at: Vector2, victim: Dictionary, speed: float, damage: float, family: String, visual: String,
		reach: float, trail: float) -> Dictionary:
	var shot = projectile(at, _shot_direction(at, victim.pos) * speed, damage, family, 0, 1.6, false, visual, trail)
	shot.locked = victim
	shot.lock_range = reach
	shot.path = PackedVector2Array([at])
	return shot

func projectile(at:Vector2, velocity:Vector2, damage:float, family:String, pierce:int, life:float, homing:bool, visual:String, trail: float = 58.0) -> Dictionary:
	var ricochet = contracts.has("vow_ricochet") and visual in ["lance", "thorn", "prism_needle"]
	var shot = Trajectory.create(at, velocity, life, trail, elapsed, homing)
	shot.merge({"damage":damage*(.85 if ricochet else 1.0),"family":family,"pierce":pierce,"homing":homing,"visual":visual,"hit":{},"dead":false,"bounce":ricochet})
	if cat_gunner_feedback and SMOKE_STYLES.has(visual):
		_shot_serial += 1
		var style: Dictionary = SMOKE_STYLES[visual]
		if _shot_serial % int(style.stride) == 0: shot.smoke_next = float(style.gap) * .3
	shots.append(shot)
	return shot

func _set_shot_rank(shot: Dictionary, rank: int):
	if expedition and rank > 0: shot.visual_scale = PROJECTILE_SCALES[rank - 1]

func _cat_muzzle(at: Vector2, axis: Vector2, size: float, color: Color):
	emit_fx("cat_muzzle", at, at + axis, size, color, .16)
	_add_smoke(at - axis * 8.0, -axis * 23.0, size * 1.7, .51, .79)

func _add_smoke(at: Vector2, drift: Vector2, size: float, life: float, opacity: float):
	if smoke.size() >= MAX_SMOKE_PUFFS: return
	var phase = at.x * .14 + at.y * .24 + elapsed * 9.0
	smoke.append({"pos": at, "drift": drift, "size": size, "life": life, "born": elapsed,
		"opacity": opacity, "frame": posmod(floori(phase * 3.7), 4)})

func _trail_smoke(shot: Dictionary, distance: float, bounds: Rect2):
	var style: Dictionary = SMOKE_STYLES[shot.visual]
	var start: Vector2 = shot.previous
	var finish: Vector2 = shot.pos
	var axis = start.direction_to(finish)
	while shot.smoke_next <= shot.travel:
		var t = clampf(1.0 - (shot.travel - shot.smoke_next) / distance, 0.0, 1.0)
		var at = start.lerp(finish, t)
		if bounds.has_point(at):
			var drift = -axis * 15.0 + axis.orthogonal() * sin(at.x * .24 + at.y * .17) * 19.0
			_add_smoke(at, drift, style.size, style.life, .72)
		shot.smoke_next += style.gap

func hostile_shot(at: Vector2, velocity: Vector2, damage: float, curve: float = 0.0) -> Dictionary:
	var shot = Trajectory.create(at, velocity, 7.0, 56.0, elapsed, not is_zero_approx(curve))
	shot.merge({"damage": damage, "curve": curve, "visual": "hostile"})
	enemy_shots.append(shot)
	return shot

func lob_hostile(at: Vector2, destination: Vector2, visual: String, radius: float, damage: float):
	var direction = _shot_direction(at, destination)
	var shot = hostile_shot(at, direction * 460.0, damage)
	shot.goal = destination if destination.distance_squared_to(at) > 1.0 else at + direction * 18.0
	shot.visual = visual
	shot.radius = radius
	shot.trail = 80.0

func _update_shots(dt: float):
	var visible = view_rect().grow(120.0)
	for i in range(shots.size() - 1, -1, -1):
		var shot: Dictionary = shots[i]
		if _ticking and shot.born == elapsed: continue
		if shot.dead or _advance_friendly(shot, dt, visible):
			_keep_impact_trail(shot, visible)
			shots.remove_at(i)
	for i in range(enemy_shots.size() - 1, -1, -1):
		var shot: Dictionary = enemy_shots[i]
		if _ticking and shot.born == elapsed: continue
		if _advance_hostile(shot, dt):
			_keep_impact_trail(shot, visible, true)
			enemy_shots.remove_at(i)

func _steer_shot(shot: Dictionary, dt: float) -> bool:
	var start: Vector2 = shot.pos
	var velocity: Vector2 = shot.velocity
	if shot.has("locked"):
		var victim: Dictionary = shot.locked
		if victim.hp <= 0.0:
			var chain: Dictionary = shot.get("chain", {})
			victim = target(start, shot.lock_range, chain.get("targets", shot.hit), shot.visual == "hunter")
			if victim.is_empty(): return false
			shot.locked = victim
			if not chain.is_empty(): chain.targets[victim.uid] = true
		shot.velocity = _shot_direction(start, victim.pos) * velocity.length()
	elif shot.homing:
		var victim: Dictionary = shot.get("tracking", {})
		var retarget = float(shot.get("retarget", 0.0)) - dt
		if retarget <= 0.0 or (not victim.is_empty() and (victim.hp <= 0.0 or shot.hit.has(victim.uid))):
			victim = target(start, 330, shot.hit, shot.family == "brood")
			shot.tracking = victim
			retarget = HOMING_RETARGET_INTERVAL
		shot.retarget = retarget
		if not victim.is_empty():
			var desired = _shot_direction(start, victim.pos) * velocity.length()
			shot.velocity = velocity.slerp(desired, minf(1.0, dt * 5.0))
	return true

func _shot_destination(shot: Dictionary, duration: float) -> Vector2:
	var start: Vector2 = shot.pos
	var velocity: Vector2 = shot.velocity
	if shot.has("goal"): return start.move_toward(shot.goal, velocity.length() * duration)
	return start + velocity * duration

func _advance_friendly(shot: Dictionary, dt: float, visible: Rect2) -> bool:
	if shot.life <= 0.0 or not _steer_shot(shot, dt): return true
	var start: Vector2 = shot.pos
	var destination = _shot_destination(shot, minf(dt, shot.life))
	var finish = clip_to_cave(start, destination)
	var wall_hit = not destination.is_equal_approx(finish)
	shot.life -= dt
	if shot.has("pool_rank"):
		_record_friendly_path(shot, finish, visible)
		if not wall_hit and finish.is_equal_approx(shot.goal):
			if shot.deep:
				zones = zones.filter(func(zone): return not zone.get("deep", false) or int(zone.get("pool_volley", 0)) >= shot.pool_volley)
			add_pool(finish, shot.pool_rank, 5.2 if shot.deep else -1.0, true, shot.deep)
			if shot.deep:
				var pool: Dictionary = zones.back()
				pool.pool_volley = shot.pool_volley
				if shot.split_pool:
					pool.radius *= .75
					pool.damage *= .70
					pool.corrosion_gain = .10
			emit_fx("cat_hit" if cat_gunner_feedback else "impact", finish, Vector2.ZERO, 26.0, Catalog.COLORS.plague, .20)
			return true
		return wall_hit or shot.life <= 0.0
	for entry in _swept_contacts(shot, start, finish):
		var victim: Dictionary = entry[1]
		if victim.hp <= 0.0: continue
		var contact = start.lerp(finish, entry[0])
		shot.hit[victim.uid] = true
		_projectile_hit(shot, victim, contact, visible)
		shot.pierce -= 1
		if shot.pierce >= 0 and victim.kind != "nest": continue
		if shot.visual == "bone_drill": _burst_bone_drill(shot, contact)
		_arc_crosses_pool(shot, start, contact)
		_record_friendly_path(shot, contact, visible)
		if shot.bounce and victim.kind != "nest" and _ricochet(shot, visible): return false
		return true
	_arc_crosses_pool(shot, start, finish)
	_record_friendly_path(shot, finish, visible)
	if not wall_hit and shot.has("goal") and finish.is_equal_approx(shot.goal):
		var relay: Dictionary = shot.get("relay_target", {})
		if not relay.is_empty() and relay.hp > 0.0:
			shot.velocity = _shot_direction(finish, relay.pos) * 590
			shot.erase("goal")
			shot.erase("relay_target")
			_link_fx("orb_lance", start, finish, "storm")
			return false
		if shot.has("return_to") and not finish.is_equal_approx(shot.return_to):
			var back = projectile(finish, finish.direction_to(shot.return_to) * 690, shot.damage, "blade", 7, 1.0, false, "lance")
			back.visual_scale = shot.get("visual_scale", 1.0)
			back.goal = shot.return_to
		return true
	if shot.visual == "bone_drill" and (wall_hit or shot.life <= 0.0):
		_burst_bone_drill(shot, finish)
	return shot.life <= 0.0 or wall_hit

func _swept_contacts(shot: Dictionary, start: Vector2, finish: Vector2) -> Array:
	var contacts = []
	if start.distance_squared_to(finish) < .000001: return contacts
	if shot.has("locked"):
		var victim: Dictionary = shot.locked
		_append_contact(contacts, shot, victim, start, finish, float(victim.radius) + 5.0)
	else:
		var middle = (start + finish) * .5
		for victim in nearby(middle, start.distance_to(finish) * .5 + 5.01, MAX_TARGET_RADIUS):
			_append_contact(contacts, shot, victim, start, finish, float(victim.radius) + 5.0)
		for core in nests:
			_append_contact(contacts, shot, core, start, finish, NEST_HIT_RADIUS)
	if contacts.size() > 1: contacts.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1].uid < b[1].uid)
	return contacts

func _append_contact(contacts: Array, shot: Dictionary, victim: Dictionary, start: Vector2, finish: Vector2, radius: float):
	if victim.hp <= 0.0 or shot.hit.has(victim.uid): return
	var fraction = Trajectory.impact_time(start, finish, victim.pos, radius)
	if fraction >= 0.0 and line_clear(start.lerp(finish, fraction), victim.pos): contacts.append([fraction, victim])

func _projectile_hit(shot: Dictionary, victim: Dictionary, contact: Vector2, visible: Rect2):
	var recipe: String = shot.get("recipe", "")
	var damage: float = shot.damage
	if victim.kind == "nest":
		victim.hp -= damage
	else:
		damage = deal(victim, damage, shot.family)
		if expedition and shot.visual == "hunter": victim.mark = 3.0
		if victim.kind != "boss" and shot.visual not in ["arc", "relay_arc", "hunter"]:
			victim.knock += Vector2(shot.velocity).normalized() * (9.0 if victim.kind == "guard" else 38.0)
	var tint: Color = Color("ffbf76") if shot.family == "neutral" else Catalog.COLORS[shot.family]
	if cat_gunner_feedback:
		_impact_on(victim, contact, Vector2(shot.velocity).angle(), damage, tint, float(shot.get("impact_scale", 1.0)))
	else:
		emit_fx("impact", victim.pos if expedition else contact, Vector2.ZERO, 17.0 + sqrt(maxf(0.0, damage)) * 2.5, tint, .18)
	if shot.has("blast_radius"):
		_blast_damage(contact, shot.blast_radius, shot.blast_damage, shot.family, victim.uid)
		if cat_gunner_feedback and visible.has_point(contact):
			_add_smoke(contact, Vector2(0, -19), shot.blast_radius * .62, .62, .77)
	if recipe == "shell_lance" and _consume_combo(int(shot.volley)):
		var axis = Vector2(shot.velocity).normalized()
		var rank = lv("lance")
		var drill = projectile(contact, axis * 570.0, 32.0 + rank * 14.0, "blade", 24, .62, false, "bone_drill", 172.0)
		_set_shot_rank(drill, rank)
		drill.impact_scale = 1.3
		drill.hit[victim.uid] = true
		drill.drill_origin_uid = victim.uid
		_link_fx(recipe, contact, contact + axis * 96.0, "blade")
	match shot.visual:
		"prism_bolt":
			_resolve_prism_bolt(shot, victim)
		"arc", "relay_arc":
			if shot.visual == "relay_arc":
				var from: Vector2 = shot.origin if line_clear(shot.origin, contact) else shot.pos
				emit_fx("relay_impact", from, contact, 40, Catalog.COLORS.storm, .33)
			_continue_arc(shot, victim.pos, contact)
		"spore":
			_spore_combo(shot, contact)
			blast(contact, 50 + lv("spore") * 7, shot.damage * .65, "plague")
			if lv("spore") >= 3: add_pool(contact, 1, 2.0)
		"lance":
			if recipe == "lance_blade" and victim.kind != "nest":
				victim.bone_until = elapsed + 2.5
				victim.bone_volley = shot.volley
		"hunter":
			_hunter_combo(shot, victim, contact)
		"thorn":
			if lv("nest") == 4 and victim.kind == "boss":
				for side in [-1, 1]:
					var echo = projectile(contact, Vector2(shot.velocity).rotated(side * .65), shot.damage * .6, "brood", 1, 1.2, true, "echo")
					echo.hit[victim.uid] = true
					echo.visual_scale = shot.get("visual_scale", 1.0)

func _burst_bone_drill(shot: Dictionary, at: Vector2):
	var radius = 74.0 + lv("lance") * 10.0
	emit_fx("shell_shatter", at, at + Vector2(shot.velocity).normalized(), radius, Color.WHITE, .40)
	_blast_damage(at, radius, shot.damage * .74, "blade", int(shot.get("drill_origin_uid", -1)))

func _resolve_prism_bolt(shot: Dictionary, victim: Dictionary):
	var center: Vector2 = victim.pos
	var radius = 77.0 + int(shot.prism_rank) * 13.0
	var axis = Vector2(shot.velocity).normalized()
	var effect_kind: String = {"storm": "prism_freeze", "blade": "prism_rend", "plague": "prism_venom"}[shot.family]
	emit_fx(effect_kind, center, center + axis, radius, Color.WHITE, .49)
	if shot.family == "plague":
		add_pool(center, int(shot.prism_rank), 2.8)
		return
	for enemy in nearby(center, radius):
		if not line_clear(center, enemy.pos): continue
		if enemy.uid != victim.uid: deal(enemy, shot.damage * .57, shot.family)
		if shot.family == "storm" and enemy.kind != "boss":
			enemy.prism_frozen_until = elapsed + .85
		elif shot.family == "blade":
			enemy.bleed = maxf(float(enemy.bleed), 5.0)

func _continue_arc(shot: Dictionary, struck_center: Vector2, contact: Vector2):
	var chain: Dictionary = shot.get("chain", {})
	if chain.is_empty(): return
	var next = target(struck_center, 185.0, chain.targets) if chain.left > 0 else {}
	if next.is_empty():
		if chain.burst > 0.0: blast(contact, 70, chain.burst, "storm")
		return
	chain.targets[next.uid] = true
	var arc = _launch_arc(contact, next, shot.damage + chain.increment, 185.0)
	arc.visual = shot.visual
	arc.visual_scale = shot.get("visual_scale", 1.0)
	chain.left -= 1
	arc.chain = chain
	if shot.has("recipe"):
		arc.recipe = shot.recipe
		arc.volley = shot.volley

func _arc_crosses_pool(shot: Dictionary, start: Vector2, finish: Vector2):
	if shot.get("recipe", "") != "chain_pool" or combo_contacts.has(shot.volley): return
	if start.distance_squared_to(finish) < .0001: return
	for zone in zones:
		if zone.hostile or not zone.get("main_pool", false) or zone.life <= 0.0: continue
		var cross = Geometry2D.get_closest_point_to_segment(zone.pos, start, finish)
		if cross.distance_to(zone.pos) > zone.radius or not line_clear(cross, zone.pos): continue
		if not _consume_combo(shot.volley): return
		var affected = 0
		for victim in nearby(zone.pos, zone.radius):
			if not line_clear(zone.pos, victim.pos): continue
			_launch_arc(cross, victim, shot.damage * .62, zone.radius * 2.0)
			affected += 1
			if affected >= 5: break
		emit_fx("ring", zone.pos, Vector2.ZERO, zone.radius, Catalog.COLORS.storm, .34)
		_link_fx("chain_pool", cross, zone.pos, "storm")
		return

func _spore_combo(shot: Dictionary, at: Vector2):
	match shot.get("recipe", ""):
		"pool_spore":
			for zone in zones:
				if zone.hostile or not zone.get("main_pool", false) or zone.life <= 0.0: continue
				if at.distance_to(zone.pos) > zone.radius or not line_clear(at, zone.pos): continue
				if not _consume_combo(shot.volley): return
				var end = clip_to_cave(at, at + Vector2(shot.velocity).normalized() * 188)
				var strength = shot.damage * .55 + minf(zone.life, 4.0) * 8.0
				zone.life = 0.0
				for victim in nearby((at + end) * .5, at.distance_to(end) * .5 + 62):
					var point = Geometry2D.get_closest_point_to_segment(victim.pos, at, end)
					if point.distance_to(victim.pos) < 61.0 and line_clear(point, victim.pos):
						deal(victim, strength, "plague")
				_link_fx("pool_spore", at, end, "plague")
				return
		"spore_nest":
			if reserved_thorn <= 0.0 or not _consume_combo(shot.volley): return
			traps.append({"pos": at, "life": 6.0, "arm": elapsed + .55, "damage": reserved_thorn * 1.8})
			if traps.size() > 8: traps.pop_front()
			reserved_thorn = 0.0
			_link_fx("spore_nest", at, at, "plague")

func _hunter_combo(shot: Dictionary, victim: Dictionary, at: Vector2):
	var recipe: String = shot.get("recipe", "")
	if recipe == "chain_hunter" and links.get("hunter", "") == recipe and _consume_combo(int(shot.get("volley", 0))):
		var dealt = deal(victim, (10.0 + lv("chain") * 6.0) * 1.3, "storm")
		_impact_on(victim, victim.pos, PI * .5, dealt, Catalog.COLORS.storm, 2.05)
		_link_fx(recipe, at, victim.pos, "storm")
	elif recipe == "blade_hunter" and shot.get("returning_hunter", false) and victim.kind not in ["boss", "elite"]:
		victim.knock += pos.direction_to(victim.pos) * 205.0
		_link_fx(recipe, at, victim.pos, "blade")
	elif recipe == "hunter_nest" and reserved_thorn > 0.0 and victim.kind in ["boss", "elite"]:
		for i in 6:
			var direction = Vector2.from_angle(i * TAU / 6.0 + elapsed)
			projectile(at, direction * 420, reserved_thorn * .65, "brood", 1, 1.05, false, "thorn").hit[victim.uid] = true
		reserved_thorn = 0.0
		_link_fx(recipe, at, victim.pos, "brood")
	if shot.get("fused_hunter", false) and victim.hp > 0.0:
		var origin = cast_origin("brood_fused")
		var count = 2 + lv("swarm") + (2 if contracts.has("vow_hunt") else 0)
		for i in count:
			var start = clip_to_cave(origin, origin + Vector2.from_angle(i * TAU / count) * 42)
			if line_clear(start, victim.pos): _launch_guided(start, victim, 660, 16, "brood", "thorn", 650, 45)
		_link_fx("brood_fused", origin, at, "brood")

func _update_traps(dt: float):
	for i in range(traps.size() - 1, -1, -1):
		var trap: Dictionary = traps[i]
		trap.life -= dt
		if trap.life <= 0.0:
			traps.remove_at(i)
			continue
		if trap.arm > elapsed: continue
		var victim = target(trap.pos, 45.0)
		if victim.is_empty(): continue
		blast(trap.pos, 78.0, trap.damage, "plague")
		traps.remove_at(i)

func _ricochet(shot: Dictionary, visible: Rect2) -> bool:
	var next = target(shot.pos, 230, shot.hit)
	if next.is_empty(): return false
	_keep_impact_trail(shot, visible)
	shot.bounce = false
	shot.pierce = 0
	shot.velocity = _shot_direction(shot.pos, next.pos) * Vector2(shot.velocity).length()
	shot.homing = true
	shot.tracking = next
	shot.retarget = HOMING_RETARGET_INTERVAL
	shot.life = maxf(shot.life, .8)
	shot.origin = shot.pos
	shot.travel = 0.0
	shot.path = PackedVector2Array([shot.pos])
	if shot.has("smoke_next"): shot.smoke_next = float(SMOKE_STYLES[shot.visual].gap) * .3
	return true

func _record_friendly_path(shot: Dictionary, finish: Vector2, visible: Rect2):
	var travel = Trajectory.record(shot, finish)
	if travel > 0.0 and shot.has("smoke_next"): _trail_smoke(shot, travel, visible)

func _advance_hostile(shot: Dictionary, dt: float) -> bool:
	if shot.life <= 0.0: return true
	var duration = minf(dt, shot.life)
	shot.life -= dt
	if shot.curve != 0.0: shot.velocity = Vector2(shot.velocity).rotated(shot.curve * duration)
	var start: Vector2 = shot.pos
	var destination = _shot_destination(shot, duration)
	var finish = clip_to_cave(start, destination)
	var wall_hit = not destination.is_equal_approx(finish)
	if shot.has("goal"):
		Trajectory.record(shot, finish)
		if not wall_hit and finish.is_equal_approx(shot.goal):
			if shot.visual == "enemy_egg": spawn_nest(finish)
			else: zones.append({"pos":finish,"radius":shot.radius,"life":6.0,"total":6.0,"tick":0.0,"hostile":true,"damage":shot.damage})
			return true
		return wall_hit or shot.life <= 0.0
	var fraction = Trajectory.impact_time(start, finish, pos, 19.0)
	if fraction < 0.0 or not line_clear(start.lerp(finish, fraction), pos): fraction = INF
	var struck: Dictionary = {}
	if body_takes_damage():
		var bounds = Rect2(start, Vector2.ZERO).expand(finish).grow(ORGAN_HIT_RADIUS)
		for i in range(1, body.parts.size()):
			var part: Dictionary = body.parts[i]
			var at: Vector2 = part.position
			if part.hp <= 0.0 or not bounds.has_point(at): continue
			var impact = Trajectory.impact_time(start, finish, at, ORGAN_HIT_RADIUS)
			if impact < 0.0 or impact >= fraction or not line_clear(start.lerp(finish, impact), at): continue
			fraction = impact
			struck = part
	if is_finite(fraction):
		Trajectory.record(shot, start.lerp(finish, fraction))
		if struck.is_empty(): hurt(shot.damage)
		else: _hurt_organ(struck, shot.damage)
		return true
	Trajectory.record(shot, finish)
	return wall_hit or shot.life <= 0.0

func _keep_impact_trail(shot: Dictionary, visible: Rect2, hostile: bool = false):
	if shot.travel < .01 or not visible.has_point(shot.pos): return
	var points = Trajectory.trail_points(shot)
	if points.size() < 2: return
	if impact_trails.size() >= MAX_IMPACT_TRAILS: impact_trails.pop_front()
	impact_trails.append({"points":points,"visual":shot.visual,"family":"neutral" if hostile else shot.family,
		"hostile":hostile,"head_stage":shot.get("head_stage", 0), "heavy":shot.get("heavy", false),
		"visual_scale":shot.get("visual_scale", 1.0),
		"expires":elapsed + IMPACT_TRAIL_TIME})

func add_pool(at:Vector2, rank:int, lifetime:float=-1, main_pool: bool = false, deep: bool = false):
	var life=3.6+rank*.5 if lifetime<0 else lifetime
	var factor=1.4 if contracts.has("vow_domain") else 1.0
	life*=factor
	zones.append({"pos":at,"radius":(52+rank*10)*(1+lv("mire")*.15)*factor,"life":life,"total":life,"tick":0.0,"hostile":false,
		"damage":55 if deep else 8+rank*5, "main_pool": main_pool, "deep": deep, "corrosion": {}})

func _update_zones(dt:float):
	for i in range(zones.size()-1,-1,-1):
		var zone:Dictionary=zones[i]
		zone.life-=dt;zone.tick-=dt
		if zone.life<=0:
			zones.remove_at(i)
			continue
		if not zone.hostile and tier("plague")>=3:zone.radius+=dt*4
		if zone.tick<=0:
			zone.tick=.45
			if zone.hostile:
				hurt_area(zone.pos, zone.radius, zone.damage, 0.0, Vector2.ZERO, 10.0)
			else:
				var present: Dictionary = {}
				for victim in nearby(zone.pos,zone.radius):
					if not line_clear(zone.pos, victim.pos): continue
					var damage: float = zone.damage * .45
					if expedition: victim.pool_slow = elapsed + .52
					if zone.get("deep", false):
						var ticks = mini(7, int(zone.corrosion.get(victim.uid, 0)) + 1)
						present[victim.uid] = ticks
						damage *= 1.0 + ticks * float(zone.get("corrosion_gain", .20))
					deal(victim,damage,"plague")
				if zone.get("deep", false): zone.corrosion = present

func blast(at:Vector2, radius:float, damage:float, family:String):
	if cat_gunner_feedback:
		var tint = Color("dca4ff") if family == "plague" else Catalog.COLORS[family]
		emit_fx("cat_blast", at, Vector2.ZERO, radius, tint, .40)
		if view_rect().grow(96.0).has_point(at): _add_smoke(at, Vector2(0, -18), radius * .83, .78, .79)
	else:
		emit_fx("burst",at,Vector2.ZERO,radius,Catalog.COLORS[family],.32)
	_blast_damage(at, radius, damage, family)

func _blast_damage(at: Vector2, radius: float, damage: float, family: String, direct_uid: int = -1):
	for victim in nearby(at,radius):
		if victim.uid != direct_uid and line_clear(at, victim.pos):
			var dealt = deal(victim, damage, family)
			if direct_uid >= 0: _impact_on(victim, victim.pos, at.angle_to_point(victim.pos), dealt, Catalog.COLORS[family], .92)
	for core in nests:
		if core.uid != direct_uid and at.distance_to(core.pos)<radius+24 and line_clear(at, core.pos):core.hp-=damage

func _impact_on(victim: Dictionary, contact: Vector2, angle: float, damage: float, tint: Color, strength: float):
	if not cat_gunner_feedback or not view_rect().grow(128.0).has_point(contact): return
	var radius = clampf((17.0 + sqrt(maxf(0.0, damage)) * 2.5) * strength, 17.0, 116.0)
	var duration = lerpf(.26, .48, smoothstep(25.0, 108.0, radius))
	var mark: Dictionary = victim.get("hit_effect", {})
	if not mark.is_empty() and not mark.get("retired", false) and elapsed - float(mark.born) < .075:
		if radius > float(mark.radius):
			mark.radius = radius
			mark.color = tint
			mark.angle = angle
			mark.life += duration - float(mark.total)
			mark.total = duration
		return
	var center: Vector2 = victim.pos
	var offset = (contact - center).limit_length(float(victim.get("radius", 20.0)) * .44)
	mark = {"pos": center + offset, "offset": offset, "angle": angle,
		"radius": radius, "color": tint, "life": duration, "total": duration, "born": elapsed}
	victim.hit_effect = mark
	if hit_effects.size() == MAX_HIT_EFFECTS:
		var replaced = hit_effects.pop_front()
		replaced.retired = true
	hit_effects.append(mark)

func _cleanup_deaths():
	# Chain reactions are processed iteratively. Each actor rewards exactly once.
	var gold_run = uses_gold()
	var again=true
	while again:
		again=false
		for enemy in enemies:
			if enemy.hp>0 or enemy.dead:continue
			enemy.dead=true;again=true;kills+=1;metric.deaths+=1
			var at:Vector2=enemy.pos
			var practice_target = enemy.has("practice_anchor") or (training and enemy.kind == "boss")
			if practice_target:
				practice_respawns.append({"kind": enemy.kind, "anchor": enemy.get("practice_anchor", SkillRange.BOSS),
					"health": enemy.max_hp, "ready_at": elapsed + PRACTICE_RESPAWN_DELAY})
			var drops_rewards = not training and not practice_target
			var swarm_member = enemy.has("swarm_source")
			var encounter: String = enemy.get("room_enemy", "")
			if drops_rewards:
				if not gold_run and (not swarm_member or int(enemy.uid) % 4 == 0): _drop_experience(enemy)
				_drop_recovery(enemy)
				if gold_run: _drop_enemy_coins(enemy)
				if gold_run and enemy.kind not in ["elite", "boss"]: _drop_common_organ(enemy, swarm_member)
			if not encounter.is_empty() and stage_waves.has(encounter):
				stage_waves[encounter].alive -= 1
			if ground_loot and drops_rewards and not gold_run and not swarm_member and enemy.kind not in ["elite", "boss"] and kills % 8 == 0:
				add_loot(at, 2, "ore")
			emit_fx("death",at,Vector2.ZERO,enemy.radius*1.6,Catalog.COLORS.plague if enemy.poison>0 else Color("d7d3c4"),.30)
			if enemy.poison>0 and (lv("infection")>0 or tier("plague")>=2):
				blast(at,64+lv("infection")*12,14+lv("infection")*8,"plague")
				if tier("plague")>=3 or lv("infection")==4:add_pool(at,1,2.2)
				if lv("mire")==4:
					for zone in zones:
						if not zone.hostile and at.distance_to(zone.pos)<zone.radius+30:zone.life=minf(zone.total+1.8,zone.life+.3)
			if enemy.conduct>0 and tier("storm")>=2:
				var next=target(at,180)
				if not next.is_empty(): _launch_arc(at, next, 20.0, 180.0, {enemy.uid: true})
				if tier("storm")>=3:blast(at,70,20,"storm")
			if enemy.bleed>0 and lv("hemorrhage")==4:
				for n in 3:projectile(at,Vector2.from_angle(n*TAU/3+elapsed)*460,22,"blade",2,1.3,false,"lance")
			if enemy.mark > 0.0: _reward_marked_kill()
			if enemy.kind == "elite" and drops_rewards:
				if first_ironjaw_stage():
					var source: String = enemy.get("gear_source", "")
					if not source.is_empty(): _drop_first_organ(at, source)
				elif ground_loot: _drop_organ_reward(at, "elite")
				else:
					pending_rewards += 1
					reward_reasons.append("elite")
			if enemy.kind=="boss":
				boss_kills += 1
				var side_role: String = enemy.get("ironjaw_role", "")
				var side_boss = not side_role.is_empty() and side_role != "king"
				if first_ironjaw_stage():
					_drop_first_organ(at, side_role if side_boss else "king")
					if side_boss:
						defeated_side_bosses[side_role] = true
						_recover(max_hp * .16)
					else:
						_drop_first_contract(at)
				elif ground_loot and not training:
					_drop_organ_reward(at, "boss")
					announce("首领击破 · 拾取战利品，按 E 整备", 5.0)
				elif not training:
					pending_rewards += 1
					reward_reasons.push_front("boss")
					announce("首领击破 · 选择一次构筑突破", 3.0)
				boss = {}
				if first_ironjaw_stage():
					for hatchling in enemies:
						if hatchling.get("boss_brood", false): hatchling.hp = 0.0
				nests.clear()
				warnings=warnings.filter(func(w):return w.owner!=enemy.uid)
				zones=zones.filter(func(zone):return not zone.hostile)
				enemy_shots.clear()
				if expedition and not training and not endless and not side_boss:
					stage_cleared = true
					final_boss_defeated = stage == 3
					if gold_run:
						stage_exit = at
						portal_opens_at = elapsed + PORTAL_OPEN_DELAY
						portal_armed = pos.distance_squared_to(at) >= PORTAL_RADIUS * PORTAL_RADIUS
						announce("首领击破 · 原地开启黑洞", 5.0)
				elif not training and enemy.boss_kind==3 and elapsed>=Boss.SCHEDULE[-1] and not endless:final_boss_defeated=true
	for i in range(enemies.size()-1,-1,-1):
		if enemies[i].dead:enemies.remove_at(i)

func _reward_marked_kill():
	var mark = lv("mark")
	if mark >= 3 and elapsed >= next_mark_heal and hp > 0.0 and hp < max_hp:
		_recover(2.0)
		next_mark_heal = elapsed + MARK_HEAL_INTERVAL
	if (tier("brood") >= 3 or mark == 4) and elapsed >= next_hunter_rush and float(cooldown.get("hunter", 0.0)) > .1:
		cooldown.hunter = .1
		next_hunter_rush = elapsed + HUNTER_RUSH_INTERVAL

func _drop_recovery(enemy: Dictionary):
	var roll = rng.randf()
	if enemy.kind == "boss":
		add_loot(enemy.pos, 20.0, "heal")
	elif enemy.kind == "elite":
		add_loot(enemy.pos, 14.0, "heal")
	elif expedition and not endless and (hp < max_hp * .75 or _organs_need_repair(.55)) and elapsed >= next_heal_drop:
		if first_ironjaw_stage() and loot.any(func(drop): return drop.kind == "heal"): return
		add_loot(enemy.pos, 12.0 if first_ironjaw_stage() else 15.0, "heal")
		next_heal_drop = elapsed + (16.0 if first_ironjaw_stage() else 13.0)
	elif hp > 0.0 and hp < max_hp * .80 and elapsed >= next_heal_drop and roll < .03:
		add_loot(enemy.pos, 10.0, "heal")
		next_heal_drop = elapsed + HEAL_DROP_INTERVAL

func _drop_experience(enemy: Dictionary):
	var at: Vector2 = enemy.pos
	var groups = 16 if enemy.kind == "boss" else (6 if enemy.kind == "elite" else 1)
	var encounter: String = enemy.get("room_enemy", "")
	if expedition and not endless and enemy.kind == "boss": encounter = "boss"
	if groups == 1:
		var shards = 4 if elapsed >= 480.0 else (2 if elapsed >= 300.0 else 1)
		var amount = (3.0 if enemy.kind == "guard" else 1.0) * Balance.ordinary_experience_scale(elapsed)
		if expedition and not endless: amount *= 3.2 + stage * .52
		if enemy.has("swarm_source"): amount *= .6
		add_loot(at, amount, "xp", shards, encounter)
		return
	var amount = 5.0 if enemy.kind == "boss" else 3.0
	for i in groups:
		var offset = Vector2.from_angle(enemy.uid * .17 + i * 2.399963) * lerpf(18.0, groups * 5.0, sqrt(float(i) / groups))
		add_loot(clip_to_cave(at, at + offset), amount, "xp", 2, encounter)

func _drop_enemy_coins(enemy: Dictionary):
	if enemy.get("boss_brood", false): return
	var amount = 1
	if enemy.has("swarm_source"):
		if swarm_coins_dropped >= SWARM_COIN_LIMIT: return
		swarm_coin_kills += 1
		if swarm_coin_kills % 20 != 0: return
		swarm_coins_dropped += 1
	else:
		match enemy.kind:
			"boss":
				if endless: return
				amount = 6 if first_ironjaw_stage() and enemy.get("ironjaw_role", "") != "king" else 10
			"elite": amount = 3 if first_ironjaw_stage() else 6
			"guard": amount = 2
			_:
				ordinary_coin_kills += 1
				if (ordinary_coin_kills - 1) % ORDINARY_COIN_INTERVAL != 0: return
	add_loot(enemy.pos, amount, "coin", mini(amount, 3))

func add_loot(at:Vector2, amount:float, kind:String, shards: int = 1, encounter: String = ""):
	if kind == "coin":
		if cave != null and cave.wall_blocked(at, 3.0): at = cave.safe_position(at, 13.0)
		# Large pulls can leave hundreds of kills on the same patch of floor.
		for drop in loot:
			if drop.kind != "coin" or drop.encounter != encounter or drop.pull or Vector2(drop.pos).distance_squared_to(at) > 42.0 * 42.0: continue
			if not line_clear(drop.pos, at): continue
			drop.value += amount
			return
		loot.append({"pos": at, "value": amount, "kind": kind, "pull": false, "born": elapsed, "shards": shards,
			"encounter": encounter, "phase": fposmod(at.x * .03 + at.y * .01, TAU)})
		return
	# Merge nearby values rather than lose drops when the floor becomes crowded.
	if loot.size() > 350 and kind != "heal":
		for drop in loot:
			if drop.kind==kind and drop.get("encounter", "") == encounter and Vector2(drop.pos).distance_squared_to(at)<120*120:
				drop.value += amount
				drop.shards = maxi(drop.shards, shards)
				return
	loot.append({"pos":at,"value":amount,"kind":kind,"pull":encounter == "boss","born":elapsed,"shards":shards,"encounter":encounter})

func _drop_gear(at: Vector2, id: String, rank: int = 1):
	var drop_point = at
	if cave != null and cave.wall_blocked(at, 3.0):
		drop_point = cave.safe_position(at, 12.0)
	gear_drops.append({"pos": drop_point, "id": id, "rank": rank, "born": elapsed})

func starter_partner() -> String:
	var recipes = Catalog.links_for(starter_organ)
	if recipes.is_empty(): return ""
	var key: String = recipes[0]
	for recipe in recipes:
		if Catalog.LINKS[recipe].has("fusion"):
			key = recipe
			break
	var parts: Array = Catalog.LINKS[key].parts
	return parts[1] if parts[0] == starter_organ else parts[0]

func _first_copy_allowed(id: String, partner: String) -> bool:
	# Keep a copy for the forepost even if the player takes another branch first.
	var limit = 1 if id == partner and not first_gear_sources.has("outpost") else 2
	return int(first_gear_copies.get(id, 0)) < limit

func _record_first_organ(source: String, id: String):
	first_gear_sources[source] = id
	first_gear_copies[id] = int(first_gear_copies.get(id, 0)) + 1

func _first_stage_organs() -> Array:
	return [starter_organ, starter_partner(), "carapace", first_support_organ]

func _needs_weapon_drop() -> bool:
	return Catalog.count_slots(build, "active") == 0 and not reserve.any(func(item):
		return Catalog.card(item.id).get("kind", "") == "active")

func _first_spare_weapons(candidates: Array) -> Array:
	var linked_pair = [starter_organ, starter_partner()]
	var familiar = candidates.filter(func(id): return id in linked_pair)
	return familiar if not familiar.is_empty() else candidates

func _first_reward_organ(source: String) -> String:
	var partner = starter_partner()
	if source == "outpost" and _can_drop_organ(partner) and not _organ_on_floor(partner): return partner
	var pool = _first_stage_organs().filter(func(id):
		return _can_drop_organ(id) and not _organ_on_floor(id) and _first_copy_allowed(id, partner))
	var needs_weapon = _needs_weapon_drop()
	if not needs_weapon and not first_gear_sources.has("outpost"): pool.erase(partner)
	if pool.is_empty(): return ""
	var preferred = pool.filter(func(id): return id in Catalog.ACTIVES if needs_weapon else lv(id) > 0)
	if not preferred.is_empty(): pool = preferred
	if Ironjaw.GEAR_POOLS.has(source):
		var branch: Array = Ironjaw.BRANCH_GEAR[Ironjaw.GEAR_POOLS[source]]
		var branch_matches = pool.filter(func(id): return id in branch)
		if not branch_matches.is_empty(): pool = branch_matches
	return pool[loot_rng.randi_range(0, pool.size() - 1)]

func _drop_first_organ(at: Vector2, source: String, rank: int = 1):
	if first_gear_sources.has(source) or first_gear_sources.size() >= Ironjaw.EQUIPMENT_DROPS: return
	if source in Ironjaw.MYSTERY_SOURCES:
		first_gear_sources[source] = MYSTERY_DROP
		_drop_gear(at, MYSTERY_DROP)
		gear_drops[-1].first_source = source
		return
	var item_id = starter_organ if source == "starter" else _first_reward_organ(source)
	if item_id.is_empty():
		first_gear_sources[source] = "coin"
		add_loot(at, FIRST_REWARD_COINS, "coin")
		return
	_record_first_organ(source, item_id)
	_drop_gear(at, item_id, rank)

func _drop_first_contract(at: Vector2):
	var available = Catalog.CONTRACTS.keys().filter(func(id): return not contracts.has(id))
	if not available.is_empty():
		_drop_gear(clip_to_cave(at, at + Vector2(68, 24)), available[loot_rng.randi_range(0, available.size() - 1)])

func _pickup_gear():
	for i in range(gear_drops.size() - 1, -1, -1):
		var item = gear_drops[i]
		if pos.distance_squared_to(item.pos) > ORGAN_PICKUP_RADIUS * ORGAN_PICKUP_RADIUS or not line_clear(pos, item.pos): continue
		if item.id == MYSTERY_DROP:
			gear_drops.remove_at(i)
			_open_mystery(item.get("first_source", ""))
			return
		if reserve.size() >= RESERVE_CAPACITY:
			gear_pickup_blocked = true
			continue
		picked_gear.append({"pos": item.pos, "id": item.id, "rank": item.rank, "slot": reserve.size()})
		reserve.append({"id": item.id, "rank": item.rank})
		gear_drops.remove_at(i)
		pickup_count += 1

func gear_name(id: String) -> String:
	return "分潭" if id == "split_pools" else Catalog.name_of(id)

func _can_drop_organ(id: String) -> bool:
	if not Catalog.CARDS.has(id) or lv(id) >= Catalog.MAX_LEVEL or banished.has(id) or _locked_by_fusion(id): return false
	if body != null and body.has_detached_organ(id): return false
	return not reserve.any(func(item): return item.id == id)

func _organ_on_floor(id: String) -> bool:
	return gear_drops.any(func(item): return item.id == id)

func _drop_common_organ(enemy: Dictionary, swarm_member: bool):
	var first = first_ironjaw_stage()
	var recovering = first and _needs_weapon_drop()
	var chance = SWARM_ORGAN_CHANCE if swarm_member else COMMON_ORGAN_CHANCE
	if first and not recovering:
		if elapsed < next_first_common_organ_at: return
		chance = FIRST_SWARM_ORGAN_CHANCE if swarm_member else FIRST_COMMON_ORGAN_CHANCE
	if loot_rng.randf() >= chance: return
	var common = gear_drops.filter(func(item): return item.get("common", false))
	var floor_limit = FIRST_COMMON_ORGAN_LIMIT + int(recovering) if first else MAX_COMMON_ORGAN_DROPS
	if common.size() >= floor_limit: return
	var eligible = func(id): return _can_drop_organ(id) and not _organ_on_floor(id)
	var pool: Array
	if recovering:
		if common.any(func(item): return item.id in Catalog.ACTIVES): return
		pool = _first_spare_weapons(Catalog.ACTIVES.filter(eligible))
	elif first:
		pool = _first_stage_organs().filter(func(id):
			return (lv(id) > 0 or first_gear_copies.has(id)) and eligible.call(id))
	else:
		pool = Catalog.CARDS.keys().filter(eligible)
		if Catalog.count_slots(build, "active") == 0:
			var weapons = pool.filter(func(id): return id in Catalog.ACTIVES)
			if not weapons.is_empty(): pool = weapons
	if pool.is_empty(): return
	_drop_gear(enemy.pos, pool[loot_rng.randi_range(0, pool.size() - 1)])
	gear_drops[-1].common = true
	if first: next_first_common_organ_at = elapsed + FIRST_COMMON_ORGAN_INTERVAL

func _open_mystery(source: String):
	mystery_source = source
	choice_reason = MYSTERY_DROP
	guaranteed_card = ""
	if first_ironjaw_stage():
		var organ = _first_reward_organ(source)
		choices = ["feast", "ore", "refresh"] if organ.is_empty() else [organ, "feast", "ore"]
		state = "choice"
		return
	var partner = starter_partner() if not source.is_empty() else ""
	var pool = Catalog.CARDS.keys().filter(func(id):
		return _can_drop_organ(id) and (source.is_empty() or _first_copy_allowed(id, partner)))
	var branch: Array = Ironjaw.BRANCH_GEAR[Ironjaw.GEAR_POOLS[source]] if Ironjaw.GEAR_POOLS.has(source) else Catalog.ACTIVES
	var preferred = pool.filter(func(id): return id in branch)
	choices.clear()
	if not preferred.is_empty():
		var first = preferred[loot_rng.randi_range(0, preferred.size() - 1)]
		choices.append(first)
		pool.erase(first)
	while not pool.is_empty() and choices.size() < 3:
		var index = loot_rng.randi_range(0, pool.size() - 1)
		choices.append(pool.pop_at(index))
	for fallback in ["feast", "ore", "refresh"]:
		if choices.size() < 3: choices.append(fallback)
	state = "choice"

func _drop_organ_reward(at: Vector2, reason: String):
	var candidates = Catalog.CARDS.keys().filter(_can_drop_organ)
	var item_id = MYSTERY_DROP if uses_gold() and reason in ["cache", "boss"] else ""
	if item_id.is_empty() and reason == "outpost":
		var origin = starter_organ
		for id in build:
			if id in Catalog.ACTIVES:
				origin = id
				break
		for key in Catalog.links_for(origin):
			var recipe: Dictionary = Catalog.LINKS[key]
			var other: String = recipe.parts[1] if recipe.parts[0] == origin else recipe.parts[0]
			if recipe.has("fusion") and other in candidates:
				item_id = other
				break
	var undropped = candidates.filter(func(id): return not _organ_on_floor(id))
	if item_id.is_empty():
		var fresh = undropped.filter(func(id): return lv(id) == 0 and Catalog.has_free_slot(build, Catalog.CARDS[id].kind, expedition))
		var pool = fresh if not fresh.is_empty() else undropped
		if not pool.is_empty(): item_id = pool[loot_rng.randi_range(0, pool.size() - 1)]
	if not item_id.is_empty(): _drop_gear(at, item_id)
	var amount = 10 if reason == "boss" else (6 if reason == "elite" else 4)
	if not uses_gold():
		add_loot(clip_to_cave(at, at + Vector2(-38, 18)), amount, "ore")
	elif reason == "cache":
		add_loot(clip_to_cave(at, at + Vector2(-38, 18)), amount, "coin", 3)
	if reason == "boss":
		var available = Catalog.CONTRACTS.keys().filter(func(id):
			return not contracts.has(id) and not reserve.any(func(item): return item.id == id) and not gear_drops.any(func(item): return item.id == id))
		if not available.is_empty():
			_drop_gear(clip_to_cave(at, at + Vector2(68, 24)), available[loot_rng.randi_range(0, available.size() - 1)])
	if stage >= 2 and reason in ["elite", "boss"] and lv("plague_fused") > 0 and not split_pools_unlocked:
		if not reserve.any(func(item): return item.id == "split_pools") and not gear_drops.any(func(item): return item.id == "split_pools"):
			_drop_gear(clip_to_cave(at, at + Vector2(12, -76)), "split_pools")

func _locked_by_fusion(id: String) -> bool:
	if id not in Catalog.ACTIVES: return false
	for fused in Catalog.FUSED:
		if id in Catalog.fusion_parts(fused) and (build.has(fused) or reserve.any(func(item): return item.id == fused)
				or (body != null and body.has_detached_organ(fused))):
			return true
	return false

func _update_loot(dt:float):
	var magnet = lv("magnet")
	var radius = 95 + magnet * 55 + (45 if elapsed >= 480.0 else (20 if elapsed >= 300.0 else 0))
	if expedition: radius += 35
	var pull_speed = 1.25 if elapsed >= 300.0 else 1.0
	var gold_run = uses_gold()
	for i in range(loot.size()-1,-1,-1):
		var drop:Dictionary=loot[i]
		var distance=pos.distance_to(drop.pos)
		var visibly_gold = gold_run and drop.kind == "coin"
		if visibly_gold and elapsed - float(drop.born) < COIN_PICKUP_DELAY: continue
		if drop.kind == "heal":
			drop.pull = hp > 0.0 and distance < HEAL_PICKUP_RADIUS and line_clear(pos, drop.pos)
			if not drop.pull: continue
		elif distance < radius + (_base_coin_range if visibly_gold else 0) and (not expedition or line_clear(pos, drop.pos)): drop.pull = true
		if drop.pull:drop.pos=Vector2(drop.pos).move_toward(pos,dt*(380+distance*2.2)*pull_speed)
		if pos.distance_to(drop.pos)<20:
			match drop.kind:
				"heal":
					var salve = lv("salve")
					var healing: float = drop.value * (1.0 + salve * .1)
					var previous_hp = hp
					_recover(healing)
					var show_salve = gold_run and salve > 0
					if show_salve and hp > previous_hp:
						body.parts[0]["salve_glow_until"] = elapsed + SALVE_GLOW_TIME
					_repair_organs(healing * .75 * _base_repair_scale, show_salve)
				"coin": _collect_coin(drop)
				"ore":
					currency += int(drop.value)
					if not gold_run: xp += drop.value * .75
				"xp":
					if not gold_run: xp += drop.value * (1.0 + magnet * .05)
			loot.remove_at(i)
	if coin_pickup > 0:
		emit_fx("coin_pickup", pos, Vector2.ZERO, minf(35.0, 19.0 + coin_pickup * 2.4), Color("ffda88"), .30)

func _collect_coin(drop: Dictionary):
	var amount = int(drop.value)
	currency += amount
	if uses_gold(): coin_pickup += amount

func _level_up():
	xp -= next_xp
	level += 1
	next_xp = Balance.expedition_experience_required(level) if expedition else Balance.experience_required(level)
	if not ground_loot: open_choice("level")

func open_choice(reason:String):
	if ground_loot or state in ["dead","victory"]:return
	choice_reason=reason
	refresh_choices()
	state="choice"

func refresh_choices(exclude: Array = [], retain_contract: bool = false):
	var contract: String = choices[2] if retain_contract and choices.size() == 3 and Catalog.CONTRACTS.has(choices[2]) else ""
	guaranteed_card = Catalog.matching_card(build, banished, rng, exclude, expedition)
	var power_available = power_picks < Catalog.POWER_LIMIT
	var featured = _first_partner() if choice_reason == "outpost" else ""
	if featured not in Catalog.legal(build, banished, expedition, true): featured = ""
	if choice_reason == "boss":
		choices = Catalog.boss_offer(build, banished, contracts, rng, exclude, guaranteed_card, power_available, expedition)
	else:
		choices = Catalog.offer(build, banished, rng, exclude, guaranteed_card, power_available, featured, expedition)
		if choice_reason == "level" and hp < max_hp * .5 and elapsed >= next_recovery_offer and not choices.has("feast"):
			choices[2] = "feast"
	if not contract.is_empty(): choices[2] = contract

func _first_partner() -> String:
	if Catalog.count_slots(build, "active") != 1: return ""
	for id in build:
		if id not in Catalog.ACTIVES: continue
		for key in Catalog.links_for(id):
			var pair: Array = Catalog.LINKS[key].parts
			var other: String = pair[1] if pair[0] == id else pair[0]
			if Catalog.LINKS[key].has("fusion") and not banished.has(other): return other
	return ""

func reward_rank(id: String) -> int:
	return mini(Catalog.MAX_LEVEL, lv(id) + (2 if choice_reason == "boss" else 1))

func link_requirement(recipe: String) -> LinkRequirement:
	if not expedition or body == null or not Catalog.LINKS.has(recipe): return LinkRequirement.UNAVAILABLE
	var parts: Array = Catalog.LINKS[recipe].parts
	var first_rank = lv(parts[0])
	var second_rank = lv(parts[1])
	if first_rank == 0 or second_rank == 0: return LinkRequirement.MISSING_PART
	if body.module_index(parts[1]) not in body.adjacent_part_indices(body.module_index(parts[0])):
		return LinkRequirement.ADJACENCY
	if maxi(first_rank, second_rank) < LINK_MIN_RANK: return LinkRequirement.RANK
	return LinkRequirement.READY

func link_ready(recipe: String) -> bool:
	return link_requirement(recipe) == LinkRequirement.READY

func _add_link(recipe: String):
	for id in Catalog.LINKS[recipe].parts:
		links[id] = recipe

func refresh_links():
	var old_spore: String = links.get("spore", "")
	var old_nest: String = links.get("nest", "")
	links.clear()
	if not expedition: return
	var ready = Catalog.LINKS.keys().filter(func(recipe): return recipe != preview_disabled_link and link_ready(recipe))
	for recipe in link_preferences:
		if recipe not in ready: continue
		var parts: Array = Catalog.LINKS[recipe].parts
		if not links.has(parts[0]) and not links.has(parts[1]): _add_link(recipe)
	var free = ready.filter(func(recipe):
		var parts: Array = Catalog.LINKS[recipe].parts
		return not links.has(parts[0]) and not links.has(parts[1]))
	for recipe in free:
		var parts: Array = Catalog.LINKS[recipe].parts
		if parts.all(func(id): return free.filter(func(other): return id in Catalog.LINKS[other].parts).size() == 1):
			_add_link(recipe)
	if old_spore != links.get("spore", ""): carried_spore = 0.0
	if old_nest != links.get("nest", ""): reserved_thorn = 0.0
	_refresh_auras()

func auras_for(part_id: String) -> Array:
	return _part_auras.get(part_id, [])

func _refresh_auras():
	active_auras = {}
	_part_auras.clear()
	if not uses_gold() or body == null: return
	var has_bleed_source = ["lance", "blade", "cleave", "blade_fused", "prism"].any(
		func(weapon): return lv(weapon) > 0)
	for aura in AURA_ORDER:
		var rank = lv(aura)
		if rank <= 0: continue
		for i in body.parts.size():
			var part: Dictionary = body.parts[i]
			if not _receives_aura(aura, part.id, i == 0, has_bleed_source): continue
			if not _part_auras.has(part.id): _part_auras[part.id] = []
			_part_auras[part.id].append(aura)
			active_auras[aura] = rank

func _receives_aura(aura: String, organ: String, head: bool, has_bleed_source: bool) -> bool:
	var info = Catalog.card(organ)
	var attack = head or info.get("kind", "") == "active"
	var family: String = info.get("family", "")
	var uses_plague = family == "plague" or organ == "prism"
	match aura:
		"carapace": return true
		"haste", "critical": return attack
		"vitality", "stride", "magnet": return head
		"conductor": return family == "storm" and attack or organ == "prism" or (head and lv("static") > 0)
		"hemorrhage": return attack and has_bleed_source
		"infection": return uses_plague and attack
		"mire":
			return (organ in ["pool", "plague_fused"]
				or (organ == "spore" and lv("spore") >= 3)
				or (organ == "prism" and links.get("prism", "") == "prism_orb")
				or (uses_plague and attack and (lv("mire") >= 3 or lv("infection") == 4)))
		"mark", "swarm": return family == "brood" and attack
	return false

func select_link(recipe: String) -> bool:
	if not link_ready(recipe): return false
	if preview_disabled_link == recipe: preview_disabled_link = ""
	var parts: Array = Catalog.LINKS[recipe].parts
	for other in link_preferences.keys():
		if Catalog.LINKS[other].parts.any(func(id): return id in parts): link_preferences.erase(other)
	link_preferences[recipe] = true
	refresh_links()
	return true

func can_refit() -> bool:
	return expedition and state == "paused" and (training or stage_cleared or (preview and stage == 0 and pos.length_squared() < 245.0 * 245.0))

func can_fuse(id: String) -> bool:
	if not can_refit() or not links.has(id): return false
	var recipe: String = links[id]
	return Catalog.LINKS[recipe].has("fusion") and fusion_ranks_met(recipe)

func fusion_ranks_met(recipe: String) -> bool:
	return Catalog.LINKS[recipe].parts.all(func(part): return lv(part) == Catalog.MAX_LEVEL)

func fuse(id: String) -> bool:
	if not can_fuse(id): return false
	_fuse_linked_parts(id)
	return true

func _fuse_linked_parts(id: String):
	var recipe: Dictionary = Catalog.LINKS[links[id]]
	var other: String = recipe.parts[1] if recipe.parts[0] == id else recipe.parts[0]
	var keep: int = body.module_index(id)
	var remove: int = body.module_index(other)
	var integrity = (float(body.parts[keep].hp) / body.parts[keep].max_hp
		+ float(body.parts[remove].hp) / body.parts[remove].max_hp) * .5
	body.change_organ(keep, recipe.fusion, Catalog.MAX_LEVEL)
	body.parts[keep].hp = body.parts[keep].max_hp * integrity
	body.remove_parts([remove])
	body.step_flagella(0.0)
	build.erase(id)
	build.erase(other)
	cooldown.erase(id)
	cooldown.erase(other)
	build[recipe.fusion] = Catalog.MAX_LEVEL
	refresh_links()

func split_mount(id: String) -> int:
	return find_split_mount(id) if can_refit() else -1

func find_split_mount(id: String) -> int:
	if body == null or not build.has(id) or id not in Catalog.FUSED: return -1
	if build.size() + body.detached_module_count() >= Catalog.EXPEDITION_SLOTS: return -1
	var mount: int = body.segment_index(body.module_index(id))
	if body.character_id == "centipede": return mount + 1
	var leg: int = body.spider_leg_for_mount(mount)
	if body.spider_leg_count(leg) < 4: return body.spider_mount(leg, body.spider_depth_for_mount(mount) + 1)
	return body.first_free_mount().x

func split_fusion(id: String) -> bool:
	var mount = split_mount(id)
	if mount < 1: return false
	var parts = Catalog.fusion_parts(id)
	var original: Dictionary = body.parts[body.module_index(id)]
	var integrity: float = float(original.hp) / original.max_hp
	if not body.install_module(parts[1], mount): return false
	body.change_organ(body.module_index(id), parts[0], Catalog.MAX_LEVEL)
	body.change_organ(body.module_index(parts[1]), parts[1], Catalog.MAX_LEVEL)
	for part in parts:
		var module: Dictionary = body.parts[body.module_index(part)]
		module.hp = module.max_hp * integrity
	build.erase(id)
	cooldown.erase(id)
	for part in parts: build[part] = Catalog.MAX_LEVEL
	refresh_links()
	return true

func reserve_item(index: int) -> Dictionary:
	return reserve[index] if index >= 0 and index < reserve.size() else {}

func gear_sale_value(id: String, rank: int) -> int:
	if Catalog.card(id).is_empty(): return 3
	return 20 if id in Catalog.FUSED else 2 + 2 * rank

func sell_reserve(index: int) -> int:
	var item = reserve_item(index)
	if state != "paused" or item.is_empty(): return 0
	var value = gear_sale_value(item.id, item.rank)
	currency += value
	reserve.remove_at(index)
	return value

func reserve_error(index: int, mount: int, replacing: bool) -> String:
	var item = reserve_item(index)
	if not ground_loot or state != "paused" or item.is_empty() or body == null: return "请选择待装体节。"
	var id: String = item.id
	var info = Catalog.card(id)
	if info.is_empty(): return "请在待装栏选中它，再使用。"
	if body.has_detached_organ(id): return "这节还在断开的身体上，可绕回接回。"
	if _locked_by_fusion(id): return "该体节已用于二合，可以出售，或拆开二合成品。"
	var installed: int = body.module_index(id)
	var target: int = body.part_at(mount) if replacing else -1
	if id in Catalog.FUSED:
		for original in Catalog.fusion_parts(id):
			if build.has(original) and (target <= 0 or body.parts[target].id != original):
				return "请先卸下仍在使用的原件。"
	if installed > 0:
		if target != installed: return "已有同名体节。拖到它上面升阶。"
		return "已到四阶，可以出售这件材料。" if lv(id) >= Catalog.MAX_LEVEL else ""
	if replacing:
		if target <= 0: return "请选择要换下的体节。"
	else:
		if build.size() + body.detached_module_count() >= Catalog.EXPEDITION_SLOTS:
			if body.detached_module_count() > 0: return "挂点已满，含可接回的断节。"
			return "体节已装满，拖到要换下的体节上。"
		if not body.can_mount(mount): return "请选择有效的空挂点。"
	return ""

func mount_reserve(index: int, mount: int, replacing: bool) -> bool:
	if not reserve_error(index, mount, replacing).is_empty(): return false
	var item = reserve[index]
	var id: String = item.id
	var rank: int = item.rank
	var old_rank = lv(id)
	if replacing:
		var slot: int = body.part_at(mount)
		var previous: String = body.parts[slot].id
		if previous == id:
			rank = mini(Catalog.MAX_LEVEL, maxi(rank, old_rank + 1))
			body.change_organ(slot, id, rank)
			reserve.remove_at(index)
		else:
			var removed: Dictionary = body.parts[slot]
			reserve[index] = {"id": previous, "rank": lv(previous), "integrity": float(removed.hp) / removed.max_hp}
			body.change_organ(slot, id, rank)
			body.parts[slot].hp = body.parts[slot].max_hp * float(item.get("integrity", 1.0))
			build.erase(previous)
			cooldown.erase(previous)
	else:
		if not body.install_module(id, mount): return false
		var slot: int = body.module_index(id)
		body.change_organ(slot, id, rank)
		body.parts[slot].hp = body.parts[slot].max_hp * float(item.get("integrity", 1.0))
		reserve.remove_at(index)
	build[id] = rank
	_update_max_health()
	if id == "vitality": _recover(12.0 * (rank - old_rank))
	refresh_links()
	return true

func organ_upgrade_cost(id: String, at_shop: bool = false) -> int:
	var rank = lv(id)
	if rank < 1 or rank >= Catalog.MAX_LEVEL: return 0
	var price: int = (GOLD_UPGRADE_COSTS if uses_gold() else ORGAN_UPGRADE_COSTS)[rank - 1]
	return roundi(price * .70) if at_shop else price

func upgrade_with_currency(id: String, at_shop: bool = false) -> bool:
	var cost = organ_upgrade_cost(id, at_shop)
	if not ground_loot or state != "paused" or cost == 0 or currency < cost: return false
	if at_shop and (shop_upgrade_used or shop_in_reach() == Vector2.INF): return false
	if not equip_card(id, lv(id) + 1): return false
	currency -= cost
	if at_shop: shop_upgrade_used = true
	return true

func reserve_usable(index: int) -> bool:
	var item = reserve_item(index)
	if item.is_empty(): return false
	if item.id == "split_pools": return lv("plague_fused") > 0 and not split_pools_unlocked
	return Catalog.CONTRACTS.has(item.id) and not contracts.has(item.id)

func use_reserve(index: int) -> bool:
	if state != "paused" or not reserve_usable(index): return false
	var id: String = reserve[index].id
	if id == "split_pools":
		split_pools_unlocked = true
		split_pools = true
	else:
		_apply_contract(id)
	reserve.remove_at(index)
	return true

func _apply_contract(id: String):
	contracts[id] = true
	if id == "vow_glass": power *= 1.45
	if id in ["vow_glass", "vow_hunt"]: _update_max_health()
	announce("契约生效 · " + Catalog.name_of(id), 3)

func toggle_split_pools() -> bool:
	if state != "paused" or lv("plague_fused") == 0 or not split_pools_unlocked: return false
	split_pools = not split_pools
	return true

func equip_card(id: String, rank: int) -> bool:
	if not Catalog.CARDS.has(id) or rank <= lv(id) or rank > Catalog.MAX_LEVEL: return false
	if id not in Catalog.legal(build, banished, expedition): return false
	if body != null:
		if not build.has(id):
			if body.has_detached_organ(id) or _locked_by_fusion(id): return false
			if expedition and build.size() + body.detached_module_count() >= Catalog.EXPEDITION_SLOTS: return false
			var mount: int = body.first_free_mount().x
			if expedition and id in Catalog.ACTIVES:
				var recipes = Catalog.links_for(id)
				for recipe in recipes:
					var parts: Array = Catalog.LINKS[recipe].parts
					var partner: String = parts[1] if parts[0] == id else parts[0]
					var other: int = body.module_index(partner)
					if other <= 0 or links.has(partner): continue
					var occupied: int = body.segment_index(other)
					if body.character_id == "centipede":
						mount = occupied + 1
						break
					var leg: int = body.spider_leg_for_mount(occupied)
					if body.spider_leg_count(leg) >= 4: continue
					mount = body.spider_mount(leg, body.spider_depth_for_mount(occupied) + 1)
					break
			if not body.install_module(id, mount): return false
		var index: int = body.module_index(id)
		body.parts[index].fusion_level = rank
		body.refresh_upgrades()
		body.step_flagella(0.0)
	var gain = rank - lv(id)
	build[id] = rank
	refresh_links()
	if id == "vitality":
		_update_max_health()
		_recover(12.0 * gain)
	return true

func _update_max_health():
	max_hp = (STARTING_HEALTH + _base_health_bonus + lv("vitality") * 18.0)
	max_hp *= (.75 if contracts.has("vow_glass") else 1.0) * (.8 if contracts.has("vow_hunt") else 1.0)
	hp = minf(hp, max_hp)

func sale_value(id: String) -> int:
	return gear_sale_value(id, lv(id)) if build.has(id) else 0

func sell_module(id: String) -> int:
	if state != "paused" or body == null or not build.has(id): return 0
	var index: int = body.module_index(id)
	if index <= 0: return 0
	var value = sale_value(id)
	body.remove_parts([index])
	body.step_flagella(0.0)
	build.erase(id)
	cooldown.erase(id)
	if id == "vitality": _update_max_health()
	currency += value
	refresh_links()
	return value

func requires_replacement(id: String) -> bool:
	return expedition and choice_reason != MYSTERY_DROP and Catalog.CARDS.has(id) and not build.has(id) and build.size() >= Catalog.EXPEDITION_SLOTS

func choose(index:int, replace: String = "")->bool:
	if state!="choice" or index<0 or index>=choices.size():return false
	var id:String=choices[index]
	var old_tier=0
	if choice_reason == MYSTERY_DROP and Catalog.CARDS.has(id):
		if reserve.size() < RESERVE_CAPACITY:
			reserve.append({"id": id, "rank": 1})
		else:
			_drop_gear(pos, id)
		if not mystery_source.is_empty(): _record_first_organ(mystery_source, id)
	elif Catalog.CONTRACTS.has(id):
		if contracts.has(id):return false
		_apply_contract(id)
	elif not Catalog.card(id).is_empty():
		var family:String=Catalog.card(id).family
		old_tier=tier(family)
		if id == guaranteed_card and lv(id) == Catalog.MAX_LEVEL:
			currency += sale_value(id)
		else:
			var rank = reward_rank(id)
			if requires_replacement(id):
				if body == null or not build.has(replace): return false
				if id not in Catalog.legal(build, banished, expedition, true): return false
				var mount: int = body.module_index(replace)
				if mount <= 0: return false
				currency += sale_value(replace)
				body.change_organ(mount, id, rank)
				build.erase(replace)
				cooldown.erase(replace)
				build[id] = rank
				if replace == "vitality" or id == "vitality": _update_max_health()
				if id == "vitality": _recover(12.0 * rank)
				refresh_links()
			elif not equip_card(id, rank): return false
			if family in Catalog.FAMILIES and tier(family)>old_tier:announce(Catalog.NAMES[family]+" · "+Catalog.milestone(family,tier(family)),4)
	elif id == "power":
		if power_picks >= Catalog.POWER_LIMIT: return false
		var previous_bonus = 1.0 + Catalog.POWER_STEP * power_picks
		power_picks += 1
		power *= (1.0 + Catalog.POWER_STEP * power_picks) / previous_bonus
	elif id == "ore": currency += REROLL_ORE_COST
	elif id == "feast":
		_recover(max_hp * .20)
		if choice_reason == MYSTERY_DROP: _repair_organs(12.0)
		next_recovery_offer = elapsed + RECOVERY_OFFER_INTERVAL
	elif id=="refresh":
		for drop in loot:
			if drop.kind == "xp": drop.pull = true
	metric.picked.append(id)
	_finish_choice()
	return true

func _finish_choice():
	choices.clear()
	guaranteed_card = ""
	mystery_source = ""
	if expedition:
		if choice_reason == "opening": announce("整备巢 · 按 Tab 查看铁颚洞穴", 5.0)
		elif choice_reason == "boss" and not final_boss_defeated: announce("首领击破 · 按 E 整备，前往下一关出口", 6.0)
	state = "victory" if final_boss_defeated and choice_reason == "boss" and not endless else "running"

func continue_endless() -> bool:
	if state != "victory": return false
	endless = true
	if expedition:
		next_elite = elapsed + 45.0
		boss_index = Boss.SCHEDULE.size()
	next_endless_boss = elapsed + 100.0
	_recover(max_hp * .25)
	state = "running"
	return true

func can_reroll() -> bool:
	return state == "choice" and choice_reason != MYSTERY_DROP and (rerolls > 0 or currency >= REROLL_ORE_COST)

func reroll()->bool:
	if not can_reroll():return false
	if rerolls > 0: rerolls -= 1
	else: currency -= REROLL_ORE_COST
	refresh_choices(choices)
	return true

func skip()->bool:
	if state!="choice" or skips<=0 or choice_reason in ["opening", MYSTERY_DROP]:return false
	skips -= 1
	_finish_choice()
	return true

func banish(index:int)->bool:
	if state!="choice" or choice_reason == MYSTERY_DROP or banishes<=0 or index<0 or index>=choices.size():return false
	var id:String=choices[index]
	if id == guaranteed_card or build.has(id) or (not Catalog.CARDS.has(id) and not Catalog.CONTRACTS.has(id)):return false
	banishes-=1;banished[id]=true
	refresh_choices()
	return true

func _recover(amount: float):
	if hp > 0.0: hp = minf(max_hp, hp + amount)

func _organs_need_repair(fraction: float = 1.0) -> bool:
	if not body_takes_damage(): return false
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		if 0.0 < part.hp and part.hp < part.max_hp * fraction - .01: return true
	return false

func _repair_organs(amount: float, show_salve: bool = false):
	if not body_takes_damage() or hp <= 0.0: return
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		if part.hp <= 0.0: continue
		var previous_hp: float = part.hp
		part.hp = minf(part.max_hp, previous_hp + amount)
		if show_salve and part.hp > previous_hp:
			part["salve_glow_until"] = elapsed + SALVE_GLOW_TIME

func body_takes_damage() -> bool:
	return body != null and uses_gold()

func _damage_taken_scale() -> float:
	return (1.0 - lv("carapace") * .04) * _base_damage_scale

func _hurt_organ(part: Dictionary, amount: float) -> bool:
	if part.hp <= 0.0 or elapsed < maxf(body_dodge_until, part.get("hurt_until", 0.0)): return false
	var damage = minf(amount * .80, part.max_hp * .70) * _damage_taken_scale()
	part.hp = maxf(0.0, part.hp - damage)
	part.hurt_until = elapsed + ORGAN_HIT_GRACE
	emit_fx("impact", part.position, Vector2.ZERO, 23.0, Color("ff8177"), .22)
	return true

func _check_organ_contacts():
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		if part.hp <= 0.0 or elapsed < float(part.get("hurt_until", 0.0)): continue
		var at: Vector2 = part.position
		for enemy in nearby(at, ORGAN_HIT_RADIUS, MAX_TARGET_RADIUS):
			if enemy.get("emerging", 0.0) > 0.0 or enemy.get("burrowed", false) or enemy.get("charge", 0.0) > 0.0: continue
			if enemy.has("plates") and enemy.recover > 0.0: continue
			if not line_clear(enemy.pos, at): continue
			_hurt_organ(part, enemy.damage * (.45 if enemy.has("plates") else 1.0))
			break

func _inside_strike(at: Vector2, center: Vector2, radius: float, inner: float, axis: Vector2, margin: float) -> bool:
	var offset = at - center
	var distance = offset.length()
	return (distance < radius + margin and (inner <= 0.0 or distance > inner - margin)
		and (axis.is_zero_approx() or axis.dot(offset.normalized()) >= Boss.SWEEP_DOT) and line_clear(center, at))

func hurt_area(center: Vector2, radius: float, amount: float, inner: float = 0.0,
		axis: Vector2 = Vector2.ZERO, head_margin: float = 13.0):
	if _inside_strike(pos, center, radius, inner, axis, head_margin): hurt(amount)
	if not body_takes_damage(): return
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		if part.hp > 0.0 and _inside_strike(part.position, center, radius, inner, axis, ORGAN_HIT_RADIUS):
			_hurt_organ(part, amount * .85)

func hurt_organs_along(start: Vector2, finish: Vector2, radius: float, amount: float, hits: Dictionary):
	if not body_takes_damage(): return
	var reach = pow(radius + 7.0, 2.0)
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		if part.hp <= 0.0 or hits.has(part.feedback_uid): continue
		var at: Vector2 = part.position
		var closest = Geometry2D.get_closest_point_to_segment(at, start, finish)
		if closest.distance_squared_to(at) < reach and line_clear(closest, at) and _hurt_organ(part, amount):
			hits[part.feedback_uid] = true

func _sever_destroyed_organs():
	var broken: Array = []
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		if part.hp > 0.0: continue
		broken.append(i)
		emit_fx("burst", part.position, Vector2.ZERO, 45.0, Color("ff916b"), .45)
	if broken.is_empty(): return
	var detached: int = body.detached_module_count()
	body.remove_destroyed_parts(broken)
	_sync_attached_organs()
	announce("体节断裂 · 绕回可接回后段" if body.detached_module_count() > detached else "体节已损毁", 3.0)

func _sync_attached_organs():
	var attached = {}
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		attached[part.id] = int(part.get("fusion_level", 1))
	for id in build:
		if not attached.has(id) and not body.has_detached_organ(id): cooldown.erase(id)
	build = attached
	_family_points.clear()
	_update_max_health()
	refresh_links()

func hurt(amount:float):
	if training or state!="running" or invulnerable>0 or hp<=0:return
	var taken = minf(amount, max_hp * .65) * _damage_taken_scale()
	hp-=taken;damage_taken+=taken;invulnerable=.65;hit_flash=.18
	last_damage_at = elapsed
	emit_fx("impact",pos,Vector2.ZERO,35,Color("ff5475"),.3)

func warn(kind:String, at:Vector2, end:Vector2, radius:float, delay:float, owner_id:int, inner:float=0, count:int=0):
	if kind == "pool": at = clip_to_cave(pos, at)
	if expedition and kind == "charge":
		var owner = actor_by_id(owner_id)
		if not owner.is_empty(): radius = Boss.charge_radius(owner)
	var show_warning = not expedition or kind != "shot" or count > 1
	warnings.append({"kind":kind,"pos":at,"end":end,"radius":radius,"left":delay,"total":delay,
		"owner":owner_id,"inner":inner,"count":count,"show_warning":show_warning})
	metric.boss_patterns[kind]=int(metric.boss_patterns.get(kind,0))+1

func _update_warnings(dt:float):
	for i in range(warnings.size()-1,-1,-1):
		var warning:Dictionary=warnings[i]
		warning.left-=dt
		var owner=actor_by_id(warning.owner)
		if owner.is_empty() or owner.hp<=0:warnings.remove_at(i);continue
		if warning.kind=="shot":warning.pos=owner.pos
		if warning.left<=0:
			warnings.remove_at(i)
			if warning.kind=="shot": _fire_shooter(warning)
			else:
				# The boss clock and warning clocks can end one tick apart.
				var last = not owner.has("plates") or not warnings.any(func(other): return other.owner == warning.owner)
				Boss.resolve(self, warning, last)

func shooter_directions(origin: Vector2, target: Vector2, count: int) -> PackedVector2Array:
	var directions = PackedVector2Array()
	var aim = _shot_direction(origin, target)
	count = maxi(1, count)
	for i in count:
		directions.append(aim.rotated((i - (count - 1) * .5) * SHOOTER_SPREAD))
	return directions

func _fire_shooter(warning: Dictionary):
	var origin: Vector2 = warning.pos
	var late = maxf(0.0, elapsed - 300.0)
	var speed = 210.0 + minf(95.0, late * .10)
	var damage = (11.0 + minf(10.0, late * .009)) * Balance.enemy_damage_scale(elapsed)
	if first_ironjaw_stage():
		speed = 255.0 if warning.count > 1 else 210.0
		damage = 8.5
	for direction in shooter_directions(origin, warning.end, warning.count):
		hostile_shot(origin, direction * speed, damage)

func spawn_nest(at:Vector2):
	uid += 1
	nests.append({"uid":uid,"kind":"nest","pos":at,"radius":NEST_HIT_RADIUS,"hp":38.0,"left":4.0,"total":4.0})
	emit_fx("ring",at,Vector2.ZERO,42,Catalog.COLORS.brood,.5)

func _update_nests(dt:float):
	for i in range(nests.size()-1,-1,-1):
		var core:Dictionary=nests[i]
		core.left-=dt
		if core.hp<=0:
			if not uses_gold(): add_loot(core.pos, 4, "xp")
			emit_fx("burst",core.pos,Vector2.ZERO,42,Catalog.COLORS.brood,.3);nests.remove_at(i)
		elif core.left<=0:
			if first_ironjaw_stage(): _hatch_ironjaw_brood(core.pos)
			else:
				for n in 7:
					if enemies.size()<MAX_ENEMIES:spawn_enemy("runner")
				for n in 8:hostile_shot(core.pos,Vector2.from_angle(n*TAU/8)*135,12)
			emit_fx("burst",core.pos,Vector2.ZERO,55,Color("ff617c"),.4);nests.remove_at(i)

func _hatch_ironjaw_brood(at: Vector2):
	var brood_count = 0
	for enemy in enemies:
		if enemy.get("boss_brood", false) and enemy.hp > 0.0: brood_count += 1
	for i in mini(3, maxi(0, 12 - brood_count)):
		var spawn_at = clip_to_cave(at, at + Vector2.from_angle(i * TAU / 3.0) * 36.0, 13.0)
		if cave.wall_blocked(spawn_at, 13.0): continue
		var enemy = spawn_enemy("runner", false, 0.0, true, spawn_at)
		enemy.hp = 24.0
		enemy.max_hp = 24.0
		enemy.damage = 5.0
		enemy.boss_brood = true

func emit_fx(kind:String, at:Vector2, end:Vector2, radius:float, color:Color, life:float):
	effects.append({"kind":kind,"pos":at,"end":end,"radius":radius,"color":color,"life":life,"total":life})
