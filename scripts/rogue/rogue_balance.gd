extends RefCounted

const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")

const FULL_PRESSURE_TIME = 480.0
const OPENING_MATURITY = .40
const PRESSURE_START = 60.0
const PRESSURE_RAMP_END = 120.0
const ENDLESS_START = 1200.0
const ENDLESS_XP_START = 1500.0
const CAMPAIGN_ENEMY_DURABILITY = 1.18
const HATCHERY_ROOM_HEALTH_SCALE = {"grunt": 1.45, "runner": 1.50, "shooter": 1.45}
const ROOM_HEALTH := [1.28, 1.23, 1.70, 2.05]
const ROOM_DAMAGE := [1.25, 1.35, 1.60, 1.85]
const SWARM_HEALTH := [31.0, 57.0, 72.0, 92.0]
const SWARM_CONTACT_DAMAGE := [2.5, 3.15, 3.85, 4.65]
const HATCHERY_BROOD_BASE_HEALTH = 40.0
const NORMAL_ENEMY_SCALE := 1.5
const CAMPAIGN_SWARM_MULTIPLIER := 2
const HARD_MULTIPLIER := 4
const HELL_MULTIPLIER := 20
const CAMPAIGN_INTENSITIES = [
	{"title": "普通", "multiplier": 1, "health": NORMAL_ENEMY_SCALE, "damage": NORMAL_ENEMY_SCALE},
	{"title": "困难", "multiplier": HARD_MULTIPLIER,
		"health": NORMAL_ENEMY_SCALE * HARD_MULTIPLIER, "damage": NORMAL_ENEMY_SCALE * HARD_MULTIPLIER},
	{"title": "地狱", "multiplier": HELL_MULTIPLIER,
		"health": NORMAL_ENEMY_SCALE * HELL_MULTIPLIER, "damage": NORMAL_ENEMY_SCALE * HELL_MULTIPLIER},
]
const CAMPAIGN_CLEAR_POINTS = 600
const CAMPAIGN_CLEAR_TIMES = [540.0, 420.0, 480.0, 600.0]
const PROJECTILE_DAMAGE_BY_CONTACT := [1.0, .80, .60, .40, .20]

static func campaign_intensity_title(index: int) -> String:
	return TranslationServer.translate(CAMPAIGN_INTENSITIES[index].title, &"difficulty")

static func projectile_contact_limit(rank: int) -> int:
	return clampi(floori((rank - 1) * .5) + 1, 1, PROJECTILE_DAMAGE_BY_CONTACT.size())

static func projectile_contact_factor(prior_hits: int) -> float:
	return PROJECTILE_DAMAGE_BY_CONTACT[clampi(prior_hits, 0, PROJECTILE_DAMAGE_BY_CONTACT.size() - 1)]

static func campaign_clear(stage: int, intensity: int, seconds: float, health_fraction: float) -> Dictionary:
	var speed = roundi(250.0 * clampf(2.0 - seconds / CAMPAIGN_CLEAR_TIMES[stage], 0.0, 1.0))
	var health = clampf(health_fraction, 0.0, 1.0)
	var survival = roundi(150.0 * health)
	return {"stage": stage, "intensity": intensity, "time": seconds, "speed": speed,
		"survival": survival, "life_percent": roundi(100.0 * health), "score": CAMPAIGN_CLEAR_POINTS + speed + survival}

static func campaign_grade(score: int) -> String:
	if score >= 900: return "S"
	if score >= 800: return "A"
	if score >= 700: return "B"
	return "C" if score > 0 else "—"

static func maturity(elapsed: float) -> float:
	return lerpf(OPENING_MATURITY, 1.0, clampf(elapsed / FULL_PRESSURE_TIME, 0.0, 1.0))

static func pressure_ramp(elapsed: float) -> float:
	return smoothstep(PRESSURE_START, PRESSURE_RAMP_END, elapsed)

static func enemy_health_scale(elapsed: float, elite: bool) -> float:
	var early = elapsed if elite else minf(elapsed, 300.0)
	var late = maxf(0.0, elapsed - 300.0)
	var base = 1.0 + elapsed * .006 + early * early * (.0000155 if elite else .000012)
	if not elite: base += late * (.011 + late * .000004)
	return base * maturity(elapsed) / OPENING_MATURITY * (1.0 + pressure_ramp(elapsed) * .14)

static func campaign_health_growth(organ_ranks: Dictionary) -> float:
	var organ_levels = _weighted_organ_levels(organ_ranks)
	return 1.0 + minf(18.0, organ_levels) * .12 + maxf(0.0, organ_levels - 18.0) * .035

static func campaign_equipped_health_growth(organ_ranks: Dictionary) -> float:
	return 1.0 + minf(.20, _weighted_organ_levels(organ_ranks) * .03)

static func _weighted_organ_levels(organ_ranks: Dictionary) -> float:
	var organ_levels = 0.0
	for id in organ_ranks:
		match Catalog.card(id).get("kind", ""):
			"active": organ_levels += organ_ranks[id]
			"passive": organ_levels += organ_ranks[id] * .5
	return organ_levels

static func spawn_rate(elapsed: float) -> float:
	var buildup = minf(elapsed / FULL_PRESSURE_TIME, 1.0)
	var midgame = clampf((elapsed - 150.0) / 330.0, 0.0, 1.0)
	var late = clampf((elapsed - FULL_PRESSURE_TIME) / 720.0, 0.0, 1.0)
	return lerpf(9.5, 17.0, buildup) + 9.0 * pressure_ramp(elapsed) + 6.0 * midgame + 12.0 * late

static func swarm_limit(elapsed: float) -> int:
	return mini(380, 28 + int(elapsed * .32 + pressure_ramp(elapsed) * 32.0))

static func surge_multiplier(elapsed: float) -> float:
	if fmod(elapsed, 50.0) <= 39.0: return 1.0
	return lerpf(1.22, 1.38, pressure_ramp(elapsed))

static func boss_reinforcement_fraction(elapsed: float) -> float:
	return lerpf(.43, .36, smoothstep(FULL_PRESSURE_TIME, ENDLESS_START, elapsed))

static func endless_damage_scale(elapsed: float) -> float:
	return 1.0 + maxf(0.0, elapsed - ENDLESS_START) / 1200.0

static func enemy_damage_scale(elapsed: float) -> float:
	var midgame = .13 * pressure_ramp(elapsed)
	return (lerpf(1.0, 1.10, minf(elapsed / FULL_PRESSURE_TIME, 1.0)) + midgame) * endless_damage_scale(elapsed)

static func experience_required(level: int) -> float:
	if level <= 1: return 7.0
	return ceilf(10.0 + 5.0 * level + 1.22 * pow(level, 2.1))

static func expedition_experience_required(level: int) -> float:
	if level <= 1: return 7.0
	return minf(225.0, ceilf(9.0 + 5.5 * level + 1.85 * pow(level, 1.46)))

static func ordinary_experience_scale(elapsed: float) -> float:
	return 1.0 + clampf((elapsed - ENDLESS_XP_START) / 900.0, 0.0, 1.0)
