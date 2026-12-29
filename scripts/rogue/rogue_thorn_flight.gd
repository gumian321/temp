extends RefCounted

# These profiles describe the vertical presentation of an existing ground path.
# Each entry gives the lift, its peak along the path, and the spread across rows.
const PROFILES := [
	Vector3(22, .34, 6), Vector3(28, .35, 10), Vector3(35, .37, 13),
	Vector3(43, .40, 17), Vector3(54, .42, 22), Vector3(65, .37, 28),
	Vector3(73, .46, 33), Vector3(86, .44, 37), Vector3(97, .49, 42), Vector3(112, .54, 47),
]
const MUZZLE_HEIGHT := 26.0
const CONTACT_HEIGHT := 14.0


static func describe(rank: int, slot: int, count: int, reach: float, from_rack: bool,
		start_height: float = MUZZLE_HEIGHT) -> Dictionary:
	rank = clampi(rank, 1, PROFILES.size())
	var profile: Vector3 = PROFILES[rank - 1]
	var lane := (float(slot) / maxi(1, count - 1) * 2.0 - 1.0) if count > 1 else 0.0
	var row := absf(lane) * .65
	if rank >= 5: row = float(slot % 2)
	if rank >= 8: row = float(slot % 3) * .5
	var distance := maxf(62.0, reach)
	var lift := (profile.x + row * profile.z) * lerpf(.35, 1.0, smoothstep(65.0, 275.0, distance))
	if not from_rack: lift *= .43
	return {"rank": rank, "lane": lane, "length": distance, "lift": lift,
		"peak": profile.y + .13 * row, "from_rack": from_rack, "start_height": start_height}


static func height(flight: Dictionary, distance: float) -> float:
	var t := clampf(distance / float(flight.length), 0.0, 1.0)
	var peak: float = flight.peak
	var arc := remap(t, 0.0, peak, 0.0, .5) if t < peak else remap(t, peak, 1.0, .5, 1.0)
	var baseline := lerpf(flight.start_height, CONTACT_HEIGHT, smoothstep(0.0, 1.0, t))
	return baseline + sin(PI * arc) * float(flight.lift)
