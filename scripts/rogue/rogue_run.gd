extends RefCounted
signal enemy_defeated(enemy: Dictionary)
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
const ThornFlight = preload("res://scripts/rogue/rogue_thorn_flight.gd")
const ChainArc = preload("res://scripts/rogue/rogue_chain_arc.gd")
const BaseProgress = preload("res://scripts/rogue/rogue_base_progress.gd")
const ElementalWeapons = preload("res://scripts/rogue/rogue_elemental_weapons.gd")
const BranchWeapons = preload("res://scripts/rogue/rogue_branch_weapons.gd")
enum LinkRequirement { READY, MISSING_PART, ADJACENCY, RANK, UNAVAILABLE }
enum HitMatchup { NORMAL, COUNTER, RESISTED, IMMUNE, CRYSTAL_ARMOR }
enum MineHitStyle { NORMAL, FRONT, FLANK, VOLATILE }
const LINK_MIN_RANK = 2
const ASSEMBLY_FLASH_TIME = 1.08

const CELL=88.0
const MAX_ENEMIES=650
const REROLL_ORE_COST = 8
const RESERVE_CAPACITY = 10
const LEGACY_RESERVE_CAPACITY = 4
const ORGAN_PICKUP_RADIUS = 58.0
const AUTO_ASSEMBLY_DELAY = .88
const FIRST_GATE_REACH = 360.0
const PORTAL_RADIUS = 46.0
const PORTAL_OPEN_DELAY = 1.05
const STAGE_CHECKPOINT_VERSION = 1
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
const FIRST_WEAPON_GROUPS = [
	["pool", "nest", "spore"], ["orb", "blade", "hunter", "flare_claw", "gel_lash", "tide_sickle",
		"shale_pit", "basalt_guard", "roving_eye", "slipstream", "vigil_mine", "sanctuary", "shade_nest", "rattle_chain"],
	["lance", "chain", "shell", "prism", "ember_helix", "cinder_ray", "magma_lob", "pressure_wave", "gel_glob",
		"fault_spines", "stone_roller", "hook_gust", "pinch_kites", "sun_lance", "mirror_ray", "halochakram", "wraith_hook", "ossuary_mark"]
]
const FIRST_REWARD_COINS = 4
const ORGAN_UPGRADE_COSTS = [6, 10, 15, 20, 25, 30, 36, 42, 48]
const GOLD_UPGRADE_COSTS = [6, 16, 30, 36, 44, 53, 63, 74, 86]
const SHOP_REACH = 144.0
const SHOP_HEAL_PRICE = 5
const SHOP_HEAL_FRACTION = .35
const ORDINARY_COIN_INTERVAL = 4
const SWARM_COIN_LIMIT = 8
const COIN_PICKUP_DELAY = .28
const COIN_FLIGHT_TIME = .38
const GUARD_START = 85.0
const HEAL_PICKUP_RADIUS = 60.0
const HEAL_DROP_INTERVAL = 26.0
const RECOVERY_FLASH_TIME = .67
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
const CAMPAIGN_CHAPTER_ENEMY_HEALTH = [1.0, 2.8, 3.15, 9.5]
const TYRANT_CHAPTER_ENEMY_HEALTH = 3.47
const ENEMY_TYPES = {
	"grunt": {"hp": 20.0, "speed": 78.0, "radius": 15.0, "damage": 9.0, "species": "grub"},
	"runner": {"hp": 14.0, "speed": 144.0, "radius": 15.0, "damage": 9.0, "species": "mantis"},
	"shooter": {"hp": 27.0, "speed": 66.0, "radius": 15.0, "damage": 9.0, "species": "moth"},
	"elite": {"hp": 170.0, "speed": 68.0, "radius": 24.0, "damage": 18.0, "species": "beetle"},
	"guard": {"hp": 138.0, "speed": 85.0, "radius": 22.0, "damage": 14.0, "species": "beetle"},
}
const HEAD_VOLLEYS = [Vector2i(1, 0), Vector2i(3, 0), Vector2i(3, 2), Vector2i(5, 2)]
const WEAPON_TARGET_RANGE := {"nest":750.0, "lance":650.0, "shell":600.0, "pool":650.0}
const HEAD_INTERVALS = [.64, .61, .59, .56]
const HEAD_PIERCE = [0, 0, 1, 1]
const HEAD_DAMAGE = [1.0, .72, .56, .45]
const HEAD_BUILD_DAMAGE_BONUS = [.35, .70, 1.4, 4.0]
const HEAD_TRAILS = [26.0, 37.0, 49.0, 62.0]
const HEAD_SCALES = [.74, .83, .93, 1.04]
const PROJECTILE_SCALES = [1.0, 1.04, 1.08, 1.12]
const SHOT_WEAPONS = {
	"core": "neutral", "arc": "chain", "relay_arc": "chain", "shell": "shell", "bone_drill": "shell",
	"lance": "lance", "thorn": "nest", "echo": "nest", "hunter": "hunter", "spore": "spore", "acid": "pool",
	"prism_arc": "prism", "prism_spore": "prism", "prism_needle": "prism", "prism_bolt": "prism",
}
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
const WARD_SPIN = 1.24
const BLADE_TURN_PER_SWEEP = .63
const BLADE_REST_RADIUS = 40.0
const PRISM_FAMILIES = ["storm", "blade", "plague"]
const HOMING_RETARGET_INTERVAL = .10
const DAMAGE_NUMBER_LIFETIME = .60
const GROVE_ARMOR_POP_TIME = .90
const MAX_DAMAGE_NUMBERS = 128
const DAMAGE_NUMBER_OFFSETS = [Vector2.ZERO, Vector2(-38, -26), Vector2(37, 7), Vector2(35, -15), Vector2(0, -35)]
const HIT_REACTION_TIMES = [.10, .18, .052, .034, .052]
const MAX_SMOKE_PUFFS = 400
const MAX_IMPACT_TRAILS = 192
const MAX_HIT_EFFECTS = 96
const IMPACT_TRAIL_TIME = .14
const MAX_TARGET_RADIUS = 66.0
const ORGAN_HIT_RADIUS = 17.0
const ORGAN_HIT_GRACE = .50
const ORGAN_LOSS_WINDOW = .5
const ORGAN_LOSS_SPAWN_DELAY = 4.0
const STARTING_HEALTH = 100.0
const ARC_SPEED = 1400.0
const HUNTER_SPEED = 960.0
const HUNTER_ESCORT_SPEED = 720.0
const HUNTER_RETURN_SPEED = 940.0
const ACID_SPEED = 550.0
const NEST_HIT_RADIUS = 30.0
const HATCHERY_EGG_WAKE_RADIUS = 176.0
const HATCHERY_EGG_HATCH_TIME = 5.5
const HATCHERY_CLUTCH_HATCH_TIME = 3.25
const HATCHERY_FIRST_CLUTCH_TIME = 5.0
const HATCHERY_WATCHED_HATCH_TIME = 5.75
const HATCHERY_WEAVE_TIME = .72
const HATCHERY_WEB_WINDUP = .86
const HATCHERY_WEB_LIFE = 2.5
const HATCHERY_WEB_RADIUS = 21.0
const HATCHERY_FIELD_KIT = "hatchery_field_kit"
const GROVE_SHELL_BACK_DOT = -.24
const GROVE_RAM_CHIP_SECONDS = 6.0
const GROVE_RAM_CHIP_BURST = .12
const GROVE_RAM_SHELL_FALL = .42
const GROVE_RAM_STAGGER = .88
const GROVE_RAM_FALL = 1.45
const GROVE_ARMOR_GUIDE_TIME = 8.0
const HATCHERY_DAMAGE_SCALE = .70
const HATCHERY_PACK_DAMAGE_SCALE = .51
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
var recovery_picked = false
var hatched_egg = Vector2.INF
var hatchery_web_slowed = false
var state="running"
var pos=Vector2.ZERO
var facing=Vector2.RIGHT
var view=Vector2(1440,900)
var view_center = Vector2.INF
var head_aim = Vector2.ZERO
var target_only_fire := false
var combat_overhaul := false
var combat_actions
var tactics
var head_weapon_angle = 0.0
var elapsed=0.0
var hp = STARTING_HEALTH
var max_hp = STARTING_HEALTH
var _base_wallet: BaseProgress
var _base_health_bonus = 0
var _base_damage_scale = 1.0
var _base_dash_distance = 1.0
var _base_coin_range = 0
var _base_repair_scale = 1.0
var level=1
var xp=0.0
var next_xp = Balance.experience_required(1)
var kills=0
var damage_done=0.0
var damage_taken=0.0
var build:Dictionary={}
var weapon_level_cap: int:
	get: return max_combat_rank() * levels_per_combat_rank()
var campaign_armory = false
var replaying_chapter := false
var chapter_trial := false
var stash: Array[Dictionary] = []
var field_kit_rank = 1
var hatchery_third_weapon = ""
var _acquired_organ_ranks: Dictionary = {}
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
var next_repair_drop = 0.0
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
var dash_axis=Vector2.RIGHT
var invulnerable=0.0
var hit_flash=0.0
var player_hitstop_until := -INF
var player_hitstop_total := 0.0
var player_impact_ready := -INF
var player_white_until := -INF
var _hitstop_dash_waiting := false
var orbit_clock=0.0
var announcement=""
var _announcement_message := ""
var _announcement_values: Array = []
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
var auto_assembly_enabled = true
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
var training_pack: Array = SkillRange.PACK
var training_head = false
var training_head_stage = -1
var practice_respawns: Array[Dictionary] = []
var stage = 0
var stage_started_at = 0.0
var campaign_intensity = 0
var stage_clear_report: Dictionary = {}
var stage_room = Vector2.ZERO
var stage_exit = Vector2.ZERO
var stage_cleared = false
var grove_enemy_element = "earth"
var grove_counter_weapons: Array = []
var grove_counter_demonstrated = false
var grove_hit_guide_until = -INF
var grove_counter_hit_text = ""
var grove_counter_hit_values: Array = []
var grove_dialogue_shown = false
var _grove_dialogue_target: Dictionary = {}
var _next_grove_armor_pop = -INF
var portal_opens_at = INF
var portal_armed = false
var stage_waves: Dictionary = {}
var defeated_side_bosses: Dictionary = {}
var first_gear_sources: Dictionary = {}
var first_gear_copies: Dictionary = {}
var first_support_organ = ""
var first_weapons: Array[String] = []
var next_first_common_organ_at = 0.0
var ordinary_coin_kills = 0
var swarm_coin_kills = 0
var swarm_coins_dropped = 0
var departed_merchants := {}
var campaign_swarm: IronjawSwarm
var crowd_density := 1.0
var elite_health_multiplier := 1.0
var crowd_avoidance
var drill_combat
var boss_available_at = 0.0
var last_organ_loss_at = -INF
var _reinforcements_resume_at = 0.0
var links: Dictionary = {}
var active_auras: Dictionary = {}
var _part_auras: Dictionary = {}
var link_preferences: Dictionary = {}
var link_events: Dictionary = {}
var link_feedback: Dictionary = {}
var assembly_flash_started_at: Dictionary[String, float] = {}
var combo_serial = 0
var combo_contacts: Dictionary = {}
var lance_axis = Vector2.RIGHT
var base_refit = false
var traps: Array = []
var cleave_bites: Array[Dictionary] = []
var carried_spore = 0.0
var reserved_thorn = 0.0
var fused_hunter_turn = 0
var hit_effects: Array[Dictionary] = []
var pool_motion_step = 0.0
var elemental_channels: Dictionary = {}
var casting_part: Dictionary = {}
var weapon_owners: Dictionary = {}
var _loose_branches := BranchWeapons.new()
var branch_weapons: BranchWeapons:
	get: return casting_part.get("branch_state", _loose_branches)

func branch_systems() -> Array:
	var systems := [_loose_branches]
	for part: Dictionary in weapon_owners.values():
		if part.has("branch_state"): systems.append(part.branch_state)
	return systems

var convoy_attacks := false
var flagellum: Dictionary = {}
var flagellum_snap_at = Vector2.INF

func start(seed_value: int, character: String = "centipede", in_cave: bool = true, source = null,
		play_expedition: bool = false, practice: bool = false, base: BaseProgress = null):
	_seed_run(seed_value)
	_clear_hitstop()
	_acquired_organ_ranks.clear()
	training = practice and in_cave
	expedition = (play_expedition or training) and in_cave
	ground_loot = expedition
	if in_cave:
		cave = SkillRange.new() if training else (_create_expedition_cave() if expedition else Cave.new())
		cave.reset_cave(true, seed_value + (stage * 709 if expedition else 0))
		body = Body.new(character, cave, Source.new() if source == null else source)
	if training:
		preview = true
		return
	if expedition:
		_base_wallet = base
		campaign_swarm = _create_campaign_swarm()
		if stage == 0:
			stage_room = Ironjaw.world(Ironjaw.ARENA)
			stage_exit = Ironjaw.world(Ironjaw.EXIT)
			body.sealed_x = Ironjaw.world(Ironjaw.GATE).x - body.collision_radius(0)
		else:
			_set_later_stage_locations()
		if cave.first_layout:
			starter_organ = "hunter"
		else:
			var starters = Catalog.ACTIVES.filter(func(id): return not links_for_weapon(id).is_empty()) if campaign_armory else Catalog.ACTIVES
			starter_organ = starters[loot_rng.randi_range(0, starters.size() - 1)]
		first_support_organ = FIRST_SUPPORT_ORGANS[loot_rng.randi_range(0, FIRST_SUPPORT_ORGANS.size() - 1)]
		var starting_rank = 1
		if base != null:
			_apply_base_upgrades(base)
			if base.selected_starter in base.specializations:
				starter_organ = base.selected_starter
				starting_rank = BaseProgress.STARTER_RANK
		_plan_first_weapons()
		if not campaign_armory or stage not in [Ironjaw.GROVE_STAGE, Ironjaw.TYRANT_STAGE]:
			if campaign_armory and stage == Ironjaw.HATCHERY_STAGE: starting_rank = LINK_MIN_RANK
			_drop_first_organ(Vector2(102, 0), "starter", starting_rank)
		if not campaign_armory: _setup_chapter()
		announce("靠近拾取起手体节", 7.0)
		return
	announce("击杀或挖矿积累经验 · 首次升级获得攻击器官", 4.0)

func deploy(seed_value: int, character: String, source, base: BaseProgress, chapter: int, intensity: int, loadout: Dictionary) -> bool:
	if character not in ["centipede", "spider"] or (character == "spider" and (base == null or not base.spider_unlocked)): return false
	campaign_armory = true
	stage = chapter
	campaign_intensity = intensity
	start(seed_value, character, true, source, true, false, base)
	if not loadout.is_empty():
		if not _restore_loadout(loadout, true): return false
		for id in build: _record_acquired_organ(id, build[id])
		for item in reserve: _record_acquired_organ(item.id, item.rank)
		_update_max_health()
		hp = max_hp
		if not _needs_weapon_drop():
			gear_drops.clear()
			first_gear_sources.clear()
			first_gear_copies.clear()
			var mounted = build.keys().filter(func(id): return id in Catalog.ACTIVES)
			if not mounted.is_empty():
				starter_organ = mounted[0]
				_plan_first_weapons()
	_setup_chapter()
	if gear_drops.is_empty() and not is_tyrant_stage() and grove_counter_weapons.is_empty():
		announce("第 %d 关 · %s", 5.0, [stage + 1, Boss.TITLES[stage]])
	return true

func prepare_base_refit(character: String, source, base: BaseProgress, loadout: Dictionary, chapter: int = 0) -> bool:
	base_refit = true
	campaign_armory = true
	stage = chapter
	expedition = true
	ground_loot = true
	state = "paused"
	cave = Ironjaw.new()
	body = Body.new(character, cave, source)
	if not loadout.is_empty() and not _restore_loadout(loadout, true): return false
	_apply_base_upgrades(base)
	currency = base.gold
	return true

func _seed_run(seed_value: int):
	rng.seed = seed_value
	loot_rng.seed = seed_value ^ 0x4306AFD
	prism_rng.seed = seed_value ^ 0x51A7E23

func _apply_base_upgrades(base: BaseProgress):
	_base_health_bonus = base.upgrade_value("health")
	_base_damage_scale = 1.0 - base.upgrade_value("defense") / 100.0
	_base_dash_distance = 1.0 + base.upgrade_value("dash") / 100.0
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
	var pack: Array = SkillRange.chain_pack() if formation == "pack" and preset == "chain" and not full_build else SkillRange.PACK
	replace_targets = replace_targets or training_pack != pack
	training_pack = pack
	training_formation = formation
	training_head = head_weapon or preset == "core"
	rank = clampi(rank, 1, Catalog.MAX_LEVEL)
	training_head_stage = Catalog.pattern_rank(rank) - 1 if preset == "core" else -1
	var recipe: Dictionary = Catalog.LINKS.get(preset, {})
	if full_build:
		for id in ["chain", "orb", "shell", "lance", "haste"]: equip_card(id, rank)
	elif not recipe.is_empty():
		if not linked: preview_disabled_link = preset
		for id in recipe.parts: equip_card(id, rank)
		if linked: select_link(preset)
	elif preset in Catalog.FUSED:
		var pair = Catalog.fusion_parts(preset)
		for id in pair: equip_card(id, maxi(rank, Catalog.PATTERN_LEVELS))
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
	elemental_channels.clear()
	branch_weapons.clear()
	flagellum.clear()
	flagellum_snap_at = Vector2.INF
	effects.clear()
	hit_effects.clear()
	damage_numbers.clear()
	smoke.clear()
	for enemy in enemies:
		enemy.erase("hit_effect")
		enemy.erase("damage_numbers")
		enemy.erase("element_hit")
		for status in ["poison", "bleed", "conduct", "mark", "flash"]: enemy[status] = 0.0
		for status in ["corrosion", "pool_slow", "bone_until", "blade_guard", "prism_frozen_until",
				"gel_slow_until", "cinder_until", "tide_until", "gel_until", "branch_slow_until", "branch_link"]: enemy.erase(status)
	carried_spore = 0.0
	reserved_thorn = 0.0
	lance_axis = facing
	orbit_clock = 0.0
	fused_hunter_turn = 0
	cooldown.clear()
	combo_contacts.clear()
	link_events.clear()
	link_feedback.clear()
	assembly_flash_started_at.clear()
	metric.casts.clear()

func _spawn_training_targets():
	match training_formation:
		"swarm": cave.seed_swarm(self)
		"boss": spawn_practice_target("boss", SkillRange.BOSS)
		"pack":
			for point in training_pack: spawn_practice_target("grunt", point, 480.0)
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

func lv(id: String) -> int:
	if not casting_part.is_empty() and casting_part.id == id: return int(casting_part.fusion_level)
	return int(build.get(id, 0))

func levels_per_combat_rank() -> int:
	return 1

func max_combat_rank() -> int:
	return Catalog.MAX_LEVEL

func uses_links() -> bool:
	return expedition

func uses_modern_combat() -> bool:
	return expedition

func weapon_combat_rank(level_value: int) -> int:
	return Catalog.combat_rank(level_value, levels_per_combat_rank())

func pattern_rank(id: String) -> int:
	return Catalog.pattern_rank(weapon_combat_rank(lv(id)))

func passive_strength(id: String) -> float:
	return Catalog.passive_strength(lv(id))
func tier(family: String) -> int:
	if uses_modern_combat(): return 0
	return mini(3, _points(family) / 2)

func _points(family: String) -> int:
	if not _ticking: return Catalog.points(build, family, levels_per_combat_rank())
	if not _family_points.has(family): _family_points[family] = Catalog.points(build, family, levels_per_combat_rank())
	return _family_points[family]

func actor_by_id(id:int)->Dictionary:
	for enemy in enemies:
		if enemy.uid==id:return enemy
	return {}

func announce(message: String, duration: float = 2.4, values: Array = []):
	_announcement_message = message
	_announcement_values = values
	announcement_left = duration
	refresh_announcement()

func refresh_announcement():
	announcement = ExpeditionText.format_message(_announcement_message, _announcement_values)

func _clear_hitstop() -> void:
	player_hitstop_until = -INF
	player_hitstop_total = 0.0
	player_impact_ready = -INF
	player_white_until = -INF
	_hitstop_dash_waiting = false

func player_action_delta(dt: float) -> float:
	return minf(dt, maxf(0.0, elapsed - player_hitstop_until))

func enemy_action_delta(enemy: Dictionary, dt: float) -> float:
	return minf(dt, maxf(0.0, elapsed - float(enemy.get("impact_stop_until", -INF))))

func player_pose_time() -> float:
	return elapsed - player_hitstop_total + maxf(0.0, player_hitstop_until - elapsed)

func tick(dt:float, move:Vector2, dash:bool=false, aim:Vector2=Vector2.ZERO):
	picked_gear.clear()
	gear_pickup_blocked = false
	coin_pickup = 0
	recovery_picked = false
	hatched_egg = Vector2.INF
	flagellum_snap_at = Vector2.INF
	if state!="running" or dt<=0:return
	_ticking = true
	elapsed+=dt
	var player_dt := player_action_delta(dt)
	if player_dt > 0.0: head_aim = aim
	dash = dash or _hitstop_dash_waiting
	_hitstop_dash_waiting = dash and player_dt <= 0.0
	invulnerable=maxf(0,invulnerable-dt)
	hit_flash=maxf(0,hit_flash-dt);announcement_left=maxf(0,announcement_left-dt)
	var axis=move.limit_length(1)
	var dash_started = false
	if dash and player_dt > 0.0:
		if combat_actions != null: combat_actions.start_dash()
		dash_started = true
		dash_axis=facing if axis.is_zero_approx() else axis.normalized()
		dash_left = .20
		invulnerable=maxf(invulnerable,.27)
		body_dodge_until = elapsed + .24
		metric.dash_count+=1
		_on_dash_started()
		emit_fx("dash",pos,pos-dash_axis*150,48,Color("e4e1d2"),.35)
		var static_rank := pattern_rank("static")
		if static_rank > 0:
			_cast_chain(1 + static_rank, 3 + static_rank, 17.0 + passive_strength("static") * 7.0)
		if lv("swarm")>=4:_cast_nest(8)
	if player_dt > 0.0:
		var record_dash := combat_actions != null and dash_left > 0.0
		_move_body(player_dt, axis)
		if record_dash: combat_actions.record_dash_positions()
	if cave != null: cave.begin_navigation_frame(dt)
	var vitality = passive_strength("vitality")
	if vitality >= 2 and elapsed - last_damage_at >= REGEN_DELAY:
		_recover((vitality - 1) * .15 * dt)
	var previous_stage = stage
	_update_director(dt)
	if state == "victory":
		settle_pulled_coins()
	if state == "victory" or stage != previous_stage:
		if combat_actions != null: combat_actions.clear_transient()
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
	player_dt = player_action_delta(dt)
	if player_dt > 0.0: _update_attacks(player_dt, dash_started)
	_update_shots(dt)
	_update_zones(dt)
	if not traps.is_empty(): _update_traps(dt)
	_update_warnings(dt)
	if body_takes_damage(): _sever_destroyed_organs()
	_cleanup_deaths()
	if combat_actions != null: combat_actions.update()
	_update_loot(dt)
	if ground_loot and hp > 0.0:
		_auto_assemble()
		_pickup_gear()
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
	if hp <= 0.0: _before_death()
	if hp <= 0.0:
		settle_pulled_coins()
		state = "dead"
		announce("虫潮吞没了母巢", 100)
	elif ground_loot:
		if not uses_gold():
			while xp >= next_xp: _level_up()
		if not expedition and final_boss_defeated and not endless: state = "victory"
	elif pending_rewards>0:
		pending_rewards-=1;open_choice(reward_reasons.pop_front() if not reward_reasons.is_empty() else "elite")
	elif xp>=next_xp:_level_up()
	_family_points.clear()
	_ticking = false

func has_arena_boundary() -> bool:
	return not boss.is_empty() and not boss.has("plates")

func walk_speed_factor(_axis: Vector2) -> float:
	return 1.0

func _on_dash_started():
	pass

func _before_death():
	pass

func _on_fragments_recovered():
	pass

func terrain_web_slowdown_enabled() -> bool:
	return first_ironjaw_stage() or (cave is Ironjaw and cave.hatchery_layout)

func _move_body(dt: float, axis: Vector2):
	var dashing = dash_left > 0
	var dash_speed: float = Body.DASH_SPEED * _base_dash_distance * (.85 if contracts.has("vow_overclock") else 1.0)
	hatchery_web_slowed = false
	var movement_factor = (1 + passive_strength("stride") * .1) * (.85 if contracts.has("vow_domain") else 1.0)
	if body != null and terrain_web_slowdown_enabled():
		for zone in zones:
			if dashing and zone.get("mine_web", false): continue
			var silk_at: Vector2 = zone.pos
			match zone.get("boss_hazard", ""):
				"hatchery_web": silk_at = Geometry2D.get_closest_point_to_segment(pos, zone.pos, zone.end)
				"silk":
					if not first_ironjaw_stage(): continue
				_: continue
			if pos.distance_squared_to(silk_at) < float(zone.radius) * float(zone.radius) and line_clear(silk_at, pos):
				movement_factor *= float(zone.get("slow", .72))
				hatchery_web_slowed = not dashing and zone.get("boss_hazard", "") == "hatchery_web"
				break
	if dashing:
		axis = dash_axis
		dash_left = maxf(0, dash_left - dt)
	else:
		movement_factor *= walk_speed_factor(axis)
	if body == null:
		if not axis.is_zero_approx(): facing = axis.normalized()
		pos += axis * (dash_speed if dashing else 245.0 * movement_factor) * dt
		if has_arena_boundary():
			var limit = Body.arena_head_limit(arena_radius, "centipede")
			pos = arena_center + (pos - arena_center).limit_length(limit)
		return
	body.arena_center = arena_center if has_arena_boundary() else Vector2.INF
	body.arena_radius = arena_radius
	var attached: int = body.parts.size()
	var salvaging: bool = not body.detached_fragments.is_empty()
	body.advance(dt, axis, movement_factor, dashing, dash_speed)
	pos = body.head
	facing = body.facing
	if salvaging and body.parts.size() != attached:
		_sync_attached_organs()
		auto_merge_weapons()
		_on_fragments_recovered()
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

func _currency_price(price: int) -> int:
	return price

func available_currency() -> int:
	# Checkpoints and end-of-run deposits keep only the coins carried in the cave.
	return currency + (_base_wallet.gold if _base_wallet != null else 0)

func _spend_currency(amount: int) -> bool:
	var carried = mini(currency, amount)
	var from_base = amount - carried
	if from_base > 0 and (_base_wallet == null or not _base_wallet.spend_gold(from_base)): return false
	currency -= carried
	return true

func campaign_loadout_ranks() -> Dictionary:
	var ranks = build.duplicate()
	for item in reserve:
		if Catalog.card(item.id).is_empty(): continue
		ranks[item.id] = maxi(ranks.get(item.id, 0), item.rank)
	# A fusion still represents both original organs when calculating strength.
	for fused in Catalog.FUSED:
		var rank: int = ranks.get(fused, 0)
		if rank == 0: continue
		for id in Catalog.fusion_parts(fused):
			ranks[id] = maxi(ranks.get(id, 0), rank)
		ranks.erase(fused)
	return ranks

func campaign_health_scale() -> float:
	if campaign_armory: return Balance.campaign_equipped_health_growth(build)
	return Balance.campaign_health_growth(campaign_loadout_ranks())

func reinforcements_paused() -> bool:
	return elapsed < _reinforcements_resume_at

func intensity_rules() -> Dictionary:
	return Balance.CAMPAIGN_INTENSITIES[campaign_intensity]

func acquired_organ_count() -> int:
	return _acquired_organ_ranks.size()

func _record_acquired_organ(id: String, rank: int):
	if not uses_gold(): return
	if id in Catalog.FUSED:
		for part in Catalog.fusion_parts(id): _record_acquired_organ(part, rank)
		return
	var kind: String = Catalog.card(id).get("kind", "")
	if kind not in ["active", "passive"]: return
	var previous: int = _acquired_organ_ranks.get(id, 0)
	if rank <= previous: return
	_acquired_organ_ranks[id] = rank

func has_campaign_goal() -> bool:
	return uses_gold() and not endless

func is_tyrant_stage() -> bool:
	return campaign_armory and stage == Ironjaw.TYRANT_STAGE and has_campaign_goal()

func tyrant_molt_time() -> float:
	return maxf(0.0, float(boss.get("molt_until", 0.0)) - elapsed)

func has_stage_portal() -> bool:
	return has_campaign_goal() and stage_cleared and portal_opens_at < INF

func first_gate_needs_clear() -> bool:
	return (stage == 0 and body != null and body.sealed_x < INF
		and defeated_side_bosses.is_empty() and not encounter_cleared("merge"))

func _near_first_gate() -> bool:
	return pos.distance_squared_to(Ironjaw.world(Ironjaw.GATE)) < FIRST_GATE_REACH * FIRST_GATE_REACH

func first_gate_notice() -> String:
	if first_ironjaw_stage() and first_gate_needs_clear() and _near_first_gate():
		return ExpeditionText.text("回转洞清场后开门")
	return ""

func campaign_goal_position() -> Vector2:
	if has_stage_portal(): return stage_exit
	if first_gate_needs_clear(): return Ironjaw.world(Ironjaw.MERGE)
	if stage == Ironjaw.GROVE_STAGE and body != null and body.sealed_x < INF: return Ironjaw.GROVE_WARD_HALL
	if is_tyrant_stage() and body.sealed_x < INF: return Ironjaw.TYRANT_GUARD_HALL
	return boss.pos if boss.has("plates") else stage_room

func campaign_goal_name() -> String:
	if has_stage_portal() and replaying_chapter: return ExpeditionText.text("黑洞 · 带回战利品")
	if has_stage_portal(): return ExpeditionText.text("黑洞 · 结算") if stage == 3 or chapter_trial else ExpeditionText.text("黑洞 · 下一关")
	if first_gate_needs_clear(): return ExpeditionText.text("回转洞 · 清场开门")
	return ExpeditionText.text(Boss.TITLES[stage])

func available_shops() -> PackedVector2Array:
	var positions := PackedVector2Array()
	if has_campaign_goal():
		for at in cave.shop_positions():
			if not departed_merchants.has(at): positions.append(at)
	return positions

func major_player_withdrawn() -> bool:
	if not boss.has("plates"): return false
	var margin = 190.0 if Boss.major_phase(boss) == 3 else 72.0
	return pos.distance_squared_to(arena_center) > pow(arena_radius + margin, 2.0)

func shop_in_reach() -> Vector2:
	if not boss.is_empty() and not major_player_withdrawn(): return Vector2.INF
	for at in available_shops():
		if pos.distance_squared_to(at) < SHOP_REACH * SHOP_REACH and line_clear(pos, at): return at
	return Vector2.INF

func shop_heal_price() -> int:
	return _currency_price(SHOP_HEAL_PRICE)

func can_buy_shop_heal() -> bool:
	return (state == "paused" and available_currency() >= shop_heal_price()
		and (hp < max_hp or _organs_need_repair()) and shop_in_reach() != Vector2.INF)

func buy_shop_heal() -> bool:
	if not can_buy_shop_heal() or not _spend_currency(shop_heal_price()): return false
	departed_merchants[shop_in_reach()] = true
	_recover(max_hp * SHOP_HEAL_FRACTION)
	_repair_organs(max_hp * SHOP_HEAL_FRACTION)
	return true

func enemy_capacity() -> int:
	return scaled_enemy_count(MAX_ENEMIES)

func scaled_enemy_count(amount: int) -> int:
	return roundi(amount * crowd_density)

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
	if reinforcements_paused(): return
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
	target_density = scaled_enemy_count(int(Balance.swarm_limit(elapsed) * surge))
	var rate = Balance.spawn_rate(elapsed) * surge * crowd_density
	# Cleared space refills sooner, while the time-based cap still bounds a full cave.
	if cave != null and boss.is_empty() and on_screen < 30:
		rate *= 1.0 + (1.0 - float(on_screen) / 30.0) * approach * .40
	if not boss.is_empty():
		target_density = roundi(target_density * .72)
		rate *= Balance.boss_reinforcement_fraction(elapsed)
	pressure=clampf(nearby/maxf(1,target_density)*100,0,100)
	if dt > 0.0 and elapsed <= dt: spawn_credit += 16.0 * crowd_density
	# Time sets the supply rate. Nearby arrivals count toward the density cap.
	spawn_credit = minf(maxi(0, target_density - incoming), spawn_credit + rate * dt)
	var guard_limit = 0 if elapsed < GUARD_START else mini(12, 1 + floori((elapsed - GUARD_START) / 105.0))
	if not boss.is_empty(): guard_limit = mini(guard_limit, 2)
	var remaining = mini(floori(spawn_credit), 18)
	var allow_close_lane = close_approaches < 18
	while remaining > 0 and enemies.size() < enemy_capacity():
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
	if elapsed>=next_elite and enemies.size()<enemy_capacity():
		next_elite=elapsed+68;spawn_enemy("elite");announce("裂甲精英进入洞穴",2)
	if boss.is_empty() and boss_index<Boss.SCHEDULE.size() and elapsed>=Boss.SCHEDULE[boss_index]:
		_spawn_boss(boss_index)
		boss_index += 1
	elif endless and boss.is_empty() and elapsed>=next_endless_boss:
		_spawn_boss(rng.randi_range(0,3))
		next_endless_boss = elapsed + 100.0

func _update_expedition(dt: float):
	if has_stage_portal() and boss.is_empty() and _try_stage_portal(): return
	if campaign_armory and not preview and not stage_cleared and boss.is_empty():
		for spec in Ironjaw.EXTRA_ENCOUNTERS[stage]:
			_update_room_encounter(spec, cave.map_to_world(spec.at))
	if stage == Ironjaw.HATCHERY_STAGE and has_campaign_goal():
		if not stage_cleared and boss.is_empty():
			var encounters = Ironjaw.HATCHERY_CAMPAIGN_ENCOUNTERS if cave.hatchery_layout else Ironjaw.HATCHERY_ENCOUNTERS
			for encounter in encounters:
				_update_room_encounter(encounter, encounter.at)
			if pos.distance_squared_to(stage_room) < 270.0 * 270.0 and line_clear(pos, stage_room):
				_spawn_boss(stage, stage_room)
				boss_index = stage + 1
		if campaign_swarm != null: campaign_swarm.update(self, dt)
		return
	if stage == Ironjaw.GROVE_STAGE and has_campaign_goal():
		_update_grove(dt)
		return
	if is_tyrant_stage():
		_update_tyrant_stage(dt)
		return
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
			var relay = {"id": "rest", "title": ExpeditionText.text("虫群洞"), "reach": 238.0, "radius": 223.0,
				"waves": [[9 + stage, 4, 2, 0, 0], [10 + stage, 5, 2, int(stage >= 2), 0]], "reward": "cache"}
			_update_room_encounter(relay, Ironjaw.STAGE_RESTS[stage])
		var guards = {"id": "arena", "title": "首领前厅", "reach": 285.0, "radius": 244.0, "waves": ARENA_GUARDS[stage], "reward": "cache"}
		_update_room_encounter(guards, stage_room)
	if campaign_swarm != null and not preview: campaign_swarm.update(self, dt)
	if not encounter_cleared("arena") or elapsed < boss_available_at or reinforcements_paused(): return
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
	if stage == 3 or replaying_chapter or chapter_trial: state = "victory"
	else: _enter_next_stage()
	return true

func _update_first_ironjaw(dt: float):
	if preview: return
	cave.refresh_shortcuts(body.collision_radius(0))
	var encounters = Ironjaw.FIRST_ENCOUNTERS if cave.first_layout else Ironjaw.ENCOUNTERS
	if not boss.is_empty():
		campaign_swarm.update(self, dt)
		if major_player_withdrawn():
			for encounter in encounters:
				_update_room_encounter(encounter, Ironjaw.world(encounter.at))
		return
	if body.sealed_x < INF and _near_first_gate() and not first_gate_needs_clear():
		_open_ironjaw_gate()
	for encounter in encounters:
		_update_room_encounter(encounter, Ironjaw.world(encounter.at))
	campaign_swarm.update(self, dt)
	if reinforcements_paused(): return
	for spec in cave.side_bosses():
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
	var at = Ironjaw.GROVE_GATE if stage == Ironjaw.GROVE_STAGE else Ironjaw.world(Ironjaw.GATE)
	if is_tyrant_stage(): at = Ironjaw.TYRANT_GATE
	emit_fx("ring", at, Vector2.ZERO, 71.0, Color("f6ba81"), .68)

func _update_grove(dt: float):
	if not stage_cleared and boss.is_empty():
		var encounters = Ironjaw.GROVE_CAMPAIGN_ENCOUNTERS if cave.grove_layout else Ironjaw.GROVE_ENCOUNTERS
		for encounter in encounters: _update_room_encounter(encounter, encounter.at)
		if body.sealed_x < INF:
			var gate_guard = Ironjaw.GROVE_CAMPAIGN_WARD if cave.grove_layout else Ironjaw.GROVE_WARD
			_update_room_encounter(gate_guard, Ironjaw.GROVE_WARD_HALL)
			if encounter_cleared(gate_guard.id): _open_ironjaw_gate()
		if body.sealed_x == INF and pos.distance_squared_to(stage_room) < 270.0 * 270.0 and line_clear(pos, stage_room):
			_spawn_boss(stage, stage_room)
			boss_index = stage + 1
	if campaign_swarm != null: campaign_swarm.update(self, dt)

func _update_tyrant_stage(dt: float):
	if not stage_cleared and boss.is_empty():
		for encounter in Ironjaw.TYRANT_ENCOUNTERS: _update_room_encounter(encounter, encounter.at)
		if encounter_cleared("tyrant_gate"): _open_ironjaw_gate()
		if body.sealed_x == INF and pos.distance_squared_to(stage_room) < 380.0 * 380.0 and line_clear(pos, stage_room):
			_spawn_boss(stage, stage_room)
			boss_index = stage + 1
	campaign_swarm.update(self, dt)

func _spawn_ironjaw_side_boss(spec: Dictionary, center: Vector2):
	uid += 1
	arena_center = center
	arena_radius = spec.radius
	boss = Boss.create(spec.form, center, 120.0, uid)
	boss.ironjaw_role = spec.id
	boss.title = spec.title
	boss.max_hp = spec.hp * intensity_rules().health
	boss.hp = boss.max_hp
	boss.radius = 45.0 if spec.id == "husk" else 39.0
	boss.damage = (10.0 if spec.id == "husk" else 7.5) * intensity_rules().damage
	boss.attack_scale = (.49 if spec.id == "husk" else .39) * intensity_rules().damage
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
	var waves: Array = spec.waves
	var last_wave: int = waves.size()
	if not status.is_empty() and status.wave == last_wave and status.alive == 0:
		status.cleared = true
		if id == "arena":
			boss_available_at = elapsed + 3.0
			campaign_swarm.pause_until = boss_available_at
		if spec.has("coins"):
			add_loot(center, spec.coins, "coin", 1, id)
			if spec.has("weapon"):
				if replaying_chapter or _can_drop_organ(spec.weapon): _drop_gear(center + Vector2(50, 0), spec.weapon, spec.rank)
				else: _drop_organ_reward(center + Vector2(50, 0), "cache")
				announce("%s已清空 · 领取武器与金币", 3.5, [spec.title])
		elif spec.has("reward"):
			_drop_organ_reward(center, spec.reward)
			_recover(max_hp * .18)
		elif first_ironjaw_stage():
			_recover(max_hp * (.12 if id == "entrance" else .06))
			if cave.first_layout and id == "merge" and _can_drop_organ("carapace"):
				_drop_gear(center + Vector2(58, 0), "carapace")
		return
	if reinforcements_paused(): return
	var distance = pos.distance_squared_to(center)
	if status.is_empty():
		if spec.has("after") and not encounter_cleared(spec.after): return
		if distance > pow(float(spec.reach), 2.0) or not line_clear(pos, center): return
		status = {"wave": 0, "alive": 0, "next": elapsed, "cleared": false, "elite_loot": spec.get("elite_loot", "")}
		stage_waves[id] = status
		if campaign_armory:
			if Ironjaw.BRANCH_DIRECTIONS.has(id): announce(Ironjaw.BRANCH_DIRECTIONS[id], 4.5)
			elif spec.has("title"): announce(spec.title, 2.5)
	elif distance > pow(float(spec.reach) + 195.0, 2.0):
		return
	if status.wave >= last_wave or elapsed < status.next: return
	var outpost = id == "entrance"
	var wave = waves[status.wave]
	var placed = wave is Dictionary
	var holdouts: int = wave.get("holdouts", 0) if placed else spec.get("holdouts", 2 if outpost else 5)
	if status.alive > holdouts: return
	var spawned = _spawn_placed_room_pack(wave, id) if placed \
		else _spawn_room_pack(center, float(spec.radius), wave, id, spec.get("element", ""))
	if spawned < 0: return
	status.alive += spawned
	status.wave += 1
	status.next = elapsed + float(wave.get("pause", .85) if placed else (3.2 if outpost else 2.6))

func _room_group_size(group: Dictionary, encounter: String) -> int:
	var point_count: int = group.points.size()
	if group.kind in ["grunt", "runner", "shooter"] and group.get("skill", "") in ["", "grove_scout"] and not group.has("loot"):
		return scaled_enemy_count(point_count)
	return point_count

func _spawn_placed_room_pack(wave: Dictionary, encounter: String) -> int:
	var count = 0
	for group in wave.groups: count += _room_group_size(group, encounter)
	if enemies.size() + count > enemy_capacity(): return -1
	var shield_guard: Dictionary = {}
	var shield_source: Dictionary = {}
	for group in wave.groups:
		var kind: String = group.kind
		var radius: float = ENEMY_TYPES[kind].radius + 3.0
		var points: Array = group.points
		for i in _room_group_size(group, encounter):
			var point_index := i % points.size()
			var at: Vector2 = cave.map_to_world(points[point_index])
			if cave.wall_blocked(at, radius): at = cave.safe_position(at, radius)
			if i >= points.size():
				var copy := floori(float(i) / points.size())
				var direction: Vector2 = pos.direction_to(at).orthogonal()
				if direction.is_zero_approx(): direction = Vector2.RIGHT
				if (point_index + copy) % 2 == 0: direction = -direction
				var gap := maxf(46.0, radius * 2.0) * ceilf(copy * .5)
				for turn in [0.0, PI * .5, -PI * .5, PI]:
					var extra := clip_to_cave(at, at + direction.rotated(turn) * gap, radius)
					if extra.distance_squared_to(at) < radius * radius or cave.wall_blocked(extra, radius): continue
					at = extra
					break
			if at.distance_squared_to(pos) < 104.0 * 104.0:
				for direction in [pos.direction_to(at), Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT]:
					var candidate = clip_to_cave(at, at + direction * 144.0, radius)
					if candidate.distance_squared_to(pos) <= 104.0 * 104.0: continue
					at = candidate
					break
			var enemy = spawn_enemy(kind, false, 0.0, true, at)
			enemy.room_enemy = encounter
			if cave.first_layout: _tune_first_room_enemy(enemy)
			if group.has("loot"): enemy.first_reward = group.loot
			var skill: String = group.get("skill", "")
			if not skill.is_empty():
				if cave.hatchery_layout: _assign_hatchery_room_skill(enemy, group)
				elif cave.grove_layout:
					_assign_grove_room_skill(enemy, skill)
					if skill == "grove_shell": shield_guard = enemy
					elif skill == "grove_shield_source": shield_source = enemy
				else: _assign_first_room_skill(enemy, skill)
			_tune_campaign_room_enemy(enemy, encounter)
	if not shield_guard.is_empty() and not shield_source.is_empty():
		shield_guard.ward_source = shield_source
		shield_source.angle = Vector2(shield_source.pos).angle_to_point(shield_guard.pos)
		announce("晶虫供盾 · 绕侧切断或用克制武器破盾", 5.5)
	return count

func _tune_campaign_room_enemy(enemy: Dictionary, encounter: String) -> void:
	if not campaign_armory or encounter.is_empty() or encounter == "entrance": return
	var durability: float = Balance.ROOM_HEALTH[stage]
	var attack: float = Balance.ROOM_DAMAGE[stage]
	enemy.max_hp *= durability
	enemy.hp = enemy.max_hp
	enemy.damage *= attack
	if enemy.has("charge_damage"): enemy.charge_damage *= attack
	if enemy.has("ward_max"):
		enemy.ward_max *= durability
		enemy.ward = enemy.ward_max

func _assign_first_room_skill(enemy: Dictionary, skill: String):
	enemy.room_skill = skill
	match skill:
		"pounce":
			enemy.max_hp = 104.0 * intensity_rules().health
			enemy.speed = 102.0
			enemy.merge({"attack_clock": .24, "windup": false, "recover": 0.0, "charge": 0.0,
				"charge_speed": 500.0, "charge_damage": 9.0 * intensity_rules().damage, "charge_recovery": 1.18})
		"stone_charge":
			enemy.merge({"attack_clock": .25, "windup": false, "recover": 0.0, "charge": 0.0,
				"charge_speed": 560.0, "charge_damage": 11.0 * intensity_rules().damage,
				"charge_recovery": 1.75, "frontal_armor": true}, true)
		"sentry":
			enemy.max_hp *= 1.24
			enemy.shoot_cd *= .32
			enemy.room_salvo = true
		"silk", "rockfall":
			enemy.max_hp *= .74
			enemy.speed = 60.0
			if skill == "silk": enemy.species = "queen"
			enemy.merge({"attack_clock": .30, "windup": false, "recover": 0.0, "attack_scale": .48 * intensity_rules().damage})
	enemy.hp = enemy.max_hp

func _tune_first_room_enemy(enemy: Dictionary):
	var stats: Dictionary = ENEMY_TYPES[enemy.kind]
	var damage_scale = .58 if campaign_armory else .78
	enemy.damage = stats.damage * damage_scale * intensity_rules().damage
	enemy.speed = stats.speed
	if enemy.kind == "guard":
		enemy.charge_damage = (11.0 if campaign_armory else 13.0) * intensity_rules().damage
		enemy.charge_speed = 560.0

func _assign_hatchery_room_skill(enemy: Dictionary, group: Dictionary):
	enemy.room_skill = group.skill
	if group.skill == "hatchery_web":
		enemy.max_hp = 165.0 * campaign_health_scale() * intensity_rules().health
		enemy.hp = enemy.max_hp
		enemy.radius = 24.0
		enemy.emerging = 0.0
		enemy.attack_clock = .33
		enemy.web_brace_until = 0.0
		enemy.watched_egg = {}
		for egg in nests:
			if egg.pos == Ironjaw.HATCHERY_FIRST_EGG:
				enemy.watched_egg = egg
				break
	elif group.skill == "brood_keeper":
		enemy.max_hp = 220.0 * campaign_health_scale() * intensity_rules().health
		enemy.hp = enemy.max_hp
		enemy.egg_weave_left = HATCHERY_WEAVE_TIME
		for egg in nests:
			if egg.pos != Ironjaw.HATCHERY_WATCHED_EGG: continue
			egg.keeper_uid = enemy.uid
			enemy.watched_egg = egg
			break
	elif group.skill == "needle_wing":
		enemy.room_salvo = true
		enemy.shoot_cd = .36
		enemy.wing_posts = PackedVector2Array([enemy.pos, group.other_post])
		enemy.wing_post = 0
		enemy.wing_move_until = 0.0

func _assign_grove_room_skill(enemy: Dictionary, skill: String):
	if skill == "grove_ram" and grove_counter_weapons.is_empty(): skill = "grove_scout"
	enemy.room_skill = skill
	var durability = campaign_health_scale() * intensity_rules().health
	match skill:
		"grove_scout":
			enemy.max_hp = 32.0 * durability
			enemy.speed = 64.0
		"grove_ram":
			var armor: float = 100.0 * intensity_rules().health
			enemy.max_hp = 62.0 * intensity_rules().health
			enemy.radius = 26.0
			enemy.speed = 106.0
			enemy.merge({"ram_armor": armor, "ram_armor_max": armor, "chip_budget": armor * GROVE_RAM_CHIP_BURST,
				"last_chip_at": elapsed, "attack_clock": .25, "windup": false, "recover": 0.0, "charge": 0.0,
				"charge_speed": 540.0, "charge_damage": 19.0 * intensity_rules().damage, "charge_recovery": 1.1})
		"grove_shell":
			enemy.ward_post = enemy.pos
			enemy.max_hp = 228.0 * durability
			enemy.ward_max = 146.0 * durability
			enemy.ward = enemy.ward_max
			enemy.speed = 63.0
			enemy.angle = PI
			enemy.emerging = 0.0
			enemy.grove_reward = 0
		"grove_shield_source":
			enemy.max_hp = 112.0 * durability
			enemy.damage = 0.0
			enemy.emerging = 0.0
		"grove_spore":
			enemy.max_hp = 248.0 * durability
			enemy.speed = 57.0
			enemy.species = "sac"
			enemy.merge({"attack_clock": .24, "windup": false, "recover": 0.0, "grove_reward": 1})
		"grove_gate_guard":
			enemy.max_hp *= .69
			enemy.ward_max = minf(enemy.max_hp * .38, 225.0 * intensity_rules().health)
			enemy.ward = enemy.ward_max
	enemy.hp = enemy.max_hp

func _spawn_room_pack(center: Vector2, reach: float, counts: Array, encounter: String = "", element: String = "") -> int:
	var phase = rng.randf_range(0, TAU)
	var spawned = 0
	for kind_index in counts.size():
		var kind: String = WAVE_ENEMY_TYPES[kind_index]
		var radius: float = ENEMY_TYPES[kind].radius
		var amount := int(counts[kind_index])
		if kind in ["grunt", "runner", "shooter"]: amount = scaled_enemy_count(amount)
		for i in amount:
			if enemies.size() >= enemy_capacity(): return spawned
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
			var enemy = spawn_enemy(kind, false, 0.0, true, at, element)
			if not encounter.is_empty(): enemy.room_enemy = encounter
			if kind == "guard" and not element.is_empty():
				enemy.max_hp *= .69
				enemy.hp = enemy.max_hp
				enemy.ward_max = minf(enemy.max_hp * .38, 225.0 * intensity_rules().health)
				enemy.ward = enemy.ward_max
			if kind == "shooter" and i == 0 and encounter not in ["", "entrance"]:
				enemy.room_salvo = true
				enemy.shoot_cd = .65 + float(enemy.shoot_cd) * .23
			if first_ironjaw_stage():
				_tune_first_room_enemy(enemy)
				if kind == "elite" and stage_waves.has(encounter):
					enemy.gear_source = stage_waves[encounter].get("elite_loot", "")
			_tune_campaign_room_enemy(enemy, encounter)
			spawned += 1
	return spawned

func _enter_next_stage():
	stage += 1
	_clear_hitstop()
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
	departed_merchants.clear()
	boss_available_at = 0.0
	_open_stage_cave()
	for group in body.detached_fragments:
		for part in group.parts: cooldown.erase(part.id)
	body.fragment_recovery.clear()
	body.arrive(cave)
	for part in body.parts: part.erase("impact_white_until")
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
	elemental_channels.clear()
	branch_weapons.clear()
	flagellum.clear()
	flagellum_snap_at = Vector2.INF
	carried_spore = 0.0
	reserved_thorn = 0.0
	settle_pulled_coins()
	for drop in loot:
		if drop.pull and drop.kind == "xp" and not uses_gold(): xp += drop.value * (1.0 + passive_strength("magnet") * .05)
	loot.clear()
	gear_drops.clear()
	effects.clear()
	link_feedback.clear()
	warnings.clear()
	smoke.clear()
	impact_trails.clear()
	hit_effects.clear()
	damage_numbers.clear()
	_setup_chapter()
	_recover(max_hp * .25)
	_repair_organs(14.0)

func _create_expedition_cave():
	return Ironjaw.new(stage, campaign_armory)

func _create_campaign_swarm() -> IronjawSwarm:
	return IronjawSwarm.new(cave.swarm_legs(), stage == 0)

func _open_stage_cave():
	casting_part = {}
	weapon_owners.clear()
	if body != null:
		for part in body.parts:
			part.erase("branch_state")
			part.erase("lash_state")
	pressure = 0.0
	stage_started_at = elapsed
	announcement_left = 0.0
	last_organ_loss_at = -INF
	_reinforcements_resume_at = 0.0
	cave = _create_expedition_cave()
	cave.reset_cave(true, rng.seed + stage * 709)
	_set_later_stage_locations()
	campaign_swarm = _create_campaign_swarm()

func _set_later_stage_locations():
	stage_room = Ironjaw.TYRANT_ARENA if cave.tyrant_layout else Ironjaw.STAGE_ARENAS[stage]
	var route: Array = cave.map_routes()[0][1]
	stage_exit = route.back()

func _setup_chapter():
	if not has_campaign_goal(): return
	if is_tyrant_stage():
		body.sealed_x = Ironjaw.TYRANT_GATE.x - body.collision_radius(0)
		var owned = _owned_weapon_ids()
		var samples = {"hook_gust": Vector2(108, -28), "cinder_ray": Vector2(158, 26), "gel_lash": Vector2(205, 58)}
		for id in samples:
			if not owned.has(id) and not stash.any(func(item): return item.id == id):
				_drop_gear(samples[id], id)
		announce("暴君巢穴 · 风破水壳，火破土壳", 8.0)
		add_loot(Ironjaw.TYRANT_FLOOD + Vector2(402, 42), 18.0, "repair")
		add_loot(Ironjaw.TYRANT_REST + Vector2(-27, 26), 28.0, "heal")
		add_loot(Ironjaw.TYRANT_REST + Vector2(50, -30), 34.0, "repair")
		add_loot(Ironjaw.TYRANT_GATE + Vector2(245, -27), 18.0, "repair")
		return
	if stage == 0 and campaign_armory:
		_setup_outpost_weapon_supply()
		if lv(first_support_organ) == 0: _drop_gear(Ironjaw.world(Ironjaw.FORK) - Vector2(51, 9), first_support_organ)
		var rest = Ironjaw.world(Ironjaw.FIRST_REST)
		add_loot(Ironjaw.world(Ironjaw.MAIN) + Vector2(224, 130), 17.0, "heal")
		add_loot(Ironjaw.world(Ironjaw.DEEP_ORE) + Vector2(480, -12), 19.0, "heal")
		add_loot(Ironjaw.world(Ironjaw.CHAMBER) + Vector2(45, 15), 22.0, "repair")
		add_loot(rest + Vector2(-84, -18), 21.0, "heal")
		add_loot(rest + Vector2(-22, 38), 24.0, "repair")
	if stage == Ironjaw.GROVE_STAGE:
		body.sealed_x = Ironjaw.GROVE_GATE.x - body.collision_radius(0)
		if campaign_armory: _setup_grove_counter_kit()
		add_loot(Ironjaw.GROVE_REST + Vector2(-22, 12), 25.0, "heal")
		add_loot(Ironjaw.GROVE_REST + Vector2(50, -27), 24.0, "repair")
		add_loot(Ironjaw.GROVE_RIDGE + Vector2(-19, 18), 22.0, "repair")
		add_loot(Ironjaw.GROVE_JOIN + Vector2(-24, 10), 18.0, "heal")
		add_loot(Ironjaw.GROVE_JOIN + Vector2(45, -23), 20.0, "repair")
		return
	if stage != Ironjaw.HATCHERY_STAGE: return
	if campaign_armory:
		if _needs_weapon_drop():
			if starter_organ.is_empty(): starter_organ = "chain"
			if not _organ_on_floor(starter_organ): _drop_first_organ(Vector2(102, 0), "starter", LINK_MIN_RANK)
			_drop_gear(Vector2(175, -47), starter_partner(), LINK_MIN_RANK)
		hatchery_third_weapon = _hatchery_carried_third()
		_drop_gear(Ironjaw.HATCHERY_FORK - Vector2(94, -16), MYSTERY_DROP)
		gear_drops[-1].field_kit = true
	var eggs = Ironjaw.HATCHERY_CAMPAIGN_EGGS if cave.hatchery_layout else Ironjaw.HATCHERY_EGGS
	for egg in eggs: spawn_nest(egg[0], true, {}, egg[1])
	if cave.hatchery_layout:
		spawn_nest(Ironjaw.BROOD_CELLAR + Vector2(-135, 70), true, {}, 4)
		spawn_nest(Ironjaw.BROOD_VAULT + Vector2(145, -75), true, {}, Ironjaw.HATCHERY_LARGE_BROOD)
	add_loot(Ironjaw.HATCHERY_MOUTH_REPAIR, 12.0, "repair")
	add_loot(Ironjaw.HATCHERY_REPAIR, 23.0, "repair")
	add_loot(Ironjaw.HATCHERY_HEAL, 22.0, "heal")
	add_loot(Ironjaw.HATCHERY_SHELTER + Vector2(-35, 22), 22.0, "repair")
	add_loot(Ironjaw.HATCHERY_SHELTER + Vector2(42, -15), 20.0, "heal")
	add_loot(Ironjaw.HATCHERY_JOIN + Vector2(-28, 16), 24.0, "heal")
	if campaign_armory: add_loot(Ironjaw.HATCHERY_JOIN + Vector2(40, -18), 20.0, "repair")

func _hatchery_carried_third() -> String:
	var weapons = equipped_weapons()
	for item in reserve:
		if Catalog.card(item.id).get("kind", "") != "active" or item.id in weapons: continue
		weapons.append(item.id)
	return weapons[2] if weapons.size() >= 3 else ""

func _hatchery_can_upgrade(id: String) -> bool:
	return not id.is_empty() and not banished.has(id) and not _locked_by_fusion(id) \
		and maxi(lv(id), int(campaign_loadout_ranks().get(id, 0))) < Catalog.MAX_LEVEL

func _drop_hatchery_keeper_reward(at: Vector2):
	var id = hatchery_third_weapon
	if id.is_empty(): id = _hatchery_carried_third()
	if _hatchery_can_upgrade(id):
		_drop_gear(at, id)
	else:
		add_loot(at, 4.0, "coin")

func _primary_weapon_element() -> String:
	var ranks = {}
	for id in equipped_weapons():
		var element = Catalog.attack_element(id)
		ranks[element] = int(ranks.get(element, 0)) + lv(id)
	var primary = "neutral"
	var highest = 0
	for element in ranks:
		if ranks[element] <= highest: continue
		primary = element
		highest = ranks[element]
	return primary

func _setup_grove_counter_kit():
	var candidates: Array = Ironjaw.GROVE_ENEMY_ORDER[_primary_weapon_element()]
	var owned = campaign_loadout_ranks()
	grove_enemy_element = candidates[0]
	grove_counter_weapons.clear()
	grove_counter_demonstrated = false
	grove_hit_guide_until = -INF
	grove_counter_hit_text = ""
	grove_counter_hit_values.clear()
	grove_dialogue_shown = false
	_grove_dialogue_target = {}
	_next_grove_armor_pop = -INF
	for element in candidates:
		var recipe = _best_grove_counter_recipe(element, owned)
		if recipe.is_empty(): continue
		grove_enemy_element = element
		grove_counter_weapons = Catalog.LINKS[recipe].parts.duplicate()
		break
	if grove_counter_weapons.is_empty(): return
	var main_id: String = grove_counter_weapons[0]
	var partner_id: String = grove_counter_weapons[1]
	if _grove_carried_rank(partner_id, owned) > _grove_carried_rank(main_id, owned):
		grove_counter_weapons.reverse()
	var highest = maxi(owned.get(main_id, 0), owned.get(partner_id, 0))
	var placed = 0
	for id in grove_counter_weapons:
		if owned.has(id): continue
		_drop_gear(Ironjaw.GROVE_KIT_POSITIONS[placed], id, LINK_MIN_RANK if highest < LINK_MIN_RANK and placed == 0 else 1)
		gear_drops[-1].grove_counter_kit = true
		placed += 1
	if placed == 0 and highest < LINK_MIN_RANK:
		_drop_gear(Ironjaw.GROVE_KIT_POSITIONS[0], grove_counter_weapons[0])
		gear_drops[-1].grove_counter_kit = true
		placed = 1
	if placed == 0:
		_announce_grove_kit_collected()
	else:
		announce("敌人%s · 拾取前方%s武器", 8.0, [Catalog.element_key(grove_enemy_element), Catalog.element_key(grove_counter_element())])

func _best_grove_counter_recipe(element: String, owned: Dictionary) -> String:
	var standard: String = Ironjaw.GROVE_COUNTER_RECIPES[element]
	var best = ""
	var best_score = -1
	for recipe in Catalog.campaign_link_recipes():
		if Catalog.element_percent(Catalog.link_element(recipe), element) <= 100: continue
		var pair: Array = Catalog.LINKS[recipe].parts
		var score = _grove_carried_rank(pair[0], owned) + _grove_carried_rank(pair[1], owned)
		if recipe == standard: score += 1
		elif score == 0: continue
		if score <= best_score or pair.any(func(id): return _locked_by_fusion(id) or banished.has(id)): continue
		best = recipe
		best_score = score
	return best

func _grove_carried_rank(id: String, owned: Dictionary) -> int:
	return 16 * int(owned.has(id)) + lv(id) * 2 + int(owned.get(id, 0))

func _announce_grove_kit_collected():
	var pair = grove_counter_weapons
	var element = grove_counter_element()
	var bonus = Catalog.element_percent(element, grove_enemy_element) - 100
	var action = "在装备页装上克制武器"
	if pair.all(func(id): return id in links) and links[pair[0]] == links[pair[1]]: action = "克制武器已联动"
	announce("%s克制 +%d%% · %s", 6.0, [Catalog.element_key(element), bonus, action])

func _grove_owned_weapons() -> Dictionary:
	var owned = _owned_weapon_ids()
	for item in stash: owned[item.id] = true
	return owned

func grove_counter_equipped() -> bool:
	return not grove_counter_weapons.is_empty() and grove_counter_weapons.all(func(id): return lv(id) > 0)

func grove_counter_element() -> String:
	return "neutral" if grove_counter_weapons.is_empty() else Catalog.attack_element(grove_counter_weapons[0])

func grove_counter_ready() -> bool:
	if grove_counter_weapons.is_empty() or gear_drops.any(func(drop): return drop.get("grove_counter_kit", false)): return false
	var owned = _grove_owned_weapons()
	return grove_counter_weapons.all(func(id):
		return owned.has(id) and not _locked_by_fusion(id) and not body.has_detached_organ(id))

func _in_grove_entrance() -> bool:
	return stage == Ironjaw.GROVE_STAGE and pos.x <= Ironjaw.GROVE_ENTRY.x + 195.0 and boss.is_empty()

func grove_hit_guide() -> String:
	if stage != Ironjaw.GROVE_STAGE or elapsed >= grove_hit_guide_until: return ""
	if not grove_counter_hit_text.is_empty(): return ExpeditionText.format_message(grove_counter_hit_text, grove_counter_hit_values)
	var counter = Catalog.element_caption(grove_counter_element())
	if grove_counter_equipped(): return ExpeditionText.text("已换上%s武器 · 再打一次") % counter
	if not grove_counter_ready(): return ExpeditionText.text("晶甲抵挡 · 先去入口拾齐%s武器") % counter
	if not grove_dialogue_shown: return ExpeditionText.text("晶甲挡住了攻击")
	return ExpeditionText.text("晶甲抵挡 · 换武器可打断冲锋")

func grove_entry_guide(controller: bool) -> String:
	if not _in_grove_entrance() or grove_counter_weapons.is_empty() or not grove_counter_hit_text.is_empty(): return ""
	var element = grove_counter_element()
	var counter = Catalog.element_caption(element)
	if not grove_counter_ready():
		return ExpeditionText.text("敌人%s · 拾取前方%s武器") % [Catalog.element_caption(grove_enemy_element), counter]
	var bonus = Catalog.element_percent(element, grove_enemy_element) - 100
	if grove_counter_equipped(): return ExpeditionText.text("%s克制 +%d%% · 去前方试打") % [counter, bonus]
	return ExpeditionText.text("打开装备 · 装上%s武器") % counter if controller else ExpeditionText.text("按 E 装上%s武器") % counter

func _drop_grove_reward(at: Vector2, slot: int):
	if slot < grove_counter_weapons.size():
		var id: String = grove_counter_weapons[slot]
		if not banished.has(id) and not _locked_by_fusion(id) and campaign_loadout_ranks().get(id, 0) < Catalog.MAX_LEVEL:
			_drop_gear(at, id)
			return
	add_loot(at, 4.0, "coin")

func carry_loadout() -> Dictionary:
	var organs: Array[Dictionary] = []
	for index in body.body_part_indices():
		var part: Dictionary = body.parts[index]
		if part.get("borrowed", false): continue
		var rank: int = part.get("owned_rank", part.fusion_level)
		var health: float = part.hp
		if part.has("owned_rank"): health *= Body.organ_max_health(rank) / part.max_hp
		organs.append({"id": part.id, "rank": rank, "mount": part.segment, "hp": health})
	var data = {
		"character": body.character_id,
		"organs": organs, "reserve": reserve.duplicate(true), "auto_assembly": auto_assembly_enabled,
		"link_preferences": link_preferences.keys(), "links": links.values(),
		"split_pools_unlocked": split_pools_unlocked, "split_pools": split_pools,
	}
	if campaign_armory:
		data.passives = passive_items()
		data.stash = stash.duplicate(true)
		data.armory_stage = stage
	return data

func stage_entry_checkpoint() -> Dictionary:
	var entry = carry_loadout()
	entry.merge({
		"version": STAGE_CHECKPOINT_VERSION, "stage": stage, "seed": rng.seed, "intensity": campaign_intensity,
		"contracts": contracts.keys(), "acquired_ranks": _acquired_organ_ranks.duplicate(),
		"currency": currency, "hp": hp, "elapsed": elapsed,
		"kills": kills, "boss_kills": boss_kills, "last_prism": last_prism,
		"rng_states": PackedInt64Array([rng.state, loot_rng.state, prism_rng.state]),
	})
	return entry

func restore_stage_entry(checkpoint: Dictionary, source, base: BaseProgress) -> bool:
	var entry_stage = checkpoint.get("stage")
	var seed_value = checkpoint.get("seed")
	var character = checkpoint.get("character")
	var acquired_ranks = checkpoint.get("acquired_ranks")
	var signed_contracts = checkpoint.get("contracts")
	var rng_states = checkpoint.get("rng_states")
	var intensity = checkpoint.get("intensity", 0)
	if checkpoint.get("version") != STAGE_CHECKPOINT_VERSION: return false
	if not (entry_stage is int and entry_stage >= 0 and entry_stage < Ironjaw.STAGE_ROUTES.size()
			and seed_value is int and character in ["centipede", "spider"]): return false
	if character == "spider" and (base == null or not base.spider_unlocked): return false
	if not (intensity is int and intensity in range(Balance.CAMPAIGN_INTENSITIES.size())): return false
	if not (acquired_ranks is Dictionary
			and signed_contracts is Array and rng_states is PackedInt64Array and rng_states.size() == 3): return false
	for key in ["elapsed", "hp"]:
		var value = checkpoint.get(key)
		if not ((value is float or value is int) and is_finite(value) and value >= 0.0): return false
	for key in ["currency", "kills", "boss_kills"]:
		var value = checkpoint.get(key)
		if not (value is int and value >= 0): return false
	if checkpoint.hp <= 0.0: return false
	elapsed = checkpoint.elapsed
	if entry_stage == 0:
		# The first chapter also places the starter, opens its mining route and sets the gate.
		if not deploy(seed_value, character, source, base, 0, intensity, checkpoint): return false
		stage_started_at = elapsed
		rng.state = rng_states[0]
		loot_rng.state = rng_states[1]
		prism_rng.state = rng_states[2]
	else:
		_seed_run(seed_value)
		rng.state = rng_states[0]
		loot_rng.state = rng_states[1]
		prism_rng.state = rng_states[2]
		expedition = true
		ground_loot = true
		stage = entry_stage
		campaign_armory = true
		campaign_intensity = intensity
		_open_stage_cave()
		body = Body.new(character, cave, source)
		_apply_base_upgrades(base)
		if not _restore_loadout(checkpoint, true): return false
	for id in signed_contracts:
		if Catalog.CONTRACTS.has(id) and not contracts.has(id): _apply_contract(id)
	for id in acquired_ranks:
		var rank = acquired_ranks[id]
		if not (id is String and Catalog.CARDS.has(id) and rank is int and rank in range(1, Catalog.MAX_LEVEL + 1)): return false
		_record_acquired_organ(id, rank)
	for id in build: _record_acquired_organ(id, build[id])
	for item in reserve: _record_acquired_organ(item.id, item.rank)
	_update_max_health()
	hp = minf(checkpoint.hp, max_hp)
	currency = checkpoint.currency
	_base_wallet = base
	kills = checkpoint.kills
	boss_kills = checkpoint.boss_kills
	last_prism = clampi(checkpoint.get("last_prism", -1), -1, 2) if checkpoint.get("last_prism") is int else -1
	if entry_stage > 0: _setup_chapter()
	return true

func _restore_loadout(data: Dictionary, preserve_health: bool) -> bool:
	var organs = data.get("organs")
	var saved_reserve = data.get("reserve")
	var saved_links = data.get("links", [])
	var preferred_links = data.get("link_preferences", [])
	var saved_passives = data.get("passives", [])
	var saved_stash = data.get("stash", [])
	var same_character: bool = data.get("character") == body.character_id
	if not (organs is Array
			and saved_reserve is Array and saved_reserve.size() <= reserve_capacity()
			and saved_links is Array and preferred_links is Array and saved_passives is Array and saved_stash is Array): return false
	for item in saved_stash:
		if not _valid_inventory_item(item): return false
		stash.append(item.duplicate(true))
	for item in saved_passives:
		if not _valid_inventory_item(item) or not _is_passive(item.id): return false
		build[item.id] = maxi(lv(item.id), item.rank)
	for part in organs:
		if not _valid_checkpoint_item(part) or Catalog.card(part.id).is_empty(): return false
		var mount = part.get("mount")
		var health = part.get("hp")
		if not (mount is int and (health is float or health is int) and health > 0.0 and is_finite(health)): return false
		if campaign_armory:
			if _is_passive(part.id):
				build[part.id] = maxi(lv(part.id), part.rank)
				continue
		if not same_character or (campaign_armory and (body.part_at(mount) > 0 or not body.can_mount(mount))): mount = body.first_free_mount().x
		if mount < 1 and not same_character and body.character_id == "spider":
			stash.append({"id": part.id, "rank": part.rank, "integrity": minf(1.0, health / Body.organ_max_health(part.rank))})
			continue
		if body.part_at(mount) > 0 or not body.install_module(part.id, mount): return false
		var index: int = body.parts.size() - 1
		body.change_organ(index, part.id, part.rank)
		if preserve_health: body.parts[index].hp = minf(health, body.parts[index].max_hp)
		build[part.id] = maxi(lv(part.id), part.rank)
	for item in saved_reserve:
		if not _valid_inventory_item(item): return false
	reserve.assign(saved_reserve.duplicate(true))
	# Older saves kept additional passives in the bag, stash, or physical body.
	# Absorb them once without healing a checkpoint's saved head health.
	auto_equip_passives(false, false)
	for item in reserve: item.auto_after = elapsed + AUTO_ASSEMBLY_DELAY
	for recipe in saved_links:
		if Catalog.LINKS.has(recipe) and link_ready(recipe): _add_link(recipe)
	for recipe in preferred_links:
		if Catalog.LINKS.has(recipe): link_preferences[recipe] = true
	refresh_links()
	auto_assembly_enabled = data.get("auto_assembly", true) == true
	if not base_refit: auto_merge_weapons()
	split_pools_unlocked = data.get("split_pools_unlocked", false) == true
	split_pools = split_pools_unlocked and data.get("split_pools", false) == true
	if body.character_id == "centipede": body.settle_at_entrance()
	return true

func _valid_checkpoint_item(item: Variant) -> bool:
	return item is Dictionary and item.get("id") is String and item.get("rank") is int and item.rank in range(1, Catalog.MAX_LEVEL + 1)

func _valid_inventory_item(item: Variant) -> bool:
	if not _valid_checkpoint_item(item): return false
	if Catalog.card(item.id).is_empty() and not Catalog.CONTRACTS.has(item.id) and item.id != "split_pools": return false
	var integrity = item.get("integrity", 1.0)
	var auto_after = item.get("auto_after", INF)
	return (integrity is float or integrity is int) and integrity > 0.0 and integrity <= 1.0 \
		and (auto_after is float or auto_after is int) and auto_after >= 0.0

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
			boss.max_hp *= intensity_rules().health
			boss.hp = boss.max_hp
			boss.damage *= .65 * intensity_rules().damage
			boss.attack_scale *= intensity_rules().damage
			if stage == Ironjaw.HATCHERY_STAGE and kind == stage:
				boss.merge({"hatchery_queen": true, "egg_round": 0, "guarded_eggs": 0})
				boss.damage *= HATCHERY_DAMAGE_SCALE
				boss.attack_scale *= HATCHERY_DAMAGE_SCALE
			if stage == Ironjaw.GROVE_STAGE and kind == stage:
				boss.grove_witch = true
				boss.element = _enemy_element(at, "boss", "undead")
				boss.attack_scale *= .58
				boss.damage *= .66
			if stage == Ironjaw.TYRANT_STAGE and kind == stage:
				boss.element = "fire"
				if is_tyrant_stage():
					arena_radius = 590.0
					boss.merge({"tyrant_molt": true, "title": ExpeditionText.text("暴君"), "element": "water", "open_time": 4.5,
						"max_hp": Boss.TYRANT_STAGE_HEALTH * intensity_rules().health}, true)
					boss.hp = boss.max_hp
					boss.attack_scale *= .64
					boss.damage *= .68
		if first_ironjaw_stage():
			boss.ironjaw_role = "king"
			boss.first_layout = cave.first_layout
			boss.title = Boss.TITLES[0]
			arena_radius = 675.0
			if campaign_armory:
				boss.max_hp *= .78
				boss.hp = boss.max_hp
				boss.damage *= .82
				boss.attack_scale *= .70
				boss.open_time = 3.45
	enemies.append(boss)
	if not boss.has("plates"): announce("%s · 即将进入战场", 4, [Boss.TITLES[kind]])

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

func _monster_barriers_enabled() -> bool:
	return convoy_attacks and lv("basalt_guard") > 0 and not branch_weapons.fields.is_empty()

func enemy_guard_clear(start: Vector2, finish: Vector2, radius: float = 0.0) -> bool:
	return not _monster_barriers_enabled() or branch_weapons.first_monster_barrier(start, finish, radius).is_empty()

func clip_enemy_barrier(start: Vector2, finish: Vector2, radius: float) -> Vector2:
	if not _monster_barriers_enabled(): return finish
	var hit: Dictionary = branch_weapons.first_monster_barrier(start, finish, radius)
	if hit.is_empty(): return finish
	return start.lerp(finish, maxf(0.0, float(hit.time) - .45 / maxf(.45, start.distance_to(finish))))

func _guard_detour(enemy: Dictionary, start: Vector2, finish: Vector2, intent: Vector2,
		stride: float, dt: float, radius: float) -> Vector2:
	if stride <= 0.0 or intent.dot(start.direction_to(pos)) <= .30:
		enemy.erase("guard_route")
		return finish
	var route: Dictionary = enemy.get("guard_route", {})
	if not route.is_empty():
		var barrier = branch_weapons.monster_barrier_at(route.born)
		if barrier == null or is_inf(barrier.hit_time(start, pos, radius)) or pos.distance_squared_to(route.goal) > 56.0 * 56.0:
			route = {}
			enemy.erase("guard_route")
	if route.is_empty() or (route.points.is_empty() and elapsed >= route.retry_at):
		var hit: Dictionary = branch_weapons.first_monster_barrier(start, finish, radius)
		if hit.is_empty(): return finish
		var points: PackedVector2Array = hit.field.guard_barrier.detour(start, pos, radius, cave)
		route = {"born": hit.field.born, "points": points, "retry_at": elapsed + .18, "goal": pos}
		enemy.guard_route = route
	var points: PackedVector2Array = route.points
	while not points.is_empty() and start.distance_squared_to(points[0]) < 2.0:
		points.remove_at(0)
	route.points = points
	if points.is_empty(): return finish
	var toward := start.move_toward(points[0], stride)
	if crowd_avoidance != null and dt > 0.0:
		toward = start + Vector2(crowd_avoidance.steer(enemy, (toward - start) / dt, elapsed)) * dt
	toward += Vector2(enemy.knock) * dt
	var next: Vector2 = cave.move(start, toward, radius) if cave != null else toward
	if enemy.kind != "boss" and not enemy.get("needle_windup", false) and next.distance_squared_to(start) > .02:
		enemy.angle = start.angle_to_point(next)
	return next

func move_actor(enemy: Dictionary, direction: Vector2, speed: float, dt: float):
	var start: Vector2 = enemy.pos
	var velocity := direction * speed
	if crowd_avoidance != null: velocity = crowd_avoidance.steer(enemy, velocity, elapsed)
	var motion := (velocity + Vector2(enemy.knock)) * dt
	var guarding := _monster_barriers_enabled()
	if cave == null and not guarding:
		enemy.pos = start + motion
		return
	if motion.is_zero_approx(): return
	var radius := enemy_footprint(enemy)
	var finish: Vector2 = cave.move(start, start + motion, radius) if cave != null else start + motion
	var blocked := (finish - start).dot(direction) < speed * dt * .4
	if crowd_avoidance != null:
		blocked = (finish - start).dot(velocity) < velocity.length_squared() * dt * .4
	if cave != null and blocked and direction.dot(start.direction_to(pos)) > .5:
		if not enemy.has("navigation"): enemy.navigation = {}
		var path: Vector2 = cave.chase_direction(start, pos, radius, enemy.navigation)
		if not path.is_zero_approx():
			var path_velocity := path * speed
			if crowd_avoidance != null: path_velocity = crowd_avoidance.steer(enemy, path_velocity, elapsed)
			finish = cave.move(start, start + path_velocity * dt, radius)
	if guarding:
		finish = _guard_detour(enemy, start, finish, direction, speed * dt, dt, radius)
	elif enemy.has("guard_route"):
		enemy.erase("guard_route")
	if cave != null and enemy.has("plates"):
		var leash = arena_radius - (150.0 if enemy.get("ironjaw_role", "") == "king" else 65.0)
		var limit = arena_center + (finish - arena_center).limit_length(leash)
		if not limit.is_equal_approx(finish): finish = cave.move(start, limit, radius)
	enemy.pos = clip_enemy_barrier(start, finish, radius) if guarding else finish

func spawn_enemy(force_kind: String = "", allow_guard: bool = false, approach: float = 0.0,
		allow_close_lane: bool = true, fixed_at: Vector2 = Vector2.INF, element: String = "") -> Dictionary:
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
	var base_hp: float = stats.hp
	if uses_gold():
		var chapter_scale: float = TYRANT_CHAPTER_ENEMY_HEALTH if is_tyrant_stage() else CAMPAIGN_CHAPTER_ENEMY_HEALTH[stage]
		if first_ironjaw_stage(): chapter_scale *= 1.32 if kind in ["elite", "guard"] else 1.10
		if campaign_armory and stage == Ironjaw.HATCHERY_STAGE:
			chapter_scale *= Balance.HATCHERY_ROOM_HEALTH_SCALE.get(kind, 1.0)
		base_hp *= chapter_scale * Balance.CAMPAIGN_ENEMY_DURABILITY * campaign_health_scale() * intensity_rules().health
	else:
		base_hp *= Balance.enemy_health_scale(elapsed, kind == "elite")
	if kind == "elite": base_hp *= elite_health_multiplier
	var speed: float = stats.speed + minf(24.0, elapsed * .025) + 10.0 * pressure_scale + ramp * 8.0
	var radius: float = stats.radius
	var damage_scale = Balance.enemy_damage_scale(elapsed)
	if uses_gold():
		damage_scale *= intensity_rules().damage
		if stage == Ironjaw.HATCHERY_STAGE and not endless: damage_scale *= HATCHERY_PACK_DAMAGE_SCALE
		if stage == Ironjaw.GROVE_STAGE and not endless: damage_scale *= .51
		if is_tyrant_stage(): damage_scale *= .57
	var damage: float = (stats.damage + 8.0 * pressure_scale) * damage_scale
	var at = fixed_at
	if at == Vector2.INF:
		at = _swarm_entrance(radius, approach, allow_close_lane) if cave != null and approach > 0.0 else entrance(radius)
	if at == Vector2.INF: return {}
	uid += 1
	var enemy={"uid":uid,"pos":at,"hp":base_hp,"max_hp":base_hp,"radius":radius,"speed":speed,"damage":damage,"kind":kind,"species":stats.species,"angle":0.0,"flash":0.0,"poison":0.0,"bleed":0.0,"conduct":0.0,"mark":0.0,"dot_clock":0.0,"knock":Vector2.ZERO,"shoot_cd":rng.randf_range(1.2,3.2),"dead":false,"emerging":ENEMY_ARRIVAL_TIME if cave != null else 0.0}
	enemy.element = _enemy_element(at, kind, element)
	if kind == "guard":
		enemy.merge({"attack_clock": enemy.shoot_cd * .23, "windup": false, "recover": 0.0,
			"charge": 0.0, "charge_dir": Vector2.ZERO, "charge_hit": false,
			"charge_speed": 560.0 + 100.0 * pressure_scale, "charge_damage": damage + 7.0 * damage_scale, "charge_recovery": 1.40})
	enemies.append(enemy)
	metric.spawned+=1
	if not view_rect().has_point(at):metric.outside_spawns+=1
	return enemy

func _enemy_element(at: Vector2, kind: String, authored: String) -> String:
	if stage < Ironjaw.GROVE_STAGE or not has_campaign_goal(): return "neutral"
	if stage == Ironjaw.GROVE_STAGE and campaign_armory: return grove_enemy_element
	if is_tyrant_stage(): return boss.get("element", "water")
	if not authored.is_empty(): return authored
	if stage == Ironjaw.GROVE_STAGE:
		if at.x < Ironjaw.GROVE_FORK.x: return "wind"
		if at.x >= Ironjaw.GROVE_GATE.x: return "undead"
		if at.x < Ironjaw.GROVE_JOIN.x and at.y > 740.0: return "water" if at.x < Ironjaw.GROVE_SPORES.x - 270.0 else "undead"
		return "earth"
	return {"grunt": "fire", "runner": "wind", "shooter": "holy", "guard": "earth", "elite": "undead"}.get(kind, "neutral")

func _move_enemies(frame_dt:float):
	var attack_area = view_rect().grow(-28)
	var shooter_range = minf(view.x, view.y) * .65
	var recycle_distance = view.length() * 1.5
	var track_pool_targets = uses_modern_combat() and (lv("pool") > 0 or lv("plague_fused") > 0)
	pool_motion_step = frame_dt if track_pool_targets else 0.0
	var swarming = training and training_formation == "swarm"
	if drill_combat != null: drill_combat.sweep(self)
	if crowd_avoidance != null: crowd_avoidance.sample(enemies, elapsed, pos)
	elif swarming: cave.update_spacing(enemies, elapsed)
	elif campaign_swarm != null and not preview and not endless: campaign_swarm.spacing.update(enemies, elapsed)
	for enemy in enemies:
		if enemy.hp<=0:continue
		if track_pool_targets: enemy.pool_previous_pos = enemy.pos
		var in_campaign_swarm = enemy.has("swarm_source")
		enemy.flash=maxf(0,enemy.flash-frame_dt)
		var dt := enemy_action_delta(enemy, frame_dt)
		if dt <= 0.0: continue
		if combat_overhaul and enemy.has("mine_rock_left"):
			enemy.mine_rock_left = maxf(0.0, float(enemy.mine_rock_left) - dt)
		if tactics != null and enemy.kind != "boss" and elapsed < float(enemy.get("mine_stagger_until", 0.0)):
			enemy.recover = maxf(0.0, float(enemy.get("recover", 0.0)) - dt)
			continue
		if drill_combat != null and drill_combat.advance(self, enemy, dt): continue
		if enemy.get("emerging", 0.0) > 0:
			enemy.emerging -= dt
			if not swarming and not in_campaign_swarm: continue
		if in_campaign_swarm and campaign_swarm.is_withdrawing(enemy):
			campaign_swarm.step_withdrawal(self, enemy, dt)
			continue
		if enemy.has("practice_anchor"):
			enemy.angle = Vector2(enemy.pos).angle_to_point(pos)
			enemy.pos = enemy.practice_anchor
			enemy.knock = Vector2.ZERO
			continue
		if enemy.kind=="boss":
			var before: Vector2 = enemy.pos
			Boss.step(self,enemy,dt)
			if enemy.has("plates") and (enemy.boss_kind <= Ironjaw.GROVE_STAGE or enemy.get("tyrant_molt", false)):
				var traveled = before.distance_to(enemy.pos)
				enemy.gait = fposmod(float(enemy.get("gait", 0.0)) + minf(traveled, dt * 200.0) * .092, TAU)
				var moving = clampf(traveled / maxf(.001, dt * 97.0), 0.0, 1.0)
				enemy.stride = move_toward(float(enemy.get("stride", 0.0)), moving, dt * 6.0)
				var bracing = 1.0 if enemy.windup > 0.0 else 0.0
				enemy.brace = move_toward(float(enemy.get("brace", 0.0)), bracing, dt * 7.0)
			if (not enemy.get("burrowed", false) and not (enemy.has("plates") and enemy.recover > 0.0)
					and elapsed >= float(enemy.get("molt_until", 0.0))
				and elapsed >= float(enemy.get("mine_stagger_until", 0.0))
				and pos.distance_to(enemy.pos) < enemy.radius + 12 and line_clear(enemy.pos, pos)
				and enemy_guard_clear(enemy.pos, pos)):
				hurt(enemy.damage, enemy.pos)
			continue
		if enemy.get("prism_frozen_until", 0.0) > elapsed: continue
		if tactics != null and tactics.step(enemy, dt):
			if enemy.hp > 0.0 and enemy.damage > 0.0 and not training and invulnerable <= 0.0 \
					and pos.distance_to(enemy.pos) < enemy.radius + 14 and line_clear(enemy.pos, pos) \
					and enemy_guard_clear(enemy.pos, pos):
				hurt(enemy.damage, enemy.pos)
			continue
		var toward:Vector2=pos-enemy.pos
		var distance = toward.length()
		var room_skill: String = enemy.get("room_skill", "")
		if room_skill == "grove_ram":
			if enemy.ram_armor > 0.0:
				enemy.knock = Vector2.ZERO
				if _step_guard(enemy, toward, distance, attack_area, dt): continue
			elif enemy.recover > 0.0:
				enemy.recover = maxf(0.0, enemy.recover - dt)
				continue
		if room_skill == "hatchery_web":
			_step_hatchery_web_spider(enemy, distance, attack_area, dt)
			continue
		if room_skill == "grove_shield_source":
			move_actor(enemy, Vector2.ZERO, 0.0, dt)
			enemy.knock = Vector2(enemy.knock).move_toward(Vector2.ZERO, dt * 580.0)
			continue
		if enemy.has("elite_cast"): _step_elite_cast(enemy, distance, attack_area, dt)
		if (enemy.kind == "guard" and room_skill != "grove_shell") or room_skill in ["pounce", "stone_charge", "grove_gate_guard"]:
			if _step_guard(enemy, toward, distance, attack_area, dt): continue
		elif room_skill == "grove_spore":
			_step_grove_spore(enemy, toward, attack_area, dt)
			continue
		elif room_skill in ["silk", "rockfall"] and _step_first_room_hazard(enemy, room_skill, toward, distance, attack_area, dt):
			continue
		elif room_skill == "brood_keeper" and _step_hatchery_keeper(enemy, dt):
			continue
		elif room_skill == "needle_wing" and _step_needle_wing_post(enemy, dt):
			continue
		var direction=toward.normalized()
		var movement=direction
		if room_skill == "grove_shell" and enemy.ward > 0.0:
			if not grove_ward_source(enemy).is_empty():
				enemy.ward = minf(enemy.ward_max, enemy.ward + float(enemy.ward_max) * .11 * dt)
			enemy.angle = rotate_toward(enemy.angle, direction.angle(), dt * .84)
			var forward = Vector2.from_angle(enemy.angle)
			var within_post: bool = Vector2(enemy.pos).distance_squared_to(enemy.ward_post) < 152.0 * 152.0
			movement = forward if within_post and forward.dot(direction) > .65 else Vector2.ZERO
		elif not enemy.get("needle_windup", false):
			_turn_enemy(enemy, direction.angle(), dt)
		if in_campaign_swarm or swarming:
			movement = campaign_swarm.steer(self, enemy, direction, distance) if in_campaign_swarm else cave.steer(enemy, direction, distance)
			if movement.length_squared() > .02: enemy.angle = movement.angle()
		if room_skill == "needle_wing": movement = Vector2.ZERO
		elif room_skill == "sentry": movement = -direction * .5 if distance < 168.0 else Vector2.ZERO
		elif enemy.kind=="shooter" and distance<310:movement=direction*(-.45 if distance<220 else 0.0)
		var slow = 1.0
		if uses_modern_combat() and enemy.get("pool_slow", 0.0) > elapsed: slow = maxf(.42, .70 - passive_strength("mire") * .04)
		if maxf(enemy.get("gel_slow_until", 0.0), enemy.get("branch_slow_until", 0.0)) > elapsed: slow = minf(slow, .68)
		elif not uses_modern_combat() and enemy.poison > 0 and tier("plague") > 0: slow = .63
		move_actor(enemy, movement, enemy.speed * slow, dt)
		enemy.knock=Vector2(enemy.knock).move_toward(Vector2.ZERO,dt*580)
		if not training and invulnerable <= 0.0 and distance < enemy.radius + 14 and line_clear(enemy.pos, pos) \
				and enemy_guard_clear(enemy.pos, pos):
			if campaign_armory and first_ironjaw_stage() and enemy.kind in ["grunt", "runner"]:
				enemy.attack_pose_at = elapsed - float(enemy.get("impact_stop_total", 0.0))
				enemy.attack_pose_dir = direction
			hurt(enemy.damage, enemy.pos)
		if enemy.kind == "shooter" or room_skill == "needle_wing":
			enemy.shoot_cd-=dt
			if enemy.shoot_cd <= 0 and elapsed >= next_shooter_attack and distance < shooter_range:
				# Only visible shooters with a clear line may start an attack.
				if attack_area.has_point(enemy.pos) and line_clear(enemy.pos, pos):
					var divisor = 2 if elapsed >= 720.0 else 3
					var room_salvo: bool = enemy.get("room_salvo", false)
					var count = 3 if room_salvo or (elapsed >= 480.0 and int(enemy.uid) % divisor == 0) else 1
					if enemy.get("route_elite", false): count = 5
					warn("shot", enemy.pos, pos, 18.0, .76 if count > 1 else .70, enemy.uid, 0.0, count)
					if room_skill == "needle_wing": enemy.needle_windup = true
					enemy.shoot_cd = 3.45 if room_skill == "sentry" else (2.65 if room_salvo else 3.2)
					var interval = lerpf(.60, .34, minf(elapsed / Balance.FULL_PRESSURE_TIME, 1.0))
					next_shooter_attack = elapsed + (interval if boss.is_empty() else .74)
		if distance>recycle_distance and not in_campaign_swarm and not enemy.has("room_enemy") and not enemy.get("hatchery_brood", false):
			# Recycle living stragglers outside the current viewport; no drops or kills.
			enemy.pos=entrance(enemy_footprint(enemy))
			enemy.erase("navigation")
			enemy.emerging = ENEMY_ARRIVAL_TIME if cave != null else 0.0

func _step_elite_cast(enemy: Dictionary, distance: float, attack_area: Rect2, dt: float) -> void:
	enemy.elite_cast_cd = maxf(0.0, float(enemy.elite_cast_cd) - dt)
	if enemy.elite_cast_cd > 0.0 or distance > 440.0: return
	if not attack_area.has_point(enemy.pos) or not line_clear(enemy.pos, pos): return
	enemy.elite_cast_cd = 4.3
	warn(enemy.elite_cast, pos, Vector2.ZERO, 104.0, .92, enemy.uid)

func _step_hatchery_web_spider(enemy: Dictionary, distance: float, attack_area: Rect2, dt: float):
	var at: Vector2 = enemy.pos
	var bracing: bool = elapsed < enemy.web_brace_until
	var sees_player = distance < 390.0 and attack_area.has_point(at) and line_clear(at, pos)
	var perch: Vector2 = enemy.get("web_perch",Ironjaw.HATCHERY_WEB_SPIDER)
	var mouth: Vector2 = enemy.get("web_mouth",Ironjaw.HATCHERY_WEB_MOUTH)
	var to_perch = perch - at
	if not bracing:
		var resting_look := mouth if enemy.get("mine_web",false) else Ironjaw.HATCHERY_FIRST_EGG
		enemy.angle = at.angle_to_point(pos if sees_player else resting_look)
	var movement = to_perch.limit_length(36.0) / 36.0 if not bracing else Vector2.ZERO
	move_actor(enemy, movement, 92.0, dt)
	enemy.knock = Vector2(enemy.knock).move_toward(Vector2.ZERO, dt * 580.0)
	if sees_player and distance < float(enemy.radius) + 14.0: hurt(enemy.damage, at)
	enemy.attack_clock = maxf(0.0, float(enemy.attack_clock) - dt)
	if bracing or enemy.attack_clock > 0.0 or not sees_player or reinforcements_paused(): return
	var egg: Dictionary = enemy.get("watched_egg",{})
	if not enemy.get("mine_web",false) and (egg.is_empty() or egg.hp <= 0.0 or egg.left <= 0.0): return
	if pos.distance_squared_to(mouth) > 270.0 * 270.0 or not line_clear(enemy.pos, mouth): return
	var across = Ironjaw.HATCHERY_FORK.direction_to(Ironjaw.HATCHERY_FIRST_EGG).orthogonal() * 112.0
	if enemy.get("mine_web",false): across = perch.direction_to(mouth).orthogonal() * 112.0
	var left = clip_to_cave(mouth, mouth - across, 5.0)
	var right = clip_to_cave(mouth, mouth + across, 5.0)
	enemy.angle = Vector2(enemy.pos).angle_to_point(mouth)
	enemy.web_brace_until = elapsed + HATCHERY_WEB_WINDUP
	enemy.attack_clock = 4.3
	warn("hatchery_web", left, right, HATCHERY_WEB_RADIUS, HATCHERY_WEB_WINDUP, enemy.uid)

func _step_hatchery_keeper(enemy: Dictionary, dt: float) -> bool:
	enemy.tending_egg = false
	var egg: Dictionary = enemy.get("watched_egg", {})
	if egg.is_empty() or egg.hp <= 0.0 or egg.left <= 0.0: return false
	var at: Vector2 = enemy.pos
	if at.distance_squared_to(egg.pos) > 278.0 * 278.0 or not line_clear(at, egg.pos):
		enemy.egg_weave_left = HATCHERY_WEAVE_TIME
		return false
	enemy.angle = at.angle_to_point(pos if egg.dormant else egg.pos)
	if not egg.dormant:
		enemy.egg_weave_left = maxf(0.0, enemy.egg_weave_left - dt)
		enemy.tending_egg = enemy.egg_weave_left <= 0.0
	move_actor(enemy, Vector2.ZERO, 0.0, dt)
	enemy.knock = Vector2(enemy.knock).move_toward(Vector2.ZERO, dt * 580.0)
	return true

func _step_needle_wing_post(enemy: Dictionary, dt: float) -> bool:
	if elapsed >= enemy.wing_move_until: return false
	var offset: Vector2 = enemy.wing_posts[enemy.wing_post] - enemy.pos
	if offset.length_squared() < 14.0 * 14.0: return false
	enemy.angle = offset.angle()
	move_actor(enemy, offset.normalized(), minf(225.0, offset.length() / maxf(.001, dt)), dt)
	enemy.knock = Vector2(enemy.knock).move_toward(Vector2.ZERO, dt * 580.0)
	enemy.shoot_cd -= dt
	return true

func grove_ward_source(guard: Dictionary) -> Dictionary:
	if guard.get("ward", 0.0) <= 0.0: return {}
	var source: Dictionary = guard.get("ward_source", {})
	if source.is_empty() or source.hp <= 0.0 or not line_clear(source.pos, guard.pos): return {}
	return source

func _cut_grove_ward(source: Dictionary):
	for guard in enemies:
		if guard.hp <= 0.0 or guard.get("ward", 0.0) <= 0.0: continue
		if guard.get("ward_source", {}).get("uid", -1) != source.uid: continue
		guard.ward = 0.0
		emit_fx("armor_change", guard.pos, Vector2.ZERO, float(guard.radius) + 22.0, Color("b2ead4"), .42)
		if view_rect().has_point(guard.pos): announce("供盾中断 · 晶壳卫已破盾", 2.8)

func _step_grove_spore(enemy: Dictionary, toward: Vector2, attack_area: Rect2, dt: float):
	enemy.recover = maxf(0.0, enemy.recover - dt)
	if enemy.windup or enemy.recover > 0.0: return
	enemy.attack_clock -= dt
	if enemy.attack_clock > 0.0 or toward.length_squared() > 555.0 * 555.0: return
	if not attack_area.has_point(enemy.pos) or not line_clear(enemy.pos, pos): return
	var center = Ironjaw.GROVE_SPORES
	var side = -1.0 if pos.y < center.y else 1.0
	var at = center + Vector2(clampf(pos.x - center.x, -275.0, 241.0), side * Ironjaw.GROVE_SPORE_BANK)
	at = clip_to_cave(center, at, 12.0)
	if enemy.get("route_elite", false): at = pos
	enemy.angle = Vector2(enemy.pos).angle_to_point(at)
	enemy.windup = true
	enemy.attack_clock = 3.15
	warn("pool", at, Vector2.ZERO, 94.0, 1.02, enemy.uid)
	warnings[-1].show_warning = enemy.get("route_elite", false)

func add_grove_spore_cloud(at: Vector2, reach: float, duration: float, damage: float):
	zones.append({"pos": at, "radius": reach, "life": duration, "total": duration, "tick": .20,
		"hostile": true, "damage": damage, "boss_hazard": "grove_spores"})

func release_grove_spore_escort(owner: Dictionary, cloud: Vector2):
	if owner.get("grove_escort_sent", false): return
	owner.grove_escort_sent = true
	var center = Ironjaw.GROVE_SPORES
	var shore = Ironjaw.GROVE_SPORE_BANK if cloud.y < center.y else -Ironjaw.GROVE_SPORE_BANK
	var offsets := [Vector2(132, 16), Vector2(185, 25), Vector2(236, 42), Vector2(153, 72)]
	for i in scaled_enemy_count(offsets.size()):
		if enemies.size() >= enemy_capacity(): break
		var offset: Vector2 = offsets[i % offsets.size()] + Vector2(29, 43) * floorf(float(i) / offsets.size())
		var at = center + Vector2(offset.x, shore + signf(shore) * offset.y)
		if cave.wall_blocked(at, 18.0): at = cave.safe_position(at, 18.0)
		if cave.wall_blocked(at, 18.0): continue
		var runner = spawn_enemy("runner", false, 0.0, true, at)
		runner.room_enemy = owner.room_enemy
		runner.emerging = 0.0
		stage_waves[owner.room_enemy].alive += 1

func _turn_enemy(enemy: Dictionary, angle: float, dt: float):
	if combat_overhaul and enemy.has("mine_turn_rate"):
		if enemy.get("mine_turn_at", -INF) != elapsed:
			enemy.mine_turn_at = elapsed
			enemy.mine_turn_from = enemy.angle
		enemy.angle = rotate_toward(enemy.mine_turn_from, angle, dt * float(enemy.mine_turn_rate))
	else:
		enemy.angle = angle

func _step_guard(enemy: Dictionary, toward: Vector2, distance: float, attack_area: Rect2, dt: float) -> bool:
	enemy.recover = maxf(0.0, enemy.recover - dt)
	if Boss.advance_charge(self, enemy, dt) or enemy.windup or enemy.recover > 0.0: return true
	var skill: String = enemy.get("room_skill", "")
	var pounce = skill == "pounce"
	enemy.attack_clock -= dt
	if enemy.attack_clock > 0.0 or elapsed < next_guard_attack or distance < 54.0 or distance > (236.0 if pounce else 420.0):
		return false
	var at: Vector2 = enemy.pos
	if not attack_area.has_point(at) or not line_clear(at, pos): return false
	if not enemy_guard_clear(at, pos, enemy_footprint(enemy)): return false
	var direction = toward.normalized()
	var wanted_end: Vector2 = pos + direction * (24.0 if pounce else 65.0)
	var end = clip_to_cave(at, wanted_end, enemy_footprint(enemy))
	if at.distance_to(end) < distance - 12.0: return false
	_turn_enemy(enemy, direction.angle(), dt)
	enemy.knock = Vector2.ZERO
	enemy.windup = true
	var intensity = clampf((elapsed - GUARD_START) / 900.0, 0.0, 1.0)
	enemy.attack_clock = lerpf(4.6, 3.1, intensity)
	next_guard_attack = elapsed + (lerpf(.86, .52, intensity) if boss.is_empty() else 1.95)
	var windup: float = enemy.get("charge_windup", .98 if skill in ["stone_charge", "grove_gate_guard", "grove_ram"] else .82)
	warn("charge", at, end, 62.0, windup, enemy.uid)
	if enemy.get("mine_breach",false):
		warnings[-1].mine_charge_end = pos + direction * 120.0
	elif combat_overhaul and enemy.has("mine_rock_recovery"):
		warnings[-1].mine_charge_end = wanted_end
	if skill == "grove_gate_guard" and not enemy.get("route_elite", false): warnings[-1].show_warning = false
	return true

func _step_first_room_hazard(enemy: Dictionary, skill: String, toward: Vector2, distance: float, attack_area: Rect2, dt: float) -> bool:
	enemy.recover = maxf(0.0, enemy.recover - dt)
	if enemy.windup or enemy.recover > 0.0: return true
	enemy.attack_clock -= dt
	if enemy.attack_clock > 0.0 or distance > 490.0 or not attack_area.has_point(enemy.pos): return false
	if not line_clear(enemy.pos, pos): return false
	var silk = skill == "silk"
	var point := Vector2(pos)
	if not silk: point = clip_to_cave(pos, pos + Vector2(body.velocity).limit_length(280.0) * .28, 5.0)
	enemy.angle = toward.angle() if silk else Vector2(enemy.pos).angle_to_point(point)
	enemy.knock = Vector2.ZERO
	enemy.windup = true
	enemy.attack_clock = 4.5 if silk else 4.8
	warn(skill, point, Vector2.ZERO, 90.0 if silk else 108.0, .98 if silk else 1.20, enemy.uid)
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

func weapon_target_range(_id: String, legacy_limit: float) -> float:
	return legacy_limit

func head_target_range(legacy_limit: float) -> float:
	return legacy_limit

func attack_target(id: String, at: Vector2, legacy_limit: float, excluded := {}, priority := false,
		away_from := Vector2.ZERO, can_hit_nest := false) -> Dictionary:
	var marked := marked_attack_target(id, at, legacy_limit, excluded, away_from, can_hit_nest)
	if not marked.is_empty(): return marked
	var reach := head_target_range(legacy_limit) if id == "core" else weapon_target_range(id, legacy_limit)
	return target(at, reach, excluded, priority, away_from, combat_overhaul)

func marked_attack_target(id: String, at: Vector2, native_limit: float, excluded := {},
		away_from := Vector2.ZERO, can_hit_nest := false) -> Dictionary:
	if combat_actions == null: return {}
	var band := head_target_range(INF) if id == "core" else weapon_target_range(id, INF)
	var reach := minf(native_limit, band + combat_actions.FOCUS_REACH)
	if can_hit_nest and combat_actions.focus.get("kind") == "nest":
		return combat_actions.marked_target("nest", at, reach, excluded, away_from)
	return combat_actions.marked_target("enemy", at, reach, excluded, away_from)

func attack_nest_target(id: String, at: Vector2, legacy_limit: float) -> Dictionary:
	var reach := head_target_range(legacy_limit) if id == "core" else weapon_target_range(id, legacy_limit)
	var marked_reach := reach
	if combat_actions != null:
		var band := head_target_range(INF) if id == "core" else weapon_target_range(id, INF)
		marked_reach = minf(legacy_limit, band + combat_actions.FOCUS_REACH)
	return _target_nest(at, reach, combat_overhaul, marked_reach)

func target(at:Vector2, radius:float=650, excluded:Dictionary={}, priority:bool=false, away_from: Vector2=Vector2.ZERO,
		center_limited := false)->Dictionary:
	if grid.is_empty(): return {}
	var best={}
	var score=INF
	var visible_area=view_rect()
	var exclude_forward = not away_from.is_zero_approx()
	var favor_encounters = campaign_swarm != null and not preview and not endless
	var early_cave = favor_encounters and stage in [Ironjaw.HATCHERY_STAGE, Ironjaw.GROVE_STAGE]
	for enemy in nearby(at,radius):
		if excluded.has(enemy.uid):continue
		if not visible_area.has_point(enemy.pos):continue
		var distance = at.distance_squared_to(enemy.pos)
		if center_limited and distance > radius * radius: continue
		if exclude_forward and (Vector2(enemy.pos) - at).dot(away_from) > sqrt(distance) * .35: continue
		if early_cave and enemy.has("plates") and not Boss.shell_open(enemy): distance *= 3.0
		elif priority and enemy.kind in ["boss","elite"]: distance *= .03
		elif favor_encounters and (enemy.has("room_enemy") or enemy.kind == "boss"): distance *= .60 if early_cave else .14
		if distance<score and _target_visible_from(at,enemy.pos):best=enemy;score=distance
	return best

func _target_visible_from(origin: Vector2, point: Vector2) -> bool:
	return line_clear(origin, point)

func _target_nest(at: Vector2, radius: float, mine_initial := false, marked_reach := 0.0) -> Dictionary:
	if mine_initial and combat_actions != null:
		var marked: Dictionary = combat_actions.marked_target("nest", at, maxf(radius, marked_reach))
		if not marked.is_empty(): return marked
	var best = {}
	var distance = radius * radius
	var visible_area := view_rect() if mine_initial else Rect2()
	for core in nests:
		if core.hp <= 0.0 or core.get("dormant", false): continue
		if core.get("membrane_intact", false): continue
		var distance_sq = at.distance_squared_to(core.pos)
		if mine_initial:
			if distance_sq > distance or (distance_sq == distance and not best.is_empty()): continue
			if not visible_area.has_point(core.pos) or not _target_visible_from(at, core.pos): continue
		elif distance_sq >= distance or not line_clear(at, core.pos):
			continue
		best = core
		distance = distance_sq
	return best

func _nest_can_take_damage(core: Dictionary, aimed_head: bool) -> bool:
	return not core.get("membrane_intact", false) or (aimed_head and not core.dormant)

func damage_nest(core: Dictionary, amount: float, aimed_head: bool = false, player_source := true) -> float:
	if not _nest_can_take_damage(core, aimed_head): return 0.0
	if combat_actions != null and player_source:
		amount *= combat_actions.damage_factor(core, "nest")
	if core.get("membrane_intact", false):
		core.membrane_intact = false
		emit_fx("ring", core.pos, Vector2.ZERO, 46.0, Color("ffdbad"), .45)
	core.hp -= amount
	if combat_actions != null and amount > 0.0:
		_show_hit_feedback(core, amount, "neutral", false, HitMatchup.NORMAL)
	return amount

func _update_status(dt:float):
	for enemy in enemies:
		if enemy.hp<=0:continue
		if enemy.has("ram_wound"):
			_settle_grove_ram_wound(enemy, dt)
			if enemy.hp <= 0.0: continue
		enemy.conduct=maxf(0,enemy.conduct-dt);enemy.mark=maxf(0,enemy.mark-dt)
		enemy.dot_clock-=dt
		if enemy.dot_clock<=0:
			enemy.dot_clock=.4
			var poison = (6.0 + _points("plague") * 1.5) * .4 if enemy.poison > 0.0 else 0.0
			var bleed = (5.0 + _points("blade") * 1.4) * .4 if enemy.bleed > 0.0 else 0.0
			if enemy.get("element", "neutral") == "neutral":
				if poison + bleed > 0.0: deal(enemy, poison + bleed, "dot", false)
			else:
				if poison > 0.0: deal(enemy, poison, "dot", false, enemy.get("poison_element", "water"))
				if bleed > 0.0: deal(enemy, bleed, "dot", false, enemy.get("bleed_element", "earth"))
		enemy.poison=maxf(0,enemy.poison-dt);enemy.bleed=maxf(0,enemy.bleed-dt)

func deal(enemy: Dictionary, amount: float, family: String, apply_status := true, source := "",
		hit_from := Vector2.INF, player_source := true) -> float:
	if enemy.is_empty() or enemy.hp<=0:return 0.0
	if enemy.has("plates") and major_player_withdrawn(): return 0.0
	var damage=amount*power*_attack_damage_factor(enemy, source, family)
	if combat_actions != null and player_source: damage *= combat_actions.damage_factor(enemy, "enemy")
	var drill_hit := source == "drill"
	var crit=.06+passive_strength("critical")*.12+(.20 if enemy.bleed>0 and tier("blade")>=2 else 0.0)
	var critical = family != "dot" and not drill_hit and rng.randf() < _attack_crit_chance(crit, source)
	if critical:damage*=2.6 if lv("critical")>=Catalog.PATTERN_LEVELS else 2.0
	if enemy.bleed>0:damage*=1+passive_strength("hemorrhage")*.1
	if enemy.conduct > 0 and family == "storm": damage *= 1.35 if enemy.kind == "boss" else 1.2
	if enemy.mark>0:damage*=1.25
	if family=="plague":damage*=1+int(enemy.get("corrosion",0))*.06
	var mine_directional := combat_overhaul and enemy.has("mine_front_factor")
	if enemy.kind == "boss" and not mine_directional: damage *= Boss.damage_multiplier(enemy)
	var piercing := _armor_piercing_attack(source)
	var shell_guard = not piercing and enemy.get("room_skill", "") == "grove_shell"
	var flank = false
	var frontal_block := false
	var mine_style := MineHitStyle.NORMAL
	if mine_directional:
		var factor := .70 if enemy.kind == "boss" else 1.0
		if float(enemy.get("mine_rock_left", 0.0)) > 0.0:
			factor = enemy.mine_rock_factor
		elif not piercing and hit_from.is_finite() and hit_from != enemy.pos:
			var toward_hit := Vector2(enemy.pos).direction_to(hit_from)
			frontal_block = Vector2.from_angle(enemy.angle).dot(toward_hit) > .42
			factor = enemy.mine_front_factor if frontal_block else enemy.mine_flank_factor
			mine_style = MineHitStyle.FRONT if frontal_block else MineHitStyle.FLANK
		damage *= factor
	elif shell_guard:
		var origin = pos if hit_from == Vector2.INF else hit_from
		flank = Vector2.from_angle(enemy.angle).dot(Vector2(enemy.pos).direction_to(origin)) < GROVE_SHELL_BACK_DOT
		damage *= .76 if enemy.ward > 0.0 and not flank else 1.17
	elif not piercing and enemy.get("frontal_armor", false):
		var origin = pos if hit_from == Vector2.INF else hit_from
		var from_front := Vector2.from_angle(enemy.angle).dot(Vector2(enemy.pos).direction_to(origin)) > .46
		frontal_block = from_front and (enemy.recover <= 0.0 or enemy.charge > 0.0)
		damage *= float(enemy.get("front_damage_factor", .52)) if frontal_block else (1.30 if enemy.recover > 0.0 else 1.08)
	elif not piercing and (enemy.kind == "guard" or enemy.get("room_skill", "") in ["stone_charge", "grove_gate_guard"]):
		damage *= 1.30 if enemy.recover > 0 and enemy.charge <= 0 else .62
	if family=="brood" and enemy.kind in ["boss","elite"]:damage*=1+passive_strength("mark")*.25
	if damage <= 0.0: return 0.0
	var attack = Catalog.attack_element(source)
	var matchup = Catalog.element_percent(attack, enemy.get("element", "neutral"))
	var crystal_armor: bool = enemy.get("ram_armor", 0.0) > 0.0
	var armor_blocks = not piercing and crystal_armor and matchup <= 100
	var feedback = HitMatchup.NORMAL
	if matchup > 100: feedback = HitMatchup.COUNTER
	elif matchup == 0: feedback = HitMatchup.IMMUNE
	elif matchup < 100 or armor_blocks or frontal_block: feedback = HitMatchup.RESISTED
	if armor_blocks and family != "dot" and _report_grove_armor_block(enemy):
		feedback = HitMatchup.CRYSTAL_ARMOR
	if matchup == 0:
		_show_hit_feedback(enemy, 0.0, family, false, feedback)
		return 0.0
	damage *= matchup * .01
	if mine_style == MineHitStyle.FRONT and combat_actions != null and family != "dot":
		combat_actions.shield_block(enemy, hit_from)
	if crystal_armor and not piercing:
		if armor_blocks:
			var chipped = _chip_grove_ram_armor(enemy, damage)
			if chipped > 0.0 or feedback == HitMatchup.CRYSTAL_ARMOR:
				_show_hit_feedback(enemy, chipped, family, false, feedback, true)
			if enemy.ram_armor <= 0.0: _break_grove_ram_armor(enemy, attack, matchup)
			return 0.0
		var shattered: float = enemy.ram_armor
		_break_grove_ram_armor(enemy, attack, matchup)
		_show_hit_feedback(enemy, shattered, family, false, feedback, true)
		if family != "dot": _confirmed_contact(enemy, shattered, true, hit_from)
		return 0.0
	if tactics != null and tactics.warded(enemy):
		damage *= .60
		var shield_hit := minf(enemy.ward, damage)
		enemy.ward -= shield_hit
		enemy.mine_ward_impact = true
		enemy.knock = Vector2.ZERO
		damage -= shield_hit
		_show_hit_feedback(enemy, shield_hit, family, critical, feedback, true, mine_style)
		if enemy.ward <= .000001:
			emit_fx("armor_change", enemy.pos, Vector2.ZERO, float(enemy.radius) + 22.0, Color("#afe6eb"), .42)
		if damage <= .000001: return 0.0
	elif not flank and not enemy.has("mine_ward_source") and float(enemy.get("ward", 0.0)) > 0.0:
		var efficiency = 1.55 if enemy.recover > 0.0 else 1.0
		var absorbed = minf(enemy.ward, damage * efficiency)
		enemy.ward -= absorbed
		if feedback == HitMatchup.COUNTER:
			enemy.element_hit = {"attack": attack, "percent": matchup, "until": elapsed + .28}
		damage = maxf(0.0, damage - absorbed / efficiency)
		if enemy.ward <= .001:
			enemy.ward = 0.0
			var flare = Catalog.ELEMENT_COLORS.get(attack, Color("f8dda2")) if matchup > 100 else Catalog.ELEMENT_COLORS[enemy.element]
			emit_fx("armor_change", enemy.pos, Vector2.ZERO, float(enemy.radius) + 22.0, flare, .42)
		if damage <= .001:
			_show_hit_feedback(enemy, absorbed, family, critical, feedback, true, mine_style)
			return 0.0
	if enemy.has("plates"):
		var available = maxf(0.0, float(enemy.hp) - Boss.plate_floor(enemy))
		damage = minf(damage, available)
		if damage <= 0.0: return 0.0
		if damage == available:
			enemy.plates = int(enemy.plates) - 1
			enemy.plate_broken = true
			emit_fx("armor_change", enemy.pos, Vector2.ZERO, enemy.radius, Boss.PHASE_COLORS[Boss.major_phase(enemy) - 1], .34)
			if int(enemy.plates) in [1, 3, 5]:
				var toward = Vector2(enemy.pos).direction_to(pos)
				var supply = clip_to_cave(enemy.pos, Vector2(enemy.pos) + toward * 132.0)
				if uses_gold(): _drop_recovery_pair(supply, 12.0, 9.0)
				else: add_loot(supply, 12.0, "heal")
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
	# Follow-up hits land during the stagger, including projectiles in the shattering volley.
	if enemy.has("ram_wound"):
		var remaining: float = enemy.hp - enemy.ram_wound
		damage = minf(damage, remaining)
		if damage <= 0.0: return 0.0
		enemy.ram_wound = enemy.hp if damage == remaining else enemy.ram_wound + damage
	else:
		enemy.hp -= damage
	_attack_landed(enemy, damage, source, family)
	if enemy.get("tyrant_molt", false) and enemy.element == "water" and enemy.plates == Boss.MAJOR_PLATES / 2:
		_molt_tyrant(enemy)
	damage_done += damage
	_show_hit_feedback(enemy, damage, family, critical, feedback, false, mine_style)
	if family != "dot": _confirmed_contact(enemy, damage, critical or feedback == HitMatchup.COUNTER, hit_from)
	if apply_status:
		if family=="storm" and (uses_modern_combat() or tier("storm")>0):enemy.conduct=3.0+passive_strength("conductor")*.7
		if family=="plague":
			enemy.poison=3.0+passive_strength("infection")*.5
			enemy.poison_element = attack
			if lv("mire")>=3:enemy.corrosion=mini(3,int(enemy.get("corrosion",0))+1)
		if family=="blade" and (tier("blade")>0 or lv("hemorrhage")>0):
			enemy.bleed=4.0
			enemy.bleed_element = attack
		if family=="brood" and tier("brood")>=2:enemy.mark=3.0
	if not drill_hit and enemy.bleed>0 and (tier("blade")>=3 or lv("hemorrhage")>=3) and enemy.kind!="boss" and enemy.hp - enemy.get("ram_wound", 0.0) < enemy.max_hp*.18:
		if enemy.has("ram_wound"): enemy.ram_wound = enemy.hp
		else: enemy.hp = 0
	if tactics != null and enemy.hp <= 0.0: tactics.on_death(enemy)
	return damage

func _molt_tyrant(owner: Dictionary):
	owner.element = "earth"
	owner.phase = 2
	owner.turn = 0
	owner.recover = 0.0
	owner.windup = 0.0
	owner.charge = 0.0
	owner.attack_clock = .30
	owner.molt_until = elapsed + Boss.TYRANT_MOLT_TIME
	_reinforcements_resume_at = maxf(_reinforcements_resume_at, owner.molt_until)
	campaign_swarm.spawn_credit = 0.0
	warnings.clear()
	enemy_shots.clear()
	zones = zones.filter(func(zone): return not zone.hostile)
	invulnerable = maxf(invulnerable, Boss.TYRANT_MOLT_TIME)
	body_dodge_until = maxf(body_dodge_until, owner.molt_until)
	for enemy in enemies:
		if enemy.hp <= 0.0: continue
		if enemy.has("swarm_source"):
			enemy.hp = 0.0
			enemy.dead = true
		elif enemy.kind != "boss":
			enemy.element = "earth"
	emit_fx("armor_change", owner.pos, Vector2.ZERO, owner.radius + 50.0, Catalog.ELEMENT_COLORS.water, .82)
	emit_fx("ring", owner.pos, Vector2.ZERO, owner.radius + 80.0, Catalog.ELEMENT_COLORS.earth, .67)

func attack_tint(source: String, fallback: Color) -> Color:
	if not campaign_armory or source.is_empty(): return fallback
	return Catalog.ELEMENT_COLORS.get(Catalog.attack_element(source), fallback)

func _chip_grove_ram_armor(enemy: Dictionary, damage: float) -> float:
	var refill: float = (elapsed - enemy.last_chip_at) * enemy.ram_armor_max / GROVE_RAM_CHIP_SECONDS
	var budget = minf(enemy.ram_armor_max * GROVE_RAM_CHIP_BURST, enemy.chip_budget + refill)
	var chipped = minf(enemy.ram_armor, minf(damage, budget))
	enemy.ram_armor -= chipped
	enemy.chip_budget = budget - chipped
	enemy.last_chip_at = elapsed
	return chipped

func _break_grove_ram_armor(enemy: Dictionary, attack: String, matchup: int):
	var interrupted: bool = enemy.windup or enemy.charge > 0.0
	enemy.ram_armor = 0.0
	enemy.ram_broke_at = elapsed
	enemy.ram_wound = 0.0
	enemy.windup = false
	enemy.charge = 0.0
	enemy.recover = 1.6
	warnings = warnings.filter(func(w): return w.owner != enemy.uid or w.kind != "charge")
	emit_fx("armor_change", enemy.pos, Vector2.ZERO, enemy.radius + 24.0, Catalog.ELEMENT_COLORS.get(attack, Color.WHITE), .48)
	grove_counter_demonstrated = matchup > 100
	grove_counter_hit_text = "晶甲已碎 · 趁现在攻击"
	grove_counter_hit_values.clear()
	if grove_counter_demonstrated:
		grove_counter_hit_text = "%s · %s克制 +%d%%"
		grove_counter_hit_values = ["冲锋已打断" if interrupted else "打穿晶甲", Catalog.element_key(attack), matchup - 100]
	grove_hit_guide_until = elapsed + 3.2

func _settle_grove_ram_wound(enemy: Dictionary, dt: float):
	var exposed: float = elapsed - enemy.ram_broke_at - GROVE_RAM_SHELL_FALL
	if exposed >= GROVE_RAM_STAGGER:
		enemy.hp -= enemy.ram_wound
		enemy.erase("ram_wound")
	elif exposed > 0.0:
		var loss = minf(enemy.ram_wound, enemy.max_hp * minf(dt, exposed) / GROVE_RAM_STAGGER)
		enemy.hp -= loss
		enemy.ram_wound -= loss

func _report_grove_armor_block(enemy: Dictionary) -> bool:
	if grove_counter_equipped() or not view_rect().has_point(enemy.pos): return false
	if not grove_counter_demonstrated: grove_hit_guide_until = elapsed + GROVE_ARMOR_GUIDE_TIME
	if not grove_dialogue_shown:
		if elapsed - enemy.get("last_block_at", -INF) > 2.5: enemy.first_block_at = elapsed
		enemy.last_block_at = elapsed
		if elapsed - enemy.first_block_at >= 1.25: _grove_dialogue_target = enemy
	if elapsed < _next_grove_armor_pop: return false
	_next_grove_armor_pop = elapsed + GROVE_ARMOR_POP_TIME
	emit_fx("ring", enemy.pos, Vector2.ZERO, enemy.radius + 20.0, Color("f3d5ab"), .34)
	return true

func take_grove_dialogue() -> bool:
	if _grove_dialogue_target.is_empty(): return false
	var enemy = _grove_dialogue_target
	_grove_dialogue_target = {}
	if stage != Ironjaw.GROVE_STAGE or enemy.hp <= 0.0 or enemy.ram_armor <= 0.0 \
			or elapsed - enemy.last_block_at > .4 or not view_rect().has_point(enemy.pos) \
			or grove_counter_equipped() or not grove_counter_ready(): return false
	grove_dialogue_shown = true
	return true

func _damage_number_lifetime() -> float:
	return DAMAGE_NUMBER_LIFETIME

func _confirmed_contact(_enemy: Dictionary, _damage: float, _strong: bool, _from: Vector2) -> void:
	pass

func _show_hit_feedback(enemy: Dictionary, damage: float, family: String, critical: bool, matchup: HitMatchup,
		shield := false, mine_style := MineHitStyle.NORMAL):
	enemy.flash = maxf(enemy.get("flash", 0.0), HIT_REACTION_TIMES[matchup])
	if not view_rect().has_point(enemy.pos): return
	var groups: Dictionary = enemy.get_or_add("damage_numbers", {})
	var group := Vector2i(matchup + 8 * mine_style, int(shield))
	var recent: Dictionary = groups.get(group, {})
	var lifetime = GROVE_ARMOR_POP_TIME if matchup == HitMatchup.CRYSTAL_ARMOR else _damage_number_lifetime()
	var merge_time = .08 if cat_gunner_feedback else .12
	if not recent.is_empty() and recent.life > lifetime - merge_time:
		recent.value += damage
		recent.critical = recent.critical or critical
		if family != "dot": recent.family = family
		return
	if damage_numbers.size() >= MAX_DAMAGE_NUMBERS: return
	var offset = Vector2(sin(enemy.uid * 2.4 + elapsed * 9.0) * 22.0, -enemy.radius * .7)
	offset += DAMAGE_NUMBER_OFFSETS[matchup]
	if shield: offset.y -= 23.0
	var number = {"pos": enemy.pos + offset, "value": damage, "family": family, "critical": critical,
		"matchup": matchup, "shield": shield, "life": lifetime, "total": lifetime, "mine_style": mine_style,
		"anchor": enemy.pos}
	groups[group] = number
	damage_numbers.append(number)

func head_volley_stage() -> int:
	if training_head_stage >= 0: return training_head_stage
	var ranks = 0
	for id in Catalog.ACTIVES: ranks += pattern_rank(id)
	if expedition:
		for id in Catalog.FUSED:
			if lv(id) > 0: ranks += 2 * Catalog.PATTERN_LEVELS
		if ranks >= 13: return 3
		if ranks >= 7: return 2
		if ranks >= 3: return 1
		return 0
	if elapsed >= 480.0 and ranks >= 8: return 3
	if elapsed >= 300.0 and ranks >= 5: return 2
	if elapsed >= 120.0 and ranks >= 3: return 1
	return 0

func _attack_damage_factor(_enemy: Dictionary, _source: String, _family: String) -> float:
	return 1.0

func mine_hit_origin(origin: Vector2) -> Vector2:
	return origin if combat_overhaul else Vector2.INF

func _attack_crit_chance(base: float, _source: String) -> float:
	return base

func _armor_piercing_attack(_source: String) -> bool:
	return false

func _attack_landed(_enemy: Dictionary, _damage: float, _source: String, _family: String):
	pass

func _weapon_frequency(_part: Dictionary) -> float:
	return 1.0

func _detached_attackers() -> Array:
	return []

func _combat_link(id: String) -> String:
	return links.get(id, "")

func _combat_has_link(id: String, recipe: String) -> bool:
	return _combat_link(id) == recipe

func _combat_recipes(id: String) -> Array:
	var recipe := _combat_link(id)
	return [] if recipe.is_empty() else [recipe]

func _combat_partner(_recipe: String, _id: String) -> Dictionary:
	return {}

func _link_effect_key(recipe: String) -> String:
	return recipe

func _link_reach(_recipe: String) -> float:
	return 1.0

func _accept_link_zone(_shot: Dictionary, _zone: Dictionary) -> bool:
	return true

func _bone_mark(enemy: Dictionary) -> Dictionary:
	return {"until":enemy.get("bone_until",0.0),"volley":enemy.get("bone_volley",0)}

func _set_bone_mark(enemy: Dictionary, until: float, volley: int):
	enemy.bone_until = until
	enemy.bone_volley = volley

func _accept_link_projectile(_recipe: String, _shot: Dictionary) -> bool:
	return true

func _set_thorn_charge(damage: float):
	reserved_thorn = damage

func _use_thorn_charge(_recipe: String, consume: bool) -> float:
	var damage: float = reserved_thorn
	if consume: reserved_thorn = 0.0
	return damage

func _uses_global_bone_follow() -> bool:
	return true

func _cast_head(direction: Vector2, stage: int, aimed: bool = false):
	var fan: Vector2i = HEAD_VOLLEYS[stage] if expedition else LEGACY_HEAD_VOLLEYS[stage]
	var bonus: float = HEAD_BUILD_DAMAGE_BONUS[stage] if uses_gold() else minf(level * .35, 4.0)
	var damage = ((12.0 + bonus) * HEAD_DAMAGE[stage] if expedition
		else (24.0 + minf(level * 1.4, 25.0)) * LEGACY_HEAD_DAMAGE[stage])
	_fire_head_fan(direction, fan.x, damage, stage, true, aimed)
	if fan.y > 0:
		var victim = attack_target("core", pos, 540, {}, false, direction)
		if target_only_fire and victim.is_empty(): return
		var second_axis = -direction if victim.is_empty() else pos.direction_to(victim.pos)
		if second_axis.is_zero_approx(): second_axis = -direction
		_fire_head_fan(second_axis, fan.y, damage, stage, false)

func _fire_head_fan(axis: Vector2, count: int, damage: float, stage: int, lead: bool, aimed: bool = false):
	_weapon_muzzle(pos, axis, 12.0 + stage * 3.0 if expedition else 15.0 + stage * 7.0, HEAD_GLOW[stage], "neutral")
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
		if aimed: shot.aimed_head = true
		shot.head_stage = stage
		if expedition: shot.visual_scale = HEAD_SCALES[stage]
		shot.impact_scale = (HEAD_SCALES[stage] if expedition else HEAD_IMPACT[stage]) * (1.20 if heavy else 1.0)
		if heavy:
			shot.heavy = true
			shot.blast_radius = 38.0
			shot.blast_damage = damage * .76

func rank_damage_multiplier(rank: int) -> float:
	return Catalog.rank_damage_multiplier(rank)

func organ_damage_scale(id: String, rank: int) -> float:
	var growth := rank_damage_multiplier(maxi(rank, weapon_combat_rank(lv(id))))
	var pattern := Catalog.pattern_rank(rank)
	if not uses_modern_combat() or pattern < 3 or links.has(id): return growth
	return growth * (.85 if pattern == 3 else .74)

func _head_attack_target() -> Dictionary:
	var marked := marked_attack_target("core", pos, 480.0, {}, Vector2.ZERO, true)
	if not marked.is_empty(): return marked
	var reach := head_target_range(480.0)
	if boss.get("hatchery_queen", false) and boss.hp > 0.0 and Boss.shell_open(boss):
		var distance: float = pos.distance_squared_to(boss.pos)
		if combat_overhaul:
			if distance <= reach * reach and view_rect().has_point(boss.pos) and _target_visible_from(pos, boss.pos):
				return boss
		elif distance < reach * reach and line_clear(pos, boss.pos):
			return boss
	var core := attack_nest_target("core", pos, 480.0 if combat_overhaul else 280.0)
	return attack_target("core", pos, 480.0) if core.is_empty() else core

func _update_attacks(dt:float, dash_started: bool = false):
	orbit_clock+=dt
	weapon_owners.clear()
	if body != null:
		for index in range(1, body.parts.size()):
			var part: Dictionary = body.parts[index]
			if part.hp > 0.0: weapon_owners[part.feedback_uid] = part
		for part: Dictionary in _detached_attackers(): weapon_owners[part.feedback_uid] = part
	if not elemental_channels.is_empty(): ElementalWeapons.update(self, dt)
	var haste=(1+passive_strength("haste")*.12)*(1.35 if contracts.has("vow_overclock") else 1.0)
	cooldown.core = maxf(0.0, float(cooldown.get("core", 0.0)) - dt * haste * _weapon_frequency({}))
	if cooldown.core <= 0.0 and (not (training or preview) or training_head):
		var direction = Vector2.ZERO if target_only_fire else head_aim
		if direction.is_zero_approx():
			var victim := _head_attack_target()
			if not victim.is_empty(): direction = _shot_direction(pos, victim.pos)
		if not direction.is_zero_approx():
			head_weapon_angle = direction.angle()
			var stage = head_volley_stage()
			_cast_head(direction.normalized(), stage, not target_only_fire and not head_aim.is_zero_approx())
			cooldown.core = HEAD_INTERVALS[stage] if expedition else LEGACY_HEAD_INTERVALS[stage]
			metric.casts.core = int(metric.casts.get("core", 0)) + 1
	for part: Dictionary in weapon_owners.values():
		casting_part = part
		var id: String = part.id
		if BranchWeapons.SPECS.has(id):
			if not part.has("branch_state"): part.branch_state = BranchWeapons.new()
			if branch_weapons.active() or id == "slipstream": branch_weapons.update(self, dt)
		if id == "gel_lash":
			flagellum = part.get("lash_state", {})
			ElementalWeapons.Flagellum.update(self, dt)
		if Catalog.ACTIVES.has(id):
			_tick_mounted_weapon(part, dt, haste * _weapon_frequency(part), dash_started)
		elif id in Catalog.FUSED:
			part.weapon_clock = float(part.get("weapon_clock", 0.0)) - dt * haste * _weapon_frequency(part)
			if part.weapon_clock <= 0:
				var interval := 0.0 if target_only_fire and not combat_overhaul and target(cast_origin(id),650.0).is_empty() else _cast_fusion(id)
				part.weapon_clock = interval if interval > 0 else .18
				if interval > 0: metric.casts[id] = int(metric.casts.get(id, 0)) + 1
		if id == "gel_lash": part.lash_state = flagellum
	casting_part = {}
	flagellum = {}
	if uses_modern_combat() and _uses_global_bone_follow():
		if links.get("blade", "") == "lance_blade":
			cooldown.bone_follow = float(cooldown.get("bone_follow", 0.0)) - dt * haste
			if cooldown.bone_follow <= 0.0:
				cooldown.bone_follow = ACTIVE_CADENCE.blade
				_follow_bone_mark(cast_origin("blade"), pattern_rank("blade"))

func _mine_builtin_target(id: String, rank: int) -> Dictionary:
	var origin: Vector2 = pos if id == "cleave" else cast_origin(id)
	var reach := float(WEAPON_TARGET_RANGE.get(id, 650.0))
	match id:
		"cleave": reach = CLEAVE_REACH[rank - 1]
		"blade": reach = (104.0 + rank * 12.0 + 8.0 if uses_modern_combat() else 72.0 + rank * 6.0) + 25.0 + rank * 2.0
		"orb": reach = 100.0 + rank * 6.0 + 25.0 + rank * 2.0
	var hits_nests := id in ["shell", "spore", "blade", "orb", "lance", "nest", "prism"]
	var victim := attack_target(id, origin, reach, {}, id in ["nest", "shell"], Vector2.ZERO, hits_nests)
	if victim.is_empty() and hits_nests:
		victim = attack_nest_target(id, origin, reach)
	return victim

func _tick_mounted_weapon(part: Dictionary, dt: float, haste: float, dash_started: bool) -> void:
	var id: String = part.id
	var rank := weapon_combat_rank(part.fusion_level)
	part.weapon_clock=float(part.get("weapon_clock", 0.0))-dt*haste
	var dash_cast: bool = dash_started and (id == "gel_lash" or (not convoy_attacks and id == "slipstream"))
	if part.weapon_clock>0 and not dash_cast:return
	if target_only_fire and not combat_overhaul and target(cast_origin(id), WEAPON_TARGET_RANGE.get(id, 650.0)).is_empty():
		part.weapon_clock = .10
		return
	# Existing weapons still use their four authored attack patterns.
	var l := Catalog.pattern_rank(rank)
	if ElementalWeapons.CADENCE.has(id):
		if elemental_channels.has(part.feedback_uid): return
		if ElementalWeapons.cast(self, id, l, dash_cast):
			part.weapon_clock = ElementalWeapons.CADENCE[id][l - 1]
			if convoy_attacks and id == "tide_sickle": part.weapon_clock += .17
			metric.casts[id] = int(metric.casts.get(id, 0)) + 1
		else:
			part.weapon_clock = .15
		return
	if BranchWeapons.SPECS.has(id):
		if branch_weapons.cast(self, id, l, dash_cast):
			part.weapon_clock = BranchWeapons.cadence(id, l)
			metric.casts[id] = int(metric.casts.get(id, 0)) + 1
		else:
			part.weapon_clock = .15
		return
	var mine_victim: Dictionary = {}
	if combat_overhaul and id != "hunter":
		mine_victim = _mine_builtin_target(id, l)
		if mine_victim.is_empty():
			part.weapon_clock = .10
			return
	var cadence: float = ACTIVE_CADENCE[id]
	if id == "cleave" and l >= 3: cadence *= .83
	if id == "shell" and l >= 3: cadence *= .86
	if uses_modern_combat():
		match id:
			"orb": cadence = .38
			"blade": cadence = _blade_interval(l)
			"hunter": cadence = 1.02 if l == 1 else .88
	part.weapon_clock=cadence
	if id == "cleave" and not _cast_cleave(l):
		part.weapon_clock = .12
		return
	if combat_overhaul and id == "hunter" and not _cast_hunters(rank):
		part.weapon_clock = .10
		return
	metric.casts[id]=int(metric.casts.get(id,0))+1
	match id:
		"chain":
			var damage = (10.0 + l * 6.0) * organ_damage_scale(id, l)
			_cast_chain(1 if l<3 else l-1,[3,5,6,8][l-1],damage,cast_origin(id),_combat_link(id))
		"lance":_cast_lance([2,3,5,7][l-1],l)
		"pool": _cast_pool(l)
		"spore":
			var origin = cast_origin(id)
			var axis: Vector2 = _shot_direction(origin, mine_victim.pos) if combat_overhaul else facing
			_weapon_muzzle(origin, axis, 21.0 + l * 2.0, Color("dca4ff"), id)
			var count: int = [3,5,7,9][l-1]
			var damage = (14.0 + l * 6.0) * organ_damage_scale(id, l)
			var recipe: String = _combat_link(id)
			if recipe == "orb_spore":
				carried_spore = damage * (1.75 if uses_modern_combat() else 1.0)
				count -= 1
			var volley = _next_combo() if recipe in ["pool_spore", "spore_nest"] else 0
			for i in count:
				var direction=axis.rotated((i-(2+l*2)*.5)*.3)
				var shot = projectile(origin,direction*260,damage,"plague",0,4,true,"spore")
				_set_launch_tracking(shot, mine_victim)
				_set_shot_rank(shot, l)
				if volley > 0:
					shot.recipe = recipe
					shot.volley = volley
		"nest":_cast_nest([4,6,8,12][l-1]+pattern_rank("swarm")*2+(6 if contracts.has("vow_hunt") else 0), true)
		"hunter":
			if not combat_overhaul: _cast_hunters(rank)
		"orb", "blade":_cast_orbits(id,l)
		"shell": _cast_shell(l)
		"prism": _cast_prism(l)

func _cast_shell(rank: int):
	var origin = cast_origin("shell")
	var victim = _target_nest(origin, 450.0) if cave is Ironjaw and cave.hatchery_layout else {}
	if victim.is_empty(): victim = attack_target("shell", origin, WEAPON_TARGET_RANGE.shell, {}, true, Vector2.ZERO, true)
	if victim.is_empty() and combat_overhaul: victim = attack_nest_target("shell", origin, WEAPON_TARGET_RANGE.shell)
	if victim.is_empty(): return
	var aim = _shot_direction(origin, victim.pos)
	var count = 2 if rank == 4 else 1
	var scale = organ_damage_scale("shell", rank)
	var volley = _next_combo() if _combat_has_link("shell", "shell_lance") else 0
	_weapon_muzzle(origin, aim, 23.0 + rank * 4.0, Color("ffc181"), "shell")
	for i in count:
		var direction = aim.rotated((i - (count - 1) * .5) * .12)
		var shot = projectile(origin, direction * 640.0, (28.0 + rank * 12.0) * scale, "neutral", 0, 1.14, false, "shell", 115.0)
		_set_shot_rank(shot, rank)
		shot.impact_scale = 1.47 + rank * .13
		shot.blast_radius = 62.0 + rank * 12.0
		shot.blast_damage = (13.0 + rank * 7.0) * scale
		if volley > 0:
			shot.recipe = "shell_lance"
			shot.volley = volley

func _cast_cleave(rank: int) -> bool:
	var reach: float = CLEAVE_REACH[rank - 1]
	var victim = attack_target("cleave", pos, reach)
	if victim.is_empty(): return false
	# The front pincers attack. The organ can be mounted several segments behind them.
	var axis = _shot_direction(pos, victim.pos)
	var origin = clip_to_cave(pos, pos.move_toward(victim.pos, 17.0))
	var width = 1.14 if rank == 4 else .84 + rank * .035
	var damage = (20.0 + rank * 13.0) * organ_damage_scale("cleave", rank)
	var tint = attack_tint("cleave", Color.WHITE)
	_emit_cleave_blade("cleave_sweep", origin, axis, reach, width, rank, tint)
	_sweep_cleave(origin, axis, reach, width, damage)
	if rank == 4:
		var cross = axis.rotated(.30)
		_emit_cleave_blade("cleave_cross", origin, cross, reach * .88, width * .80, rank, Color("ffd7a3"))
	if _combat_has_link("cleave", "cleave_blade"):
		var partner := _combat_partner("cleave_blade","blade")
		var blade_level: int = partner.get("fusion_level",lv("blade"))
		var blade_rank := Catalog.pattern_rank(weapon_combat_rank(blade_level))
		var bite_radius := (69.0 + blade_rank * 10.0) * _link_reach("cleave_blade")
		emit_fx("jaw_open", victim.pos, victim.pos + axis, bite_radius, tint, .16)
		if cleave_bites.size() == MAX_PENDING_BITES: cleave_bites.pop_front()
		cleave_bites.append({"pos": victim.pos, "axis": axis, "at": elapsed + .16,
			"radius": bite_radius, "damage": (36.0 + blade_rank * 21.0) * rank_damage_multiplier(blade_level),
			"organ":casting_part})
	return true

func _emit_cleave_blade(kind: String, origin: Vector2, axis: Vector2, reach: float, width: float, rank: int, tint: Color):
	emit_fx(kind, origin, clip_to_cave(origin, origin + axis * reach), reach, tint, .32, "cleave")
	effects.back().merge({"arc": ElementalWeapons.sweep_arc(self, origin, axis, reach, width), "rank": rank,
		"reverse": kind == "cleave_cross", "heated": false, "finisher": kind == "cleave_cross"})

func _sweep_cleave(origin: Vector2, axis: Vector2, reach: float, half_angle: float, damage: float):
	var threshold = cos(half_angle)
	for victim in nearby(origin, reach):
		var delta: Vector2 = victim.pos - origin
		if delta.length_squared() >= 25.0 and delta.normalized().dot(axis) < threshold: continue
		if not line_clear(origin, victim.pos): continue
		var dealt = deal(victim, damage, "blade", true, "cleave", mine_hit_origin(origin))
		if dealt > 0.0:
			victim.bleed = maxf(float(victim.bleed), 3.0)
			victim.bleed_element = Catalog.WEAPON_ELEMENTS.cleave
		_impact_on(victim, victim.pos, axis.angle(), dealt, attack_tint("cleave", Catalog.COLORS.blade), 1.18, "cleave")

func _update_cleave_bites():
	while not cleave_bites.is_empty() and cleave_bites[0].at <= elapsed:
		var bite = cleave_bites.pop_front()
		casting_part = bite.get("organ", {})
		var tint = attack_tint("cleave_blade", Color.WHITE)
		emit_fx("jaw_snap", bite.pos, bite.pos + bite.axis, bite.radius, tint, .31)
		_record_link_feedback("cleave_blade", bite.pos, bite.axis, "blade")
		for victim in nearby(bite.pos, bite.radius):
			if not line_clear(bite.pos, victim.pos): continue
			var dealt = deal(victim, bite.damage, "blade", true, "cleave_blade", mine_hit_origin(bite.pos))
			if dealt > 0.0:
				victim.bleed = maxf(float(victim.bleed), 4.0)
				victim.bleed_element = Catalog.WEAPON_ELEMENTS.cleave
			if victim.kind in ["grunt", "runner", "shooter"]: victim.knock += Vector2(victim.pos).direction_to(bite.pos) * 145.0
			_impact_on(victim, victim.pos, Vector2(bite.axis).angle(), dealt, attack_tint("cleave_blade", Catalog.COLORS.blade), 1.38, "cleave_blade")
		casting_part = {}

func _cast_prism(rank: int):
	var origin = cast_origin("prism")
	var victim = attack_target("prism", origin, 600.0, {}, false, Vector2.ZERO, true)
	if combat_overhaul and victim.is_empty(): victim = attack_nest_target("prism", origin, 600.0)
	if victim.is_empty(): return
	var chosen = prism_rng.randi_range(0, 2)
	if chosen == last_prism: chosen = (chosen + 1 + prism_rng.randi_range(0, 1)) % 3
	last_prism = chosen
	var aim = _shot_direction(origin, victim.pos)
	var family: String = PRISM_FAMILIES[chosen]
	if _combat_has_link("prism", "prism_orb"):
		var ward = _prism_ward_in_range(origin, victim.pos)
		if ward != Vector2.INF:
			var damage := (44.0 + rank * 24.0) * rank_damage_multiplier(lv("prism"))
			var bolt = _launch_guided(ward, victim, 660.0, damage, family, "prism_bolt", 630.0, 150.0)
			bolt.prism_rank = rank
			bolt.pressure_recipe = "prism_orb"
			bolt.impact_scale = 1.40 + rank * .20
			_set_shot_rank(bolt, rank)
			_link_fx("prism_orb", origin, ward, family)
			return
	var count: int = [3, 4, 5, 7][rank - 1]
	_weapon_muzzle(origin, aim, 18.0 + rank * 3.0, Catalog.COLORS[family], "prism")
	for i in count:
		_fire_prism_round(origin, aim.rotated((i - (count - 1) * .5) * .135), family, rank, victim)

func _prism_ward_in_range(origin: Vector2, at: Vector2) -> Vector2:
	for ward in orbit_positions("orb"):
		if line_clear(ward, at) and line_clear(origin, ward): return ward
	return Vector2.INF

func _fire_prism_round(origin: Vector2, direction: Vector2, family: String, rank: int, victim: Dictionary):
	var visual: String = {"storm": "prism_arc", "blade": "prism_needle", "plague": "prism_spore"}[family]
	var scale = organ_damage_scale("prism", rank)
	var shot = projectile(origin, direction * (710.0 if family == "storm" else 560.0), (10.0 + rank * 5.0) * scale, family,
		1 + int(rank >= 3) if family == "blade" else 0, 1.8, family != "blade", visual, 82.0)
	_set_launch_tracking(shot, victim)
	_set_shot_rank(shot, rank)
	if family == "plague":
		shot.blast_radius = 36.0 + rank * 3.5
		shot.blast_damage = (5.0 + rank * 3.0) * scale

func cast_origin(id: String) -> Vector2:
	if body == null: return pos
	var part := casting_part
	if part.get("id", "") != id:
		var index: int = body.module_index(id)
		if index <= 0: return pos
		part = body.parts[index]
	var at: Vector2 = part.position
	# A spider's extended socket can overlap a ledge while the body turns.
	if cave.wall_blocked(at, 2): return clip_to_cave(pos, at, 2)
	return at

func _cast_chain(branches:int, jumps:int, damage:float, origin:Vector2=Vector2.INF, recipe: String = ""):
	if origin == Vector2.INF: origin = pos
	var targets = {}
	var first: Dictionary = {}
	var conductor = passive_strength("conductor")
	var volley = _next_combo() if recipe == "chain_pool" else 0
	for branch in branches + (1 if tier("storm") >= 2 else 0):
		var victim = attack_target("chain", origin, 600.0, targets)
		if victim.is_empty(): break
		if first.is_empty(): first = victim
		targets[victim.uid] = true
		var count = jumps + (1 if victim.conduct > 0 and conductor > 0 else 0)
		var arc = _launch_arc(origin, victim, damage, 600.0)
		if uses_modern_combat():
			arc.chain_arc = ChainArc.describe(lv("chain"), branch, _shot_direction(origin, first.pos), 29.0, true)
		arc.chain = {"left": count - 1, "increment": damage * (.04 + conductor * .04) if conductor > 0 else 0.0,
			"burst": damage * .7 if pattern_rank("chain") == 4 else 0.0, "targets": targets}
		if recipe == "chain_pool":
			arc.recipe = recipe
			arc.volley = volley
	if uses_modern_combat() and not first.is_empty():
		_weapon_muzzle(origin, _shot_direction(origin, first.pos), 16.0 + 2.0 * pattern_rank("chain"), Catalog.COLORS.storm, "chain")
	if recipe == "chain_orb" and not first.is_empty():
		_cast_relay_arc(origin, first, targets, jumps, damage)

func _cast_relay_arc(origin: Vector2, first: Dictionary, targets: Dictionary, jumps: int, damage: float):
	var part := casting_part
	var partner := _combat_partner("chain_orb","orb")
	if not partner.is_empty(): casting_part = partner
	var positions = orbit_positions("orb")
	casting_part = part
	var reach := 460.0 * _link_reach("chain_orb")
	positions.sort_custom(func(a, b): return Vector2(a).distance_squared_to(origin) > Vector2(b).distance_squared_to(origin))
	var relay_origin = Vector2.INF
	var victim: Dictionary = {}
	for at in positions:
		if not line_clear(origin, at): continue
		victim = target(at, reach, targets)
		if not victim.is_empty():
			relay_origin = at
			break
		if relay_origin == Vector2.INF and Vector2(at).distance_to(first.pos) <= reach and line_clear(at, first.pos):
			relay_origin = at
	if relay_origin == Vector2.INF: return
	var solo = victim.is_empty()
	if solo: victim = first
	targets[victim.uid] = true
	var relay_scale = (1.24 if solo else 1.05) if uses_modern_combat() else (.55 if solo else .78)
	var relay = _launch_arc(relay_origin, victim, damage * relay_scale, reach)
	relay.visual = "relay_arc"
	relay.pressure_recipe = "chain_orb"
	if uses_modern_combat():
		relay.chain_arc = ChainArc.describe(lv("chain"), 5, Vector2(relay.velocity).normalized(), 30.0, false)
	relay.chain = {"left": 0 if solo else maxi(1, jumps / 2), "increment": 0.0, "burst": 0.0, "targets": {victim.uid: true}}
	_link_fx("chain_orb", origin, relay_origin, "storm", victim.pos)

func _launch_arc(at: Vector2, victim: Dictionary, damage: float, reach: float, visited: Dictionary = {}) -> Dictionary:
	var arc = _launch_guided(at, victim, ARC_SPEED, damage, "storm", "arc", reach, 105.0, "chain", true)
	_set_shot_rank(arc, maxi(lv("chain"), lv("orb")))
	arc.hit = visited
	return arc

func _acid_flight_time(distance: float) -> float:
	return clampf(distance / ACID_SPEED, .32, .86)

func _cast_pool(rank: int, organ: String = "pool") -> bool:
	var origin = cast_origin(organ)
	var used = {}
	var deep = organ == "plague_fused"
	var split = deep and split_pools
	var count = (2 if split else 1) if deep else rank
	var volley = _next_combo() if deep else 0
	var first_landing = Vector2.INF
	for i in count:
		var victim = attack_target(organ, origin, WEAPON_TARGET_RANGE.pool, used)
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
			if pool_motion_step > 0.0:
				var step = landing - Vector2(victim.get("pool_previous_pos", landing))
				var lead = (step * (_acid_flight_time(origin.distance_to(landing)) / pool_motion_step)).limit_length(94.0)
				var predicted = clip_to_cave(landing, landing + lead, 5.0)
				if line_clear(origin, predicted): landing = predicted
		if landing.distance_squared_to(origin) < 1.0: landing = origin + facing * 18.0
		if i == 0: first_landing = landing
		var direction = _shot_direction(origin, landing)
		var distance = origin.distance_to(landing)
		var speed = distance / _acid_flight_time(distance) if uses_modern_combat() else ACID_SPEED
		var seed_shot = projectile(origin, direction * speed, 0.0, "plague", 0, 1.6, false, "acid", 76.0, organ)
		_set_shot_rank(seed_shot, rank)
		seed_shot.goal = landing
		seed_shot.pool_rank = rank
		seed_shot.deep = deep
		seed_shot.split_pool = split
		seed_shot.pool_volley = volley
		if uses_modern_combat():
			seed_shot.lob_height = clampf(distance * .26, 37.0, 114.0)
		if not uses_modern_combat() or i == 0:
			_weapon_muzzle(origin, direction, 13.0 + rank * 2.0, Catalog.COLORS.plague, organ)
	if deep and first_landing.is_finite(): _link_fx(organ, origin, first_landing, "plague")
	return not used.is_empty()

func _cast_lance(count:int, rank:int):
	var origin = cast_origin("lance")
	var victim = attack_target("lance", origin, WEAPON_TARGET_RANGE.lance, {}, false, Vector2.ZERO, true)
	if combat_overhaul and victim.is_empty(): victim = attack_nest_target("lance", origin, WEAPON_TARGET_RANGE.lance)
	if combat_overhaul and victim.is_empty(): return
	var aim=facing if victim.is_empty() else _shot_direction(origin, victim.pos)
	lance_axis = aim
	var recipe: String = "lance_blade" if _combat_has_link("lance", "lance_blade") else _combat_link("lance")
	var volley = _next_combo() if recipe == "lance_blade" else 0
	var damage = (12.0 + rank * 7.0) * organ_damage_scale("lance", rank)
	_weapon_muzzle(origin, aim, 17.0 + rank * 4.0, Color("ffefd0"), "lance")
	for layer in (2 if rank==4 else 1):
		for i in count:
			var direction=aim.rotated((i-(count-1)*.5)*.13+layer*.05)
			var shot = projectile(origin,direction*(590-layer*55),damage,"blade",[2,2,4,6][rank-1]+(1 if tier("blade")>0 else 0),2,false,"lance")
			_set_shot_rank(shot, rank)
			if recipe == "lance_blade":
				shot.recipe = recipe
				shot.volley = volley
			if recipe == "orb_lance" and i == 0 and layer == 0:
				for at in orbit_positions("orb"):
					if at.distance_to(origin) < 24 or not line_clear(origin, at): continue
					var flank = target(at, 450, {} if victim.is_empty() else {victim.uid: true})
					if flank.is_empty(): flank = victim
					if flank.is_empty() or not line_clear(at, flank.pos): continue
					shot.goal = at
					shot.velocity = origin.direction_to(at) * 590
					shot.relay_target = flank
					break

func _cast_nest(count:int, linked: bool = false):
	var origin = cast_origin("nest")
	var victim = attack_target("nest", origin, WEAPON_TARGET_RANGE.nest, {}, true, Vector2.ZERO, true)
	if combat_overhaul and victim.is_empty(): victim = attack_nest_target("nest", origin, WEAPON_TARGET_RANGE.nest)
	if target_only_fire and victim.is_empty(): return
	var aim=facing if victim.is_empty() else _shot_direction(origin, victim.pos)
	var recipe: String = _combat_link("nest") if linked else ""
	var skill_rank := weapon_combat_rank(lv("nest"))
	var rank := Catalog.pattern_rank(skill_rank)
	var damage := (15.0 + rank * 7.0) * organ_damage_scale("nest", rank) * _swarm_damage_multiplier()
	if recipe in ["hunter_nest", "spore_nest"]:
		_set_thorn_charge(damage)
		count -= 1
	elif recipe == "lance_nest" and not victim.is_empty():
		var direction = lance_axis.normalized()
		var carried = mini(3, count)
		for i in carried:
			var at = clip_to_cave(origin, origin - direction * (10.0 + i * 18.0))
			var splinter = projectile(at, direction * (490 + i * 28), damage * 1.65, "brood", 2, 1.6, false, "thorn")
			splinter.pressure_recipe = recipe
			_set_shot_rank(splinter, rank)
			if uses_modern_combat():
				splinter.nest_flight = ThornFlight.describe(skill_rank, i, carried, at.distance_to(victim.pos), false, ThornFlight.CONTACT_HEIGHT)
		count -= carried
		_link_fx(recipe, origin, clip_to_cave(origin, origin + direction * 160), "brood")
	_weapon_muzzle(origin, aim, 23.0 + rank * 3.0, Color("ffbd7b"), "nest")
	for i in count:
		var muzzle = clip_to_cave(origin, origin + Vector2.from_angle(i*2.4)*28)
		var thorn = projectile(muzzle,aim.rotated((i-(count-1)*.5)*.12)*420,damage,"brood",1 if rank>=3 else 0,3,true,"thorn")
		_set_launch_tracking(thorn, victim)
		thorn.boss_echo = rank == Catalog.PATTERN_LEVELS
		_set_shot_rank(thorn, rank)
		if uses_modern_combat() and linked and skill_rank > 0:
			var reach: float = 270.0 if victim.is_empty() else muzzle.distance_to(victim.pos) - victim.radius - 5.0
			thorn.nest_flight = ThornFlight.describe(skill_rank, i, count, reach, true)
			thorn.nest_flight.aim = aim
			thorn.nest_flight.cast_origin = origin

func _cast_hunters(rank:int) -> bool:
	var used={}
	var recipe: String = _combat_link("hunter")
	var volley = _next_combo() if recipe == "chain_hunter" else 0
	var damage := (12.0 + Catalog.pattern_rank(rank) * 8.0) * organ_damage_scale("hunter", rank) * _swarm_damage_multiplier()
	var airborne = hunters_in_flight() if uses_modern_combat() else {}
	var focus = target(cast_origin("hunter"), 660, {}, true) if uses_modern_combat() and not combat_overhaul else {}
	if not focus.is_empty() and focus.kind not in ["elite", "boss"]: focus = {}
	var formation = hunter_positions(hunter_count(rank))
	for slot in formation.size():
		var flight: Dictionary = airborne.get(slot, {})
		if not flight.is_empty() and not flight.has("escort_return"): continue
		var at: Vector2 = formation[slot]
		var launch: Vector2 = flight.get("pos", at)
		var victim: Dictionary = {}
		var returning = false
		if recipe == "blade_hunter" and used.is_empty():
			for enemy in nearby(pos, 155):
				if enemy.hp > 0 and enemy.get("blade_guard", 0.0) > elapsed and line_clear(at, enemy.pos):
					victim = enemy
					returning = true
					break
		if combat_overhaul:
			var marked := marked_attack_target("hunter", launch, 660.0, used, Vector2.ZERO, true)
			if not marked.is_empty():
				victim = marked
				returning = false
			elif not victim.is_empty() and (launch.distance_squared_to(victim.pos) > weapon_target_range("hunter", 660.0) ** 2
					or not view_rect().has_point(victim.pos) or not _target_visible_from(launch, victim.pos)):
				victim = {}
				returning = false
			if victim.is_empty(): victim = attack_target("hunter", launch, 660.0, used, true, Vector2.ZERO, true)
			if victim.is_empty(): victim = attack_target("hunter", launch, 660.0, {}, true, Vector2.ZERO, true)
			if victim.is_empty(): victim = attack_nest_target("hunter", launch, 660.0)
		else:
			if victim.is_empty() and not focus.is_empty() and line_clear(at, focus.pos): victim = focus
			if victim.is_empty(): victim=target(at,660,used,true)
			if victim.is_empty():victim=target(at,660,{},true)
		if victim.is_empty():continue
		if not flight.is_empty() and not line_clear(launch, victim.pos): continue
		used[victim.uid]=true
		var speed := HUNTER_ESCORT_SPEED if uses_modern_combat() else HUNTER_SPEED
		var shot = _launch_guided(launch, victim, speed, damage, "brood", "hunter", 660.0, 84.0, "hunter", true)
		_set_shot_rank(shot, rank)
		if uses_modern_combat():
			shot.hunter_slot = slot
			if not flight.is_empty(): flight.dead = true
		if recipe in ["hunter_nest", "chain_hunter", "blade_hunter"]:
			shot.recipe = recipe
			shot.returning_hunter = returning
			if volley > 0: shot.volley = volley
			if returning: victim.blade_guard = 0.0
	return not used.is_empty()

func hunter_count(rank: int) -> int:
	if rank <= 0: return 0
	return Catalog.HUNTER_COUNTS[rank - 1] + pattern_rank("swarm") + (3 if contracts.has("vow_hunt") else 0)

func _swarm_damage_multiplier() -> float:
	return 1.0 + Catalog.extra_levels(lv("swarm")) * .05

func hunters_in_flight() -> Dictionary:
	var deployed = {}
	for shot in shots:
		if shot.has("hunter_slot") and not shot.dead and shot.get("mount_uid", -1) == casting_part.get("feedback_uid", -1):
			deployed[shot.hunter_slot] = shot
	return deployed

func hunter_positions(number: int) -> Array:
	var origin = cast_origin("hunter")
	var positions = []
	for i in number:
		if uses_modern_combat():
			positions.append(_hunter_escort_point(origin, i))
		else:
			var offset = Vector2.from_angle(i * TAU / number + elapsed * .8) * 82.0
			positions.append(clip_to_cave(origin, origin + offset))
	return positions

func _hunter_escort_point(origin: Vector2, slot: int) -> Vector2:
	var row = floori(slot * .5)
	var side = 1.0 if slot % 2 == 0 else -1.0
	var phase = elapsed * 3.2 + slot * .8
	var offset = -facing * (18.0 + row * 26.0 + slot % 2 * 8.0 + cos(phase) * 6.0)
	offset += facing.orthogonal() * side * (49.0 + sin(phase) * 10.0 + row % 2 * 12.0)
	return clip_to_cave(origin, origin + offset)

func _hunter_destination(shot: Dictionary, dt: float) -> Vector2:
	var start: Vector2 = shot.pos
	var goal: Vector2 = shot.locked.pos
	var distance = start.distance_to(goal)
	var radius: float = shot.locked.radius
	var clearance = smoothstep(radius + 14.0, radius + 153.0, distance)
	var age = maxf(0.0, elapsed - float(shot.born))
	var side = 1.0 if int(shot.hunter_slot) % 2 == 0 else -1.0
	var flutter = side * (.60 * exp(-age * 5.5) + .43 * sin(age * 14.0)) * clearance
	return start + _shot_direction(start, goal).rotated(flutter) * minf(HUNTER_ESCORT_SPEED * dt, maxf(1.0, distance))

# A returning escort keeps its slot until it reaches the organ or takes off
# again on the next cast. The return leg does not participate in combat.
func _finish_hunter_sortie(shot: Dictionary, visible: Rect2) -> bool:
	if casting_part.get("id", "") != "hunter": return true
	var rank = lv("hunter")
	var slot: int = shot.hunter_slot
	if rank == 0 or slot >= hunter_count(rank): return true
	var start: Vector2 = shot.pos
	var home = _hunter_escort_point(cast_origin("hunter"), slot)
	var length = start.distance_to(home)
	if length < 4.0: return true
	var axis = start.direction_to(home)
	var side = 1.0 if slot % 2 == 0 else -1.0
	var bend = start - axis * minf(24.0, length * .18) + axis.orthogonal() * side * minf(67.0, length * .36)
	_keep_impact_trail(shot, visible)
	shot.escort_return = {"start": start, "bend": bend, "age": 0.0, "duration": clampf(length / HUNTER_RETURN_SPEED, .25, .72)}
	shot.path = PackedVector2Array([start])
	return false

func _advance_hunter_return(shot: Dictionary, dt: float) -> bool:
	if casting_part.get("id", "") != "hunter": return true
	var rank = lv("hunter")
	var slot: int = shot.hunter_slot
	if rank == 0 or slot >= hunter_count(rank): return true
	var home = _hunter_escort_point(cast_origin("hunter"), slot)
	var flight: Dictionary = shot.escort_return
	flight.age += dt
	var t = clampf(flight.age / flight.duration, 0.0, 1.0)
	var first: Vector2 = Vector2(flight.start).lerp(flight.bend, t)
	var second: Vector2 = Vector2(flight.bend).lerp(home, t)
	var start: Vector2 = shot.pos
	var next = first.lerp(second, t)
	var finish = clip_to_cave(start, next)
	if not finish.is_equal_approx(next):
		if not line_clear(start, home): return true
		finish = start.move_toward(home, HUNTER_RETURN_SPEED * dt)
	if not finish.is_equal_approx(start): shot.velocity = (finish - start) / dt
	Trajectory.record(shot, finish)
	return finish.distance_squared_to(home) <= 4.0 * 4.0 or t >= 1.0

func _blade_interval(rank: int) -> float:
	return .93 if rank >= 3 else 1.14

func blade_extension(rank: int) -> float:
	var remaining = float(cooldown.get("blade", 0.0))
	var interval = _blade_interval(rank)
	return maxf(1.0 - smoothstep(0.0, .22, remaining), smoothstep(interval - .27, interval, remaining))

func orbit_positions(id:String)->Array:
	var l := pattern_rank(id)
	if l<=0:return []
	var ward = id == "orb"
	var number: int = ([2,3,4,6] if ward else [3,4,6,8])[l-1]
	var radius = (100.0 if ward else 72.0) + l * 6.0
	var spin = 2.0 if ward else -3.3
	if uses_modern_combat():
		if ward: spin = WARD_SPIN
		else:
			spin = -TAU * BLADE_TURN_PER_SWEEP / (number * _blade_interval(l))
			radius = lerpf(BLADE_REST_RADIUS, 104.0 + l * 12.0, blade_extension(l))
	var origin = cast_origin(id)
	var result=[]
	for i in number:
		var at = origin + Vector2.from_angle(i * TAU / number + orbit_clock * spin) * radius
		result.append(clip_to_cave(origin, at))
	return result

func ward_wires(positions: Array) -> Array[PackedVector2Array]:
	var wires: Array[PackedVector2Array] = []
	var count = positions.size()
	if count < 2: return wires
	for i in (1 if count == 2 else count):
		var start: Vector2 = positions[i]
		var end: Vector2 = positions[(i + 1) % count]
		if start.distance_squared_to(end) > 16.0 * 16.0 and line_clear(start, end):
			wires.append(PackedVector2Array([start, end]))
	return wires

func _cast_orbits(id:String, rank:int):
	var reach = 25.0 + rank * 2.0
	var recipe: String = _combat_link(id)
	var ward = id == "orb"
	var family = "storm" if ward else "blade"
	var damage = (5.0 + rank * 4.0) * organ_damage_scale(id, rank)
	var origin = cast_origin(id)
	var points = orbit_positions(id)
	var paths: Array[PackedVector2Array] = []
	for at in points:
		var start: Vector2 = origin.move_toward(at, BLADE_REST_RADIUS) if uses_modern_combat() and not ward else at
		paths.append(PackedVector2Array([start, at]))
	if uses_modern_combat():
		if ward: paths.append_array(ward_wires(points))
		else: damage *= 2.5
	var dragged = false
	var struck = {}
	var chains = 0
	for i in paths.size():
		var start: Vector2 = paths[i][0]
		var end: Vector2 = paths[i][1]
		var wire = ward and i >= points.size()
		var width = (13.0 + rank * 2.2) if wire else (reach + 8.0 if uses_modern_combat() and not ward else reach)
		var contact = Vector2.INF
		var contact_from = start
		if recipe == "blade_pool" and not dragged and body != null and body.velocity.length_squared() > 70.0 * 70.0:
			dragged = _drag_poison(start, end)
		for core in nests:
			if core.hp <= 0.0 or (uses_modern_combat() and struck.has(core.uid)): continue
			var from = Geometry2D.get_closest_point_to_segment(core.pos, start, end)
			if from.distance_to(core.pos) > width + NEST_HIT_RADIUS or not line_clear(from, core.pos): continue
			if damage_nest(core, damage) <= 0.0: continue
			struck[core.uid] = true
			if ward and not contact.is_finite():
				contact = core.pos
				contact_from = from
		var center = start.lerp(end, .5)
		for enemy in nearby(center, start.distance_to(center) + width, MAX_TARGET_RADIUS if uses_modern_combat() else 0.0):
			if uses_modern_combat() and struck.has(enemy.uid): continue
			var from = Geometry2D.get_closest_point_to_segment(enemy.pos, start, end)
			if from.distance_to(enemy.pos) > width + float(enemy.radius) or not line_clear(from, enemy.pos): continue
			struck[enemy.uid] = true
			var dealt = deal(enemy, damage * (.80 if wire else 1.0), family, true, id, mine_hit_origin(from))
			_impact_on(enemy, enemy.pos, from.angle_to_point(enemy.pos), dealt, attack_tint(id, Catalog.COLORS[family]), .92, id)
			if ward:
				enemy.conduct = 3.0
				if dealt > 0.0 and not contact.is_finite():
					contact = enemy.pos
					contact_from = from
			elif dealt > 0.0:
				enemy.bleed=4.0
				enemy.bleed_element = Catalog.attack_element(id)
			if recipe == "blade_hunter" and (dealt > 0.0 or enemy.get("ward", 0.0) > 0.0):
				enemy.blade_guard = elapsed + .80
			elif recipe == "orb_spore" and not wire and carried_spore > 0.0:
				blast(from, 56.0 + pattern_rank("spore") * 7.0, carried_spore, "plague", recipe)
				carried_spore = 0.0
				_link_fx(recipe, from, enemy.pos, "plague")
			if ward and rank >= 3 and (not uses_modern_combat() or chains < rank):
				var next=target(enemy.pos,130,{enemy.uid:true})
				if not next.is_empty():
					chains += 1
					_launch_arc(enemy.pos, next, 10.0 * organ_damage_scale(id, rank), 130.0, {enemy.uid: true})
		if contact.is_finite():
			emit_fx("ward_contact", contact_from, contact, 28.0, attack_tint("orb", Catalog.COLORS.storm), .20)
	if not uses_modern_combat() and recipe == "lance_blade": _follow_bone_mark(origin, rank)
	if rank != 4: return
	if uses_modern_combat() and not ward:
		for at in points:
			if origin.distance_squared_to(at) < BLADE_REST_RADIUS * BLADE_REST_RADIUS: continue
			var shard = projectile(at, origin.direction_to(at) * 430.0, 14.0 * organ_damage_scale(id, rank),
				family, 1, .60, false, "lance", 58.0, id)
			_set_shot_rank(shard, rank)
			shard.hit = struck.duplicate()
	elif not uses_modern_combat() and int(orbit_clock * 5.0) % 10 == 0:
		for i in 6: projectile(origin, Vector2.from_angle(i * TAU / 6.0) * 430, 24.0 * organ_damage_scale(id, rank), family, 2, 2, false, "thorn" if ward else "lance")

func _follow_bone_mark(origin: Vector2, rank: int):
	for enemy in nearby(origin, 248.0 * _link_reach("lance_blade")):
		var mark := _bone_mark(enemy)
		if enemy.hp <= 0.0 or mark.get("until", 0.0) <= elapsed: continue
		if enemy.kind == "boss" and Boss.damage_multiplier(enemy) <= 0.0: continue
		if not line_clear(origin, enemy.pos) or not _consume_combo(mark.get("volley", 0)): continue
		_set_bone_mark(enemy, 0.0, 0)
		var partner := _combat_partner("lance_blade", "lance")
		var lance_level: int = partner.get("fusion_level", lv("lance"))
		var damage := (63.0 + (rank + Catalog.pattern_rank(weapon_combat_rank(lance_level))) * 15.0) * rank_damage_multiplier(maxi(lance_level, lv("blade")))
		deal(enemy, damage, "blade", true, "lance_blade", mine_hit_origin(origin))
		for side in 6:
			var axis = Vector2.from_angle(side * TAU / 6.0 + orbit_clock)
			projectile(enemy.pos, axis * 365.0, 17.0 + rank * 6.0, "blade", 0, .56, false, "lance").hit[enemy.uid] = true
		_link_fx("lance_blade", origin, enemy.pos, "blade")
		return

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

func _record_link_feedback(recipe: String, at: Vector2, axis: Vector2, family: String):
	link_events[recipe] = int(link_events.get(recipe, 0)) + 1
	if not uses_modern_combat(): return
	link_feedback = {"recipe": recipe, "family": family, "until": elapsed + .85}
	_combo_ink(at, axis, family)

func _combo_ink(at: Vector2, axis: Vector2, family: String):
	if view_rect().grow(48.0).has_point(at):
		emit_fx("combo_hit", at, at, 73.0, Color.WHITE, .33)
		effects[-1].family = family
		effects[-1].angle = axis.angle()

func _link_fx(recipe: String, at: Vector2, finish: Vector2, family: String, ink_at: Vector2 = Vector2.INF):
	_record_link_feedback(recipe, ink_at if ink_at.is_finite() else finish, finish - at, family)
	match recipe:
		"chain_hunter": emit_fx("hunter_lightning", finish, at, 58, Catalog.COLORS.storm, .60)
		"chain_orb": emit_fx("storm_network", at, finish, 45, attack_tint(recipe, Catalog.COLORS.storm), .55)
		"storm_fused": emit_fx("storm_beam", at, finish, 58, attack_tint(recipe, Catalog.COLORS.storm), .33)
		"prism_orb": emit_fx("prism_relay", at, finish, 45, Catalog.COLORS[family], .46)
		"shell_lance": emit_fx("shell_shatter", at, finish, 73, attack_tint(recipe, Color.WHITE), .38)
		"pool_spore": emit_fx("poison_eruption", at, finish, 68, attack_tint(recipe, Color.WHITE), .62)
		_: emit_fx("link", at, finish, 42, attack_tint(recipe, Catalog.COLORS[family]), .34, recipe)

func _drag_poison(start: Vector2, finish: Vector2) -> bool:
	for zone in zones:
		if zone.hostile or not zone.get("main_pool", false) or zone.life < .40: continue
		var at = Geometry2D.get_closest_point_to_segment(zone.pos, start, finish)
		if at.distance_to(zone.pos) > zone.radius + 18 or not line_clear(at, zone.pos): continue
		if float(zone.get("next_drag", 0.0)) > elapsed: continue
		zone.next_drag = elapsed + .52
		zone.life -= .28
		var end = clip_to_cave(at, at - body.velocity.normalized() * 110)
		for i in 3:
			add_pool(at.lerp(end, i / 2.0), mini(3, lv("pool")), 1.65)
			zones[-1].pressure_recipe = "blade_pool"
		_link_fx("blade_pool", at, end, "plague")
		return true
	return false

func _cast_fusion(id: String) -> float:
	if id == "plague_fused": return 2.8 if _cast_pool(Catalog.PATTERN_LEVELS, id) else 0.0
	var at = cast_origin(id)
	var hits_nests := id in ["blade_fused", "brood_fused"]
	var victim = attack_target(id, at, 700.0, {}, true, Vector2.ZERO, hits_nests)
	if combat_overhaul and victim.is_empty() and hits_nests: victim = attack_nest_target(id, at, 700.0)
	if victim.is_empty(): return 0.0
	var axis = _shot_direction(at, victim.pos)
	var growth := rank_damage_multiplier(lv(id))
	match id:
		"storm_fused":
			var end = clip_to_cave(at, at + axis * minf(710, at.distance_to(victim.pos) + 120))
			for enemy in nearby((at + end) * .5, at.distance_to(end) * .5 + 58):
				var closest = Geometry2D.get_closest_point_to_segment(enemy.pos, at, end)
				if closest.distance_to(enemy.pos) > enemy.radius + 13 or not line_clear(closest, enemy.pos): continue
				var extra = 1.0 + passive_strength("conductor") * .09 if enemy.conduct > 0 else 1.0
				var dealt = deal(enemy, (202.0 if enemy.uid == victim.uid else 84.0) * extra * growth, "storm", true, id, mine_hit_origin(at))
				_impact_on(enemy, enemy.pos, axis.angle(), dealt, attack_tint(id, Catalog.COLORS.storm), 1.38, id)
			_link_fx(id, at, end, "storm", victim.pos)
			return .98
		"blade_fused":
			for side in [-1, 0, 1]:
				var direction = axis.rotated(side * .065)
				var end = clip_to_cave(at, at + direction * 585)
				var shot = projectile(at, direction * 615, 68.0 * growth, "blade", 7, 1.1, false, "lance", 58.0, id)
				_set_shot_rank(shot, Catalog.PATTERN_LEVELS)
				shot.goal = end
				shot.return_to = at
			_link_fx(id, at, victim.pos, "blade")
			return .84
		"brood_fused":
			var offset = Vector2.from_angle(fused_hunter_turn * 2.39996323) * 73
			fused_hunter_turn += 1
			var source = clip_to_cave(at, at + offset)
			var damage := (66.0 + pattern_rank("swarm") * 8.0) * growth * _swarm_damage_multiplier()
			var shot = _launch_guided(source, victim, HUNTER_SPEED, damage, "brood", "hunter", 700, 90, id, true)
			_set_shot_rank(shot, Catalog.PATTERN_LEVELS)
			shot.fused_hunter = true
			return maxf(.20, .42 - pattern_rank("swarm") * .03 - (.05 if contracts.has("vow_hunt") else 0.0))
	return 0.0

func _shot_direction(at: Vector2, aim: Vector2) -> Vector2:
	var direction = at.direction_to(aim)
	return facing if direction.is_zero_approx() else direction

func _launch_guided(at: Vector2, victim: Dictionary, speed: float, damage: float, family: String, visual: String,
		reach: float, trail: float, weapon: String = "", single_contact: bool = false) -> Dictionary:
	var shot = projectile(at, _shot_direction(at, victim.pos) * speed, damage, family, 0, 1.6, false, visual, trail, weapon)
	shot.locked = victim
	if single_contact: shot.targeted_contact = true
	shot.lock_range = reach
	shot.path = PackedVector2Array([at])
	return shot

func uses_ranked_penetration() -> bool:
	return false

func projectile(at:Vector2, velocity:Vector2, damage:float, family:String, pierce:int, life:float, homing:bool, visual:String,
		trail: float = 58.0, weapon: String = "") -> Dictionary:
	# Pass the owning skill here when its projectile visual uses a different ID.
	var owner: String = weapon if not weapon.is_empty() else SHOT_WEAPONS.get(visual, visual if Catalog.CARDS.has(visual) else "neutral")
	var ranked := uses_ranked_penetration()
	var rank := 1
	if ranked: rank = head_volley_stage() + 1 if visual == "core" else lv(owner)
	var ricochet = contracts.has("vow_ricochet") and visual in ["lance", "thorn", "prism_needle"] \
		and (not ranked or Balance.projectile_contact_limit(rank) > 1)
	var shot = Trajectory.create(at, velocity, life, trail, elapsed, homing)
	shot.merge({"damage":damage*(.85 if ricochet else 1.0),"family":family,"homing":homing,"visual":visual,"hit":{},"dead":false,"bounce":ricochet})
	shot.source_weapon = owner
	if ranked:
		shot.penetration_rank = clampi(rank, 1, Catalog.MAX_LEVEL)
		shot.direct_contacts = 0
	else:
		shot.pierce = pierce
	if not uses_modern_combat() and cat_gunner_feedback and SMOKE_STYLES.has(visual):
		_shot_serial += 1
		var style: Dictionary = SMOKE_STYLES[visual]
		if _shot_serial % int(style.stride) == 0: shot.smoke_next = float(style.gap) * .3
	shot.mount_uid = casting_part.get("feedback_uid", -1)
	if casting_part.has("item_uid"): shot.item_uid = casting_part.item_uid
	shots.append(shot)
	return shot

func _set_shot_rank(shot: Dictionary, rank: int):
	if rank <= 0 or not (uses_modern_combat() or campaign_armory): return
	shot.visual_rank = Catalog.pattern_rank(rank)
	shot.visual_scale = PROJECTILE_SCALES[shot.visual_rank - 1]

func _weapon_muzzle(at: Vector2, axis: Vector2, size: float, color: Color, source: String):
	if uses_modern_combat():
		if view_rect().grow(64.0).has_point(at):
			emit_fx("weapon_muzzle", at, at + axis, size, color, .13, source)
	elif cat_gunner_feedback:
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
		casting_part = _effect_weapon_owner(shot)
		if shot.dead or _advance_friendly(shot, dt, visible):
			if shot.get("branch_shot", false): branch_weapons.finish_projectile(self, shot)
			_keep_impact_trail(shot, visible)
			shots.remove_at(i)
	casting_part = {}
	for i in range(enemy_shots.size() - 1, -1, -1):
		var shot: Dictionary = enemy_shots[i]
		if _ticking and shot.born == elapsed: continue
		if _advance_hostile(shot, dt):
			_keep_impact_trail(shot, visible, true)
			enemy_shots.remove_at(i)

func _set_launch_tracking(shot: Dictionary, victim: Dictionary):
	if combat_actions == null or not shot.homing or victim.is_empty(): return
	if combat_actions.focus.get("uid", -1) != victim.uid: return
	shot.tracking = victim
	shot.retarget = HOMING_RETARGET_INTERVAL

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
	if shot.has("glob_hops_left"): return ElementalWeapons.advance_glob(self, shot, dt, visible)
	var escort = shot.has("hunter_slot")
	if escort and shot.has("escort_return"): return _advance_hunter_return(shot, dt)
	if shot.life <= 0.0 or not _steer_shot(shot, dt): return _finish_hunter_sortie(shot, visible) if escort else true
	var start: Vector2 = shot.pos
	var duration = minf(dt, shot.life)
	var destination: Vector2
	var wind: BranchWeapons.WindBoomerang = shot.get("wind_boomerang")
	if wind != null: destination = wind.destination(self, shot, duration)
	elif shot.has("curve_axis"): destination = ElementalWeapons.curved_destination(self, shot, duration)
	elif shot.has("gust_curve"): destination = BranchWeapons.gust_destination(self, shot, duration)
	elif escort: destination = _hunter_destination(shot, duration)
	else: destination = _shot_destination(shot, duration)
	var finish = clip_to_cave(start, destination)
	var wall_hit = not destination.is_equal_approx(finish)
	if escort:
		if wall_hit:
			destination = _shot_destination(shot, duration)
			finish = clip_to_cave(start, destination)
			wall_hit = not destination.is_equal_approx(finish)
		if not finish.is_equal_approx(start): shot.velocity = start.direction_to(finish) * HUNTER_ESCORT_SPEED
	shot.life -= dt
	if shot.visual == "stone_roller":
		shot.hit_radius = shot.start_radius + minf(shot.travel * .059, 30.0 + shot.visual_rank * 3.0)
	if shot.visual == "magma_lob":
		_record_friendly_path(shot, finish, visible)
		if wall_hit or finish.is_equal_approx(shot.goal):
			ElementalWeapons.land_magma(self, shot, finish)
			return true
		return shot.life <= 0.0
	if shot.has("pool_rank"):
		_record_friendly_path(shot, finish, visible)
		if not wall_hit and finish.is_equal_approx(shot.goal):
			if shot.deep:
				zones = zones.filter(func(zone): return not zone.get("deep", false) or int(zone.get("pool_volley", 0)) >= shot.pool_volley)
			add_pool(finish, shot.pool_rank, 5.2 if shot.deep else -1.0, true, shot.deep)
			var pool: Dictionary = zones.back()
			if shot.deep:
				pool.pool_volley = shot.pool_volley
				if shot.split_pool:
					pool.radius *= .75
					pool.damage *= .70
					pool.corrosion_gain = .10
			var tint = attack_tint(shot.source_weapon, Catalog.COLORS.plague)
			if shot.has("lob_height"):
				emit_fx("acid_splash", finish, shot.origin, pool.radius, tint, .44, shot.source_weapon)
			else:
				emit_fx("cat_hit" if cat_gunner_feedback else "impact", finish, Vector2.ZERO, 26.0, tint, .20)
			return true
		return wall_hit or shot.life <= 0.0
	var ranked := shot.has("penetration_rank")
	var contacts: Array = [] if wind != null and wind.spent else _swept_contacts(shot, start, finish)
	for entry in contacts:
		var victim: Dictionary = entry[1]
		if victim.hp <= 0.0: continue
		var contact = start.lerp(finish, entry[0])
		if not ranked: shot.hit[victim.uid] = true
		if not _projectile_hit(shot, victim, contact, visible): continue
		if not ranked: shot.pierce -= 1
		var can_pass: bool = victim.kind != "nest" and (_projectile_can_contact(shot) if ranked else shot.pierce >= 0)
		if wind != null:
			# Finish the visible return even after this throw has spent every hit.
			if not can_pass:
				wind.spent = true
				break
			continue
		var redirect: Dictionary = {}
		if ranked and can_pass:
			# Return trips and redirects spend the same contact budget as the outbound shot.
			shot.erase("locked")
			if shot.bounce:
				redirect = target(contact, 230.0, shot.hit)
			elif shot.visual == "gel_glob" and shot.rebounds > 0 and shot.life > 0.0:
				redirect = target(contact, shot.seek_radius, shot.hit)
		if can_pass and redirect.is_empty(): continue
		if shot.visual == "bone_drill": _burst_bone_drill(shot, contact)
		_arc_crosses_pool(shot, start, contact)
		_record_friendly_path(shot, contact, visible)
		if shot.visual == "gel_glob" and (not ranked or not redirect.is_empty()) \
				and ElementalWeapons.rebound_from_enemy(self, shot, redirect): return false
		if shot.visual == "tide_sickle" and not shot.get("returning", false):
			return ElementalWeapons.turn_sickle(self, shot, true)
		if escort: return _finish_hunter_sortie(shot, visible)
		if shot.bounce and victim.kind != "nest" and (not ranked or not redirect.is_empty()) and _ricochet(shot, visible, redirect):
			return false
		return true
	_arc_crosses_pool(shot, start, finish)
	_record_friendly_path(shot, finish, visible)
	if wind != null:
		wind.caught = not wall_hit and wind.age >= wind.duration()
		return wind.caught or wall_hit or shot.life <= 0.0
	if shot.visual == "tide_sickle": return ElementalWeapons.turn_sickle(self, shot, wall_hit)
	if wall_hit and shot.visual == "pressure_wave": shot.pressure_wall = true
	if wall_hit and shot.visual == "gel_glob" and ElementalWeapons.rebound_from_wall(self, shot, start, finish, destination): return false
	if not wall_hit and shot.has("goal") and finish.is_equal_approx(shot.goal):
		var relay: Dictionary = shot.get("relay_target", {})
		if not relay.is_empty() and relay.hp > 0.0:
			shot.velocity = _shot_direction(finish, relay.pos) * 590
			shot.erase("goal")
			shot.erase("relay_target")
			shot.pressure_recipe = "orb_lance"
			_link_fx("orb_lance", start, finish, "storm")
			return false
		if shot.has("return_to") and not finish.is_equal_approx(shot.return_to):
			var back = projectile(finish, finish.direction_to(shot.return_to) * 690, shot.damage, "blade", 7, 1.0, false,
				"lance", 58.0, shot.source_weapon)
			_set_shot_rank(back, shot.get("visual_rank", 0))
			if ranked:
				back.penetration_rank = shot.penetration_rank
				back.direct_contacts = shot.direct_contacts
				back.hit = shot.hit.duplicate()
				back.damage = shot.damage
				back.bounce = shot.bounce
			back.returning = true
			back.goal = shot.return_to
		return true
	if shot.visual == "bone_drill" and (wall_hit or shot.life <= 0.0):
		_burst_bone_drill(shot, finish)
	if escort and (wall_hit or shot.life <= 0.0): return _finish_hunter_sortie(shot, visible)
	return shot.life <= 0.0 or wall_hit

func _swept_contacts(shot: Dictionary, start: Vector2, finish: Vector2) -> Array:
	var contacts = []
	if start.distance_squared_to(finish) < .000001 or not _projectile_can_contact(shot): return contacts
	var hit_radius: float = shot.get("hit_radius", 5.0)
	if shot.has("locked") and (not shot.has("penetration_rank") or _targeted_contact(shot)):
		var victim: Dictionary = shot.locked
		if victim.kind != "nest" or _nest_can_take_damage(victim, shot.get("aimed_head", false)):
			_append_contact(contacts, shot, victim, start, finish, float(victim.radius) + hit_radius)
	else:
		var middle = (start + finish) * .5
		for victim in nearby(middle, start.distance_to(finish) * .5 + hit_radius + .01, MAX_TARGET_RADIUS):
			_append_contact(contacts, shot, victim, start, finish, float(victim.radius) + hit_radius)
		for core in nests:
			if not _nest_can_take_damage(core, shot.get("aimed_head", false)): continue
			_append_contact(contacts, shot, core, start, finish, maxf(NEST_HIT_RADIUS, hit_radius + 24.0))
	if contacts.size() > 1: contacts.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1].uid < b[1].uid)
	return contacts

func _append_contact(contacts: Array, shot: Dictionary, victim: Dictionary, start: Vector2, finish: Vector2, radius: float):
	if victim.hp <= 0.0 or shot.hit.has(victim.uid): return
	var fraction = Trajectory.impact_time(start, finish, victim.pos, radius)
	if fraction >= 0.0 and line_clear(start.lerp(finish, fraction), victim.pos): contacts.append([fraction, victim])

func _targeted_contact(shot: Dictionary) -> bool:
	return shot.get("targeted_contact", false)

func _projectile_can_contact(shot: Dictionary) -> bool:
	if not shot.has("penetration_rank"): return true
	var limit := 1 if _targeted_contact(shot) else Balance.projectile_contact_limit(shot.penetration_rank)
	return int(shot.direct_contacts) < limit

func projectile_contact_factor(shot: Dictionary) -> float:
	return Balance.projectile_contact_factor(int(shot.get("direct_contacts", 1)) - 1)

func _projectile_hit(shot: Dictionary, victim: Dictionary, contact: Vector2, visible: Rect2) -> bool:
	if shot.has("penetration_rank"):
		if not _projectile_can_contact(shot) or shot.hit.has(victim.uid): return false
		shot.direct_contacts += 1
		shot.hit[victim.uid] = true
	var contact_factor := projectile_contact_factor(shot)
	var recipe: String = shot.get("recipe", "")
	if not recipe.is_empty() and not _accept_link_projectile(recipe, shot): recipe = ""
	var source: String = shot.get("pressure_recipe", shot.get("source_weapon", "neutral"))
	var elemental = ElementalWeapons.CADENCE.has(shot.visual)
	var damage: float = ElementalWeapons.impact_damage(self, shot, victim) if elemental else shot.damage
	damage *= contact_factor
	if victim.kind == "nest":
		damage = damage_nest(victim, damage, shot.get("aimed_head", false))
	else:
		var from := contact
		if combat_overhaul and not Vector2(shot.velocity).is_zero_approx():
			from = Vector2(victim.pos) - Vector2(shot.velocity).normalized()
		damage = deal(victim, damage, shot.family, true, source, from)
		if uses_modern_combat() and shot.visual == "hunter": victim.mark = 3.0
		if victim.kind != "boss" and shot.visual not in ["arc", "relay_arc", "hunter", "pressure_wave"]:
			victim.knock += Vector2(shot.velocity).normalized() * (9.0 if victim.kind == "guard" else 38.0)
	var tint = attack_tint(source, Color("ffbf76") if shot.family == "neutral" else Catalog.COLORS[shot.family])
	var art_source: String = shot.get("source_weapon", "neutral") if Catalog.attack_element(source).is_empty() else source
	var nest_impact: Dictionary = {}
	if shot.has("nest_flight"):
		var travel := float(shot.travel) + Vector2(shot.pos).distance_to(contact)
		nest_impact = {"height": ThornFlight.height(shot.nest_flight, travel), "rank": shot.nest_flight.rank}
	if uses_modern_combat() or cat_gunner_feedback:
		if not (convoy_attacks and shot.has("wind_boomerang")):
			_impact_on(victim, contact, Vector2(shot.velocity).angle(), damage, tint, float(shot.get("impact_scale", 1.0)),
				source, shot.visual, art_source, nest_impact)
	else:
		emit_fx("impact", contact, Vector2.ZERO, 17.0 + sqrt(maxf(0.0, damage)) * 2.5, tint, .18)
	if elemental: ElementalWeapons.on_hit(self, shot, victim, contact, damage)
	if shot.get("branch_shot", false) or shot.source_weapon == "prism":
		branch_weapons.projectile_hit(self, shot, victim, contact, damage)
	if shot.has("blast_radius"):
		_blast_damage(contact, shot.blast_radius, shot.blast_damage * contact_factor, shot.family, victim.uid, source)
		if visible.grow(shot.blast_radius).has_point(contact):
			if uses_modern_combat():
				var direction = Vector2(shot.velocity).normalized()
				emit_fx("weapon_burst", contact, contact + direction, shot.blast_radius, tint, .33, art_source)
			elif cat_gunner_feedback and visible.has_point(contact):
				_add_smoke(contact, Vector2(0, -19), shot.blast_radius * .62, .62, .77)
	if recipe == "shell_lance" and _consume_combo(int(shot.volley)):
		var axis = Vector2(shot.velocity).normalized()
		var partner := _combat_partner(recipe, "lance")
		var lance_level: int = partner.get("fusion_level", lv("lance"))
		var rank := Catalog.pattern_rank(weapon_combat_rank(lance_level))
		var growth := rank_damage_multiplier(lance_level)
		if victim.kind != "nest": deal(victim, (29.0 + rank * 14.0) * growth * contact_factor, "blade", true, recipe)
		var drill = projectile(contact, axis * 570.0, (32.0 + rank * 14.0) * growth * contact_factor,
			"blade", 24, .62, false, "bone_drill", 172.0, "lance" if shot.has("penetration_rank") else "shell")
		_set_shot_rank(drill, rank)
		drill.impact_scale = 1.3
		drill.hit[victim.uid] = true
		drill.drill_origin_uid = victim.uid
		drill.pressure_recipe = recipe
		_link_fx(recipe, contact, contact + axis * 96.0, "blade", victim.pos)
	match shot.visual:
		"prism_bolt":
			_resolve_prism_bolt(shot, victim)
		"arc", "relay_arc":
			if shot.has("chain_arc"):
				shot.chain_arc.contact_socket = ChainArc.contact_socket(victim, contact)
				var mark: Dictionary = victim.get("hit_effect", {})
				if not mark.is_empty() and mark.born == elapsed and mark.visual == shot.visual:
					mark.raised_chain = true
			if shot.visual == "relay_arc":
				var from: Vector2 = shot.origin if line_clear(shot.origin, contact) else shot.pos
				emit_fx("relay_impact", from, contact, 40, attack_tint(source, Catalog.COLORS.storm), .33)
				if shot.has("chain_arc"): effects.back().raised_chain = true
			_continue_arc(shot, victim.pos, contact)
		"spore":
			if not recipe.is_empty(): _spore_combo(shot, contact)
			var rank: int = shot.get("visual_rank", pattern_rank("spore")) if uses_modern_combat() else pattern_rank("spore")
			blast(contact, 50 + rank * 7, shot.damage * .65 * contact_factor, "plague", "spore")
			if (rank if uses_modern_combat() else lv("spore")) >= 3: add_pool(contact, 1, 2.0)
		"lance":
			if recipe == "lance_blade" and victim.kind != "nest" and (damage > 0.0 or victim.get("ward", 0.0) > 0.0):
				_set_bone_mark(victim, elapsed + 2.5, shot.volley)
		"hunter":
			_hunter_combo(shot, victim, contact)
		"thorn":
			if victim.kind == "boss" and shot.get("boss_echo", pattern_rank("nest") == Catalog.PATTERN_LEVELS):
				for side in [-1, 1]:
					var echo = projectile(contact, Vector2(shot.velocity).rotated(side * .65), shot.damage * .6 * contact_factor,
						"brood", 1, 1.2, true, "echo")
					echo.hit[victim.uid] = true
					_set_shot_rank(echo, shot.get("visual_rank", 0))
					if not nest_impact.is_empty():
						echo.nest_flight = ThornFlight.describe(nest_impact.rank, int(side > 0), 2, 132.0, false, nest_impact.height)
	return true

func _burst_bone_drill(shot: Dictionary, at: Vector2):
	var partner := _combat_partner("shell_lance", "lance")
	var rank: int = partner.get("fusion_level",pattern_rank("lance"))
	var radius := (74.0 + Catalog.pattern_rank(rank) * 10.0) * _link_reach("shell_lance")
	emit_fx("shell_shatter", at, at + Vector2(shot.velocity).normalized(), radius, attack_tint("shell_lance", Color.WHITE), .40)
	_blast_damage(at, radius, shot.damage * .74 * projectile_contact_factor(shot), "blade",
		int(shot.get("drill_origin_uid", -1)), "shell_lance")

func _resolve_prism_bolt(shot: Dictionary, victim: Dictionary):
	var center: Vector2 = victim.pos
	var radius = 77.0 + int(shot.prism_rank) * 13.0
	var axis = Vector2(shot.velocity).normalized()
	var effect_kind: String = {"storm": "prism_freeze", "blade": "prism_rend", "plague": "prism_venom"}[shot.family]
	if uses_modern_combat(): _combo_ink(center, axis, shot.family)
	emit_fx(effect_kind, center, center + axis, radius, Color.WHITE, .49)
	if shot.family == "plague":
		add_pool(center, int(shot.prism_rank), 2.8)
		zones[-1].pressure_recipe = "prism_orb"
		return
	for enemy in nearby(center, radius):
		if not line_clear(center, enemy.pos): continue
		if enemy.uid != victim.uid: deal(enemy, shot.damage * .57 * projectile_contact_factor(shot), shot.family, true, "prism_orb")
		if shot.family == "storm" and enemy.kind != "boss":
			enemy.prism_frozen_until = elapsed + .85
		elif shot.family == "blade":
			enemy.bleed = maxf(float(enemy.bleed), 5.0)

func _continue_arc(shot: Dictionary, struck_center: Vector2, contact: Vector2):
	var chain: Dictionary = shot.get("chain", {})
	if chain.is_empty(): return
	var art: Dictionary = shot.get("chain_arc", {})
	var next = target(struck_center, 185.0, chain.targets) if chain.left > 0 else {}
	if next.is_empty():
		if chain.burst > 0.0:
			if not art.is_empty(): art.finisher = true
			blast(contact, 70, chain.burst, "storm")
		return
	chain.targets[next.uid] = true
	var arc = _launch_arc(contact, next, shot.damage + chain.increment, 185.0)
	arc.visual = shot.visual
	_set_shot_rank(arc, shot.get("visual_rank", 0))
	if not art.is_empty():
		arc.chain_arc = ChainArc.describe(art.rank, art.branch + 1, Vector2(arc.velocity).normalized(),
			art.contact_socket.height, false)
		arc.chain_arc.origin_socket = art.contact_socket
		arc.chain_arc.previous_arc = art
	chain.left -= 1
	arc.chain = chain
	if shot.has("pressure_recipe"): arc.pressure_recipe = shot.pressure_recipe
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
			var arc = _launch_arc(cross, victim, shot.damage * 1.05, zone.radius * 2.0)
			arc.pressure_recipe = "chain_pool"
			if shot.has("chain_arc"):
				arc.chain_arc = ChainArc.describe(shot.chain_arc.rank, affected + 6, Vector2(arc.velocity).normalized(), 7.0, false)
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
				var reach := _link_reach("pool_spore")
				if not _accept_link_zone(shot, zone) or at.distance_to(zone.pos) > zone.radius * reach or not line_clear(at, zone.pos): continue
				if not _consume_combo(shot.volley): return
				var end = clip_to_cave(at, at + Vector2(shot.velocity).normalized() * 188 * reach)
				var strength = (shot.damage * 1.25 + minf(zone.life, 4.0) * 15.0) * projectile_contact_factor(shot)
				zone.life = 0.0
				for victim in nearby((at + end) * .5, at.distance_to(end) * .5 + 62 * reach):
					var point = Geometry2D.get_closest_point_to_segment(victim.pos, at, end)
					if point.distance_to(victim.pos) < 61.0 * reach and line_clear(point, victim.pos):
						deal(victim, strength, "plague", true, "pool_spore")
				_link_fx("pool_spore", at, end, "plague", at)
				return
		"spore_nest":
			if _use_thorn_charge("spore_nest", false) <= 0.0 or not _consume_combo(shot.volley): return
			traps.append({"pos": at, "life": 6.0, "arm": elapsed + .55, "damage": _use_thorn_charge("spore_nest", true) * 2.7})
			if traps.size() > 8: traps.pop_front()
			_link_fx("spore_nest", at, at, "plague")

func _hunter_combo(shot: Dictionary, victim: Dictionary, at: Vector2):
	var recipe: String = shot.get("recipe", "")
	if not recipe.is_empty() and not _accept_link_projectile(recipe, shot): recipe = ""
	if recipe == "chain_hunter" and victim.kind != "nest" and links.get("hunter", "") == recipe and _consume_combo(int(shot.get("volley", 0))):
		var damage := (10.0 + pattern_rank("chain") * 6.0) * 2.3 * rank_damage_multiplier(lv("chain"))
		var dealt = deal(victim, damage, "storm", true, recipe)
		_impact_on(victim, victim.pos, PI * .5, dealt, Catalog.COLORS.storm, 2.05, recipe, "", "chain")
		_link_fx(recipe, at, victim.pos, "storm")
	elif recipe == "blade_hunter" and shot.get("returning_hunter", false) and victim.kind != "nest":
		if victim.kind not in ["boss", "elite"]: victim.knock += pos.direction_to(victim.pos) * 205.0
		deal(victim, shot.damage * 1.5, "brood", true, recipe)
		_link_fx(recipe, at, victim.pos, "blade")
	elif recipe == "hunter_nest" and _use_thorn_charge(recipe, false) > 0.0 and victim.kind in ["boss", "elite"]:
		var charge := _use_thorn_charge(recipe, true)
		var partner := _combat_partner(recipe, "nest")
		deal(victim, charge * 2.65, "brood", true, recipe)
		for i in 6:
			var direction = Vector2.from_angle(i * TAU / 6.0 + elapsed)
			var thorn = projectile(at, direction * 420 * _link_reach(recipe), charge * .86, "brood", 1, 1.05, false, "thorn")
			thorn.hit[victim.uid] = true
			thorn.pressure_recipe = recipe
			if uses_modern_combat():
				thorn.nest_flight = ThornFlight.describe(partner.get("fusion_level", lv("nest")), i, 6, 155.0, false, ThornFlight.CONTACT_HEIGHT)
		_link_fx(recipe, at, victim.pos, "brood")
	if shot.get("fused_hunter", false) and victim.hp > 0.0:
		var origin = cast_origin("brood_fused")
		var count = 3 + pattern_rank("swarm") + (2 if contracts.has("vow_hunt") else 0)
		var damage := 22.0 * rank_damage_multiplier(lv("brood_fused")) * _swarm_damage_multiplier()
		for i in count:
			var start = clip_to_cave(origin, origin + Vector2.from_angle(i * TAU / count) * 42)
			if line_clear(start, victim.pos):
				var thorn = _launch_guided(start, victim, 660, damage, "brood", "thorn", 650, 45, "brood_fused")
				_set_shot_rank(thorn, Catalog.PATTERN_LEVELS)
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
		blast(trap.pos, 78.0, trap.damage, "plague", "spore_nest")
		traps.remove_at(i)

func _ricochet(shot: Dictionary, visible: Rect2, next: Dictionary = {}) -> bool:
	if next.is_empty(): next = target(shot.pos, 230, shot.hit)
	if next.is_empty(): return false
	_keep_impact_trail(shot, visible)
	shot.bounce = false
	if not shot.has("penetration_rank"): shot.pierce = 0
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
	if shot.has("sickle_trace"): ElementalWeapons.record_sickle(shot, finish)
	if shot.has("wind_boomerang"): shot.wind_boomerang.record(finish)
	if travel > 0.0 and shot.has("smoke_next"): _trail_smoke(shot, travel, visible)

func _intercept_cargo_shot(_shot: Dictionary, _start: Vector2, _finish: Vector2, _first_hit: float) -> bool:
	return false

func _advance_hostile(shot: Dictionary, dt: float) -> bool:
	if combat_actions == null: return _advance_hostile_step(shot, dt)
	var strike: Dictionary = shot.get("combat_sweep", {})
	var start: Vector2 = shot.pos
	combat_actions.enter_sweep(strike)
	var finished := _advance_hostile_step(shot, dt)
	combat_actions.exit_sweep()
	if not strike.is_empty():
		combat_actions.sweep_resolved(strike, start, shot.pos, 19.0, ORGAN_HIT_RADIUS)
		if finished: combat_actions.finish_sweep(strike)
	return finished

func _advance_hostile_step(shot: Dictionary, dt: float) -> bool:
	if shot.life <= 0.0: return true
	var duration = minf(dt, shot.life)
	shot.life -= dt
	var start: Vector2 = shot.pos
	if shot.visual == "boss_seeker":
		if boss.is_empty() or boss.hp <= 0.0 or major_player_withdrawn(): return true
		var tracking = minf(duration, shot.seek_left)
		shot.seek_left -= tracking
		if start.distance_squared_to(pos) <= 143.0 * 143.0:
			shot.seek_left = 0.0
		elif tracking > 0.0 and line_clear(start, pos):
			var aim = pos + Vector2(body.velocity).limit_length(375.0) * .18 if body != null else pos
			var turn = Vector2(shot.velocity).angle_to(start.direction_to(aim))
			shot.velocity = Vector2(shot.velocity).rotated(clampf(turn, -tracking * 4.9, tracking * 4.9))
	if shot.curve != 0.0: shot.velocity = Vector2(shot.velocity).rotated(shot.curve * duration)
	var destination = _shot_destination(shot, duration)
	var finish = clip_to_cave(start, destination)
	var wall_hit = not destination.is_equal_approx(finish)
	if tactics != null and shot.has("mine_hits"):
		return tactics.advance_sniper(shot, start, finish, wall_hit)
	if shot.has("goal"):
		Trajectory.record(shot, finish)
		if not wall_hit and finish.is_equal_approx(shot.goal):
			if shot.visual == "enemy_egg": spawn_nest(finish)
			elif shot.has("mine_acid_dps"): add_mine_acid_pool(finish, shot.radius, shot.mine_acid_dps, 4.5)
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
	if lv("basalt_guard") > 0:
		var nearest: Dictionary = {}
		var owner: BranchWeapons
		var limit := start.distance_squared_to(start.lerp(finish, minf(1.0, fraction)))
		for system: BranchWeapons in branch_systems():
			var hit := system.first_barrier(start, finish)
			if hit.is_empty() or start.distance_squared_to(hit.pos) > limit: continue
			nearest = hit
			owner = system
			limit = start.distance_squared_to(hit.pos)
		if not nearest.is_empty():
			owner.block(self, nearest)
			Trajectory.record(shot, nearest.pos)
			return true
	if _intercept_cargo_shot(shot,start,finish,fraction): return true
	if is_finite(fraction):
		var contact = start.lerp(finish, fraction)
		Trajectory.record(shot, contact)
		if struck.is_empty(): hurt(shot.damage, contact)
		else: _hurt_organ(struck, shot.damage * float(shot.get("organ_scale", 1.0)), contact)
		return true
	Trajectory.record(shot, finish)
	return wall_hit or shot.life <= 0.0

func _keep_impact_trail(shot: Dictionary, visible: Rect2, hostile: bool = false):
	if shot.has("lob_height") or shot.has("glob_hops_left"): return
	if convoy_attacks and shot.has("wind_boomerang"): return
	if uses_modern_combat() and not hostile and shot.visual == "pressure_wave":
		ElementalWeapons.finish_wave(self, shot, visible)
		return
	var arc: Dictionary = shot.get("chain_arc", {})
	var contact := arc.has("contact_socket")
	if arc.has("previous_arc"):
		if contact: arc.previous_arc.handoff = elapsed
		arc.erase("previous_arc")
	var view := visible.grow(68.0) if not arc.is_empty() else visible
	if (shot.travel < .01 and not contact) or not view.has_point(shot.pos): return
	var points = Trajectory.trail_points(shot)
	if points.size() < 2 and not contact: return
	if impact_trails.size() >= MAX_IMPACT_TRAILS: impact_trails.pop_front()
	impact_trails.append({"points":points,"visual":shot.visual,"family":"neutral" if hostile else shot.family,
		"hostile":hostile,"head_stage":shot.get("head_stage", 0), "heavy":shot.get("heavy", false),
		"source_weapon":shot.get("source_weapon", ""), "pressure_recipe":shot.get("pressure_recipe", ""),
		"visual_scale":shot.get("visual_scale", 1.0), "visual_rank":shot.get("visual_rank", int(shot.get("head_stage", 0)) + 1),
		"expires":elapsed + IMPACT_TRAIL_TIME})
	if shot.has("nest_flight"):
		impact_trails[-1].nest_flight = shot.nest_flight
		impact_trails[-1].travel = shot.travel
	if shot.has("sickle_trace"): impact_trails[-1].sickle_shot = shot
	if not arc.is_empty(): impact_trails[-1].chain_arc = arc
	if not contact: return
	var path := ChainArc.discharge_path(shot, line_clear(shot.origin, shot.pos))
	var duration := ChainArc.FINISHER_TIME if arc.get("finisher", false) else ChainArc.DISCHARGE_TIME
	emit_fx("chain_discharge", path[-1], path[0], 52.0, Catalog.COLORS.storm, duration, "chain")
	var discharge: Dictionary = effects.back()
	discharge.arc = arc
	discharge.path = path
	discharge.born = elapsed
	discharge.relay = shot.visual == "relay_arc"

func pool_radius(rank: int) -> float:
	var factor = 1.4 if contracts.has("vow_domain") else 1.0
	return (52.0 + rank * 10.0) * (1.0 + pattern_rank("mire") * .15) * factor

func add_pool(at:Vector2, rank:int, lifetime:float=-1, main_pool: bool = false, deep: bool = false):
	var life=3.6+rank*.5 if lifetime<0 else lifetime
	var factor=1.4 if contracts.has("vow_domain") else 1.0
	life*=factor
	var damage = 55.0 * rank_damage_multiplier(lv("plague_fused")) if deep else (8.0 + rank * 5.0) * (organ_damage_scale("pool", rank) if main_pool else 1.0)
	zones.append({"pos":at,"radius":pool_radius(rank),"life":life,"total":life,"tick":0.0,"hostile":false,
		"damage":damage, "main_pool": main_pool, "deep": deep, "corrosion": {}})
	if not casting_part.is_empty():
		zones[-1].mount_uid = casting_part.feedback_uid
		if casting_part.has("item_uid"): zones[-1].item_uid = casting_part.item_uid

func _effect_weapon_owner(effect: Dictionary) -> Dictionary:
	var owner: Dictionary = weapon_owners.get(effect.get("mount_uid",-1),{})
	if effect.has("item_uid") and owner.get("item_uid",-1) != effect.item_uid: return {}
	return owner

func _update_zones(dt:float):
	for i in range(zones.size()-1,-1,-1):
		var zone:Dictionary=zones[i]
		if zone.has("mine_acid_dps"):
			var step := minf(dt, zone.life)
			zone.life -= step
			zone.tick += step
			# The same cadence as head-hit protection, so a stationary player
			# takes the intended DPS without every other tick being discarded.
			if zone.tick >= .65 or zone.life <= 0.0:
				hurt_area(zone.pos, zone.radius, zone.mine_acid_dps * zone.tick,
					0.0, Vector2.ZERO, 10.0, .85, true)
				zone.tick = 0.0
			if zone.life <= 0.0: zones.remove_at(i)
			continue
		zone.life-=dt;zone.tick-=dt
		if zone.life<=0:
			zones.remove_at(i)
			continue
		if zone.get("magma", false):
			casting_part = _effect_weapon_owner(zone)
			ElementalWeapons.update_magma(self, zone)
			casting_part = {}
			continue
		if not zone.hostile and tier("plague")>=3:zone.radius+=dt*4
		if zone.tick<=0:
			zone.tick=.45
			if zone.hostile:
				if zone.damage > 0.0:
					var attack: Variant = zone.get("combat_key", -1)
					var source := actor_by_id(zone.get("combat_source", -1)) if attack != -1 else {}
					if source.is_empty() or source.hp <= 0.0: attack = -1
					hurt_warned_area(attack, zone.pos, zone.radius, zone.damage, 0.0, 10.0)
					zone.erase("combat_key")
			else:
				casting_part = _effect_weapon_owner(zone)
				var present: Dictionary = {}
				for victim in nearby(zone.pos,zone.radius):
					if not line_clear(zone.pos, victim.pos): continue
					var damage: float = zone.damage * .45
					if uses_modern_combat(): victim.pool_slow = elapsed + .52
					if zone.get("deep", false):
						var ticks = mini(7, int(zone.corrosion.get(victim.uid, 0)) + 1)
						present[victim.uid] = ticks
						damage *= 1.0 + ticks * float(zone.get("corrosion_gain", .20))
					deal(victim, damage, "plague", true, zone.get("pressure_recipe", "pool"))
				if zone.get("deep", false): zone.corrosion = present
				casting_part = {}

func add_mine_acid_pool(at: Vector2, radius: float, dps: float, duration: float):
	zones.append({"pos":at, "radius":radius, "life":duration, "total":duration, "tick":0.0,
		"hostile":true, "damage":dps * .65, "mine_acid_dps":dps})
	emit_fx("ring", at, Vector2.ZERO, radius, Color("#b5db76"), .42)

func blast(at:Vector2, radius:float, damage:float, family:String, recipe: String = ""):
	if uses_modern_combat():
		var source = recipe
		if source.is_empty() or Catalog.attack_element(source).is_empty():
			source = {"storm": "wind", "plague": "water", "brood": "undead", "blade": "earth"}.get(family, "neutral")
		if view_rect().grow(radius).has_point(at):
			emit_fx("weapon_burst", at, at, radius, attack_tint(source, Catalog.COLORS[family]), .35, source)
	elif cat_gunner_feedback:
		var tint = attack_tint(recipe, Color("dca4ff") if family == "plague" else Catalog.COLORS[family])
		emit_fx("cat_blast", at, Vector2.ZERO, radius, tint, .40)
		if view_rect().grow(96.0).has_point(at): _add_smoke(at, Vector2(0, -18), radius * .83, .78, .79)
	else:
		emit_fx("burst",at,Vector2.ZERO,radius,attack_tint(recipe, Catalog.COLORS[family]),.32)
	_blast_damage(at, radius, damage, family, -1, recipe)

func _blast_damage(at: Vector2, radius: float, damage: float, family: String, direct_uid: int = -1, recipe: String = ""):
	for victim in nearby(at,radius):
		if victim.uid != direct_uid and line_clear(at, victim.pos):
			var dealt = deal(victim, damage, family, true, recipe, mine_hit_origin(at))
			if direct_uid >= 0: _impact_on(victim, victim.pos, at.angle_to_point(victim.pos), dealt, attack_tint(recipe, Catalog.COLORS[family]), .92, recipe)
	for core in nests:
		if core.uid != direct_uid and at.distance_to(core.pos)<radius+24 and line_clear(at, core.pos): damage_nest(core, damage)

func _impact_on(victim: Dictionary, contact: Vector2, angle: float, damage: float, tint: Color, strength: float,
		source: String = "", visual: String = "", art_source: String = "", nest_impact: Dictionary = {}):
	if (not uses_modern_combat() and not cat_gunner_feedback) or not view_rect().grow(128.0).has_point(contact): return
	if uses_modern_combat() and damage <= 0.0: return
	var radius = clampf((17.0 + sqrt(maxf(0.0, damage)) * 2.5) * strength, 17.0, 116.0)
	var duration = lerpf(.26, .48, smoothstep(25.0, 108.0, radius))
	var opacity = 1.0
	if uses_modern_combat():
		radius = minf(radius, 46.0)
		var matchup = Catalog.element_percent(Catalog.attack_element(source), victim.get("element", "neutral"))
		var resisted: bool = matchup < 100 or (matchup == 100 and victim.get("ram_armor", 0.0) > 0.0)
		if matchup > 100: radius = minf(radius * 1.40, 46.0)
		elif resisted:
			radius *= .55
			opacity = .58
		duration = lerpf(.15, .23, smoothstep(17.0, 46.0, radius))
		if resisted: duration *= .83
	if art_source.is_empty(): art_source = source
	var mark: Dictionary = victim.get("hit_effect", {})
	if not mark.is_empty() and not mark.get("retired", false) and elapsed - float(mark.born) < .075 \
			and (not uses_modern_combat() or Catalog.attack_element(mark.get("source_weapon", "")) == Catalog.attack_element(art_source)):
		if radius > float(mark.radius):
			mark.radius = radius
			mark.color = tint
			mark.angle = angle
			mark.visual = visual
			mark.opacity = opacity
			mark.life += duration - float(mark.total)
			mark.total = duration
			if mark.has("nest_impact") or not nest_impact.is_empty():
				mark.source_weapon = art_source
				if nest_impact.is_empty(): mark.erase("nest_impact")
				else: mark.nest_impact = nest_impact
		return
	var center: Vector2 = victim.pos
	var offset = (contact - center).limit_length(float(victim.get("radius", 20.0)) * .44)
	mark = {"pos": center + offset, "offset": offset, "angle": angle,
		"radius": radius, "color": tint, "life": duration, "total": duration, "born": elapsed,
		"source_weapon": art_source, "visual": visual, "opacity": opacity}
	if not nest_impact.is_empty(): mark.nest_impact = nest_impact
	victim.hit_effect = mark
	if hit_effects.size() == MAX_HIT_EFFECTS:
		var replaced = hit_effects.pop_front()
		replaced.retired = true
	hit_effects.append(mark)

func _enemy_drops_allowed(_enemy: Dictionary) -> bool:
	return true

func _cleanup_deaths():
	# Chain reactions are processed iteratively. Each actor rewards exactly once.
	var gold_run = uses_gold()
	var again=true
	while again:
		again=false
		for enemy in enemies:
			if enemy.hp>0 or enemy.dead:continue
			enemy.dead=true;again=true;metric.deaths+=1
			if not enemy.get("sac_spawned", false): kills += 1
			enemy_defeated.emit(enemy)
			var at:Vector2=enemy.pos
			if enemy.get("room_skill", "") == "grove_ram":
				effects.append({"kind": "grove_ram_fall", "pos": at, "angle": enemy.angle,
					"life": GROVE_RAM_FALL, "total": GROVE_RAM_FALL})
				grove_counter_hit_text = "晶甲冲锋虫已击败"
				grove_counter_hit_values.clear()
				grove_hit_guide_until = elapsed + 2.6
			if enemy.get("room_skill", "") == "grove_shield_source": _cut_grove_ward(enemy)
			var practice_target = enemy.has("practice_anchor") or (training and enemy.kind == "boss")
			if practice_target:
				practice_respawns.append({"kind": enemy.kind, "anchor": enemy.get("practice_anchor", SkillRange.BOSS),
					"health": enemy.max_hp, "ready_at": elapsed + PRACTICE_RESPAWN_DELAY})
			var drops_rewards = not training and not practice_target and _enemy_drops_allowed(enemy)
			var swarm_member = enemy.has("swarm_source")
			var encounter: String = enemy.get("room_enemy", "")
			if drops_rewards:
				if not gold_run and (not swarm_member or int(enemy.uid) % 4 == 0): _drop_experience(enemy)
				_drop_recovery(enemy)
				if gold_run: _drop_enemy_coins(enemy)
				if enemy.has("first_reward"): _drop_first_organ(at, enemy.first_reward)
				if enemy.has("grove_reward"):
					_drop_grove_reward(at, enemy.grove_reward)
				elif gold_run and enemy.kind not in ["elite", "boss"]: _drop_common_organ(enemy, swarm_member)
			if not encounter.is_empty() and stage_waves.has(encounter):
				stage_waves[encounter].alive -= 1
			if ground_loot and drops_rewards and not gold_run and not swarm_member and enemy.kind not in ["elite", "boss"] and kills % 8 == 0:
				add_loot(at, 2, "ore")
			_emit_enemy_death(enemy)
			if enemy.poison>0 and (lv("infection")>0 or tier("plague")>=2):
				blast(at, 64 + pattern_rank("infection") * 12, 14.0 + passive_strength("infection") * 8.0, "plague")
				if tier("plague") >= 3 or lv("infection") >= Catalog.PATTERN_LEVELS: add_pool(at, 1, 2.2)
				if lv("mire") >= Catalog.PATTERN_LEVELS:
					for zone in zones:
						if not zone.hostile and at.distance_to(zone.pos)<zone.radius+30:zone.life=minf(zone.total+1.8,zone.life+.3)
			if enemy.conduct>0 and tier("storm")>=2:
				var next=target(at,180)
				if not next.is_empty(): _launch_arc(at, next, 20.0, 180.0, {enemy.uid: true})
				if tier("storm")>=3:blast(at,70,20,"storm")
			if enemy.bleed > 0 and lv("hemorrhage") >= Catalog.PATTERN_LEVELS:
				for n in 3:projectile(at,Vector2.from_angle(n*TAU/3+elapsed)*460,22,"blade",2,1.3,false,"lance")
			if enemy.mark > 0.0 and not enemy.get("sac_spawned", false): _reward_marked_kill()
			if enemy.kind == "elite" and drops_rewards and not enemy.has("grove_reward"):
				if first_ironjaw_stage():
					var source: String = enemy.get("gear_source", "")
					if not source.is_empty(): _drop_first_organ(at, source)
					if source == "outpost" and not first_gear_sources.has(Ironjaw.FIRST_WEAPON_CACHE):
						_drop_first_organ(Ironjaw.world(Ironjaw.FIRST_WEAPON_CACHE_AT), Ironjaw.FIRST_WEAPON_CACHE)
						announce("前方有武器补给", 4.0)
				elif enemy.get("room_skill", "") == "brood_keeper": _drop_hatchery_keeper_reward(at)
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
				elif ground_loot and not training:
					_drop_organ_reward(at, "boss")
				elif not training:
					pending_rewards += 1
					reward_reasons.push_front("boss")
					announce("首领击破 · 选择一次构筑突破", 3.0)
				boss = {}
				if first_ironjaw_stage() or enemy.get("hatchery_queen", false):
					for hatchling in enemies:
						if hatchling.get("boss_brood", false): hatchling.hp = 0.0
				nests = nests.filter(func(core): return core.has("mine_pillar"))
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
						if hp > 0.0:
							stage_clear_report = Balance.campaign_clear(stage, campaign_intensity, stage_time(), hp / max_hp)
				elif not training and enemy.boss_kind==3 and elapsed>=Boss.SCHEDULE[-1] and not endless:final_boss_defeated=true
	for i in range(enemies.size()-1,-1,-1):
		if enemies[i].dead:enemies.remove_at(i)

func _emit_enemy_death(enemy: Dictionary) -> void:
	emit_fx("death", enemy.pos, Vector2.ZERO, enemy.radius * 1.6,
		Catalog.COLORS.plague if enemy.poison > 0.0 else Color("d7d3c4"), .30)

func _reward_marked_kill():
	var mark = lv("mark")
	if mark >= 3 and elapsed >= next_mark_heal and hp > 0.0 and hp < max_hp:
		_recover(2.0)
		next_mark_heal = elapsed + MARK_HEAL_INTERVAL
	if (tier("brood") >= 3 or mark >= Catalog.PATTERN_LEVELS) and elapsed >= next_hunter_rush and float(cooldown.get("hunter", 0.0)) > .1:
		cooldown.hunter = .1
		next_hunter_rush = elapsed + HUNTER_RUSH_INTERVAL

func _drop_recovery(enemy: Dictionary):
	var roll = rng.randf()
	if uses_gold():
		_drop_campaign_recovery(enemy, roll)
		return
	if enemy.kind == "boss":
		add_loot(enemy.pos, 20.0, "heal")
	elif enemy.kind == "elite":
		add_loot(enemy.pos, 14.0, "heal")
	elif expedition and not endless and hp < max_hp * .75 and elapsed >= next_heal_drop:
		add_loot(enemy.pos, 15.0, "heal")
		next_heal_drop = elapsed + 13.0
	elif hp > 0.0 and hp < max_hp * .80 and elapsed >= next_heal_drop and roll < .03:
		add_loot(enemy.pos, 10.0, "heal")
		next_heal_drop = elapsed + HEAL_DROP_INTERVAL

func _drop_campaign_recovery(enemy: Dictionary, roll: float):
	var at: Vector2 = enemy.pos
	if enemy.kind in ["boss", "elite"]:
		var boss_reward: bool = enemy.kind == "boss"
		_drop_recovery_pair(at, 20.0 if boss_reward else 14.0, 15.0 if boss_reward else 11.0)
		return
	if hp <= 0.0: return
	var first = first_ironjaw_stage()
	var interval = 16.0 if first else 13.0
	var low_health = not endless and hp < max_hp * .75
	if elapsed >= next_heal_drop and (low_health or (hp < max_hp * .8 and roll < .03)):
		if not first or not _nearby_recovery("heal", at):
			add_loot(at, (12.0 if first else 15.0) if low_health else 10.0, "heal")
			next_heal_drop = elapsed + (interval if low_health else HEAL_DROP_INTERVAL)
			return
	if elapsed < next_repair_drop: return
	if not _organs_need_repair(.58 if roll >= .12 else .85): return
	if _nearby_recovery("repair", at): return
	add_loot(at, 9.0 if first else 11.0, "repair")
	next_repair_drop = elapsed + interval

func _drop_recovery_pair(at: Vector2, head_amount: float, repair_amount: float):
	add_loot(at, head_amount, "heal")
	if not _organs_need_repair(): return
	var side = pos.direction_to(at).orthogonal() * 55.0
	if side.is_zero_approx(): side = Vector2.RIGHT * 55.0
	var repair_at = clip_to_cave(at, at + side, 5.0)
	if at.distance_squared_to(repair_at) < 28.0 * 28.0: repair_at = clip_to_cave(at, at - side, 5.0)
	add_loot(repair_at, repair_amount, "repair")

func _nearby_recovery(kind: String, at: Vector2) -> bool:
	return loot.any(func(drop): return drop.kind == kind and at.distance_squared_to(drop.pos) < 340.0 * 340.0)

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
			if encounter == "mine" and drop.born != elapsed: continue
			if not line_clear(drop.pos, at): continue
			drop.value += amount
			return
		loot.append({"pos": at, "value": amount, "kind": kind, "pull": false, "born": elapsed, "shards": shards,
			"encounter": encounter, "phase": fposmod(at.x * .03 + at.y * .01, TAU)})
		return
	var recovery = kind in ["heal", "repair"]
	if recovery and uses_gold() and cave.wall_blocked(at, 3.0): at = cave.safe_position(at, 12.0)
	# Merge nearby values rather than lose drops when the floor becomes crowded.
	if loot.size() > 350 and not recovery:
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

func link_recipes() -> Array:
	var recipes := Catalog.campaign_link_recipes()
	return recipes.filter(func(key): return not Catalog.link_element(key).is_empty()) if campaign_armory else recipes

func link_min_rank() -> int:
	return LINK_MIN_RANK

func ordered_automatic_links() -> bool:
	return false

func links_for_weapon(id: String) -> Array:
	return link_recipes().filter(func(key): return id in Catalog.LINKS[key].parts)

func starter_partner() -> String:
	var recipes = links_for_weapon(starter_organ)
	if recipes.is_empty(): return "shell" if starter_organ == "prism" else ""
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

func _plan_first_weapons():
	first_weapons.clear()
	var pair = [starter_organ, starter_partner()]
	for group in FIRST_WEAPON_GROUPS:
		var alternatives: Array = group.filter(func(id): return id not in pair)
		# Show the liquid weapon whenever it isn't already in the starter pair.
		var index = 0 if group[0] == "pool" else loot_rng.randi_range(0, alternatives.size() - 1)
		first_weapons.append(alternatives[index])

func _setup_outpost_weapon_supply() -> void:
	if first_gear_sources.has("outpost"): return
	var carried: Array = _owned_weapon_ids().keys().filter(func(id): return Catalog.WEAPON_ELEMENTS.has(id))
	if carried.size() >= 2: return
	if carried.size() == 1 and starter_organ != carried[0]:
		starter_organ = carried[0]
		_plan_first_weapons()
	for id in [starter_partner()] + first_weapons:
		if not _can_drop_organ(id) or _organ_on_floor(id): continue
		# Use the normal forepost reward so the runner cannot drop a second copy.
		_record_first_organ("outpost", id)
		_drop_gear(Ironjaw.world(Ironjaw.FIRST_WEAPON_CACHE_AT), id)
		return

func _first_stage_organs() -> Array:
	return [starter_organ, starter_partner(), "carapace", first_support_organ] + first_weapons

func _needs_weapon_drop() -> bool:
	return Catalog.count_slots(build, "active") == 0 and not reserve.any(func(item):
		return Catalog.card(item.id).get("kind", "") == "active")

func _first_spare_weapons(candidates: Array) -> Array:
	var linked_pair = [starter_organ, starter_partner()]
	var familiar = candidates.filter(func(id): return id in linked_pair)
	return familiar if not familiar.is_empty() else candidates

func _first_reward_organ(source: String) -> String:
	var partner = starter_partner()
	if cave.first_layout:
		match source:
			"outpost", "brood_upgrade":
				return partner if lv(partner) < Catalog.MAX_LEVEL and not _locked_by_fusion(partner) else ""
			"stone_upgrade":
				return starter_organ if lv(starter_organ) < Catalog.MAX_LEVEL and not _locked_by_fusion(starter_organ) else ""
			"husk", "king":
				var spare = first_weapons.filter(func(id): return _can_drop_organ(id) and not _organ_on_floor(id) and lv(id) == 0)
				if not spare.is_empty(): return spare[loot_rng.randi_range(0, spare.size() - 1)]
	if source == "outpost" and _can_drop_organ(partner) and not _organ_on_floor(partner): return partner
	var pool = _first_stage_organs().filter(func(id):
		return _can_drop_organ(id) and not _organ_on_floor(id) and _first_copy_allowed(id, partner))
	var needs_weapon = _needs_weapon_drop()
	if not needs_weapon and not first_gear_sources.has("outpost"): pool.erase(partner)
	if pool.is_empty(): return ""
	if Ironjaw.GEAR_POOLS.has(source):
		var branch: Array = Ironjaw.BRANCH_GEAR[Ironjaw.GEAR_POOLS[source]]
		var new_weapons = pool.filter(func(id): return id in branch and id in first_weapons and not first_gear_copies.has(id))
		if not new_weapons.is_empty(): return new_weapons[loot_rng.randi_range(0, new_weapons.size() - 1)]
	var preferred = pool.filter(func(id): return id in Catalog.ACTIVES if needs_weapon else lv(id) > 0)
	if not preferred.is_empty(): pool = preferred
	if Ironjaw.GEAR_POOLS.has(source):
		var branch: Array = Ironjaw.BRANCH_GEAR[Ironjaw.GEAR_POOLS[source]]
		var branch_matches = pool.filter(func(id): return id in branch)
		if not branch_matches.is_empty(): pool = branch_matches
	return pool[loot_rng.randi_range(0, pool.size() - 1)]

func _drop_first_organ(at: Vector2, source: String, rank: int = 1):
	if first_gear_sources.has(source) or first_gear_sources.size() >= Ironjaw.EQUIPMENT_DROPS: return
	if source in Ironjaw.MYSTERY_SOURCES or (cave.first_layout and source == "husk"):
		first_gear_sources[source] = MYSTERY_DROP
		_drop_gear(at, MYSTERY_DROP)
		gear_drops[-1].first_source = source
		if source == "king": gear_drops[-1].boss_contract = _boss_contract_offer()
		return
	var item_id = starter_organ if source == "starter" else _first_reward_organ(source)
	if item_id.is_empty():
		first_gear_sources[source] = "coin"
		add_loot(at, FIRST_REWARD_COINS, "coin")
		return
	_record_first_organ(source, item_id)
	_drop_gear(at, item_id, rank)

func _boss_contract_offer() -> String:
	var available = Catalog.CONTRACTS.keys().filter(func(id):
		return (not contracts.has(id) and not reserve.any(func(item): return item.id == id)
			and not gear_drops.any(func(item): return item.id == id)))
	return "" if available.is_empty() else available[loot_rng.randi_range(0, available.size() - 1)]

func _pickup_gear():
	var first_pickup := picked_gear.size()
	for i in range(gear_drops.size() - 1, -1, -1):
		var item = gear_drops[i]
		if pos.distance_squared_to(item.pos) > ORGAN_PICKUP_RADIUS * ORGAN_PICKUP_RADIUS or not line_clear(pos, item.pos): continue
		if item.id == MYSTERY_DROP:
			gear_drops.remove_at(i)
			_open_mystery(item.get("first_source", ""), item.get("boss_contract", ""), item.get("field_kit", false))
			break
		var passive = campaign_armory and _is_passive(item.id)
		var full = not passive and reserve.size() >= reserve_capacity()
		var counter_kit: bool = item.get("grove_counter_kit", false)
		if full:
			var entry := {"id": item.id, "rank": item.rank}
			var mounted := false
			if auto_assembly_enabled and campaign_armory:
				reserve.append(entry)
				auto_merge_weapons(item.id, true)
				mounted = reserve.size() <= reserve_capacity() or _try_auto_mount(reserve.size() - 1)
				if not mounted: reserve.pop_back()
			if not mounted:
				if not counter_kit:
					gear_pickup_blocked = true
					continue
				stash.append(entry)
				_record_acquired_organ(item.id, item.rank)
		else:
			var slot = -1 if passive else reserve.size()
			var queued = _queue_gear(item.id, item.rank, true)
			picked_gear.append({"pos": item.pos, "id": item.id, "rank": item.rank, "slot": slot, "entry": queued})
		gear_drops.remove_at(i)
		pickup_count += 1
		if counter_kit and not gear_drops.any(func(drop): return drop.get("grove_counter_kit", false)):
			_announce_grove_kit_collected()
	if picked_gear.size() > first_pickup and campaign_armory and auto_assembly_enabled:
		auto_merge_weapons("", true)
		for pickup in picked_gear:
			if pickup.slot >= 0:
				pickup.slot = reserve.find_custom(func(entry): return is_same(entry, pickup.entry))

func _queue_gear(id: String, rank: int, defer_merge: bool = false) -> Dictionary:
	var item = {"id": id, "rank": rank}
	if campaign_armory and _is_passive(id):
		_absorb_passive(id, rank)
		return item
	if uses_gold(): item.auto_after = elapsed + AUTO_ASSEMBLY_DELAY
	reserve.append(item)
	_record_acquired_organ(id, rank)
	if not defer_merge: auto_merge_weapons(id, true)
	return item

func gear_name(id: String) -> String:
	return ExpeditionText.text("分潭") if id == "split_pools" else Catalog.name_of(id)

func _can_drop_organ(id: String) -> bool:
	if not Catalog.CARDS.has(id) or banished.has(id) or _locked_by_fusion(id): return false
	if id in Catalog.ACTIVES: return true
	if lv(id) >= Catalog.MAX_LEVEL: return false
	if body != null and body.has_detached_organ(id): return false
	return not reserve.any(func(item): return item.id == id)

func _organ_on_floor(id: String) -> bool:
	return gear_drops.any(func(item): return item.id == id)

func _drop_common_organ(enemy: Dictionary, swarm_member: bool):
	var first = first_ironjaw_stage()
	var restricted = campaign_armory and stage <= Ironjaw.GROVE_STAGE
	var recovering = (first or restricted) and _needs_weapon_drop()
	if first and cave.first_layout and not encounter_cleared("merge") and not recovering and not replaying_chapter: return
	var chance = SWARM_ORGAN_CHANCE if swarm_member else COMMON_ORGAN_CHANCE
	if (first or restricted) and not recovering:
		if elapsed < next_first_common_organ_at: return
		chance = FIRST_SWARM_ORGAN_CHANCE if swarm_member else FIRST_COMMON_ORGAN_CHANCE
	if loot_rng.randf() >= chance: return
	var common = gear_drops.filter(func(item): return item.get("common", false))
	var floor_limit = FIRST_COMMON_ORGAN_LIMIT + int(recovering) if first or restricted else MAX_COMMON_ORGAN_DROPS
	if common.size() >= floor_limit: return
	var eligible = func(id): return _can_drop_organ(id) and not _organ_on_floor(id)
	var pool: Array
	if recovering:
		if common.any(func(item): return item.id in Catalog.ACTIVES): return
		pool = _first_spare_weapons(Catalog.ACTIVES.filter(eligible))
	elif replaying_chapter:
		var weapons: Array = _first_stage_organs() if first else build.keys()
		var cache_weapon: String = Ironjaw.EXTRA_ENCOUNTERS[stage][-1].weapon
		if cache_weapon not in weapons: weapons.append(cache_weapon)
		pool = weapons.filter(func(id): return id in Catalog.ACTIVES and eligible.call(id))
	elif first:
		pool = _first_stage_organs().filter(func(id):
			return (lv(id) > 0 or first_gear_copies.has(id)) and eligible.call(id))
	elif restricted:
		pool = build.keys().filter(eligible)
	else:
		pool = Catalog.CARDS.keys().filter(eligible)
		if Catalog.count_slots(build, "active") == 0:
			var weapons = pool.filter(func(id): return id in Catalog.ACTIVES)
			if not weapons.is_empty(): pool = weapons
	if pool.is_empty(): return
	_drop_gear(enemy.pos, pool[loot_rng.randi_range(0, pool.size() - 1)])
	gear_drops[-1].common = true
	if first or restricted: next_first_common_organ_at = elapsed + FIRST_COMMON_ORGAN_INTERVAL

func _open_mystery(source: String, contract: String = "", field_kit: bool = false):
	mystery_source = HATCHERY_FIELD_KIT if field_kit else source
	choice_reason = MYSTERY_DROP
	field_kit_rank = 1
	guaranteed_card = ""
	if field_kit:
		var third = _hatchery_carried_third()
		if third.is_empty(): third = hatchery_third_weapon
		hatchery_third_weapon = third
		if third.is_empty():
			field_kit_rank = 2
			var owned = campaign_loadout_ranks()
			var available = func(id): return not owned.has(id) and _can_drop_organ(id)
			choices = ["pressure_wave", "shell"].filter(available)
			if choices.is_empty(): choices = ["lance", "orb"].filter(available)
		else:
			choices = [third] if _hatchery_can_upgrade(third) else []
		for fallback in ["feast", "ore", "refresh"]:
			if choices.size() < 3: choices.append(fallback)
		state = "choice"
		return
	var has_contract = Catalog.CONTRACTS.has(contract) and not contracts.has(contract)
	if first_ironjaw_stage():
		if source == Ironjaw.FIRST_WEAPON_CACHE:
			choices = first_weapons.filter(func(id):
				return _can_drop_organ(id) and not _organ_on_floor(id) and _first_copy_allowed(id, starter_partner()))
		else:
			var organ = _first_reward_organ(source)
			choices = [] if organ.is_empty() else [organ]
		for fallback in ["feast", "ore", "refresh"]:
			if choices.size() < 3: choices.append(fallback)
		if has_contract: choices[2] = contract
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
	if has_contract: choices[2] = contract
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
		for key in links_for_weapon(origin):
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
	if not item_id.is_empty():
		_drop_gear(at, item_id)
		if item_id == MYSTERY_DROP and reason == "boss": gear_drops[-1].boss_contract = _boss_contract_offer()
	var amount = 10 if reason == "boss" else (6 if reason == "elite" else 4)
	if not uses_gold():
		add_loot(clip_to_cave(at, at + Vector2(-38, 18)), amount, "ore")
	elif reason == "cache":
		add_loot(clip_to_cave(at, at + Vector2(-38, 18)), amount, "coin", 3)
	if reason == "boss" and item_id != MYSTERY_DROP:
		var contract = _boss_contract_offer()
		if not contract.is_empty(): _drop_gear(clip_to_cave(at, at + Vector2(68, 24)), contract)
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

func _collect_copper(amount: int):
	currency += amount

func _ground_loot_visible(at: Vector2) -> bool:
	return not expedition or line_clear(pos, at)

func _update_loot(dt:float):
	var magnet = passive_strength("magnet")
	var radius = 95 + magnet * 55 + (45 if elapsed >= 480.0 else (20 if elapsed >= 300.0 else 0))
	if expedition: radius += 35
	var pull_speed = 1.25 if elapsed >= 300.0 else 1.0
	var gold_run = uses_gold()
	var previous_gain = coin_pickup
	for i in range(loot.size()-1,-1,-1):
		var drop:Dictionary=loot[i]
		if gold_run and drop.kind == "coin":
			if _advance_coin(drop, dt, radius + _base_coin_range): loot.remove_at(i)
			continue
		var distance=pos.distance_to(drop.pos)
		if drop.kind in ["heal", "repair"]:
			drop.pull = hp > 0.0 and distance < HEAL_PICKUP_RADIUS and line_clear(pos, drop.pos)
			if not drop.pull: continue
		elif distance < radius + _loot_reach_bonus(drop.kind) and _ground_loot_visible(drop.pos): drop.pull = true
		if drop.pull:drop.pos=Vector2(drop.pos).move_toward(pos,dt*(380+distance*2.2)*pull_speed)
		if pos.distance_to(drop.pos)<20:
			match drop.kind:
				"heal", "repair": _collect_recovery(drop, gold_run)
				"coin": _collect_coin(drop)
				"ore":
					_collect_copper(int(drop.value))
					if not gold_run: xp += _copper_pickup_xp(drop.value)
				"crystal_ore":
					xp += drop.value
					announce("拾取晶矿 · 经验 +%d", 2.4, [int(drop.value)])
				"xp":
					if not gold_run: xp += drop.value * (1.0 + magnet * .05)
			loot.remove_at(i)
	var new_gain = coin_pickup - previous_gain
	if new_gain > 0:
		emit_fx("coin_pickup", pos, Vector2.ZERO, minf(48.0, 27.0 + new_gain * 3.0), Color("ffda88"), .40)

func _loot_reach_bonus(_kind: String) -> float:
	return 0.0

func _copper_pickup_xp(amount: float) -> float:
	return amount * .75

func _collect_recovery(drop: Dictionary, campaign: bool):
	var amount: float = drop.value * (1.0 + passive_strength("salve") * .1)
	if drop.kind == "repair":
		if not _repair_organs(amount * _base_repair_scale, true) and campaign:
			_recovery_gain("repair", {}, 0.0)
	else:
		var before = hp
		_recover(amount)
		if campaign: _recovery_gain("heal", {}, hp - before)

func _advance_coin(drop: Dictionary, dt: float, reach: float) -> bool:
	if not drop.pull:
		if hp <= 0.0 or elapsed - float(drop.born) < COIN_PICKUP_DELAY: return false
		if pos.distance_squared_to(drop.pos) >= reach * reach or not line_clear(pos, drop.pos): return false
		drop.pull = true
	if not drop.has("flight_from"):
		drop.flight_from = drop.pos
		drop.flight_age = 0.0
		return false
	drop.flight_age = minf(float(drop.flight_age) + dt, COIN_FLIGHT_TIME)
	var progress = float(drop.flight_age) / COIN_FLIGHT_TIME
	drop.pos = Vector2(drop.flight_from).lerp(pos, smoothstep(0.0, 1.0, progress))
	if progress < 1.0: return false
	_collect_coin(drop)
	return true

func settle_pulled_coins():
	for i in range(loot.size() - 1, -1, -1):
		var drop: Dictionary = loot[i]
		if drop.kind != "coin" or not drop.pull: continue
		_collect_coin(drop)
		loot.remove_at(i)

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
		for key in links_for_weapon(id):
			var pair: Array = Catalog.LINKS[key].parts
			var other: String = pair[1] if pair[0] == id else pair[0]
			if Catalog.LINKS[key].has("fusion") and not banished.has(other): return other
	return ""

func reward_rank(id: String) -> int:
	if choice_reason == MYSTERY_DROP: return field_kit_rank
	return mini(Catalog.MAX_LEVEL, lv(id) + (2 if choice_reason == "boss" else 1))

func link_mounts(recipe: String) -> Vector2i:
	var parts: Array = Catalog.LINKS[recipe].parts
	var first: int = body.module_index(parts[0])
	var second: int = body.module_index(parts[1])
	if second in body.adjacent_part_indices(first): return Vector2i(first, second)
	return Vector2i(-1, -1)

func link_requirement(recipe: String) -> LinkRequirement:
	if not uses_links() or body == null or not link_recipes().has(recipe): return LinkRequirement.UNAVAILABLE
	var parts: Array = Catalog.LINKS[recipe].parts
	var first_rank = lv(parts[0])
	var second_rank = lv(parts[1])
	if first_rank == 0 or second_rank == 0: return LinkRequirement.MISSING_PART
	if link_mounts(recipe).x < 1: return LinkRequirement.ADJACENCY
	if maxi(first_rank, second_rank) < link_min_rank(): return LinkRequirement.RANK
	return LinkRequirement.READY

func link_ready(recipe: String) -> bool:
	return link_requirement(recipe) == LinkRequirement.READY

func assembly_flash_progress(id: String) -> float:
	return clampf((elapsed - assembly_flash_started_at.get(id, -INF)) / ASSEMBLY_FLASH_TIME, 0.0, 1.0)

func _add_link(recipe: String):
	for id in Catalog.LINKS[recipe].parts:
		links[id] = recipe

func refresh_links(automatic_for: String = ""):
	var old_spore: String = links.get("spore", "")
	var old_nest: String = links.get("nest", "")
	# A manual choice takes priority over a link that is still valid after a rearrangement.
	var previous = links.values()
	var preferred = link_preferences.keys() + previous
	links.clear()
	if not uses_links(): return
	var ordered := ordered_automatic_links()
	var ready = link_recipes().filter(func(recipe): return recipe != preview_disabled_link and link_ready(recipe))
	for recipe in preferred:
		if recipe not in ready: continue
		var parts: Array = Catalog.LINKS[recipe].parts
		if not links.has(parts[0]) and not links.has(parts[1]): _add_link(recipe)
	if not ordered and not automatic_for.is_empty() and not links.has(automatic_for):
		for recipe in ready:
			var parts: Array = Catalog.LINKS[recipe].parts
			if automatic_for not in parts or links.has(parts[0]) or links.has(parts[1]): continue
			_add_link(recipe)
			break
	var free = ready.filter(func(recipe):
		var parts: Array = Catalog.LINKS[recipe].parts
		return not links.has(parts[0]) and not links.has(parts[1]))
	for recipe in free:
		var parts: Array = Catalog.LINKS[recipe].parts
		if ordered:
			if not links.has(parts[0]) and not links.has(parts[1]): _add_link(recipe)
		elif parts.all(func(id): return free.filter(func(other): return id in Catalog.LINKS[other].parts).size() == 1):
			_add_link(recipe)
	var active = links.values()
	for id in assembly_flash_started_at.keys():
		if id not in active and not build.has(id): assembly_flash_started_at.erase(id)
	for recipe in active:
		if recipe not in previous: assembly_flash_started_at[recipe] = elapsed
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
				or (uses_plague and attack and (lv("mire") >= 3 or lv("infection") >= Catalog.PATTERN_LEVELS)))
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
	return expedition and state == "paused" and (base_refit or training or stage_cleared
		or (preview and stage == 0 and pos.length_squared() < 245.0 * 245.0))

func can_fuse(id: String) -> bool:
	if not can_refit() or not links.has(id): return false
	var recipe: String = links[id]
	return Catalog.LINKS[recipe].has("fusion") and fusion_ranks_met(recipe)

func fusion_ranks_met(recipe: String) -> bool:
	var parts: Array = Catalog.LINKS[recipe].parts
	var rank := lv(parts[0])
	return rank >= Catalog.PATTERN_LEVELS and rank == lv(parts[1])

func fuse(id: String) -> bool:
	if not can_fuse(id): return false
	_fuse_linked_parts(id)
	return true

func _fuse_linked_parts(id: String):
	var recipe: Dictionary = Catalog.LINKS[links[id]]
	var other: String = recipe.parts[1] if recipe.parts[0] == id else recipe.parts[0]
	var keep: int = body.module_index(id)
	var remove: int = body.module_index(other)
	var rank := lv(id)
	var integrity = (float(body.parts[keep].hp) / body.parts[keep].max_hp
		+ float(body.parts[remove].hp) / body.parts[remove].max_hp) * .5
	body.change_organ(keep, recipe.fusion, rank)
	body.parts[keep].hp = body.parts[keep].max_hp * integrity
	body.remove_parts([remove])
	body.step_flagella(0.0)
	build.erase(id)
	build.erase(other)
	cooldown.erase(id)
	cooldown.erase(other)
	build[recipe.fusion] = rank
	_sync_attached_organs()
	assembly_flash_started_at[recipe.fusion] = elapsed
	auto_merge_weapons(recipe.fusion)

func split_mount(id: String) -> int:
	return find_split_mount(id) if can_refit() else -1

func find_split_mount(id: String) -> int:
	if body == null or not build.has(id) or id not in Catalog.FUSED: return -1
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
	var rank: int = original.fusion_level
	var integrity: float = float(original.hp) / original.max_hp
	if not body.install_module(parts[1], mount): return false
	var added: Dictionary = body.parts.back()
	body.change_organ(body.parts.find(original), parts[0], rank)
	body.change_organ(body.parts.find(added), parts[1], rank)
	for module in [original, added]:
		module.hp = module.max_hp * integrity
	_sync_attached_organs()
	auto_merge_weapons()
	return true

func reserve_item(index: int) -> Dictionary:
	return reserve[index] if index >= 0 and index < reserve.size() else {}

func reserve_capacity() -> int:
	return RESERVE_CAPACITY if campaign_armory else LEGACY_RESERVE_CAPACITY

func combined_organ_rank(first: int, second: int) -> int:
	var higher := maxi(first, second)
	return higher + 1 if mini(first, second) > 0 and higher < weapon_level_cap else 0

func auto_merge_weapons(only_id: String = "", notify: bool = false) -> bool:
	if not campaign_armory or not auto_assembly_enabled or body == null: return false
	if not only_id.is_empty() and Catalog.card(only_id).get("kind") != "active": return false
	var groups := {}
	for index in range(1, body.parts.size()):
		var part: Dictionary = body.parts[index]
		if not only_id.is_empty() and part.id != only_id: continue
		if part.hp <= 0 or part.get("borrowed", false) or part.has("owned_rank"): continue
		if part.fusion_level >= weapon_level_cap or Catalog.card(part.id).get("kind") != "active": continue
		if not groups.has(part.id): groups[part.id] = []
		groups[part.id].append({"mounted": true, "index": index, "order": part.segment, "rank": part.fusion_level})
	for index in reserve.size():
		var item: Dictionary = reserve[index]
		if not only_id.is_empty() and item.id != only_id: continue
		if item.rank >= weapon_level_cap or Catalog.card(item.id).get("kind") != "active": continue
		if not groups.has(item.id): groups[item.id] = []
		groups[item.id].append({"mounted": false, "index": index, "order": index, "rank": item.rank})
	var consumed_parts := []
	var consumed_items := []
	var upgraded_mounts := []
	for id in groups:
		var copies: Array = groups[id]
		if copies.size() < 2: continue
		if _merge_weapon_copies(id, copies, consumed_parts, consumed_items, notify): upgraded_mounts.append(id)
	if consumed_parts.is_empty() and consumed_items.is_empty(): return false
	# Keep indices valid until every group has finished choosing its surviving weapons.
	body.remove_parts(consumed_parts)
	consumed_items.sort()
	for i in range(consumed_items.size() - 1, -1, -1): reserve.remove_at(consumed_items[i])
	if not upgraded_mounts.is_empty():
		_sync_attached_organs()
		for id in upgraded_mounts: refresh_links(id)
	return true

func _merge_weapon_copies(id: String, copies: Array, consumed_parts: Array, consumed_items: Array, notify: bool) -> bool:
	copies.sort_custom(func(a, b):
		if a.rank != b.rank: return a.rank > b.rank
		if a.mounted != b.mounted: return a.mounted
		return a.order < b.order)
	var changed_mount := false
	var next_target := 0
	var donor_end := copies.size()
	while next_target + 1 < donor_end:
		var target: Dictionary = copies[next_target]
		next_target += 1
		var rank: int = target.rank
		var integrity: float = body.parts[target.index].hp / body.parts[target.index].max_hp if target.mounted \
			else reserve[target.index].get("integrity", 1.0)
		var first_donor := donor_end
		while first_donor > next_target and rank < weapon_level_cap:
			first_donor -= 1
			rank = combined_organ_rank(rank, copies[first_donor].rank)
		for i in range(first_donor, donor_end):
			var donor: Dictionary = copies[i]
			# A stronger pickup takes over the existing mount, including its place in the chain.
			if not target.mounted and donor.mounted:
				consumed_items.append(target.index)
				target = donor
			elif donor.mounted: consumed_parts.append(donor.index)
			else: consumed_items.append(donor.index)
		donor_end = first_donor
		if target.mounted:
			changed_mount = true
			body.change_organ(target.index, id, rank)
			var part: Dictionary = body.parts[target.index]
			part.hp = part.max_hp * integrity
			if notify: emit_fx("ring", part.position, Vector2.ZERO, 34.0, Catalog.COLORS[Catalog.card(id).family], .46)
		else:
			reserve[target.index].rank = rank
		_record_acquired_organ(id, rank)
		if notify: announce("%s · %s %d 阶", 2.4, ["同名合成", Catalog.name_key(id), rank])
	return changed_mount

func mounted_merge_rank(source: Dictionary, target: Dictionary) -> int:
	if not campaign_armory or state != "paused" or body == null or source.is_empty() or target.is_empty(): return 0
	if is_same(source, target) or source.id != target.id or Catalog.card(source.id).is_empty(): return 0
	if source.hp <= 0.0 or target.hp <= 0.0 or source.get("borrowed", false) or target.get("borrowed", false): return 0
	if body.parts.find(source) <= 0 or body.parts.find(target) <= 0: return 0
	return combined_organ_rank(source.fusion_level, target.fusion_level)

func previous_merge_target(source: Dictionary) -> Dictionary:
	if source.is_empty() or body == null: return {}
	var nearest := {}
	for part in body.parts:
		if part.id != source.id or part.segment >= source.segment or part.segment <= nearest.get("segment", 0): continue
		if part.hp > 0 and not part.get("borrowed", false) and combined_organ_rank(source.fusion_level, part.fusion_level) > 0:
			nearest = part
	return nearest if mounted_merge_rank(source, nearest) > 0 else {}

func merge_mounted(source: Dictionary, target: Dictionary) -> bool:
	var rank := mounted_merge_rank(source, target)
	if rank <= 0: return false
	body.remove_parts([body.parts.find(source)])
	body.change_organ(body.parts.find(target), target.id, rank)
	_sync_attached_organs()
	_record_acquired_organ(target.id, rank)
	return true

func reserve_merge_rank(source_index: int, target_index: int) -> int:
	if not campaign_armory or state != "paused" or source_index == target_index: return 0
	var source = reserve_item(source_index)
	var target = reserve_item(target_index)
	if source.is_empty() or target.is_empty() or source.id != target.id or Catalog.card(target.id).is_empty(): return 0
	return combined_organ_rank(source.rank, target.rank)

func reserve_merge_partner(target_index: int) -> int:
	var partner = -1
	for index in reserve.size():
		if reserve_merge_rank(index, target_index) == 0: continue
		if partner < 0 or reserve[index].rank < reserve[partner].rank: partner = index
	return partner

func merge_reserve(source_index: int, target_index: int) -> int:
	var rank = reserve_merge_rank(source_index, target_index)
	if rank == 0: return -1
	var source = reserve[source_index]
	var target = reserve[target_index]
	var result = (source if source.rank > target.rank else target).duplicate()
	result.rank = rank
	result.auto_after = elapsed + AUTO_ASSEMBLY_DELAY
	reserve[target_index] = result
	reserve.remove_at(source_index)
	_record_acquired_organ(result.id, rank)
	return target_index - int(source_index < target_index)

func equipped_weapons() -> Array:
	return body.body_part_indices().map(func(index): return body.parts[index].id)

func _mounted_weapon_item(part: Dictionary) -> Dictionary:
	return {"id": part.id, "rank": int(part.get("owned_rank", part.fusion_level)),
		"integrity": float(part.hp) / part.max_hp}

func weapon_is_borrowed(id: String) -> bool:
	if body == null: return false
	var index: int = body.module_index(id)
	return index > 0 and body.parts[index].get("borrowed", false)

func _owned_equipment_rank(id: String) -> int:
	var index: int = body.module_index(id) if body != null else -1
	return int(body.parts[index].get("owned_rank", lv(id))) if index > 0 else lv(id)

func _owned_weapon_ids() -> Dictionary:
	var owned = build.duplicate()
	for item in reserve:
		if Catalog.WEAPON_ELEMENTS.has(item.id): owned[item.id] = true
	return owned

func _is_passive(id: String) -> bool:
	return Catalog.card(id).get("kind", "") == "passive"

func equipped_passives() -> Array:
	return build.keys().filter(_is_passive) if campaign_armory else []

func passive_items() -> Array:
	return equipped_passives().map(func(id): return {"id": id, "rank": lv(id)})

func _absorb_passive(id: String, rank: int, notify: bool = true, recover_health: bool = true):
	var old_rank = lv(id)
	var next_rank = mini(Catalog.MAX_LEVEL, maxi(rank, old_rank + 1))
	build[id] = next_rank
	_record_acquired_organ(id, next_rank)
	_family_points.clear()
	_update_max_health()
	if id == "vitality" and recover_health and next_rank > old_rank:
		_recover(12.0 * (Catalog.passive_strength(next_rank) - Catalog.passive_strength(old_rank)))
	refresh_links()
	if notify and next_rank > old_rank:
		announce("%s · %s %d 阶", 2.4, ["被动自动升阶" if old_rank > 0 else "被动生效", Catalog.name_key(id), next_rank])

func auto_equip_passives(notify: bool = true, recover_health: bool = true) -> bool:
	if not campaign_armory: return false
	var changed = false
	for items in [reserve, stash]:
		var index = 0
		while index < items.size():
			var item: Dictionary = items[index]
			if not _is_passive(item.id):
				index += 1
				continue
			items.remove_at(index)
			_absorb_passive(item.id, item.rank, notify, recover_health)
			changed = true
	return changed

func can_access_stash() -> bool:
	return campaign_armory and state == "paused" and (base_refit or stage_cleared \
		or (boss.is_empty() and (pos.length_squared() <= 248.0 * 248.0 \
		or (stage == Ironjaw.GROVE_STAGE and cave.grove_layout and cave.grove_refuge(pos)) \
		or (is_tyrant_stage() and cave.tyrant_refuge(pos)))))

func stash_reserve(index: int) -> bool:
	var item = reserve_item(index)
	if not can_access_stash() or item.is_empty(): return false
	stash.append(item)
	reserve.remove_at(index)
	return true

func stash_equipped(id: String, mount: int = -1) -> bool:
	if not can_access_stash() or sale_value(id, mount) <= 0: return false
	if campaign_armory and _is_passive(id): return false
	var item = {"id": id, "rank": lv(id)}
	var index := _equipment_index(id, mount)
	if index > 0:
		var part: Dictionary = body.parts[index]
		item = _mounted_weapon_item(part)
		body.remove_parts([index])
		body.step_flagella(0.0)
	stash.append(item)
	_sync_attached_organs()
	return true

func withdraw_stash(index: int) -> bool:
	if not can_access_stash() or index < 0 or index >= stash.size(): return false
	if campaign_armory and _is_passive(stash[index].id):
		var passive: Dictionary = stash.pop_at(index)
		_absorb_passive(passive.id, passive.rank)
		return true
	if reserve.size() >= reserve_capacity(): return false
	var item: Dictionary = stash.pop_at(index)
	item.auto_after = elapsed + AUTO_ASSEMBLY_DELAY
	reserve.append(item)
	_record_acquired_organ(item.id, item.rank)
	auto_merge_weapons(item.id)
	return true

func gear_sale_value(id: String, rank: int) -> int:
	if Catalog.card(id).is_empty(): return 3
	return 20 + Catalog.extra_levels(rank) * 4 if id in Catalog.FUSED else 2 + 2 * rank

func sell_reserve(index: int) -> int:
	var item = reserve_item(index)
	if state != "paused" or item.is_empty(): return 0
	var value = gear_sale_value(item.id, item.rank)
	currency += value
	reserve.remove_at(index)
	return value

func reserve_error(index: int, mount: int, replacing: bool) -> String:
	if state != "paused": return ExpeditionText.text("请选择待装体节。")
	return _reserve_mount_error(index, mount, replacing)

func _reserve_mount_error(index: int, mount: int, replacing: bool) -> String:
	var item = reserve_item(index)
	if not ground_loot or item.is_empty() or body == null: return ExpeditionText.text("请选择待装体节。")
	var id: String = item.id
	var info = Catalog.card(id)
	if info.is_empty(): return ExpeditionText.text("请在待装栏选中它，再使用。")
	if campaign_armory and _is_passive(id): return ExpeditionText.text("被动会自动装备并同时生效。")
	if not campaign_armory and body.has_detached_organ(id): return ExpeditionText.text("这节还在断开的身体上，可绕回接回。")
	# A physical pickup can coexist with the components of a different, already fused weapon.
	if not campaign_armory and _locked_by_fusion(id): return ExpeditionText.text("该体节已用于二合，可以出售，或拆开二合成品。")
	var target: int = body.part_at(mount) if replacing else -1
	if not campaign_armory and id in Catalog.FUSED:
		for original in Catalog.fusion_parts(id):
			if build.has(original) and (target <= 0 or body.parts[target].id != original):
				return ExpeditionText.text("请先卸下仍在使用的原件。")
	if target > 0 and body.parts[target].id == id and not body.parts[target].get("borrowed", false):
		if body.parts[target].hp <= 0.0: return ExpeditionText.text("请先修复这个挂点。")
		return merge_rank_error() if combined_organ_rank(item.rank, body.parts[target].fusion_level) == 0 else ""
	if replacing:
		if target <= 0: return ExpeditionText.text("请选择要换下的体节。")
	else:
		if not body.can_mount(mount): return ExpeditionText.text("请选择有效的空挂点。")
	return ""

func merge_rank_error() -> String:
	return ExpeditionText.text("已有满阶武器，可将新体节单独安装。")

func mount_reserve(index: int, mount: int, replacing: bool) -> bool:
	if not reserve_error(index, mount, replacing).is_empty(): return false
	return _mount_reserve(index, mount, replacing)

func _mount_reserve(index: int, mount: int, replacing: bool, automatic_for: String = "") -> bool:
	var item = reserve[index]
	var id: String = item.id
	var rank: int = item.rank
	var old_rank = _owned_equipment_rank(id)
	if replacing:
		var slot: int = body.part_at(mount)
		var removed: Dictionary = body.parts[slot]
		var previous: String = removed.id
		if previous == id and not removed.get("borrowed", false):
			rank = combined_organ_rank(rank, removed.fusion_level)
			body.change_organ(slot, id, rank)
			reserve.remove_at(index)
		else:
			reserve[index] = _mounted_weapon_item(removed)
			reserve[index].auto_after = elapsed + AUTO_ASSEMBLY_DELAY
			body.change_organ(slot, id, rank)
			_transfer_item_identity(body.parts[slot], item)
			body.parts[slot].hp = body.parts[slot].max_hp * float(item.get("integrity", 1.0))
			build.erase(previous)
			cooldown.erase(previous)
	else:
		if not body.install_module(id, mount): return false
		var slot: int = body.parts.size() - 1
		body.change_organ(slot, id, rank)
		_transfer_item_identity(body.parts[slot], item)
		body.parts[slot].hp = body.parts[slot].max_hp * float(item.get("integrity", 1.0))
		reserve.remove_at(index)
	_sync_attached_organs()
	_record_acquired_organ(id, rank)
	_update_max_health()
	if id == "vitality": _recover(12.0 * (rank - old_rank))
	refresh_links(automatic_for)
	return true

func _transfer_item_identity(_part: Dictionary, _item: Dictionary):
	pass

func _auto_assemble():
	auto_equip_passives()
	if reserve.is_empty() or not auto_assembly_enabled or state != "running" or not uses_gold(): return
	for index in reserve.size():
		if float(reserve[index].get("auto_after", 0.0)) <= elapsed and _try_auto_mount(index): return

func _try_auto_mount(index: int) -> bool:
	var item: Dictionary = reserve[index]
	var id: String = item.id
	if Catalog.card(id).is_empty(): return false
	var mount: int = body.first_free_mount().x
	if mount < 1: return false
	if item.rank < weapon_level_cap and build.has(id) and auto_merge_weapons(id, true): return true
	if not _reserve_mount_error(index, mount, false).is_empty(): return false
	var previous_link: String = links.get(id, "")
	if not _mount_reserve(index, mount, false, id): return false
	var installed: Dictionary = body.parts[body.part_at(mount)]
	var action := "接入尾部" if body.character_id == "centipede" else "装入腿部"
	var message := "%s · %s %d 阶"
	var values := [action, Catalog.name_key(id), installed.fusion_level]
	var recipe: String = links.get(id, "")
	if not recipe.is_empty() and recipe != previous_link:
		message = "%s · %s %d 阶 · %s"
		values.append(Catalog.LINKS[recipe].title)
	emit_fx("ring", installed.position, Vector2.ZERO, 34.0, Catalog.COLORS[Catalog.card(id).family], .46)
	announce(message, 2.4, values)
	return true

func _equipment_index(id: String, mount: int) -> int:
	if body == null: return -1
	if mount < 1: return body.module_index(id)
	var index: int = body.part_at(mount)
	return index if index > 0 and body.parts[index].id == id else -1

func organ_upgrade_cost(id: String, at_shop: bool = false, mount: int = -1) -> int:
	var index := _equipment_index(id, mount)
	if index > 0 and body.parts[index].get("borrowed", false): return 0
	var rank: int = body.parts[index].fusion_level if index > 0 else lv(id)
	if rank < 1 or rank >= Catalog.MAX_LEVEL: return 0
	var prices: Array = GOLD_UPGRADE_COSTS if uses_gold() else ORGAN_UPGRADE_COSTS
	var price := _currency_price(prices[rank - 1])
	if id in Catalog.FUSED: price *= 2
	return roundi(price * .70) if at_shop else price

func upgrade_with_currency(id: String, at_shop: bool = false, mount: int = -1) -> bool:
	var cost = organ_upgrade_cost(id, at_shop, mount)
	if not ground_loot or state != "paused" or cost == 0 or available_currency() < cost: return false
	var merchant: Vector2 = shop_in_reach() if at_shop else Vector2.INF
	if at_shop and merchant == Vector2.INF: return false
	var index := _equipment_index(id, mount)
	if index > 0:
		if not _spend_currency(cost): return false
		var rank: int = body.parts[index].fusion_level + 1
		body.change_organ(index, id, rank)
		_record_acquired_organ(id, rank)
		_sync_attached_organs()
	elif not equip_card(id, _owned_equipment_rank(id) + 1, cost): return false
	if at_shop: departed_merchants[merchant] = true
	return true

func reserve_usable(index: int) -> bool:
	var item = reserve_item(index)
	if item.is_empty(): return false
	if item.id == "split_pools": return lv("plague_fused") > 0 and not split_pools_unlocked
	return not base_refit and Catalog.CONTRACTS.has(item.id) and not contracts.has(item.id)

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
	announce("契约生效 · %s", 3, [Catalog.name_key(id)])

func toggle_split_pools() -> bool:
	if state != "paused" or lv("plague_fused") == 0 or not split_pools_unlocked: return false
	split_pools = not split_pools
	return true

func _preferred_mount(id: String, rank: int) -> int:
	var free: int = body.first_free_mount().x
	if not expedition or id not in Catalog.ACTIVES: return free
	var possible = -1
	for recipe in links_for_weapon(id):
		var parts: Array = Catalog.LINKS[recipe].parts
		var partner: String = parts[1] if parts[0] == id else parts[0]
		var other: int = body.module_index(partner)
		if other <= 0 or links.has(partner): continue
		var occupied: int = body.segment_index(other)
		var mount = occupied + 1
		if body.character_id == "spider":
			var leg: int = body.spider_leg_for_mount(occupied)
			mount = body.spider_mount(leg, body.spider_depth_for_mount(occupied) + 1)
		if not body.can_mount(mount): continue
		if maxi(rank, lv(partner)) >= LINK_MIN_RANK: return mount
		if possible < 0: possible = mount
	return possible if possible > 0 else free

func equip_card(id: String, rank: int, upgrade_cost: int = 0) -> bool:
	if rank <= _owned_equipment_rank(id) or rank > Catalog.MAX_LEVEL or weapon_is_borrowed(id): return false
	if id in Catalog.FUSED:
		if not build.has(id): return false
	elif id not in Catalog.legal(build, banished, expedition): return false
	var passive = campaign_armory and _is_passive(id)
	if upgrade_cost > 0:
		if not build.has(id) or (body != null and not passive and body.module_index(id) <= 0): return false
		if not _spend_currency(upgrade_cost): return false
	if body != null and not passive:
		if not build.has(id):
			if body.has_detached_organ(id) or _locked_by_fusion(id): return false
			if not body.install_module(id, _preferred_mount(id, rank)): return false
		var index: int = body.module_index(id)
		body.parts[index].fusion_level = rank
		body.parts[index].erase("owned_rank")
		body.refresh_upgrades()
		body.step_flagella(0.0)
	var previous := lv(id)
	build[id] = rank
	_record_acquired_organ(id, rank)
	refresh_links()
	auto_merge_weapons(id)
	if id == "vitality":
		_update_max_health()
		_recover(12.0 * (Catalog.passive_strength(rank) - Catalog.passive_strength(previous)))
	return true

func _update_max_health():
	max_hp = STARTING_HEALTH + _base_health_bonus + passive_strength("vitality") * 18.0
	max_hp *= (.75 if contracts.has("vow_glass") else 1.0) * (.8 if contracts.has("vow_hunt") else 1.0)
	hp = minf(hp, max_hp)

func sale_value(id: String, mount: int = -1) -> int:
	if not build.has(id): return 0
	var index := _equipment_index(id, mount)
	if index < 1: return gear_sale_value(id, lv(id)) if _is_passive(id) else 0
	var part: Dictionary = body.parts[index]
	return 0 if part.get("borrowed", false) else gear_sale_value(id, part.fusion_level)

func sell_module(id: String, mount: int = -1) -> int:
	if state != "paused" or body == null: return 0
	var value := sale_value(id, mount)
	if value <= 0: return 0
	var index := _equipment_index(id, mount)
	if index > 0:
		body.remove_parts([index])
		body.step_flagella(0.0)
	else:
		build.erase(id)
	currency += value
	_sync_attached_organs()
	return value

func requires_replacement(_id: String) -> bool:
	return false

func choose(index:int, replace: String = "")->bool:
	if state!="choice" or index<0 or index>=choices.size():return false
	var id:String=choices[index]
	var old_tier=0
	if choice_reason == MYSTERY_DROP and Catalog.CARDS.has(id):
		if (campaign_armory and _is_passive(id)) or reserve.size() < reserve_capacity():
			_queue_gear(id, field_kit_rank)
		else:
			_drop_gear(pos, id, field_kit_rank)
		if mystery_source == HATCHERY_FIELD_KIT: hatchery_third_weapon = id
		elif not mystery_source.is_empty(): _record_first_organ(mystery_source, id)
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
				_record_acquired_organ(id, rank)
				if replace == "vitality" or id == "vitality": _update_max_health()
				if id == "vitality": _recover(12.0 * Catalog.passive_strength(rank))
				refresh_links()
			elif not equip_card(id, rank): return false
			if family in Catalog.FAMILIES and tier(family) > old_tier:
				announce("%s · %s", 4, [Catalog.NAMES[family], Catalog.milestone_key(family, tier(family), uses_ranked_penetration())])
	elif id == "power":
		if power_picks >= Catalog.POWER_LIMIT: return false
		var previous_bonus = 1.0 + Catalog.POWER_STEP * power_picks
		power_picks += 1
		power *= (1.0 + Catalog.POWER_STEP * power_picks) / previous_bonus
	elif id == "ore": currency += reroll_price()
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
		elif choice_reason == "boss" and chapter_trial: announce("首领击破 · 进入黑洞结算", 6.0)
		elif choice_reason == "boss" and replaying_chapter: announce("首领击破 · 进入黑洞带回战利品", 6.0)
		elif choice_reason == "boss" and not final_boss_defeated: announce("首领击破 · 按 E 整备，前往下一关出口", 6.0)
	state = "victory" if final_boss_defeated and choice_reason == "boss" and not endless and not has_stage_portal() else "running"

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

func reroll_price() -> int:
	return _currency_price(REROLL_ORE_COST)

func can_reroll() -> bool:
	return state == "choice" and choice_reason != MYSTERY_DROP and (rerolls > 0 or available_currency() >= reroll_price())

func reroll()->bool:
	if not can_reroll():return false
	if rerolls > 0: rerolls -= 1
	elif not _spend_currency(reroll_price()): return false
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

func _repair_organs(amount: float, animation: bool = false) -> bool:
	if not body_takes_damage() or hp <= 0.0: return false
	var parts: Array = body.parts.slice(1)
	if animation: parts.sort_custom(func(a, b): return a.segment < b.segment)
	var delay = 0.0
	var spacing = minf(.055, .36 / maxi(1, parts.size() - 1))
	var repaired = false
	for part in parts:
		if part.hp <= 0.0: continue
		var previous_hp: float = part.hp
		part.hp = minf(part.max_hp, previous_hp + amount)
		if part.hp <= previous_hp: continue
		repaired = true
		if animation:
			_recovery_gain("repair", part, part.hp - previous_hp, delay)
			delay += spacing
	return repaired

func _recovery_gain(pickup_kind: String, part: Dictionary, gain: float, delay: float = 0.0):
	recovery_picked = true
	var at: Vector2 = pos if part.is_empty() else part.position
	var duration = RECOVERY_FLASH_TIME + delay
	effects.append({"kind": "recovery_gain", "pickup_kind": pickup_kind, "pos": at, "part": part, "gain": gain,
		"life": duration, "total": duration})
	if gain > 0.0 and lv("salve") > 0:
		var lit: Dictionary = body.parts[0] if part.is_empty() else part
		lit["salve_glow_from"] = elapsed + delay
		lit["salve_glow_until"] = elapsed + delay + SALVE_GLOW_TIME

func body_takes_damage() -> bool:
	return body != null and uses_gold()

func _damage_taken_scale() -> float:
	return (1.0 - passive_strength("carapace") * .04) * _base_damage_scale

func _begin_damage_group(_hits: Dictionary):
	pass

func _end_damage_group():
	pass

func _hurt_organ(part: Dictionary, amount: float, source: Vector2 = Vector2.INF) -> bool:
	if part.hp <= 0.0: return false
	if combat_actions != null: combat_actions.contact(part, amount)
	if elapsed < maxf(body_dodge_until, part.get("hurt_until", 0.0)): return false
	var armor_hit_cap: float = part.max_hp * .70 * (intensity_rules().damage if campaign_armory else 1.0)
	var damage = minf(amount * .80, armor_hit_cap) * _damage_taken_scale()
	damage = minf(damage, part.hp)
	part.hp -= damage
	part.hurt_until = elapsed + ORGAN_HIT_GRACE
	if uses_gold(): _player_hit(part, part.position, source, damage)
	else: emit_fx("impact", part.position, Vector2.ZERO, 23.0, Color("ff8177"), .22)
	return true

func _check_organ_contacts():
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		if part.hp <= 0.0 or elapsed < float(part.get("hurt_until", 0.0)): continue
		var at: Vector2 = part.position
		for enemy in nearby(at, ORGAN_HIT_RADIUS, MAX_TARGET_RADIUS):
			if enemy.has("drill_flight"): continue
			if tactics != null and (enemy.damage <= 0.0 or elapsed < float(enemy.get("mine_stagger_until", 0.0))): continue
			if campaign_swarm != null and campaign_swarm.is_withdrawing(enemy): continue
			if enemy.get("emerging", 0.0) > 0.0 or enemy.get("burrowed", false) or enemy.get("charge", 0.0) > 0.0: continue
			if enemy.get("room_skill", "") == "grove_ram" and (enemy.windup or enemy.recover > 0.0): continue
			if enemy.has("plates") and enemy.recover > 0.0: continue
			if not line_clear(enemy.pos, at): continue
			_hurt_organ(part, enemy.damage * (.45 if enemy.has("plates") else 1.0), enemy.pos)
			break

func _inside_strike(at: Vector2, center: Vector2, radius: float, inner: float, axis: Vector2, margin: float) -> bool:
	var offset = at - center
	var distance = offset.length()
	return (distance < radius + margin and (inner <= 0.0 or distance > inner - margin)
		and (axis.is_zero_approx() or axis.dot(offset.normalized()) >= Boss.SWEEP_DOT) and line_clear(center, at))

func hurt_warned_area(attack: Variant, center: Vector2, radius: float, amount: float, inner: float = 0.0,
		head_margin: float = 13.0, organ_scale: float = .85, rock_blocks := false):
	if combat_actions != null and amount > 0.0:
		combat_actions.circle_resolved(attack, center, radius, inner, head_margin)
	hurt_area(center, radius, amount, inner, Vector2.ZERO, head_margin, organ_scale, rock_blocks)

func hurt_area(center: Vector2, radius: float, amount: float, inner: float = 0.0,
		axis: Vector2 = Vector2.ZERO, head_margin: float = 13.0, organ_scale: float = .85, rock_blocks := false):
	if _inside_strike(pos, center, radius, inner, axis, head_margin) and (not rock_blocks or line_clear(center, pos)):
		hurt(amount, center)
	if not body_takes_damage(): return
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		if part.hp > 0.0 and _inside_strike(part.position, center, radius, inner, axis, ORGAN_HIT_RADIUS) \
				and (not rock_blocks or line_clear(center,part.position)):
			_hurt_organ(part, amount * organ_scale, center)

func hurt_organs_along(start: Vector2, finish: Vector2, radius: float, amount: float, hits: Dictionary,
		respect_guard: bool = false):
	if not body_takes_damage(): return
	var reach = pow(radius + 7.0, 2.0)
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		if part.hp <= 0.0 or hits.has(part.feedback_uid): continue
		var at: Vector2 = part.position
		var closest = Geometry2D.get_closest_point_to_segment(at, start, finish)
		if closest.distance_squared_to(at) >= reach or not line_clear(closest, at): continue
		if respect_guard and not enemy_guard_clear(closest, at): continue
		if _hurt_organ(part, amount, closest): hits[part.feedback_uid] = true

func _sever_destroyed_organs():
	var broken: Array = []
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		if part.hp > 0.0: continue
		broken.append(i)
		emit_fx("burst", part.position, Vector2.ZERO, 45.0, Color("ff916b"), .45)
	if broken.is_empty(): return
	var detached: int = body.detached_module_count()
	var attached_before: int = body.parts.size()
	body.remove_destroyed_parts(broken)
	_sync_attached_organs()
	var lost: int = attached_before - body.parts.size()
	if lost >= 2 or elapsed - last_organ_loss_at <= ORGAN_LOSS_WINDOW:
		_reinforcements_resume_at = elapsed + ORGAN_LOSS_SPAWN_DELAY
		spawn_credit = 0.0
		if campaign_swarm != null: campaign_swarm.spawn_credit = 0.0
	last_organ_loss_at = elapsed
	announce("体节断裂 · 绕回可接回后段" if body.detached_module_count() > detached else "体节已损毁", 3.0)

func _sync_attached_organs():
	var attached = {}
	for id in equipped_passives(): attached[id] = lv(id)
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		attached[part.id] = maxi(attached.get(part.id, 0), int(part.get("fusion_level", 1)))
	for id in build:
		if not attached.has(id) and not body.has_detached_organ(id): cooldown.erase(id)
	build = attached
	_family_points.clear()
	_update_max_health()
	refresh_links()

func hurt(amount:float, source:Vector2 = Vector2.INF):
	if training or state!="running" or hp<=0:return
	if combat_actions != null: combat_actions.contact({}, amount)
	if invulnerable>0:return
	var head_hit_cap: float = max_hp * .65 * (intensity_rules().damage if campaign_armory and not combat_overhaul else 1.0)
	var taken = minf(amount, head_hit_cap) * _damage_taken_scale()
	hp-=taken;damage_taken+=taken;invulnerable=.65;hit_flash=.18
	last_damage_at = elapsed
	if uses_gold(): _player_hit({}, pos, source, taken)
	else: emit_fx("impact",pos,Vector2.ZERO,35,Color("ff5475"),.3)

func _player_hit(part: Dictionary, at: Vector2, source: Vector2, damage: float):
	if damage > 0.0 and campaign_swarm != null and campaign_swarm.pacing != null:
		var is_head := part.is_empty()
		var maximum: float = max_hp if is_head else part.max_hp
		campaign_swarm.pacing.record_hit(elapsed, -1 if is_head else int(part.feedback_uid), damage / maxf(1.0, maximum))
	var axis = source.direction_to(at) if source.is_finite() else Vector2.ZERO
	if axis.is_zero_approx(): axis = -facing
	var duration = .34 if part.is_empty() else .28
	effects.append({"kind": "player_hit", "pos": at, "axis": axis, "part": part,
		"damage": damage, "total": duration, "life": duration})

func warn(kind:String, at:Vector2, end:Vector2, radius:float, delay:float, owner_id:int, inner:float=0, count:int=0, lock_left:float=0.0):
	if kind == "pool": at = clip_to_cave(pos, at)
	if expedition and kind == "charge":
		var owner = actor_by_id(owner_id)
		if not owner.is_empty(): radius = Boss.charge_radius(owner)
	var show_warning = not expedition or kind != "shot" or count > 1
	warnings.append({"kind":kind,"pos":at,"end":end,"radius":radius,"left":delay,"total":delay,
		"owner":owner_id,"inner":inner,"count":count,"show_warning":show_warning,"lock_left":lock_left})
	metric.boss_patterns[kind]=int(metric.boss_patterns.get(kind,0))+1

func _update_warnings(dt:float):
	for i in range(warnings.size()-1,-1,-1):
		var warning:Dictionary=warnings[i]
		var owner=actor_by_id(warning.owner)
		if owner.is_empty() or owner.hp<=0:warnings.remove_at(i);continue
		if tactics != null and warning.kind in ["mine_sniper", "tail_bite", "mine_web"]:
			if warning.get("mine_cancelled", false) or (warning.kind == "mine_sniper" and not view_rect().has_point(owner.pos)):
				tactics.cancel_warning(warning, owner, 1.2)
				warnings.remove_at(i)
			elif tactics.tick_warning(warning, owner, enemy_action_delta(owner, dt)):
				warnings.remove_at(i)
			continue
		if warning.get("mine_cancelled", false):
			warnings.remove_at(i)
			continue
		if owner.has("plates") and major_player_withdrawn():
			warnings.remove_at(i)
			continue
		if warning.kind == "hatchery_web" and not owner.get("mine_web",false):
			var egg: Dictionary = owner.watched_egg
			if egg.hp <= 0.0 or egg.left <= 0.0:
				owner.web_brace_until = elapsed
				warnings.remove_at(i)
				continue
		var action_dt := enemy_action_delta(owner, dt)
		if action_dt <= 0.0: continue
		warning.left -= action_dt
		if warning.kind=="shot":warning.pos=owner.pos
		if warning.kind == "pursuit" and warning.left > warning.lock_left:
			var advance = .18 if owner.phase == 3 else .08
			var lead = Vector2.ZERO if body == null else Vector2(body.velocity).limit_length(380.0) * advance
			warning.pos = clip_to_cave(pos, pos + lead, 5.0)
		if warning.kind == "boss_seeker" and warning.left > warning.lock_left:
			var lead_time = clampf(Vector2(warning.pos).distance_to(pos) / 920.0, .22, .70)
			var lead = Vector2.ZERO if body == null else Vector2(body.velocity).limit_length(410.0) * lead_time
			warning.end = clip_to_cave(pos, pos + lead, 5.0)
		if warning.left<=0:
			warnings.remove_at(i)
			if warning.kind=="shot": _fire_shooter(warning, owner)
			elif warning.kind == "hatchery_web":
				var web = {"pos": warning.pos, "end": warning.end, "radius": warning.radius,
					"life": HATCHERY_WEB_LIFE, "total": HATCHERY_WEB_LIFE, "tick": 0.0,
					"hostile": true, "damage": 0.0, "slow": .58, "boss_hazard": "hatchery_web"}
				zones.append(web)
				var center = Vector2(web.pos).lerp(web.end, .5)
				emit_fx("hatchery_silk_cast", owner.pos, center, 12.0, Color("fff0c8"), .25)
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

func _fire_shooter(warning: Dictionary, owner: Dictionary):
	var origin: Vector2 = warning.pos
	var late = maxf(0.0, elapsed - 300.0)
	var speed = 210.0 + minf(95.0, late * .10)
	var damage = (11.0 + minf(10.0, late * .009)) * Balance.enemy_damage_scale(elapsed)
	if first_ironjaw_stage():
		speed = 255.0 if warning.count > 1 else 210.0
		damage = 8.5
		if campaign_armory and owner.kind == "shooter":
			owner.attack_pose_at = elapsed - float(owner.get("impact_stop_total", 0.0))
			owner.attack_pose_dir = _shot_direction(origin, warning.end)
	elif stage == Ironjaw.HATCHERY_STAGE and has_campaign_goal():
		damage *= HATCHERY_PACK_DAMAGE_SCALE
	elif stage == Ironjaw.GROVE_STAGE and has_campaign_goal():
		damage *= .53
	if has_campaign_goal(): damage *= intensity_rules().damage
	if owner.get("route_elite", false):
		speed *= 1.24
		damage *= 1.28
	if combat_overhaul and owner.has("mine_shot_damage"):
		damage = owner.mine_shot_damage
	for direction in shooter_directions(origin, warning.end, warning.count):
		hostile_shot(origin, direction * speed, damage)
	if owner.get("room_skill", "") == "needle_wing":
		owner.needle_windup = false
		owner.wing_post = 1 - int(owner.wing_post)
		owner.wing_move_until = elapsed + 2.1

func spawn_nest(at: Vector2, dormant: bool = false, queen: Dictionary = {}, brood: int = 3):
	uid += 1
	var hatchery = dormant or not queen.is_empty()
	var duration = HATCHERY_EGG_HATCH_TIME if dormant else 4.0
	var health = 34.0 if hatchery else 38.0
	var first_clutch = dormant and cave is Ironjaw and cave.hatchery_layout and at == Ironjaw.HATCHERY_FIRST_EGG
	if dormant and brood > 3:
		duration = HATCHERY_CLUTCH_HATCH_TIME
		health = 48.0
		if first_clutch:
			duration = HATCHERY_FIRST_CLUTCH_TIME
			health = 192.0
		elif cave is Ironjaw and cave.hatchery_layout and at == Ironjaw.HATCHERY_WATCHED_EGG:
			duration = HATCHERY_WATCHED_HATCH_TIME
			health = 64.0
	if has_campaign_goal(): health *= intensity_rules().health
	var core = {"uid": uid, "kind": "nest", "pos": at, "radius": NEST_HIT_RADIUS,
		"hp": health, "left": duration, "total": duration}
	if hatchery:
		core.hatchery = true
		core.dormant = dormant
	if first_clutch:
		core.first_clutch = true
		core.membrane_intact = true
	if dormant: core.brood_size = brood
	if not queen.is_empty():
		core.queen_uid = queen.uid
		core.egg_round = queen.egg_round
		if queen.get("mine_egg_rules", false):
			core.mine_egg_slot = queen.get("mine_egg_serial", 0)
			queen.mine_egg_serial = core.mine_egg_slot + 1
		queen.guarded_eggs += 1
	nests.append(core)
	if not dormant: emit_fx("ring", at, Vector2.ZERO, 42, Catalog.COLORS.brood, .5)

func hatchery_egg_keeper(core: Dictionary) -> Dictionary:
	if not core.has("keeper_uid") or core.hp <= 0.0 or core.dormant: return {}
	var keeper = actor_by_id(core.keeper_uid)
	if keeper.is_empty() or keeper.hp <= 0.0 or not keeper.get("tending_egg", false): return {}
	if elapsed < float(keeper.get("prism_frozen_until", 0.0)): return {}
	return keeper

func hatchery_clutch_nearby() -> bool:
	if boss.get("guarded_eggs", 0) > 0 and not major_player_withdrawn(): return true
	for core in nests:
		if core.hp <= 0.0 or int(core.get("brood_size", 0)) <= 3: continue
		if pos.distance_squared_to(core.pos) <= 410.0 * 410.0 and line_clear(pos, core.pos): return true
	return false

func first_hatchery_clutch_remaining() -> float:
	if not (cave is Ironjaw and cave.hatchery_layout): return 0.0
	for core in nests:
		if not core.get("first_clutch", false) or core.dormant or core.hp <= 0.0: continue
		if pos.distance_squared_to(core.pos) < 310.0 * 310.0 and line_clear(pos, core.pos): return maxf(0.0, core.left)
	return 0.0

func _update_nests(dt:float):
	var hatching_paused = reinforcements_paused()
	if boss.get("guarded_eggs", 0) > 0:
		for egg in nests:
			if egg.hp <= 0.0 and egg.has("queen_uid"):
				Boss.finish_egg(self, egg, true)
	for i in range(nests.size()-1,-1,-1):
		var core:Dictionary=nests[i]
		var broken: bool = core.hp <= 0.0
		var large_clutch: bool = int(core.get("brood_size", 0)) > 3
		if not broken:
			if core.get("dormant", false):
				if pos.distance_squared_to(core.pos) > HATCHERY_EGG_WAKE_RADIUS * HATCHERY_EGG_WAKE_RADIUS or not line_clear(pos, core.pos): continue
				core.dormant = false
				emit_fx("ring", core.pos, Vector2.ZERO, 42, Color("ffc690"), .5)
			if hatching_paused: continue
			core.left -= dt * (1.65 if not hatchery_egg_keeper(core).is_empty() else 1.0)
			if core.left > 0.0: continue
			if first_ironjaw_stage() or core.get("hatchery", false):
				_hatch_ironjaw_brood(core.pos, core.get("brood_size", 0))
				if core.get("hatchery", false) and view_rect().has_point(core.pos): hatched_egg = core.pos
				if large_clutch:
					emit_fx("clutch_hatch", core.pos, Vector2.ZERO, 114.0, Color("ffbb76"), .70)
					if campaign_swarm != null and cave.hatchery_layout:
						campaign_swarm.pause_until = maxf(campaign_swarm.pause_until, elapsed + 2.2)
						campaign_swarm.spawn_credit = 0.0
			else:
				for n in mini(scaled_enemy_count(7), enemy_capacity() - enemies.size()): spawn_enemy("runner")
				var burst_damage: float = 12.0 * intensity_rules().damage if has_campaign_goal() else 12.0
				for n in 8: hostile_shot(core.pos, Vector2.from_angle(n * TAU / 8) * 135, burst_damage)
		elif large_clutch:
			add_loot(core.pos, 11.0, "repair")
		elif not uses_gold(): add_loot(core.pos, 4, "xp")
		if core.has("queen_uid"): Boss.finish_egg(self, core, broken)
		emit_fx("burst", core.pos, Vector2.ZERO, 42 if broken else 55, Catalog.COLORS.brood if broken else Color("ff617c"), .3 if broken else .4)
		nests.remove_at(i)

func _hatch_ironjaw_brood(at: Vector2, cave_brood: int):
	var count := scaled_enemy_count(cave_brood)
	if count == 0:
		var boss_brood = 0
		for enemy in enemies:
			if enemy.hp > 0.0 and enemy.get("boss_brood", false) and not enemy.get("hatchery_brood", false):
				boss_brood += 1
		count = mini(3, maxi(0, 12 - boss_brood))
	var base_health := 24.0
	if campaign_armory and stage == Ironjaw.HATCHERY_STAGE and cave_brood > 0:
		base_health = Balance.HATCHERY_BROOD_BASE_HEALTH
	var health: float = base_health * Balance.CAMPAIGN_ENEMY_DURABILITY * campaign_health_scale() * intensity_rules().health
	for i in mini(count, enemy_capacity() - enemies.size()):
		var spread = 39.0 + (i % 3) * 13.0 if cave_brood > 3 else 36.0
		var offset = Vector2.from_angle(i * TAU / float(count)) * spread
		var spawn_at = clip_to_cave(at, at + offset, 13.0)
		if cave.wall_blocked(spawn_at, 13.0): continue
		var enemy = spawn_enemy("runner", false, 0.0, true, spawn_at)
		enemy.max_hp = health
		enemy.hp = health
		enemy.damage = (2.75 if cave_brood > 0 else 5.0) * intensity_rules().damage
		enemy.boss_brood = true
		if cave_brood > 0: enemy.hatchery_brood = true
		if cave_brood > 3:
			enemy.speed = maxf(enemy.speed, 184.0)
			enemy.emerging = .42 + (i % 4) * .10

func emit_fx(kind:String, at:Vector2, end:Vector2, radius:float, color:Color, life:float, source: String = ""):
	var effect = {"kind":kind,"pos":at,"end":end,"radius":radius,"color":color,"life":life,"total":life}
	if not source.is_empty(): effect.source_weapon = source
	effects.append(effect)
