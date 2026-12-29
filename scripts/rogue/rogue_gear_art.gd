extends RefCounted

const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const RogueSource = preload("res://scripts/rogue/rogue_source.gd")
const UI = preload("res://scripts/game_ui.gd")
const Ink = preload("res://scripts/blue_ink.gd")
const BRASS = Color("f7c977")
const GREEN = Color("8ee0aa")
const PAPER = Color("eee8d9")
const FAINT = Color("65685e")
const SHADE = Color("171916")
const ICON_ATLAS = preload("res://assets/ui_field/rogue_gear_icons.png")
const ELEMENTAL_ICONS = preload("res://assets/ironjaw_elemental/organ_icons.png")
const BRANCH_ICONS = preload("res://assets/ironjaw_elemental/branch_icons.png")
const ELEMENTAL_ORDER = [
	"ember_helix", "cinder_ray", "flare_claw", "magma_lob",
	"tide_sickle", "pressure_wave", "gel_lash", "gel_glob",
]
const AURA_GLOW = preload("res://assets/ui_field/rogue_aura_glow.png")
const AURA_GOLD = Color("ffe2b5")
const AURA_HEAL = Color("a2ff97")
const ICON_CELL = 96
const ICON_COLUMNS = 6
const ICON_ORDER = [
	"chain", "orb", "lance", "blade", "pool", "spore",
	"hunter", "nest", "shell", "cleave", "prism", "conductor",
	"static", "critical", "hemorrhage", "infection", "mire", "mark",
	"swarm", "vitality", "haste", "magnet", "stride", "carapace",
	"salve", "storm_fused", "blade_fused", "plague_fused", "brood_fused", "split_pools"
]
static var organ_icons: Dictionary[String, Texture2D] = {}
static var gear_pixels: Image

static func texture(db, id: String) -> Texture2D:
	if db is RogueSource and db.gear_icon_overrides.has(id): return db.gear_icon_overrides[id]
	if Catalog.CONTRACTS.has(id): return UI.icon_texture("threat")
	if organ_icons.has(id): return organ_icons[id]
	var expansion_index = Catalog.BRANCH_ACTIVES.find(id)
	if expansion_index >= 0:
		var branch_icon = AtlasTexture.new()
		branch_icon.atlas = BRANCH_ICONS
		branch_icon.region = Rect2(expansion_index % 6 * 128, floori(expansion_index / 6.0) * 128, 128, 128)
		branch_icon.filter_clip = true
		organ_icons[id] = branch_icon
		return branch_icon
	var elemental_index = ELEMENTAL_ORDER.find(id)
	if elemental_index >= 0:
		var elemental_icon = AtlasTexture.new()
		elemental_icon.atlas = ELEMENTAL_ICONS
		elemental_icon.region = Rect2(elemental_index % 4 * 128, floori(elemental_index / 4.0) * 128, 128, 128)
		elemental_icon.filter_clip = true
		organ_icons[id] = elemental_icon
		return elemental_icon
	var index := ICON_ORDER.find(id)
	if index < 0: return db.core_sprite(db.asset(id))
	var cell = Vector2i(index % ICON_COLUMNS, floori(float(index) / ICON_COLUMNS))
	if Catalog.WEAPON_ELEMENTS.has(id):
		if gear_pixels == null:
			gear_pixels = ICON_ATLAS.get_image()
			if gear_pixels.is_compressed(): gear_pixels.decompress()
		var tile = gear_pixels.get_region(Rect2i(cell * ICON_CELL, Vector2i.ONE * ICON_CELL))
		tile.convert(Image.FORMAT_RGBA8)
		var hue: Color = Catalog.ELEMENT_COLORS[Catalog.WEAPON_ELEMENTS[id]]
		for y in ICON_CELL:
			for x in ICON_CELL:
				var pixel = tile.get_pixel(x, y)
				if pixel.a == 0.0: continue
				var light = maxf(pixel.r, maxf(pixel.g, pixel.b))
				var tone = Color("171917").lerp(hue, smoothstep(.03, .83, light))
				tile.set_pixel(x, y, Color(tone.lerp(Color.WHITE, smoothstep(.77, 1.0, light) * .65), pixel.a))
		organ_icons[id] = ImageTexture.create_from_image(tile)
		return organ_icons[id]
	var icon := AtlasTexture.new()
	icon.atlas = ICON_ATLAS
	icon.region = Rect2(cell * ICON_CELL, Vector2.ONE * ICON_CELL)
	icon.filter_clip = true
	organ_icons[id] = icon
	return icon

static func kind_label(id: String) -> String:
	match Catalog.card(id).get("kind", ""):
		"active": return ExpeditionText.text("主动")
		"passive": return ExpeditionText.text("被动")
	return ExpeditionText.text("契约") if Catalog.CONTRACTS.has(id) else ExpeditionText.text("改造")

static func tint(id: String) -> Color:
	if Catalog.WEAPON_ELEMENTS.has(id): return Catalog.ELEMENT_COLORS[Catalog.WEAPON_ELEMENTS[id]]
	var family: String = Catalog.card(id).get("family", Catalog.CONTRACTS.get(id, {}).get("family", "neutral"))
	return Catalog.COLORS[family]

static func emblem(canvas, art: Texture2D, center: Vector2, width: float, color: Color = Color.WHITE):
	if art == null: return
	var extent = Ink.fitted_size(art, Vector2.ONE * width)
	canvas.draw_texture_rect(art, Rect2(center - extent * .5, extent), false, color)

static func organ_badge(canvas: CanvasItem, db, id: String, center: Vector2, width: float, opacity: float = 1.0):
	var extent = Vector2.ONE * width
	frame(canvas, Rect2(center - extent * .5, extent), Color(tint(id), .68 * opacity),
		Color(SHADE, .96 * opacity), 1.4)
	emblem(canvas, texture(db, id), center, width, Color(Color.WHITE, opacity))

static func paint_head_weapon(canvas: CanvasItem, run, head: Vector2, facing: float, scale_factor: float, tint_color := Color.WHITE):
	var body = run.body
	var turret: Texture2D = body.db.core_sprite(body.effective_core(0))
	if turret == null: return
	var field_facing: float = run.facing.angle()
	var aim: float = run.head_weapon_angle if run.metric.casts.has("core") else field_facing
	if not run.head_aim.is_zero_approx(): aim = run.head_aim.angle()
	var turn := facing - field_facing
	var offset: Vector2 = (body.weapon_origin(0) - body.head).rotated(turn) * scale_factor
	var extent: Vector2 = Vector2.ONE * body.module_size(0)
	canvas.draw_set_transform(head + offset, aim + turn + PI * .5, Vector2.ONE * scale_factor)
	canvas.draw_texture_rect(turret, Rect2(-extent * .5, extent), false, tint_color)
	canvas.draw_set_transform(Vector2.ZERO)

static func paint_aura(canvas, center: Vector2, angle: float, scale_factor: float, count: int,
		head: bool = false, salve: float = 0.0):
	if count == 0 and salve <= 0.0: return
	var footprint = Vector2(101, 129) if head else Vector2(83, 111)
	var opacity = minf(.09 + .12 * count, .58) if count > 0 else 0.0
	var flash = salve * salve
	var color = Color(AURA_GOLD.lerp(AURA_HEAL, salve), lerpf(opacity, .68, flash))
	canvas.draw_set_transform(center, angle, Vector2.ONE * scale_factor)
	canvas.draw_texture_rect(AURA_GLOW, Rect2(-footprint * .5, footprint), false, color)
	canvas.draw_set_transform(Vector2.ZERO)

static func frame(canvas, rect: Rect2, edge: Color, fill: Color = SHADE, width: float = 1.5):
	var p = rect.position
	var q = rect.end
	var cut = minf(8.0, minf(rect.size.x, rect.size.y) * .18)
	var shape = PackedVector2Array([p + Vector2(cut, 0), Vector2(q.x - cut, p.y),
		Vector2(q.x, p.y + cut), q - Vector2(0, cut), q - Vector2(cut, 0),
		Vector2(p.x + cut, q.y), Vector2(p.x, q.y - cut), p + Vector2(0, cut)])
	canvas.draw_colored_polygon(shape, fill)
	shape.append(shape[0])
	canvas.draw_polyline(shape, edge, width, true)

static func rank_badge(canvas: CanvasItem, top: Vector2, rank: int, color: Color, font_size: int = 15, compact: bool = false):
	if rank <= 0: return
	var font = UI.font()
	var caption = str(rank) if compact else ExpeditionText.text("%d 阶") % rank
	var width = ceilf(font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + (4.0 if compact else 10.0)
	var height = ceili(font.get_height(font_size)) + 2.0
	var bounds = Rect2(top - Vector2(width * .5, 0), Vector2(width, height))
	frame(canvas, bounds, Color(color, .80), Color("101412"), 1.0)
	var baseline = bounds.position + Vector2(0, 1 + font.get_ascent(font_size))
	canvas.draw_string(font, baseline, caption, HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, font_size, PAPER)

static func pips(canvas, at: Vector2, rank: int, color: Color, spacing: float = 7.0):
	if rank > Catalog.PATTERN_LEVELS:
		var width := spacing * Catalog.PATTERN_LEVELS
		canvas.draw_string(UI.font(), at + Vector2(-width * .5, spacing * .65), str(rank),
			HORIZONTAL_ALIGNMENT_CENTER, width, maxi(12, roundi(spacing * 2.0)), color)
		return
	for i in Catalog.PATTERN_LEVELS:
		var point = at + Vector2((i - (Catalog.PATTERN_LEVELS - 1) * .5) * spacing, 0)
		var r = spacing * .29
		var cut = PackedVector2Array([point + Vector2.UP * r, point + Vector2.RIGHT * r,
			point + Vector2.DOWN * r, point + Vector2.LEFT * r])
		canvas.draw_colored_polygon(cut, color if i < rank else Color(color, .18))

static func arrow(canvas: CanvasItem, from: Vector2, to: Vector2, color: Color, width: float = 2.4):
	var back = to.direction_to(from)
	var side = back.orthogonal() * (width * 2.0)
	canvas.draw_line(from, to, color, width, true)
	canvas.draw_polyline(PackedVector2Array([to + back * width * 3.0 + side, to, to + back * width * 3.0 - side]), color, width, true)

