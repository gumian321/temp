extends RefCounted
## Bind pose for the original mine enemy artwork. Each cut meets at a joint in
## the source PNG. Runtime geometry moves those pieces as rigid limbs.

const Anatomy := preload("res://scripts/insect_anatomy.gd")
const Brood := preload("res://scripts/brood_theme.gd")
const Hatchery := preload("res://scripts/rogue/rogue_hatchery_art.gd")

enum { FOOT, CLAW, WING }

# Each row gives hip, knee, toe, then the cut along the left flank in source UV.
# The other side is mirrored. The cut ends in transparent space on both sides
# of the limb so antennae, markings and the shell stay in the original body.
const CUTS := {
	"grub": [
		[FOOT, Vector2(.300,.302), Vector2(.218,.298), Vector2(.166,.325),
			[[0,.254],[.290,.255],[.309,.289],[.294,.337],[0,.343]]],
		[FOOT, Vector2(.253,.460), Vector2(.179,.451), Vector2(.126,.488),
			[[0,.407],[.249,.407],[.260,.433],[.243,.493],[0,.506]]],
	],
	"beetle": [
		[FOOT, Vector2(.292,.401), Vector2(.217,.387), Vector2(.189,.222),
			[[0,.207],[.266,.205],[.307,.253],[.329,.318],[.292,.366],[.279,.462],[0,.467]]],
		[FOOT, Vector2(.250,.530), Vector2(.176,.532), Vector2(.029,.742),
			[[0,.480],[.247,.479],[.268,.520],[.231,.579],[.205,.634],[.149,.681],[.128,.753],[0,.764]]],
[FOOT, Vector2(.231,.704), Vector2(.226,.854), Vector2(.202,.985),
			[[0,.774],[.133,.765],[.153,.727],[.204,.675],[.219,.677],[.237,.719],[.267,.758],
			 [.291,.791],[.294,1.021],[0,1.021]]],
	],
	"mantis": [
		[CLAW, Vector2(.430,.270), Vector2.ZERO, Vector2.ZERO,
			[[0,.158],[.388,.154],[.412,.204],[.415,.242],[.449,.267],[.417,.300],[.405,.366],
			 [.388,.438],[.225,.468],[.176,.551],[0,.573]]],
		[FOOT, Vector2(.347,.559), Vector2(.220,.508), Vector2(.157,.625),
			[[0,.586],[.179,.574],[.190,.518],[.217,.481],[.329,.501],[.360,.544],
			 [.342,.590],[.310,.642],[0,.645]]],
		[FOOT, Vector2(.338,.665), Vector2(.225,.682), Vector2(.187,.800),
			[[0,.655],[.295,.648],[.338,.640],[.342,.671],[.329,.721],[.303,.808],[0,.821]]],
	],
	"moth": [
		[WING, Vector2(.391,.279), Vector2.ZERO, Vector2.ZERO,
			[[0,.244],[.356,.248],[.389,.272],[.394,.303],[.382,.371],[.368,.490],
			 [.351,.599],[.328,.663],[.312,.727],[.270,.829],[.270,.932],[0,.943]]],
	],
}
# Half a cycle travels this fraction of the sprite extent. At least one set of
# feet supports the body, with a longer stance on the heavy beetles.
const HALF_STRIDE := {"grub":.145, "beetle":.205, "mantis":.265, "widow":.167}
const SWING_SHARE := {"grub":.61, "beetle":.56, "mantis":.66, "widow":.65}
const SPIDER_EXTENT := 96.0

class Cutout:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()

	func _init(polygons: Array, region: Rect2, sheet_size: Vector2):
		for polygon: PackedVector2Array in polygons:
			var triangles := Geometry2D.triangulate_polygon(polygon)
			var first := points.size()
			for index in triangles:
				indices.append(first + index)
			for point in polygon:
				points.append((point * sheet_size - region.get_center()) / region.size)
				uv.append(point)

class Joint:
	var type: int
	var side: int
	var group: int
	var hip: Vector2
	var knee: Vector2
	var toe: Vector2
	var upper_length: float
	var lower_length: float
	var bend: float
	var upper: Cutout
	var lower: Cutout

	func _init(kind: int, flank: int, phase: int, pivots: Array[Vector2]):
		type = kind
		side = flank
		group = phase
		hip = pivots[0]
		knee = pivots[1]
		toe = pivots[2]
		if type == FOOT:
			upper_length = hip.distance_to(knee)
			lower_length = knee.distance_to(toe)
			bend = 1.0 if (toe - hip).cross(knee - hip) > 0.0 else -1.0

class Rig:
	var atlas: Texture2D
	var body: Cutout
	var joints: Array[Joint] = []
	var stride: float
	var swing_share: float

static var rigs := {}

static func supports(species: String) -> bool:
	return CUTS.has(species) or species == "widow"

static func rig_for(species: String) -> Rig:
	if rigs.has(species): return rigs[species]
	var rig := Rig.new()
	rig.stride = HALF_STRIDE.get(species, 0.0)
	rig.swing_share = SWING_SHARE.get(species, 0.0)
	if species == "widow":
		for side in [-1, 1]:
			for index in Hatchery.SPIDER_LEGS.size():
				var pivots: Array[Vector2] = []
				for pivot: Vector2 in Hatchery.SPIDER_LEGS[index]:
					pivots.append(Vector2(pivot.y * side, -pivot.x) / SPIDER_EXTENT)
				rig.joints.append(Joint.new(FOOT, side, (index + int(side == 1)) % 2, pivots))
	else:
		_bind_sprite(rig, species)
	rigs[species] = rig
	return rig

static func _bind_sprite(rig: Rig, species: String):
	var source: AtlasTexture = Brood.texture("enemy_" + species)
	rig.atlas = source.atlas
	var sheet_size := Vector2(source.atlas.get_size())
	var crop := Rect2(source.region.position / sheet_size, source.region.size / sheet_size)
	var bounds := Anatomy.rect(crop.position.x, crop.position.y, crop.size.x, crop.size.y)
	var body: Array[PackedVector2Array] = [bounds]
	for side in [-1, 1]:
		for index in CUTS[species].size():
			var spec: Array = CUTS[species][index]
			var kind: int = spec[0]
			var mask := Anatomy.polygon(spec[4])
			# Open the cut through the edge of the crop, including insets in the trim.
			mask[0].x = -.025
			mask[-1].x = -.025
			if side == 1: mask = Anatomy.mirror(mask)
			var pivots: Array[Vector2] = []
			for i in range(1, 4):
				var point: Vector2 = spec[i]
				if side == 1: point.x = 1.0 - point.x
				pivots.append((point - crop.get_center()) / crop.size)
			var joint := Joint.new(kind, side, (index + int(side == 1)) % 2, pivots)
			var limbs := Geometry2D.intersect_polygons(bounds, mask)
			var remaining: Array[PackedVector2Array] = []
			for contour in body:
				remaining.append_array(Geometry2D.clip_polygons(contour, mask))
			body = remaining
			if kind == FOOT:
				var upper: Array[PackedVector2Array] = []
				var lower: Array[PackedVector2Array] = []
				var knee := pivots[1] * crop.size + crop.get_center()
				var toe := pivots[2] * crop.size + crop.get_center()
				for piece in limbs:
					var halves := Anatomy.split_leg(piece, knee, toe)
					upper.append_array(halves[0])
					lower.append_array(halves[1])
				joint.upper = Cutout.new(upper, source.region, sheet_size)
				joint.lower = Cutout.new(lower, source.region, sheet_size)
			else:
				joint.upper = Cutout.new(limbs, source.region, sheet_size)
			rig.joints.append(joint)
	rig.body = Cutout.new(body, source.region, sheet_size)
