extends RefCounted
## Local, bounded fodder waves. Mission fleets and permanent economy stay separate.
const MAX_MOBILE = 120
const MAX_WORLD = 320
const RECOVERY_WEIGHT = 0.25

static func target(elapsed: float) -> int:
	if elapsed < 6.0: return 4
	if elapsed < 16.0: return 6
	if elapsed < 30.0: return 10
	if elapsed < 50.0: return 20
	if elapsed < 80.0: return 28
	if elapsed < 120.0: return 35
	var regular = 50 if elapsed < 180.0 else (65 if elapsed < 330.0 else 85)
	# A ten-second crest followed by a clearing interval; the floor never vanishes.
	return mini(MAX_MOBILE, regular + (30 if fmod(elapsed - 120.0, 48.0) < 10.0 else 0))

static func dispatch_limit(elapsed: float) -> int:
	return 4 if elapsed < 30.0 else (6 if elapsed < 80.0 else 10)

static func local_count(battle, center: Vector2) -> int:
	var result = 0
	for enemy in battle.enemies:
		if enemy.hp > 0 and not enemy.get("despawn",false) and enemy.get("role","") != "friendly" and enemy.get("kind","") in ["AISwarmingUnit","AIFollowingUnit","AIPatrolUnit"] and center.distance_squared_to(enemy.position) < 1350.0 * 1350.0: result += 1
	return result

static func prepare_fodder(enemy: Dictionary):
	if enemy.get("parent",0) != 0 or enemy.get("kind","") != "AISwarmingUnit": return
	enemy.swarm_fodder = true
	enemy.recovery_weight = RECOVERY_WEIGHT
	enemy.hp *= 0.45
	enemy.max_hp = enemy.hp
	enemy.damage_modifier *= 0.45
	# Unit data belongs to the catalog. Only this actor's copy receives lower drops.
	enemy.unit = enemy.unit.duplicate(true)
	enemy.swarm_scrap_value = float(enemy.unit.get("scrapsCount",enemy.unit.get("totalScrapsOnDestroy",0)))*0.25
	enemy.unit.scrapsCount = maxi(0,roundi(float(enemy.unit.get("scrapsCount",0))*0.25))
	enemy.unit.totalScrapsOnDestroy = maxi(0,roundi(float(enemy.unit.get("totalScrapsOnDestroy",0))*0.25))
	# Contact self-destructors store their damage in a component, outside the modifier.
	enemy.components = enemy.components.duplicate(true)
	for component in enemy.components:
		if component.get("class","") == "KamikazeTrigger" and component.has("explosionDamage"):
			component.explosionDamage.hullDamage *= 0.45
			component.explosionDamage.shieldDamage *= 0.45
