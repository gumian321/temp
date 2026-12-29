extends RefCounted
## Each visible mark is a painted sprite. Paths supply position and heading.
const Art = preload("res://scripts/combat_art.gd")
const ARC_FRAMES = ["skill_arc_a", "skill_arc_b", "skill_arc_c"]
const FORK_FRAMES = ["skill_fork_a", "skill_fork_b"]
const RAY_FRAMES = ["skill_ray_a", "skill_ray_b"]
const VOID_PIECES = ["skill_void_a", "skill_void_b", "skill_void_c"]
const ARM_FRAMES = ["skill_arm_a", "skill_arm_b", "skill_arm_c"]
const FLIGHT_WAKES = {"emp": "skill_silk_bundle", "sonic": "sonic_wave", "blackhole": "skill_void_c"}
const MUTATION_WAKES = {"toxin": "skill_wake_toxin", "boneblade": "skill_wake_boneblade", "parasite": "skill_wake_parasite"}
const HOSTILE_TINT = Color("ff94ae")
const MINE_MARKER_SIZE = Vector2(36.0, 28.0)

static func place_link(canvas, key: String, start: Vector2, heading: float, step: float, span: float, height: float, fill: float, tint: Color):
	var center := start + Vector2.from_angle(heading) * step * .5
	var visible_width := minf(1.0, 1.0 - fill + fill * span / step)
	Art.stamp(canvas, key, center, Vector2(step / fill, height), heading, tint, visible_width)

static func beam(canvas, start: Vector2, end: Vector2, zoom: float, progress: float, time: float, family: String, friendly: bool):
	var distance := start.distance_to(end)
	if distance < .5 or progress >= 1.0:
		return
	var electric := family != "rail"
	var frames := ARC_FRAMES if electric else RAY_FRAMES
	var tick := floori(time * 24.0)
	var alpha := 1.0 - smoothstep(.57 if electric else .34, 1.0, progress)
	var heading := start.angle_to_point(end)
	var axis := Vector2.from_angle(heading)
	var unit_zoom := maxf(.36, zoom)
	var step := maxf((68.0 if electric else 91.0) * unit_zoom, distance / 48.0)
	var links := mini(48, ceili(distance / step))
	var tint := Color.WHITE if friendly else HOSTILE_TINT
	var section_height := (34.0 if electric else 23.0) * unit_zoom
	for i in links:
		var offset := step * i
		var span := minf(step, distance - offset)
		var center := (offset + span * .5) / distance
		var charge := 1.0 - minf(1.0, absf(center - progress * 2.8) * 4.0)
		var link_alpha := alpha * ((.86 + .14 * charge) if electric else (.59 + .41 * charge))
		var key: String = frames[posmod(tick + i * 2, frames.size())]
		var anchor := start + axis * offset
		# Clip the terminal piece as the beam retracts. All other cells retain their size.
		place_link(canvas, key, anchor, heading, step, span, section_height, .84, Color(tint, link_alpha))
		if electric and (i % 2 == 0 or links < 3) and span > 24.0 * unit_zoom:
			var fork_angle := heading + (1.17 if i % 4 == 0 else -1.15)
			var root := anchor + axis * minf(step * .43, span * .56)
			var extent := Vector2(43.0, 27.0) * unit_zoom
			var root_offset := Vector2(extent.x * .36, -extent.y * .07).rotated(fork_angle)
			Art.stamp(canvas, FORK_FRAMES[posmod(tick + i, 2)], root + root_offset, extent,
				fork_angle, Color(tint, alpha * (.68 + .20 * charge)))
	var impact := (1.0 - smoothstep(.36, .92, progress)) * alpha
	Art.stamp(canvas, "skill_discharge", end, Vector2(23.0, 21.0) * unit_zoom,
		heading + tick * .35, Color(tint, impact))
	Art.flush_ordered(canvas)

static func tether(canvas, points: PackedVector2Array, kind: String, zoom: float, tint: Color, bundled: bool):
	if points.size() < 2 or tint.a <= .001:
		return
	var cumulative := PackedFloat32Array([0.0])
	for i in range(1, points.size()):
		cumulative.append(cumulative[-1] + points[i - 1].distance_to(points[i]))
	var length := float(cumulative[-1])
	if length < 1.0:
		return
	var key := "skill_tendril" if kind == "tendril" else ("skill_silk_bundle" if bundled else "skill_silk")
	var unit_zoom := maxf(.32, zoom)
	var height := (14.0 if kind == "tendril" or bundled else 10.0) * unit_zoom
	var step := maxf(39.0 * unit_zoom, length / 32.0)
	var count := mini(32, ceili(length / step))
	var section := 1
	var previous := points[0]
	for i in range(1, count + 1):
		var distance := minf(step * i, length)
		while section < points.size() - 1 and cumulative[section] < distance:
			section += 1
		var weight := clampf((distance - cumulative[section - 1]) / maxf(.001, cumulative[section] - cumulative[section - 1]), 0.0, 1.0)
		var next := points[section - 1].lerp(points[section], weight)
		var span := previous.distance_to(next)
		if span > .01:
			place_link(canvas, key, previous, previous.angle_to_point(next), step, span, height, .80, tint)
		previous = next
	Art.flush_ordered(canvas)

static func arm(canvas, at: Vector2, zoom: float, progress: float, heading: float, friendly: bool):
	var frame := clampi(int(progress * ARM_FRAMES.size()), 0, ARM_FRAMES.size() - 1)
	var alpha := 1.0 - smoothstep(.58, 1.0, progress)
	var tint := Color.WHITE if friendly else HOSTILE_TINT
	Art.stamp(canvas, ARM_FRAMES[frame], at, Vector2(47.0, 40.0) * zoom, heading, Color(tint, alpha))

static func vortex(canvas, at: Vector2, reach: float, phase: float, time: float, heading: float, friendly: bool, detailed: bool = true):
	# phase < 0 denotes the live well. The outro moves detached pieces inward.
	var closing := phase >= 0.0
	var tint := Color.WHITE if friendly else HOSTILE_TINT
	var spread := 1.0 - smoothstep(.0, .77, phase) if closing else 1.0
	var alpha := 1.0 - smoothstep(.28, .84, phase) if closing else .92
	var spin := heading + time * 2.0 + (phase * 3.9 if closing else 0.0)
	if not closing:
		Art.stamp(canvas, "shadow", at, Vector2.ONE * reach * .88, spin,
			Color(Color("a18dc9"), .70))
	for i in (3 if detailed else 2):
		var angle := spin + i * TAU / 3.0
		var distance := reach * (.46 + i * .09) * spread
		var extent := reach * (1.18 - .13 * i)
		Art.stamp(canvas, VOID_PIECES[i], at + Vector2.from_angle(angle) * distance,
			Vector2(extent * .76, extent), angle + PI + .34, Color(tint, alpha))
	if closing:
		var flash := smoothstep(.50, .65, phase) * (1.0 - smoothstep(.66, .92, phase))
		Art.stamp(canvas, "glint", at, Vector2.ONE * reach * .33, spin, Color(tint, flash))

static func vortex_birth(canvas, at: Vector2, reach: float, progress: float, heading: float, friendly: bool):
	var tint := Color.WHITE if friendly else HOSTILE_TINT
	var alpha := 1.0 - smoothstep(.27, .95, progress)
	for i in 3:
		var angle := heading + i * TAU / 3.0 + progress * 2.2
		var distance := reach * lerpf(.86, .32, smoothstep(0.0, .8, progress))
		Art.stamp(canvas, VOID_PIECES[2 - i], at + Vector2.from_angle(angle) * distance,
			Vector2(.45, .76) * reach, angle + PI, Color(tint, alpha))
	Art.stamp(canvas, "glint", at, Vector2.ONE * reach * .62, heading,
		Color(tint, 1.0 - smoothstep(.02, .44, progress)))

static func wake(canvas, points: PackedVector2Array, key: String, zoom: float, tint: Color):
	if points.size() < 2 or tint.a <= .001:
		return
	var unit_zoom := maxf(.32, zoom)
	var extent := Vector2(27.0, 12.0) * unit_zoom
	if key == "sonic_wave" or key == "skill_void_c":
		extent = Vector2(11.0, 14.0) * unit_zoom
	var last := points[-1]
	var placed := 0
	for i in range(points.size() - 2, -1, -1):
		if last.distance_squared_to(points[i]) < (9.0 * unit_zoom) ** 2:
			continue
		var direction := points[i].angle_to_point(points[i + 1])
		if key == "sonic_wave":
			direction += PI
		var alpha := tint.a * (1.0 - placed / 5.0)
		Art.stamp(canvas, key, points[i], extent, direction, Color(tint, alpha))
		last = points[i]
		placed += 1
		if placed == 5:
			break
	Art.flush_ordered(canvas)
