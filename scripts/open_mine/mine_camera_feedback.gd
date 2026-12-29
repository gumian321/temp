extends RefCounted

enum Mode {STANDARD, REDUCED, OFF}
const SETTINGS := ["standard", "reduced", "off"]

var baseline := Vector2.ZERO
var steady := Vector2.ZERO
var base_zoom := 1.0
var viewport := Vector2.ZERO
var center := Vector2.ZERO
var zoom := 1.0
var lead := Vector2.ZERO
var multiplier := 1.0
var trauma := 0.0
var impact_direction := Vector2.ZERO
var phase := 0.0

static func base_scale(extent: Vector2) -> float:
	return clampf(minf(extent.x / 1390.0, extent.y / 805.0), .48, 1.05)

static func legacy_center(previous: Vector2, head: Vector2, dt: float, pillar_age: float, rock_age: float) -> Vector2:
	var result := previous.lerp(head, 1.0 - exp(-9.0 * dt))
	if pillar_age < .38: result += Vector2.from_angle(pillar_age * 113.0) * (1.0 - pillar_age / .38) * 4.8
	if rock_age < .23: result += Vector2.from_angle(rock_age * 132.0) * (1.0 - rock_age / .23) * 3.2
	return result

func reset(head: Vector2):
	baseline = head
	steady = head
	clear_motion()

func clear_motion():
	lead = Vector2.ZERO
	multiplier = 1.0
	trauma = 0.0
	impact_direction = Vector2.ZERO
	phase = 0.0
	center = steady
	zoom = base_zoom

func track(head: Vector2, extent: Vector2, dt: float, pillar_age: float, rock_age: float):
	viewport = extent
	base_zoom = base_scale(extent)
	baseline = legacy_center(baseline, head, dt, pillar_age, rock_age)
	steady = steady.lerp(head, 1.0 - exp(-9.0 * dt))

func baseline_rect() -> Rect2:
	var span := viewport / base_zoom
	return Rect2(baseline - span * .5, span)

func hit(amount: float, direction: Vector2):
	trauma = minf(1.0, trauma + amount)
	impact_direction = direction.limit_length()

func present(mode: int, motion: Vector2, target_offset: Vector2, in_boss_fight: bool, working: bool,
		dodge_age: float, dt: float, protected_bounds: Rect2):
	if mode == Mode.OFF:
		clear_motion()
		return
	var strength := 1.0 if mode == Mode.STANDARD else 1.0 / 3.0
	var forward := motion.limit_length(255.0) * (34.0 / 255.0)
	lead = lead.lerp((forward + target_offset * .18).limit_length(42.0) * strength, 1.0 - exp(-5.0 * dt))
	var desired := .93 if in_boss_fight else (1.03 if working else 1.0)
	desired = lerpf(1.0, desired, strength)
	multiplier = lerpf(multiplier, desired, 1.0 - exp(-6.0 * dt))
	var bounce := 1.0 - smoothstep(0.0, .22, dodge_age)
	zoom = base_zoom * clampf(multiplier * (1.0 + .025 * bounce * strength), .93, 1.055)
	phase += dt
	var wobble := Vector2(sin(phase * 101.0), sin(phase * 127.0 + 1.2)) * .68 + impact_direction * .32
	var shake := wobble.limit_length() * (trauma * trauma * 6.0 * strength / zoom)
	trauma = move_toward(trauma, 0.0, dt * 2.4)
	center = steady + lead + shake
	var span := protected_bounds.size + Vector2.ONE * 20.0
	zoom = maxf(.93 * base_zoom, minf(zoom, minf(viewport.x / span.x, viewport.y / span.y)))
	var safe_half := (viewport * .5 / zoom - Vector2.ONE * 9.0).max(Vector2.ZERO)
	var least := protected_bounds.end - safe_half
	var most := protected_bounds.position + safe_half
	center = center.clamp(least.min(most), most.max(least))
