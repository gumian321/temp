extends "res://scripts/rogue/rogue_run.gd"

const Land = preload("res://scripts/open_mine/mine_terrain.gd")
const CompactLand = preload("res://scripts/open_mine/mine_v5_terrain.gd")
const Exploration = preload("res://scripts/open_mine/mine_v5_exploration.gd")
const Chapter = preload("res://scripts/open_mine/mine_v5_chapter.gd")
const FieldJobs = preload("res://scripts/open_mine/mine_contracts.gd")
const CombatProfile = preload("res://scripts/open_mine/mine_combat_profile.gd")
const MineTactics = preload("res://scripts/open_mine/mine_tactics.gd")
const MineCombatActions = preload("res://scripts/open_mine/mine_combat_actions.gd")
const CRYSTAL_CLUE := "心跳越快，晶心越近。靠近晶簇按 F 采集。"
const ORDERS := [
	[
		{"id":"copper", "name":"修轨用铜", "clue":"营地东南的岩壁上露着铜。", "need":"ore", "count":18, "reward":"lance", "rank":1},
		{"id":"acid", "name":"收购完整酸囊", "clue":"西口散落的虫壳一路通向巢穴。", "need":"acid", "count":1, "reward":"shell", "rank":2}
	],
	[
		{"id":"crystal", "name":"裂谷晶心样本", "clue":CRYSTAL_CLUE, "need":"crystal", "count":1, "reward":"lance", "rank":3},
		{"id":"supply", "name":"中转站备料", "clue":"从前哨沿东北矿脉挖，附近还有旧钻架。", "need":"ore", "count":36, "reward":"shell", "rank":2}
	]
]
const ITEMS := {"ore":"铜矿", "acid":"完整酸囊", "crystal":"晶心", "lance":"骨钻节", "nest":"棘针节", "pool":"酸囊节", "shell":"重炮节"}
const CACHE_REWARDS := {
	"cargo":{"organ":"nest", "rank":1, "material":"ore", "amount":9},
	"tools":{"organ":"lance", "rank":1},
	"vault":{"organ":"shell", "rank":2, "material":"crystal", "amount":1},
	"crystal":{"organ":"shell", "rank":2, "material":"crystal", "amount":1}
}
const REPAIR_COST := 12
const REFIT_COST := 4
const HATCH_TIME := 95.0
const ACID_BEARER_INDEX := 0
const FIRST_FIND_WORK := 32
const FIND_WORK := [240, 200]
const ORE_FIND_BONUS := 4
const WORKFACE_FIRST_ORE := 6
const BURIED_ORGANS := [["lance", "nest", "shell"], ["pool", "shell", "lance", "nest"]]
const M1_BURIED_ORGANS := ["lance", "blade", "lance", "pool", "spore", "hunter", "nest", "shell"]
const M1_FIND_WORK := 144
const M1_LINKS := ["shell_lance", "lance_blade", "pool_spore", "hunter_nest"]
const RIFT_LINKS := ["chain_orb", "cleave_blade", "sickle_wave", "noon_mirror"]
## Calibrated against the actual hit and status pipeline in test_itch_mine_v5_m1.
const M1_DAMAGE_SCALE := {
	"shell": [1.0, 1.692, 1.739, 1.011],
	"lance": [1.0, 1.058, .774, .509],
	"blade": [1.0, 1.353, 1.076, 1.270],
	"pool": [1.0, 1.587, 1.800, 1.950],
	"spore": [1.0, 1.055, .407, .422],
	"hunter": [1.0, .888, .637, .520],
	"nest": [1.0, 1.089, 1.023, .796]
}
const RIFT_DAMAGE_SCALE := {
	"chain":[1.0,1.600,1.943,1.329], "orb":[1.0,.592,.674,.738], "cleave":[1.0,1.685,1.738,2.033],
	"tide_sickle":[1.0,1.399,1.258,.823], "pressure_wave":[1.0,1.603,1.700,.818],
	"sun_lance":[1.0,1.697,1.125,.809], "mirror_ray":[1.0,1.700,2.024,1.094]
}
const M1_SPEED := 178.0
const M1_SLIDE := 1.35

class PlaytestBody extends Body:
	var organ_health_scale := 1.0

	func movement_speed() -> float:
		return M1_SPEED * speed_factor

	func refresh_upgrades():
		super.refresh_upgrades()
		for part in parts.slice(1):
			part.max_hp *= organ_health_scale
			part.hp *= organ_health_scale
		for group in detached_fragments:
			for part in group.parts:
				part.max_hp *= organ_health_scale
				part.hp *= organ_health_scale

const UNEARTH_TIME := .44
const CONTRACT_POSTS := [{"bearings":Vector2(2256,-480),"pump":Vector2(5304,-1656)},{"parcel":Land.RIFT_GUARD}]

signal surveyed(cell: Vector2i, material: int)
signal task_feedback_started(kind: String)

const TASK_COMPLETE_TIME := 3.2
const TASK_NEXT_BEAT := 1.5
const TASK_BRIEF_TIME := 2.45

var district := 0
var districts := {}
var orders := {}
var bag := {"acid":0, "crystal":0}
var acid_recipe := false
var acid_sac_used := false
var flags := {}
var survey := {}
var charted_sites := {}
var trail := {}
var residents := {}
var finds: Array = []
var active_habitats := {}
var last_survey := Vector2i.MAX
var last_revision := -1
var territory_clock := 0.0
var landmark := {}
var last_dock := "camp"
var receipt := {}
var handoff := {}
var pending_handoffs: Array[Dictionary] = []
var dig_progress := 0
var buried_count := 0
var workface_progress := {}
var charge_rock_at := -INF
signal visual_event(kind: StringName, at: Vector2, axis: Vector2, tint: Color, subject: int)
var auto_equip_finds := false
var m1_playtest := false
var exploration: Exploration
var chapter: Chapter
var last_blast_dash := -1
var jobs: FieldJobs

func levels_per_combat_rank() -> int:
	return 1 if m1_playtest else 10

func max_combat_rank() -> int:
	return 4 if m1_playtest else super.max_combat_rank()

func uses_links() -> bool:
	return m1_playtest

func uses_modern_combat() -> bool:
	return m1_playtest

func organ_damage_scale(id: String, rank: int) -> float:
	var growth := rank_damage_multiplier(maxi(rank,weapon_combat_rank(lv(id))))
	if m1_playtest and M1_DAMAGE_SCALE.has(id):
		return M1_DAMAGE_SCALE[id][Catalog.pattern_rank(rank) - 1] * growth
	if chapter != null and RIFT_DAMAGE_SCALE.has(id):
		return RIFT_DAMAGE_SCALE[id][Catalog.pattern_rank(rank) - 1] * growth
	return super.organ_damage_scale(id, rank)

func weapon_target_range(id: String, legacy_limit: float) -> float:
	return minf(legacy_limit, CombatProfile.WEAPON_RANGES.get(id, 395.0)) if combat_overhaul else legacy_limit

func head_target_range(legacy_limit: float) -> float:
	return minf(legacy_limit, CombatProfile.HEAD_RANGE) if combat_overhaul else legacy_limit

func mine_enemy_scale() -> Vector2:
	return CombatProfile.SCALES[district] if combat_overhaul else Vector2.ONE

func _apply_combat_resident(enemy: Dictionary, role: String, prior: Dictionary, named := ""):
	var profile: Dictionary = CombatProfile.RESIDENTS[role]
	var scale := mine_enemy_scale()
	var legacy_max := float(enemy.max_hp)
	enemy.mine_role = role
	enemy.mine_named = named
	enemy.kind = profile.kind
	enemy.max_hp = CombatProfile.NAMED_HP.get(named, profile.hp * scale.x)
	enemy.hp = CombatProfile.restored_hp(prior, legacy_max, enemy.max_hp)
	enemy.damage = float(enemy.damage if named in ["acid_warden", "magma_lord"] else profile.contact) * scale.y
	if role in ["grunt", "runner", "shooter"]: enemy.damage = minf(enemy.damage, 24.0)
	if named not in ["acid_warden", "magma_lord"]: enemy.speed = profile.speed
	enemy.mine_shot_damage = float(profile.get("shot", 14.0)) * scale.y
	if role == "acid_bearer":
		enemy.acid_bearer = true
		enemy.acid_ready = enemy.get("acid_ready", elapsed + .5)
	if enemy.get("acid_bearer", false): enemy.mine_acid_dps = 16.0 * scale.y
	if role == "tail_biter":
		enemy.tail_biter = true
		enemy.bite_ready = enemy.get("bite_ready", elapsed + .6)
		enemy.bite_at = enemy.get("bite_at", Vector2.INF)
		enemy.mine_bite_damage = float(profile.heavy) * scale.y
	if role == "iron_guard" or named == "root_elite":
		enemy.frontal_armor = true
		enemy.mine_front_factor = .20 if named == "acid_warden" else .18
		enemy.mine_flank_factor = 1.45
		enemy.mine_turn_rate = 1.85
		enemy.mine_rock_recovery = 2.6 if named == "magma_lord" else 2.4
		enemy.mine_rock_factor = 1.70 if named == "magma_lord" else 1.60
		enemy.erase("wall_recovery")
		var charge_base := 25.0 if named == "acid_warden" else (31.0 if named == "magma_lord" else float(profile.heavy))
		enemy.charge_damage = charge_base * scale.y
		if named not in ["acid_warden", "magma_lord"]:
			enemy.charge_windup = .92
			enemy.charge_speed = 590.0
		enemy.recover = float(prior.get("recover", 0.0))
		enemy.mine_rock_left = float(prior.get("rock_left", 0.0))
		enemy.angle = float(prior.get("angle", enemy.angle))
	elif role == "elite":
		var health: float = enemy.hp
		var maximum: float = enemy.max_hp
		_assign_first_room_skill(enemy, "pounce")
		enemy.max_hp = maximum
		enemy.hp = health
		enemy.speed = profile.speed
		enemy.charge_damage = float(profile.heavy) * scale.y
		enemy.erase("frontal_armor")
	elif enemy.has("charge_damage"):
		enemy.charge_damage = float(enemy.charge_damage) * scale.y
	if tactics != null: tactics.configure(enemy, role, prior.get("tactics", {}))

func link_recipes() -> Array:
	if chapter != null and (district == 1 or districts.has(1)): return M1_LINKS + RIFT_LINKS
	return M1_LINKS if m1_playtest else super.link_recipes()

func link_min_rank() -> int:
	return 1 if m1_playtest else super.link_min_rank()

func ordered_automatic_links() -> bool:
	return m1_playtest

func link_mounts(recipe: String) -> Vector2i:
	if not m1_playtest: return super.link_mounts(recipe)
	if not link_recipes().has(recipe): return Vector2i(-1, -1)
	var ids: Array = Catalog.LINKS[recipe].parts
	var selected := Vector2i(-1, -1)
	for first in body.body_part_indices():
		var part: Dictionary = body.parts[first]
		if part.id != ids[0] or part.hp <= 0.0: continue
		for second in body.adjacent_part_indices(first):
			if second < 1: continue
			var neighbor: Dictionary = body.parts[second]
			if neighbor.id != ids[1] or neighbor.hp <= 0.0: continue
			var pair := Vector2i(first, second)
			if chapter == null or not Catalog.LINKS[recipe].has("fusion"): return pair
			if part.fusion_level == 4 and neighbor.fusion_level == 4: return pair
			if selected.x < 0: selected = pair
	return selected

func open_mine(source, saved: Dictionary = {}, v5_m1 := false, v5_m2 := false, v5_m3 := false):
	if combat_overhaul:
		tactics = MineTactics.new(self)
		combat_actions = MineCombatActions.new(self)
	var compact_playtest := v5_m2 or v5_m3
	m1_playtest = v5_m1 or compact_playtest
	district = saved.get("district", 0)
	elapsed = saved.get("elapsed", 0.0)
	_seed_run(673921 + district)
	ground_loot = true
	target_only_fire = true
	campaign_armory = true
	auto_assembly_enabled = false
	auto_equip_finds = saved.get("auto_equip_finds", false)
	reserve.assign(saved.get("reserve", []).duplicate(true))
	for item in reserve: item.rank = clampi(item.rank, 1, weapon_level_cap)
	districts = saved.get("districts", {}).duplicate(true)
	var local: Dictionary = districts.get(district, {})
	if compact_playtest:
		var seed_hint: int = saved.get("layout_seed", randi() & 0x7fffffff)
		var compact := _make_compact_terrain(seed_hint, district, v5_m3)
		cave = compact
		if v5_m3:
			chapter = _make_chapter(local.get("exploration", {}), saved.get("chapter", {}))
			exploration = chapter
		else:
			exploration = Exploration.new(self, local.get("exploration", {}))
		compact.acid_rank = exploration.acid_level
		compact.crystal_cut.connect(exploration.wake_crystal)
	else:
		cave = Land.new(district)
	cave.fast_bites = m1_playtest
	cave.reset_cave(true, cave.layout_seed ^ (district * 7919) if compact_playtest else 77351 + district)
	cave.restore_terrain(local.get("terrain", {}))
	flags = local.get("flags", {}).duplicate()
	if combat_overhaul:
		flags.combat_revision = 2
		if district == 4 and not flags.has("combat_mutation"):
			flags.combat_mutation = ["A","B","C","D"][posmod(cave.layout_seed, 4)]
	jobs = FieldJobs.new(self,local.get("field_jobs",{}))
	survey = local.get("survey", {}).duplicate()
	charted_sites = local.get("charted_sites", {}).duplicate()
	if not compact_playtest and not local.has("charted_sites"):
		for site in cave.sites:
			if survey.has(Vector2i((Vector2(site.pos) / Land.SURVEY).floor())) or is_looted(site):
				charted_sites[site.id] = true
	dig_progress = local.get("dig_progress", 0)
	buried_count = local.get("buried_count", 0)
	workface_progress = local.get("workface_progress",{}).duplicate()
	trail = local.get("trail", {}).duplicate()
	residents = local.get("residents", {}).duplicate(true)
	loot = local.get("loot", []).duplicate(true)
	finds = local.get("finds", []).duplicate(true)
	last_dock = local.get("dock", "camp")
	orders = saved.get("orders", {}).duplicate()
	bag.merge(saved.get("bag", {}), true)
	acid_recipe = saved.get("acid_recipe", false)
	if saved.has("acid_sac_used"):
		acid_sac_used = saved.acid_sac_used
	elif not compact_playtest and orders.get("acid") != "paid":
		acid_sac_used = _legacy_acid_sac_used()
	currency = saved.get("currency", 0)
	kills = saved.get("kills", 0)
	level = saved.get("level", 1)
	xp = saved.get("xp", 0.0)
	next_xp = level_cost(level)
	body = _make_mine_body(source)
	# A direction held in the sandbox must eventually turn the mandibles toward
	# that wall, even at a blind end with a long saved trail behind the player.
	body.motion.reverse_along_trail = false
	for part in saved.get("organs", [{"id":"nest", "rank":1}, {"id":"shell", "rank":1}]):
		_restore_mine_organ(part)
	if m1_playtest:
		for recipe in saved.get("link_preferences", []):
			if recipe in link_recipes(): link_preferences[recipe] = true
		for recipe in saved.get("active_links", []):
			if recipe not in link_recipes(): continue
			if Catalog.LINKS[recipe].parts.all(func(id): return not links.has(id)): _add_link(recipe)
	_sync_attached_organs()
	_rebuild_growth()
	hp = clampf(saved.get("hp", max_hp), 1.0, max_hp)
	place_head(saved.get("pos", Land.CAMP), saved.get("facing", Vector2.RIGHT), saved.get("history",PackedVector2Array()))
	for group in local.get("fragments", []):
		var parts := []
		for item in group.parts:
			var mount: int = item.get("mount",parts.size()+1)
			var part: Dictionary = body.make_part(item.id,body.mount_cell(mount))
			part.segment = mount
			part.fusion_level = clampi(item.rank, 1, weapon_level_cap)
			part.max_hp = Body.organ_max_health(part.fusion_level)
			part.hp = item.hp
			_restore_part(part, item)
			part.position = group.poses[parts.size()].point
			parts.append(part)
		body.fragment_recovery.store_group(parts, group.poses.duplicate(true))
	enemy_defeated.connect(_record_kill)
	if chapter != null: chapter.encounters.restore()
	_update_local_state(false)

func _make_chapter(local: Dictionary, profile: Dictionary) -> Chapter:
	return Chapter.new(self, local, profile)

func _make_compact_terrain(seed_hint: int, floor_index: int, chapters: bool) -> CompactLand:
	return CompactLand.new(seed_hint, floor_index, chapters)

func mine_title() -> String:
	return Land.MAP_NAMES[district]

func mine_lamp_radius() -> float:
	return FieldJobs.LAMP_RADIUS

func _make_mine_body(source) -> Body:
	return PlaytestBody.new("centipede", cave, source) if m1_playtest else Body.new("centipede", cave, source)

func _restore_part(_part: Dictionary, _saved: Dictionary):
	pass

func _restore_mine_organ(part: Dictionary):
	if _attach(part.id,part.rank,part.get("hp",INF),false,part.get("mount",-1) if body.character_id == "spider" else -1):
		_restore_part(body.parts.back(),part)

func place_head(at: Vector2, axis := Vector2.RIGHT, history := PackedVector2Array()):
	body.head = cave.safe_position(at, body.collision_radius(0)) if cave.wall_blocked(at, body.collision_radius(0)) else at
	body.facing = axis.normalized() if not axis.is_zero_approx() else Vector2.RIGHT
	body.velocity = Vector2.ZERO
	body.motion.reset()
	if history.size() >= 2 and history[0].distance_to(body.head) < 4.0:
		body.history.assign(history)
	else:
		body.history = cave.initial_trail(body.head, body.facing)
	body.settle_at_entrance()
	pos = body.head
	facing = body.facing
	last_survey = Vector2i.MAX

func _attach(id: String, rank := 1, health := INF, sync := true, mount := -1) -> bool:
	var placed: bool = body.install_module(id,mount) if mount > 0 else body.append_segment(id)
	if not placed: return false
	var index: int = body.parts.size() - 1
	body.change_organ(index, id, clampi(rank, 1, weapon_level_cap))
	body.parts[index].hp = minf(health, body.parts[index].max_hp)
	if sync: _sync_attached_organs()
	return true

func combined_organ_rank(first: int, second: int) -> int:
	if mini(first, second) < 1 or maxi(first, second) >= weapon_level_cap: return 0
	if m1_playtest and first + second > weapon_level_cap: return 0
	return mini(first + second, weapon_level_cap)

func merge_rank_error() -> String:
	return ExpeditionText.text("合计超过 4 阶，两件均已保留。") if m1_playtest else super.merge_rank_error()

func _merge_mount(id: String, rank: int) -> int:
	var mount := -1
	var highest := 0
	for index in range(1, body.parts.size()):
		var part: Dictionary = body.parts[index]
		if part.id != id or part.hp <= 0: continue
		var installed_rank: int = part.fusion_level
		if installed_rank > highest and combined_organ_rank(installed_rank, rank) > 0:
			mount = index
			highest = installed_rank
	return mount

func _merge_organ(mount: int, incoming_rank: int, donor := -1) -> int:
	var part: Dictionary = body.parts[mount]
	var rank := combined_organ_rank(part.fusion_level, incoming_rank)
	if rank == 0: return 0
	body.change_organ(mount, part.id, rank)
	if donor > 0: body.remove_parts([donor])
	_sync_attached_organs()
	emit_fx("ring", part.position, Vector2.ZERO, 34.0, Color("#b2e7c3"), .55)
	return rank

func _award_organ(id: String, rank: int, source: String, material := "", amount := 0, _item := {}) -> bool:
	rank = clampi(rank, 1, weapon_level_cap)
	var merged := false
	var stowed := not auto_equip_finds
	if auto_equip_finds:
		var mount := _merge_mount(id, rank)
		if mount > 0:
			rank = _merge_organ(mount, rank)
			merged = true
		elif m1_playtest and body.parts.any(func(part): return part.id == id and part.hp > 0.0):
			stowed = true
		elif not _attach(id, rank):
			return false
	if stowed:
		if reserve.size() >= reserve_capacity():
			if announcement_left <= 0.0: announce("背包已满 · 按 E 装配腾出位置", 2.5)
			return false
		_queue_gear(id, rank, true)
	_set_organ_receipt(id, rank, source, merged)
	receipt.stowed = stowed
	if not material.is_empty():
		receipt.material = material
		receipt.amount = amount
	return true

func _set_organ_receipt(id: String, rank: int, source: String, merged: bool):
	receipt = {"source":source, "organ":id, "rank":rank, "merged":merged, "expires":elapsed+5.0}

func gear_name(id: String) -> String:
	return ExpeditionText.text(ITEMS[id]) if ITEMS.has(id) else super.gear_name(id)

func _find_name_key(id: String) -> String:
	return ITEMS.get(id, Catalog.name_key(id))

func can_receive_organ() -> bool:
	return auto_equip_finds or reserve.size() < reserve_capacity()

func can_stow_organ(part: Dictionary) -> bool:
	return state == "paused" and reserve.size() < reserve_capacity() \
		and body.parts.find(part) > 0 and part.hp > 0.0

func stow_organ(part: Dictionary) -> bool:
	if not can_stow_organ(part): return false
	reserve.append(_mounted_weapon_item(part))
	body.remove_parts([body.parts.find(part)])
	body.step_flagella(0.0)
	_sync_attached_organs()
	return true

func workshop_merge_pair() -> Vector2i:
	if m1_playtest:
		for receiver in range(1, body.parts.size()):
			var part: Dictionary = body.parts[receiver]
			if part.hp <= 0.0: continue
			for donor in range(receiver + 1, body.parts.size()):
				var other: Dictionary = body.parts[donor]
				if other.id == part.id and other.hp > 0.0 and combined_organ_rank(part.fusion_level, other.fusion_level) > 0:
					return Vector2i(receiver, donor)
		return Vector2i(-1, -1)
	var seen := {}
	for index in range(1, body.parts.size()):
		var part: Dictionary = body.parts[index]
		if part.hp <= 0 or combined_organ_rank(part.fusion_level, 1) == 0: continue
		var first: int = seen.get(part.id, -1)
		if first > 0:
			var mount := _merge_mount(part.id, part.fusion_level)
			return Vector2i(mount, index if first == mount else first)
		seen[part.id] = index
	return Vector2i(-1, -1)

func body_takes_damage() -> bool:
	return body != null

static func level_cost(current: int) -> float:
	return 14.0 + current * 8.0

func _level_up():
	xp -= next_xp
	level += 1
	next_xp = level_cost(level)
	_rebuild_growth()
	_recover(9.0)
	announce("升到 %d 级 · 攻击和头部耐久提升", 3.2, [level])

func _rebuild_growth():
	power = 1.0 + .07 * mini(16, level - 1)
	_base_health_bonus = 5 * mini(16, level - 1)
	_update_max_health()

func walk_speed_factor(axis: Vector2) -> float:
	if not m1_playtest or axis.is_zero_approx(): return 1.0
	var ahead: Vector2 = pos + axis.normalized() * 72.0
	if not cave.wall_hit(pos, ahead, body.collision_radius(0) + 2.0).is_empty(): return 1.0
	return Chapter.SLIDE_SPEED[chapter.grade("slide")] if chapter != null else M1_SLIDE

func has_arena_boundary() -> bool:
	return chapter == null and super.has_arena_boundary()

func terrain_web_slowdown_enabled() -> bool:
	return chapter != null or super.terrain_web_slowdown_enabled()

func organ_light_reach() -> float:
	return chapter.organ_light() if chapter != null else Ironjaw.ORGAN_SIGHT

func _move_body(dt: float, axis: Vector2):
	cave.acid_rank = exploration.acid_level if exploration != null else lv("pool")
	cave.drill_rank = lv("lance")
	if chapter != null:
		cave.drill_rank = 0
		cave.drill_upgrade = chapter.grade("drill")
		cave.blast_upgrade = chapter.grade("blast")
	var removed: int = cave.removed_count
	var ore: int = cave.ore_total
	if _legacy_blast_enabled() and m1_playtest and cave.blast_upgrade > 0 and dash_left > 0.0 and last_blast_dash != int(metric.dash_count):
		var at: Vector2 = cave.dash_excavate(pos, dash_axis, body.collision_radius(0), Body.DASH_SPEED * dt)
		if at.is_finite():
			last_blast_dash = int(metric.dash_count)
			emit_fx("burst", at, Vector2.ZERO, 104.0, Color("#ffbc81"), .30)
			emit_fx("ring", at, Vector2.ZERO, 87.0, Color("#f5d5a5"), .36)
		if cave.blast_upgrade >= 3:
				for enemy: Dictionary in enemies:
					if enemy.kind == "boss" or enemy.hp <= 0.0: continue
					var offset: Vector2 = enemy.pos - at
					if offset.dot(dash_axis) >= 0.0 and offset.length_squared() < 192.0 ** 2:
						enemy.prism_frozen_until = maxf(enemy.get("prism_frozen_until",0.0), elapsed + 1.15)
	super._move_body(dt, axis)
	if exploration != null: return
	if cave.removed_count > removed:
		var dug: int = cave.removed_count - removed
		var nuggets: int = cave.ore_total - ore
		dig_progress += dug + ORE_FIND_BONUS * nuggets
		var face: Vector2 = cave.workface_at(cave.mining_surface)
		if face.is_finite():
			dig_progress += 3 * dug
			var first: int = workface_progress.get(face,0)
			if first >= 0:
				workface_progress[face] = first + nuggets
				if first + nuggets >= WORKFACE_FIRST_ORE: dig_progress = maxi(dig_progress,work_to_next_find())
		if dig_progress >= work_to_next_find():
			if face.is_finite(): workface_progress[face] = -1
			_unearth_organ()

func _legacy_blast_enabled() -> bool:
	return true

func work_to_next_find() -> int:
	if buried_count == 0: return FIRST_FIND_WORK
	return M1_FIND_WORK if m1_playtest and district == 0 else FIND_WORK[district]

func _unearth_organ():
	dig_progress -= work_to_next_find()
	var pool: Array = M1_BURIED_ORGANS if m1_playtest and district == 0 else BURIED_ORGANS[district]
	var organ: String = pool[buried_count % pool.size()]
	var rank := 1 if m1_playtest and district == 0 else 1 + district + int(buried_count % 4 == 3)
	buried_count += 1
	var at: Vector2 = pos.lerp(cave.mining_surface, .48)
	if not line_clear(pos, at): at = pos
	finds.append({"kind":organ, "rank":rank, "pos":at, "unearthed":elapsed})
	emit_fx("ring", at, Vector2.ZERO, 43.0, Color("#ffd48b"), .55)
	announce("挖出了%s", 2.5, [_find_name_key(organ)])

func _target_visible_from(origin: Vector2, point: Vector2) -> bool:
	return line_clear(origin, point) and mine_point_lit(point, origin)

func mine_point_lit(point: Vector2, origin := Vector2.INF) -> bool:
	if pos.distance_squared_to(point) <= Land.SIGHT_RADIUS ** 2 and (origin == pos or line_clear(pos, point)): return true
	for lamp: Vector2 in jobs.lamps.values():
		if lamp.distance_squared_to(point) < mine_lamp_radius() ** 2 and line_clear(lamp,point): return true
	if chapter != null and chapter.encounters.cargo_lights(point): return true
	var base_reach := organ_light_reach()
	var viewport := view_rect()
	var lights := 0
	for i in range(1, body.parts.size()):
		var part: Dictionary = body.parts[i]
		var at: Vector2 = part.position
		var reach: float = base_reach + part.get("mine_light_bonus",0.0)
		if reach <= 0.0 or part.hp <= 0.0 or not viewport.grow(reach).has_point(at): continue
		if at.distance_squared_to(point) < reach ** 2 and (origin == at or line_clear(at, point)):
			return true
		lights += 1
		if lights == Catalog.EXPEDITION_SLOTS: break
	return false

func _update_director(dt: float):
	if not pending_handoffs.is_empty() and not task_feedback_active():
		_present_task_feedback(pending_handoffs.pop_front())
	if exploration == null: jobs.tick(dt)
	if chapter != null:
		chapter.observe_loadout()
		chapter.encounters.tick(dt)
	territory_clock -= dt
	if territory_clock <= 0.0:
		territory_clock = .22
		_update_local_state()

func task_feedback_active() -> bool:
	if handoff.is_empty(): return false
	return elapsed - float(handoff.born) < task_feedback_duration()

func task_feedback_duration() -> float:
	return TASK_COMPLETE_TIME if handoff.get("kind") == "complete" else TASK_BRIEF_TIME

func report_task(kind: String, title: String, detail: String, next: Dictionary = {}):
	var notice := {"kind":kind,"done":ExpeditionText.text(title),"reward":ExpeditionText.text(detail),
		"title_key":title,"detail_key":detail,"next":next.duplicate(),"pos":pos}
	if task_feedback_active() and handoff.kind == "complete":
		if kind == "complete":
			# If a batch completes several steps, the last receipt guides the next step.
			if elapsed - float(handoff.born) < TASK_NEXT_BEAT: handoff.next = {}
			for queued: Dictionary in pending_handoffs:
				if queued.kind == "complete": queued.next = {}
		elif kind == "progress":
			pending_handoffs = pending_handoffs.filter(func(queued): return queued.kind != "progress")
		pending_handoffs.append(notice)
		return
	_present_task_feedback(notice)

func _present_task_feedback(notice: Dictionary):
	handoff = notice
	handoff.born = elapsed
	task_feedback_started.emit(handoff.kind)
	if handoff.kind == "complete":
		emit_fx("ring",handoff.pos,Vector2.ZERO,92.0,Color("#ffd995"),.64)
		emit_fx("ring",handoff.pos,Vector2.ZERO,139.0,Color("#e7ad6280"),.88)

func _update_local_state(collect_finds := true):
	landmark = nearby_site(true)
	if exploration != null:
		exploration.tick_nearby(landmark)
	elif not landmark.is_empty() and landmark.kind in ["camp","station"] and (landmark.kind == "camp" or flags.has("rail")):
		last_dock = landmark.id
		_learn_acid_recipe()
	if collect_finds: _collect_finds()
	_survey_ground()
	for e in enemies:
		if e.get("acid_bearer",false) and e.hp > 0 and elapsed >= e.acid_ready and not e.get("windup", false):
			if pos.distance_squared_to(e.pos) < 365.0**2 and line_clear(e.pos,pos):
				warn("pool",pos,Vector2.ZERO,64.0 if combat_overhaul else 69.0,.85,e.uid)
				e.acid_ready = elapsed+5.4
	for habitat in cave.habitats:
		if not _habitat_enabled(habitat): continue
		var distance: float = pos.distance_squared_to(habitat.pos)
		if active_habitats.has(habitat.id):
			if distance > 1080.0 ** 2: _sleep_habitat(habitat.id)
		elif distance < 610.0 ** 2 and (not combat_overhaul or _combat_habitat_window(habitat)):
			_wake_habitat(habitat)
	if exploration == null: _update_contract_guards()

func _collect_copper(amount: int):
	if exploration != null: exploration.carried += amount
	else: super._collect_copper(amount)

func _habitat_enabled(habitat: Dictionary) -> bool:
	return habitat.kind != "crystal_alarm" or exploration.alarm_active(habitat.id)

func _combat_habitat_window(habitat: Dictionary) -> bool:
	if district != 6 or not str(habitat.id).begins_with("spore_sample_"): return true
	for hazard: Dictionary in cave.spec.hazards:
		if hazard.get("site","") == habitat.id: return float(chapter.call("hazard_strength", hazard)) < .7
	return true

func _move_enemies(dt: float):
	if tactics != null: tactics.update(dt)
	super._move_enemies(dt)

func _cleanup_deaths():
	if tactics != null and district == 7:
		for actor: Dictionary in enemies:
			if actor.get("molten_lord", false) and actor.hp > 0.0 and actor.hp <= actor.max_hp * .5:
				_magma_half_wave(actor)
				break
	super._cleanup_deaths()

func _magma_half_wave(actor: Dictionary):
	var key: String = actor.room_enemy
	var record: Dictionary = residents[key]
	if record.get("mine_half_wave", false): return
	var site: Dictionary = cave.site_by_id(key)
	var points: Array[Vector2] = tactics.spawn_points(actor.pos, 2, [78.0, 120.0, 162.0], site)
	if points.size() != 2: return
	record.mine_half_wave = true
	for i in points.size():
		var spawned := _spawn_room_resident({"id":key,"pos":site.pos,"kind":"act1_room"}, 80 + i, "volatile_grub", {}, false, points[i])
		spawned.emerging = .75
		emit_fx("ring", points[i], Vector2.ZERO, 48.0, Color("#ff9d5e"), .75)

func _ground_loot_visible(at: Vector2) -> bool:
	return line_clear(pos, at) if exploration != null else super._ground_loot_visible(at)

func _update_contract_guards():
	var id: String = jobs.active.get("id","")
	var stage_name: String = jobs.active.get("stage","")
	for route: String in CONTRACT_POSTS[district]:
		var key := "post_"+route
		if (route != id or stage_name not in ["wire","cargo"]) and not residents.has(key): continue
		var post: Vector2 = CONTRACT_POSTS[district][route]
		if pos.distance_to(post) < 590: _contract_enemy(key,0,"guard",post)
	for e in enemies.duplicate():
		if e.has("mine_post") and not e.rig_raider and pos.distance_to(e.mine_post) > 1030: _sleep_habitat(e.room_enemy)
	if stage_name == "defend" and pos.distance_to(jobs.point("seam")) < 660:
		_contract_enemy("rig_crew",0,"guard",jobs.point("seam")+Vector2(-164,18))
		if jobs.active.second_wave: contract_defense_wave()

func _contract_enemy(key: String, slot: int, kind: String, at: Vector2):
	var prior := _resident_prior(residents.get(key, {}), slot)
	if prior.get("dead",false): return
	for enemy in enemies:
		if enemy.get("room_enemy","") == key and enemy.get("resident_index",-1) == slot: return
	var home: Vector2 = cave.safe_position(at,24.0) if cave.wall_blocked(at,24.0) else at
	var position: Vector2 = prior.get("pos",home)
	var role := "iron_guard" if kind == "guard" else kind
	var base_kind: String = CombatProfile.RESIDENTS[role].kind if combat_overhaul else kind
	var e := spawn_enemy(base_kind,false,0,true,position)
	if e.is_empty(): return
	if not residents.has(key): residents[key] = {}
	e.room_enemy = key
	e.resident_index = slot
	e.acid_bearer = false
	e.mine_post = home
	e.rig_raider = key in ["rig_crew","v5_drill","v5_cargo"]
	_assign_first_room_skill(e,"stone_charge" if base_kind == "guard" else "pounce")
	e.max_hp = (340.0 if district else 210.0) if base_kind == "guard" else 55.0
	e.hp = clampf(prior.get("hp",e.max_hp),0,e.max_hp)
	e.damage = 14 if district else 10
	if base_kind == "guard":
		e.charge_damage = 24 if district else 18
		e.charge_windup = .9
		e.charge_recovery = .62
		e.wall_recovery = 1.6
		e.front_damage_factor = .55
		e.title = "裂谷重甲" if district else "铁背守卫"
	if combat_overhaul:
		var named := ""
		if key == "v5_drill" and not cave.site_by_id("root_drill").is_empty():
			e.max_hp = 438.0 if kind == "guard" else 94.0
			if slot == 16: named = "root_elite"
			e.title = "根系精英" if not named.is_empty() else ("根甲守卫" if kind == "guard" else "毒窟猎虫")
		_apply_combat_resident(e, role, prior, named)
		if named == "root_elite": e.kind = "elite"

func clear_contract_defense():
	var removed := {}
	for e in enemies:
		if e.get("rig_raider",false): removed[e.uid] = true
	enemies = enemies.filter(func(e): return not removed.has(e.uid))
	warnings = warnings.filter(func(w): return not removed.has(w.get("owner",-1)))
	residents.erase("rig_crew")

func begin_contract_defense():
	clear_contract_defense()
	_contract_enemy("rig_crew",0,"guard",jobs.point("seam")+Vector2(-164,18))

func contract_defense_wave():
	for i in 2:
		_contract_enemy("rig_crew",i+1,"runner",jobs.point("seam")+Vector2(150,72 if i else -72))

func ride_freight() -> bool:
	if not flags.get("freight_lift",false) or jobs.active.get("stage","") == "wire": return false
	for key in ["station","seam"]:
		if jobs.near(jobs.point(key)):
			place_head(jobs.point("seam" if key == "station" else "station"))
			_update_local_state()
			return true
	return false

func _step_guard(enemy: Dictionary, toward: Vector2, distance: float, attack_area: Rect2, dt: float) -> bool:
	if enemy.has("mine_post") and not enemy.rig_raider and enemy.charge <= 0 and not enemy.windup and pos.distance_to(enemy.mine_post) > 5 * Land.SURVEY:
		enemy.recover = maxf(0,enemy.recover-dt)
		var home: Vector2 = enemy.mine_post
		var direction: Vector2 = Vector2(enemy.pos).direction_to(home)
		if enemy.recover <= 0 and Vector2(enemy.pos).distance_to(home) > 6:
			_turn_enemy(enemy, direction.angle(), dt)
			super.move_actor(enemy,direction,enemy.speed,dt)
		return true
	return super._step_guard(enemy,toward,distance,attack_area,dt)

func hurt_area(center: Vector2, radius: float, amount: float, inner: float = 0.0,
		axis: Vector2 = Vector2.ZERO, head_margin: float = 13.0, organ_scale: float = .85, rock_blocks := false):
	super.hurt_area(center,radius,amount,inner,axis,head_margin,organ_scale,rock_blocks)
	if jobs.active.get("id","") == "parcel" and amount > 0 and _inside_strike(jobs.cargo_position(),center,radius,inner,axis,13) \
			and (not rock_blocks or line_clear(center, jobs.cargo_position())):
		jobs.cargo_hit()

func _intercept_cargo_shot(shot: Dictionary, start: Vector2, finish: Vector2, first_hit: float) -> bool:
	if jobs.active.get("stage","") != "cargo" or jobs.active.id != "parcel": return false
	var box := jobs.cargo_position()
	var t: float = Trajectory.impact_time(start,finish,box,16)
	if t < 0 or t >= first_hit: return false
	var contact := start.lerp(finish,t)
	if not line_clear(contact,box) or not jobs.cargo_hit(): return false
	Trajectory.record(shot,contact)
	return true

func hurt_organs_along(start: Vector2, finish: Vector2, radius: float, amount: float, hits: Dictionary, respect_guard: bool = false):
	super.hurt_organs_along(start,finish,radius,amount,hits,respect_guard)
	if jobs.active.get("id","") != "parcel" or hits.has("parcel"): return
	var box := jobs.cargo_position()
	var closest := Geometry2D.get_closest_point_to_segment(box,start,finish)
	if closest.distance_to(box) < radius + 12 and line_clear(closest,box) and jobs.cargo_hit(): hits.parcel = true

func _survey_ground():
	var tile := Vector2i((pos / Land.SURVEY).floor())
	trail[Vector2i((pos / (Land.SURVEY * .5)).floor())] = true
	var head_cell := Vector2i((pos / Land.CELL).floor())
	if head_cell == last_survey and last_revision == cave.revision: return
	last_survey = head_cell
	last_revision = cave.revision
	for y in range(-4,5):
		for x in range(-4,5):
			var id := tile + Vector2i(x,y)
			var at := (Vector2(id)+Vector2(.5,.5)) * Land.SURVEY
			if pos.distance_squared_to(at) > Land.SIGHT_RADIUS ** 2 or not cave.bounds.has_point(at): continue
			if survey.get(id, -1) == 0: continue
			var cell := Vector2i((at / Land.CELL).floor())
			var material := (2 if cave.original_ore(cell) > 0 else 1) if cave.solid(cell) else 0
			var hit: Dictionary = cave.wall_hit(pos, at)
			if not hit.is_empty():
				var face: Vector2 = hit.position - hit.normal
				if Vector2i((face / Land.SURVEY).floor()) != id: continue
				material = 2 if cave.original_ore(hit.cell) > 0 else 1
			if survey.get(id, -1) == material: continue
			survey[id] = material
			surveyed.emit(id, material)
	for site in cave.sites:
		if not charted_sites.has(site.id) and pos.distance_squared_to(site.pos) <= Land.SIGHT_RADIUS ** 2 and _site_exposed(site) and line_clear(pos, site.pos):
			charted_sites[site.id] = true

func _site_exposed(_site: Dictionary) -> bool:
	return true

func is_looted(site: Dictionary) -> bool:
	if exploration != null and site.kind == "molt": return exploration.claimed(site.id)
	return flags.has("opened_" + str(site.id))

func crystal_detector_enabled() -> bool:
	return district == 1 and bool(flags.get("crystal_detector", orders.get("crystal") == "active" and bag.crystal == 0))

func _nearest_crystal_distance() -> float:
	var nearest := INF
	for site in cave.sites:
		if site.kind == "crystal" and not is_looted(site):
			nearest = minf(nearest, pos.distance_to(site.pos))
	return nearest

func has_crystal_to_find() -> bool:
	return district == 1 and is_finite(_nearest_crystal_distance())

func toggle_crystal_detector() -> bool:
	if district != 1: return false
	if not has_crystal_to_find():
		announce("这里的晶心都采完了。", 2.5)
		return false
	flags.crystal_detector = not crystal_detector_enabled()
	announce("晶心探测已开启 · 心跳越快，晶心越近" if flags.crystal_detector else "晶心探测已关闭", 2.5)
	return true

func crystal_heartbeat_interval() -> float:
	if exploration != null: return exploration.heartbeat_interval()
	if not crystal_detector_enabled(): return 0.0
	var nearest := _nearest_crystal_distance()
	if not is_finite(nearest): return 0.0
	# The far side of the rift still gives a beat. The last stretch changes tempo most.
	return 0.40 + 1.20 * sqrt(nearest / 2400.0)

func site_action(site: Dictionary) -> String:
	if exploration != null: return exploration.action_for(site)
	if is_looted(site): return ""
	match site.kind:
		"camp": return "查看订单与补给"
		"station": return "查看订单与补给" if flags.has("rail") else "检查绞盘"
		"shaft": return "" if m1_playtest else ("前往白晶裂谷" if district == 0 else "返回旧铜矿")
		"cargo": return "打开货箱"
		"tools": return "取下骨钻"
		"vault": return "开启宝库"
		"crystal": return "采集晶心"
	return ""

func site_detail(site: Dictionary) -> String:
	if exploration != null: return exploration.detail_for(site)
	if is_looted(site):
		match site.kind:
			"tools": return "骨钻已取走"
			"crystal": return "晶心已采集"
			_: return "物资已取空"
	match site.kind:
		"camp": return "接订单、交材料，也能修复和补充身节。"
		"station": return "矿车已接通，可往返营地。" if flags.has("rail") else "修好绞盘，可在这里补给并乘车回营地。"
		"shaft": return "白晶裂谷将在后续试玩开放。" if m1_playtest else "通往另一张矿图，也可乘原井返回。"
		"cargo": return "箱中装着铜矿和一节备用棘针。"
		"tools": return "架上的骨钻可接到尾部，加快挖掘。"
		"vault": return "锁箱里藏着晶心和重炮节。"
		"crystal": return "采下晶心，可取回埋在晶簇下的重炮节。"
		"nest": return "这一带的虫群已清理。" if residents.get(site.id,{}).has("cleared") else "酸甲虫守着巢穴。击倒它可以取得完整酸囊。"
	return ""

func nearby_site(include_scenery: bool = false) -> Dictionary:
	var best := {}
	var closest := 118.0 ** 2
	var scenery := {}
	var scenery_distance := closest
	if chapter != null:
		var shaft := chapter.shaft_site()
		if not shaft.is_empty():
			best = shaft
			closest = pos.distance_squared_to(shaft.pos)
	for site in cave.sites:
		var d: float = pos.distance_squared_to(site.pos)
		if site.kind == "nest" or is_looted(site) or (exploration != null and site_action(site).is_empty()):
			if include_scenery and d < scenery_distance and line_clear(pos,site.pos):
				scenery = site
				scenery_distance = d
			continue
		if d < closest and line_clear(pos, site.pos):
			best = site
			closest = d
	return scenery if best.is_empty() else best

func _wake_habitat(habitat: Dictionary):
	var key: String = habitat.id
	if combat_overhaul and active_habitats.has(key): return
	var record: Dictionary = residents.get(key, {})
	if record.has("cleared"):
		if exploration != null or habitat.kind != "acid" or elapsed < float(record.cleared) + HATCH_TIME:
			if combat_overhaul and not record.get("mine_fuses",{}).is_empty(): active_habitats[key] = true
			return
		residents.erase(key)
		record = {}
	active_habitats[key] = true
	var species: Array = {
		"acid":["guard","runner","grunt"], "guard":["guard","shooter","grunt"],
		"foragers":["runner","grunt","grunt"], "sentries":["shooter","runner"],
		"crystal_alarm":["runner","grunt","grunt"], "elite_nest":["guard","elite","runner","grunt"],
		"web_nest":["shooter","runner","grunt"]
	}.get(habitat.kind,[])
	if habitat.has("roster"): species = habitat.roster
	elif district == 1: species = species + ["runner"]
	if combat_overhaul:
		# A saved room keeps its roster until it clears, even if the stage preset changes.
		if record.has("combat_roster"):
			species = record.combat_roster
		else:
			# Without a pinned roster, an existing V11 record refers to the legacy preset.
			if record.is_empty():
				if key == "mutation_vein" and flags.has("combat_mutation"):
					species = CombatProfile.MUTATION_ROSTERS[flags.combat_mutation]
					record.tactical_roster = true
				elif habitat.has("combat_roster"):
					species = habitat.combat_roster
					record.tactical_roster = true
			record.combat_roster = species.duplicate()
		residents[key] = record
	var legacy: bool = not record.get("tactical_roster", false)
	for i in species.size():
		var prior := _resident_prior(record, i)
		if prior.get("dead", false): continue
		_spawn_room_resident(habitat, i, species[i], prior, legacy)
	if not combat_overhaul: return
	if key == "pit_shelf" and not legacy:
		var prior := _resident_prior(record, 40)
		if not prior.get("dead", false):
			var at: Vector2 = habitat.pos + Vector2(-34.0, 49.0)
			var guard := _spawn_room_resident(habitat, 40, "elite", prior, false, at)
			if prior.is_empty(): emit_fx("ring", guard.pos, Vector2.ZERO, 66.0, Color("#ffc071"), .76)
	for member in record.values():
		if not member is Dictionary or member.get("dead", false): continue
		if member.has("sac_parent"):
			spawn_mine_young(key, member.slot, member.sac_parent, member.get("pos", habitat.pos), member)
		elif key == "magma_lord" and member.get("slot",0) in [80,81]:
			var at: Vector2 = habitat.pos + Vector2(0, 86.0 if member.slot == 80 else -86.0)
			_spawn_room_resident(habitat, member.slot, "volatile_grub", member, false, at)

func _spawn_room_resident(habitat: Dictionary, i: int, authored: String, prior: Dictionary, legacy: bool,
		placement := Vector2.INF) -> Dictionary:
	var key: String = habitat.id
	var axis := Vector2.from_angle(i * 2.4 + .4)
	var at: Vector2 = habitat.pos + axis * (65.0 + i * 19.0) if placement == Vector2.INF else placement
	if not legacy and placement == Vector2.INF:
		var site: Dictionary = cave.site_by_id(key)
		if not site.is_empty():
			var extent := (Vector2(site.extent) - Vector2.ONE * 29.0).max(Vector2.ZERO)
			var center: Vector2 = site.pos
			at = center + (at - center).clamp(-extent, extent)
			if prior.is_empty() and authored in ["shield_linker", "sniper_moth"]:
				var approach := Vector2(pos).direction_to(center)
				var side := approach.orthogonal()
				var lateral := (at - center).dot(side)
				var spread := clampf(lateral, -55.0, 55.0)
				if authored == "sniper_moth": spread = 73.0 if lateral >= 0.0 else -73.0
				var offset := approach * 142.0 + side * spread
				var back := clip_to_cave(center, center + offset.clamp(-extent, extent), 25.0)
				if (back - center).dot(approach) >= 65.0: at = back
	at = prior.get("pos", at)
	if cave.wall_blocked(at, 25): at = cave.safe_position(habitat.pos, 25)
	var role := "iron_guard" if authored == "guard" else authored
	var kind: String = CombatProfile.RESIDENTS[role].kind if combat_overhaul else authored
	var e := spawn_enemy(kind, false, 0, true, at)
	e.room_enemy = key
	e.resident_index = i
	if kind == "shooter": _assign_first_room_skill(e,"sentry")
	elif kind == "runner": _assign_first_room_skill(e,"pounce")
	elif kind == "guard": _assign_first_room_skill(e,"stone_charge")
	e.max_hp = {"guard":105.0, "shooter":45.0, "runner":38.0, "grunt":28.0, "elite":206.0}[kind] * (1.45 if district else 1.0)
	e.hp = minf(e.max_hp, prior.get("hp", e.max_hp))
	e.damage = 10.0 if district == 0 else 14.0
	if (legacy and habitat.kind == "web_nest" and i == 0) or (combat_overhaul and role == "web_spinner"):
		role = "web_spinner"
		e.room_skill = "hatchery_web"
		e.species = "widow"
		e.web_brace_until = 0.0
		e.web_perch = at
		e.web_mouth = clip_to_cave(habitat.pos, habitat.pos + Vector2(116.0,-19.0))
		e.mine_web = true
		e.hp = minf(176.0,prior.get("hp",176.0))
		e.max_hp = 176.0
	e.acid_bearer = (legacy and habitat.kind == "acid" and i == ACID_BEARER_INDEX) or (combat_overhaul and role == "acid_bearer")
	if e.acid_bearer:
		role = "acid_bearer"
		e.species = "beetle"
		e.max_hp = 159.0 if district == 0 else 218.0
		e.hp = minf(e.max_hp,prior.get("hp",e.max_hp))
		e.acid_ready = elapsed+.5
	if (legacy and authored == "grunt" and habitat.kind in ["acid","foragers","elite_nest"]) or (combat_overhaul and role == "tail_biter"):
		if role != "acid_bearer": role = "tail_biter"
		e.tail_biter = true
		e.bite_ready = elapsed + .6
		e.bite_at = Vector2.INF
		e.speed = 143.0
		e.max_hp = 65.0 if not district else 87.0
		e.hp = minf(e.max_hp,prior.get("hp",e.max_hp))
	_configure_resident(e,habitat,prior)
	if combat_overhaul:
		var named := ""
		if (key == "acid_warden" and kind == "elite") or e.get("molten_lord", false):
			named = key
			role = "iron_guard"
		elif key == "spore_shelter" and i == 0:
			named = "spore_elite"
			role = "elite"
			e.title = "孢雾精英"
		elif key == "pit_shelf" and kind == "elite":
			named = key
		_apply_combat_resident(e, role, prior, named)
		if not legacy and prior.is_empty() and e.has("mine_turn_rate") and line_clear(e.pos, pos):
			e.angle = Vector2(e.pos).angle_to_point(pos)
		if named in ["acid_warden", "magma_lord"]: e.kind = "elite"
	return e

func spawn_mine_young(group: String, slot: int, parent: int, at: Vector2, saved := {}):
	if cave.wall_blocked(at, 18.0): at = cave.safe_position(at, 18.0)
	var young := spawn_enemy("runner", false, 0.0, true, at)
	young.room_enemy = group
	young.resident_index = slot
	young.sac_parent = parent
	young.sac_spawned = true
	young.emerging = .6
	_apply_combat_resident(young, "runner", saved)

func _resident_prior(room: Dictionary, index: int) -> Dictionary:
	return room.get("member:%d" % index, room.get(index, {})) if combat_overhaul else room.get(index, {})

func _write_resident(room: Dictionary, enemy: Dictionary, state_data: Dictionary):
	var index: int = enemy.resident_index
	if combat_overhaul:
		room.erase(index)
		room["member:%d" % index] = state_data
	else:
		room[index] = state_data

func _configure_resident(_enemy: Dictionary, _habitat: Dictionary, _prior: Dictionary):
	pass

func move_actor(enemy: Dictionary, direction: Vector2, speed: float, dt: float):
	var mine_special: bool = combat_overhaul and str(enemy.get("room_skill","")).begins_with("mine_")
	if tactics != null:
		if tactics.warded(enemy) or enemy.get("mine_ward_impact",false):
			enemy.knock = Vector2.ZERO
			enemy.erase("mine_ward_impact")
		if elapsed < float(enemy.get("mine_panic_until", 0.0)): speed *= .6
	if not mine_special and enemy.get("rig_raider",false) and pos.distance_to(enemy.pos) > 145:
		var rig := jobs.point("seam")
		if chapter != null:
			rig = chapter.encounters.cargo_position() if enemy.room_enemy == "v5_cargo" else Vector2(enemy.get("mine_goal",enemy.mine_post))
		direction = Vector2(enemy.pos).direction_to(rig) if Vector2(enemy.pos).distance_to(rig) > 48 else Vector2.ZERO
		if not direction.is_zero_approx(): _turn_enemy(enemy, direction.angle(), dt)
	if mine_special or not enemy.get("tail_biter", false):
		super.move_actor(enemy,direction,speed,dt)
		return
	var destination: Vector2 = body.parts.back().position if body.parts.size()>1 else pos
	if enemy.bite_at.is_finite():
		if elapsed >= float(enemy.bite_ready):
			# The target is a spot on the ground. The tail can follow the head out
			# of the warning before the jaws actually close.
			if Vector2(enemy.pos).distance_squared_to(enemy.bite_at)<110.0**2 and line_clear(enemy.pos,enemy.bite_at):
				if combat_overhaul: hurt_area(enemy.bite_at, 37.0, enemy.get("mine_bite_damage", 26.0 * mine_enemy_scale().y), 0.0, Vector2.ZERO, 13.0, 1.35, true)
				else: hurt_area(enemy.bite_at,37.0,32.0)
			emit_fx("impact",enemy.bite_at,Vector2.ZERO,36,Color("#e1b281"),.3)
			enemy.bite_at = Vector2.INF
			enemy.bite_ready = elapsed + 1.5
		return
	if line_clear(enemy.pos,destination):
		direction = Vector2(enemy.pos).direction_to(destination)
		enemy.angle = direction.angle()
		if Vector2(enemy.pos).distance_squared_to(destination) < 82.0**2 and elapsed >= enemy.bite_ready:
			enemy.bite_at = destination
			enemy.bite_ready = elapsed+.65
			return
	super.move_actor(enemy,direction,speed,dt)

func _resident_book() -> Dictionary:
	var book := residents.duplicate(true)
	for e in enemies:
		if not e.has("room_enemy") or (chapter != null and e.get("boss_brood",false)): continue
		if not book.has(e.room_enemy): book[e.room_enemy] = {}
		var state_data := {"hp":e.hp, "pos":e.pos}
		if combat_overhaul:
			state_data.merge({"max_hp":e.max_hp, "slot":e.resident_index, "recover":e.get("recover", 0.0),
				"rock_left":e.get("mine_rock_left", 0.0), "role":e.get("mine_role", e.kind),
				"tactics":tactics.snapshot_actor(e)})
			if e.has("mine_turn_rate"): state_data.angle = e.angle
			if e.has("sac_parent"): state_data.sac_parent = e.sac_parent
		_write_resident(book[e.room_enemy], e, state_data)
	return book

func _sleep_habitat(key: String):
	residents = _resident_book()
	if combat_overhaul:
		var outgoing := {}
		for actor: Dictionary in enemies:
			if actor.get("room_enemy","") == key: outgoing[actor.uid] = true
		warnings = warnings.filter(func(warning): return not outgoing.has(warning.owner))
		zones = zones.filter(func(zone): return zone.get("mine_web_group","") != key)
	enemies = enemies.filter(func(e): return e.get("room_enemy","") != key)
	if combat_actions != null: combat_actions.focus_actor()
	active_habitats.erase(key)
	# A sleeping colony keeps its survivors at home instead of chasing across the map.
	for member in residents.get(key, {}).values():
		if member is Dictionary: member.erase("pos")

func _record_kill(e: Dictionary):
	if e.get("mine_boss",false):
		chapter.encounters.boss_defeated(e)
		return
	if visual_event.has_connections() and not e.get("mine_exploded", false):
		var kind: StringName = &"kill"
		if e.has("mine_acid_dps") or e.get("acid_bearer", false): kind = &"acid_kill"
		elif e.kind in ["elite", "guard"]: kind = &"elite_kill"
		emit_visual(kind, e.pos, Vector2.ZERO, Catalog.COLORS.get(e.get("element", ""), Color("#b68f73")))
	if tactics != null:
		tactics.on_death(e)
		if e.has("mine_acid_dps"): add_mine_acid_pool(e.pos, 64.0, e.mine_acid_dps, 3.0)
		if e.get("sac_spawned", false):
			residents[e.room_enemy].erase("member:%d" % int(e.resident_index))
			return
	if not e.has("room_enemy") or (chapter != null and e.get("boss_brood",false)): return
	var key: String = e.room_enemy
	if not residents.has(key): residents[key] = {}
	_write_resident(residents[key], e, {"dead":true, "slot":e.resident_index} if combat_overhaul else {"dead":true})
	if exploration != null:
		if not enemies.any(func(other): return other.get("room_enemy","") == key and other.hp > 0.0 and not other.get("sac_spawned",false)):
			residents[key].cleared = elapsed
			exploration.record_clear(cave.site_by_id(key), e.pos)
		return
	if e.get("rig_raider",false): return
	if e.get("acid_bearer",false):
		finds.append({"kind":"acid", "pos":e.pos})
		announce("酸甲虫落下一枚完整酸囊", 3.5)
	elif e.get("tail_biter",false) or e.kind == "guard" or (e.kind == "runner" and e.resident_index == 0):
		finds.append({"kind":"nest", "pos":e.pos})
	if not enemies.any(func(other): return other.get("room_enemy","") == key and other.hp > 0.0):
		residents[key].cleared = elapsed

func _enemy_drops_allowed(enemy: Dictionary) -> bool:
	return not enemy.get("sac_spawned",false) and super._enemy_drops_allowed(enemy)

func _drop_organ_reward(at: Vector2, reason: String):
	if exploration != null: return
	if not m1_playtest:
		super._drop_organ_reward(at, reason)
		return
	var pool := M1_DAMAGE_SCALE.keys()
	var id: String = pool[loot_rng.randi_range(0, pool.size() - 1)]
	var drop_at: Vector2 = cave.safe_position(at, 4.0) if cave.wall_blocked(at, 4.0) else at
	finds.append({"kind":id, "rank":1, "pos":drop_at})
	var amount := 10 if reason == "boss" else (6 if reason == "elite" else 4)
	add_loot(clip_to_cave(at, at + Vector2(-38, 18)), amount, "ore")

func _collect_finds():
	for i in range(finds.size()-1,-1,-1):
		var item: Dictionary = finds[i]
		var buried := item.has("unearthed")
		if buried and elapsed < float(item.unearthed) + UNEARTH_TIME: continue
		var reach := 156.0 if buried else 68.0
		if pos.distance_squared_to(item.pos) > reach * reach or not line_clear(pos,item.pos): continue
		if not _auto_collect_find(item): continue
		if item.kind == "acid":
			bag.acid += 1
			if exploration != null:
				announce("完整酸囊 +1 · 可在营地学习一级溶酸" if exploration.acid_level == 0 else "完整酸囊 +1", 3.5)
			elif acid_reserved_for_order():
				announce("拾取完整酸囊 · 回补给点交付订单", 3.5)
			elif can_receive_organ() and landmark.get("kind", "") != "nest":
				announce("完整酸囊 +1 · Q 消耗一枚制作酸囊节", 3.5)
			else:
				announce("完整酸囊 +1", 3.0)
		elif item.kind == "crystal" and chapter != null:
			bag.crystal += 1
			announce("采到晶心 +%d", 3.0, [1])
		elif not _award_organ(item.kind, item.get("rank", 1), "岩层出土" if buried else "拾取战利品", "", 0, item):
			continue
		elif buried and _announcement_message == "挖出了%s" and _announcement_values == [_find_name_key(item.kind)]:
			announcement_left = 0.0
		finds.remove_at(i)

func _auto_collect_find(_item: Dictionary) -> bool:
	return true

func acid_reserved_for_order() -> bool:
	return orders.get("acid") == "active" and bag.acid == 1

func fit_acid() -> bool:
	if exploration != null: return false
	if acid_reserved_for_order():
		announce("这枚酸囊已留给订单，回补给点交付。", 3.5)
		return false
	if bag.acid < 1 or not _award_organ("pool", 1, ITEMS.acid): return false
	bag.acid -= 1
	acid_sac_used = orders.get("acid") != "paid"
	if auto_equip_finds and not receipt.merged: announce("酸囊已接入 · 可蚀穿硬岩并喷酸", 3.6)
	return true

func _legacy_acid_sac_used() -> bool:
	# Older saves recorded defeated beetles and outstanding drops. Before this
	# order was paid, crafting was the only way to consume a picked-up sac.
	var remaining := int(bag.acid)
	var defeated := 0
	for region in ORDERS.size():
		var local: Dictionary = districts.get(region, {})
		for item: Dictionary in local.get("finds", []):
			if item.kind == "acid": remaining += 1
		var inhabitants: Dictionary = local.get("residents", {})
		if inhabitants.is_empty(): continue
		var terrain: Land = cave if region == district else Land.new(region)
		for habitat: Dictionary in terrain.habitats:
			if habitat.kind == "acid" and inhabitants.get(habitat.id, {}).get(ACID_BEARER_INDEX, {}).get("dead", false):
				defeated += 1
	return defeated > remaining

func order_amount(spec: Dictionary) -> int:
	if spec.need == "ore": return currency
	if spec.id == "acid" and acid_sac_used: return maxi(1, bag.acid)
	return int(bag.get(spec.need, 0))

func at_board() -> bool:
	var at := nearby_site()
	if exploration != null: return exploration.dock_available(at)
	return at.get("kind","") == "camp" or (at.get("kind","") == "station" and flags.has("rail"))

func handle_order(id: String) -> bool:
	if exploration != null: return false
	if not at_board(): return false
	for spec in ORDERS[district]:
		if spec.id != id: continue
		if not orders.has(id):
			orders[id] = "active"
			if id == "crystal": flags.erase("crystal_detector")
			var detail: String = spec.clue
			if order_amount(spec) >= spec.count: detail = "材料齐备，可以交付。"
			report_task("accepted",spec.name,detail)
			return true
		if orders[id] != "active" or order_amount(spec) < spec.count: return false
		if not _award_organ(spec.reward, spec.rank, spec.name): return false
		if spec.need == "ore":
			currency -= spec.count
		elif id == "acid":
			bag.acid = maxi(0, bag.acid - spec.count)
			acid_recipe = true
			acid_sac_used = false
		else:
			bag[spec.need] -= spec.count
		orders[id] = "paid"
		if id == "crystal": flags.erase("crystal_detector")
		xp += 24.0
		report_task("complete",spec.name,ExpeditionText.text("%s %d 阶 · +%d XP") % [gear_name(spec.reward),spec.rank,24])
		return true
	return false

func _learn_acid_recipe():
	if bag.acid > 0 or lv("pool") > 0 or reserve.any(func(item): return item.id == "pool"):
		acid_recipe = true

func spare_cost() -> int:
	return 0 if body.segment_count() == 0 and reserve.is_empty() else REFIT_COST

func workshop(action: String) -> bool:
	if not at_board(): return false
	if exploration != null and action != "mend": return false
	if exploration == null: _learn_acid_recipe()
	match action:
		"mend":
			if hp >= max_hp and body.parts.slice(1).all(func(p):return p.hp >= p.max_hp): return false
			hp = max_hp
			_repair_organs(200.0,true)
		"spare":
			var cost := spare_cost()
			if currency < cost or not _award_organ("nest", 1, "补给工坊"): return false
			currency -= cost
		"acid":
			if not acid_recipe or currency < 18 or not _award_organ("pool", 1, "补给工坊"): return false
			currency -= 18
		"merge":
			var pair := workshop_merge_pair()
			if pair.x < 1: return false
			var id: String = body.parts[pair.x].id
			var rank := _merge_organ(pair.x, body.parts[pair.y].fusion_level, pair.y)
			if rank == 0: return false
			_set_organ_receipt(id, rank, "补给工坊", true)
		_: return false
	return true

func restore_station() -> bool:
	if exploration != null: return exploration.restore_station(nearby_site())
	if nearby_site().get("kind","") != "station" or flags.has("rail") or currency < REPAIR_COST: return false
	currency -= REPAIR_COST
	flags.rail = true
	last_dock = "station"
	announce("矿车通了 · 可在营地和矿站间往返", 4.0)
	return true

func open_cache() -> bool:
	var site := nearby_site()
	var reward: Dictionary = CACHE_REWARDS.get(site.get("kind",""), {})
	if reward.is_empty(): return false
	var material: String = reward.get("material","")
	var amount: int = reward.get("amount",0)
	if not _award_organ(reward.organ, reward.rank, site.title, material, amount): return false
	match material:
		"ore": currency += amount
		"crystal":
			bag.crystal += amount
			flags.erase("crystal_detector")
	flags["opened_"+str(site.id)] = true
	xp += 14
	return true

func receipt_text() -> String:
	if receipt.is_empty() or elapsed >= receipt.expires: return ""
	var organ := gear_name(receipt.organ)
	var line: String
	if receipt.merged:
		line = ExpeditionText.text("同名二合 · %s升至 %d 阶") % [organ, receipt.rank]
	else:
		if receipt.rank > 1: organ = ExpeditionText.text("%s %d 阶") % [organ, receipt.rank]
		line = ExpeditionText.text("%s已放入背包" if receipt.get("stowed", false) else "%s已接入") % organ
	if receipt.has("material"):
		line = "%s +%d   ·   %s" % [ExpeditionText.text(ITEMS[receipt.material]),receipt.amount,line]
	return line

func snapshot() -> Dictionary:
	var fragments := []
	for group in body.detached_fragments:
		var pieces := []
		for part in group.parts:
			pieces.append(_save_fragment(part))
		fragments.append({"parts":pieces, "poses":group.poses.duplicate(true)})
	var local := {"terrain":cave.terrain_save(), "flags":flags, "survey":survey, "trail":trail, "charted_sites":charted_sites,
		"residents":_resident_book(), "finds":finds, "loot":loot, "dock":last_dock, "fragments":fragments}
	if exploration != null:
		local.exploration = exploration.snapshot()
	else:
		local.merge({"dig_progress":dig_progress, "buried_count":buried_count,
			"workface_progress":workface_progress.duplicate(), "field_jobs":jobs.snapshot()})
	districts[district] = local
	var saved := {"version":2 if exploration != null else 1, "district":district, "districts":districts, "pos":pos, "facing":facing,
		"organs":carry_loadout().organs, "reserve":reserve.duplicate(true), "auto_equip_finds":auto_equip_finds,
		"history":PackedVector2Array(body.history), "hp":hp, "elapsed":elapsed, "kills":kills, "level":level,
		"xp":xp, "currency":currency, "orders":orders, "bag":bag, "acid_recipe":acid_recipe, "acid_sac_used":acid_sac_used}
	if exploration != null: saved.layout_seed = cave.layout_seed
	if chapter != null: saved.chapter = chapter.profile_save()
	if m1_playtest:
		saved.link_preferences = link_preferences.keys()
		saved.active_links = links.values()
	return saved

func _save_fragment(part: Dictionary) -> Dictionary:
	return {"id":part.id, "rank":part.fusion_level, "hp":part.hp}

func travel() -> Dictionary:
	if chapter != null: return chapter.crossing()
	if m1_playtest or nearby_site().get("kind","") != "shaft": return {}
	if jobs.in_transit():
		announce("先在本矿区交货或收回线卷。",2.5)
		return {}
	var saved := snapshot()
	saved.district = 1 - district
	saved.erase("history")
	saved.pos = (Land.LANDING if saved.district == 1 else Land.SHAFT) + Vector2(12,70)
	return saved

func ride() -> bool:
	if exploration != null:
		var origin := nearby_site()
		if origin.get("kind") != "station" or not exploration.dock_available(origin): return false
		place_head(Land.CAMP)
		_update_local_state()
		return true
	if not flags.has("rail") or not at_board() or jobs.in_transit(): return false
	var target: String = "station" if nearby_site().id == "camp" else "camp"
	place_head(cave.site_by_id(target).pos)
	last_dock = target
	_update_local_state()
	return true

func rescue() -> Dictionary:
	if chapter != null: chapter.encounters.on_death()
	if exploration != null: exploration.settle_death()
	var saved := snapshot()
	if exploration == null:
		var work: Dictionary = saved.districts[district].field_jobs.active
		if work.get("stage","") in ["cargo","defend"]:
			work.stage = "pickup"
			if work.id == "rig": saved.districts[district].residents.erase("rig_crew")
	saved.erase("history")
	saved.pos = cave.site_by_id(last_dock).pos
	saved.hp = max_hp
	if saved.organs.is_empty() and reserve.is_empty(): saved.organs = [{"id":"nest","rank":1}]
	return saved

func can_refit() -> bool:
	if chapter == null: return super.can_refit()
	return state == "paused" and at_board() and chapter.milestones.has("jaw")

func fusion_ranks_met(recipe: String) -> bool:
	if chapter == null: return super.fusion_ranks_met(recipe)
	var pair := link_mounts(recipe)
	return pair.x > 0 and body.parts[pair.x].fusion_level == 4 and body.parts[pair.y].fusion_level == 4

func _fuse_linked_parts(id: String):
	if chapter == null:
		super._fuse_linked_parts(id)
		return
	var key: String = links[id]
	var pair := link_mounts(key)
	var first: Dictionary = body.parts[pair.x]
	var second: Dictionary = body.parts[pair.y]
	var product: String = Catalog.LINKS[key].fusion
	var integrity := (float(first.hp) / float(first.max_hp) + float(second.hp) / float(second.max_hp)) * .5
	body.change_organ(pair.x, product, 4)
	body.parts[pair.x].hp = body.parts[pair.x].max_hp * integrity
	body.remove_parts([pair.y])
	body.step_flagella(0.0)
	_sync_attached_organs()
	assembly_flash_started_at[product] = elapsed

func _update_nests(dt: float):
	if chapter != null: chapter.encounters.tick_clusters()
	super._update_nests(dt)

func _hatch_ironjaw_brood(at: Vector2, cave_brood: int):
	if chapter != null: chapter.encounters.spawn_brood(at, 3, "v5_queen_brood")
	else: super._hatch_ironjaw_brood(at, cave_brood)

func mine_charge_collided(actor: Dictionary, hit: Dictionary):
	cave.crack_charge_wall(hit, actor.charge_dir, enemy_footprint(actor))
	chapter.encounters.boss_vulnerability(actor,3.1,hit.position)

func impact_mine_rock(actor: Dictionary, hit: Dictionary) -> bool:
	if hit.is_empty() or not cave.bounds.has_point(cave.cell_center(hit.cell)): return false
	if cave.has_method("locked_gate_at") and not cave.locked_gate_at(hit.cell).is_empty(): return false
	var duration: float = actor.mine_rock_recovery
	if actor.get("mine_boss", false): mine_charge_collided(actor, hit)
	actor.windup = 0.0 if actor.kind == "boss" else false
	actor.recover = maxf(actor.recover, duration)
	actor.mine_rock_left = duration
	actor.knock = Vector2.ZERO
	charge_rock_at = elapsed
	emit_fx("mining", hit.position, Vector2.ZERO, 47.0, Color("#e6ca9d"), .38)
	emit_fx("armor_change", actor.pos, Vector2.ZERO, float(actor.radius) + 18.0, Color("#f1ce9b"), .42)
	emit_visual(&"rock_impact", hit.position, hit.normal, Color("#ffc38e"))
	if tactics != null: tactics._sound("rock", hit.position)
	return true

func mine_queen_egg_broken(queen: Dictionary, egg: Dictionary):
	chapter.encounters.queen_egg_break(queen,egg)
	emit_visual(&"burst", egg.pos, Vector2.ZERO, Color("#bcf0d5"))

func emit_visual(kind: StringName, at: Vector2, axis := Vector2.ZERO, tint := Color.WHITE, subject := -1):
	if visual_event.has_connections(): visual_event.emit(kind, at, axis, tint, subject)

func emit_fx(kind: String, at: Vector2, end: Vector2, radius: float, color: Color, life: float, source: String = ""):
	super.emit_fx(kind, at, end, radius, color, life, source)
	if kind == "weapon_muzzle": emit_visual(&"muzzle", at, at.direction_to(end), color)

func _show_hit_feedback(enemy: Dictionary, damage: float, family: String, critical: bool, matchup: HitMatchup,
		shield := false, mine_style := MineHitStyle.NORMAL):
	super._show_hit_feedback(enemy, damage, family, critical, matchup, shield, mine_style)
	if not visual_event.has_connections() or family == "dot" or damage <= 0.0: return
	if mine_style == MineHitStyle.FRONT:
		emit_visual(&"block", enemy.pos, Vector2.from_angle(enemy.get("angle", 0.0)), Color("#c8e3de"), enemy.uid)
	elif mine_style == MineHitStyle.FLANK or critical or (enemy.get("mine_boss", false) and enemy.get("mine_vulnerable", 0.0) > 0.0):
		emit_visual(&"flank", enemy.pos, pos.direction_to(enemy.pos), Color("#ffdb8d"), enemy.uid)

func _boss_weakness_supply(_at: Vector2):
	pass

func _each_queen_egg_is_weakness() -> bool:
	return false
