extends RefCounted

# The original rail tile occupies the first 72 px. Padded cuts keep adjacent
# colours out of the mip chain; each sprite is centred in its own square.
const ATLAS := preload("res://assets/open_mine/mine_props_atlas.png")
enum { BEACON, LENS, WALL, GATE, PACK, CORE, PUMP, CART, JUNCTION,
	VENOM, IRON, RUNE, CARGO, PILLAR, SAC, POD, CLUSTER, MOLT,
	SHELL, SHELL_B, SHELL_C, ACID, ACID_B, ACID_C, ORE_ECHO, GEAR_ECHO, NEST_ECHO }

static func region(index: int) -> Rect2:
	if index >= SHELL: return Rect2(4 + (index - SHELL) * 72, 508, 64, 64)
	return Rect2(6 + (index % 6) * 144, 78 + floori(index / 6.0) * 144, 132, 132)

static func stamp(canvas: CanvasItem, index: int, at: Vector2, span: float, ink := Color.WHITE):
	var size := Vector2.ONE * span
	canvas.draw_texture_rect_region(ATLAS, Rect2(at - size * .5, size), region(index), ink)
