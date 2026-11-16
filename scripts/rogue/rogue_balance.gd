extends RefCounted

const FULL_PRESSURE_TIME = 480.0
const OPENING_MATURITY = .40
const PRESSURE_START = 60.0
const PRESSURE_RAMP_END = 120.0
const ENDLESS_START = 1200.0
const ENDLESS_XP_START = 1500.0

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
