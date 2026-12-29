extends RefCounted
## 三档能量块、铜币、药瓶各一批。实体和反光共享实例，拾取仍按原来的奖励记录结算。
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const BLOCK = preload("res://assets/reboot/energy_block.png")
const BLOCK_INK = preload("res://shaders/reboot_energy_block.gdshader")
enum { SMALL, MEDIUM, LARGE, COIN, TONIC }
const TYPES := [
	["energy_small", 25.0, 0.045, Color("#0bf8ec"), Color("#10ffeb", 0.41)],
	["energy_medium", 30.0, 0.045, Color("#32caff"), Color("#29caff", 0.46)],
	["energy_large", 36.0, 0.045, Color("#bc89ff"), Color("#c492ff", 0.48)],
	["coin", 23.0, 0.0, Color(1.11, 1.08, 1.0), Color("#ffab26", 0.13)],
	["tonic", 33.0, 0.065, Color.WHITE, Color("#fa413a", 0.28)],
]

class Strip:
	var instances := MultiMesh.new()
	var sizes := PackedVector2Array()
	var regions := PackedColorArray()
	var texture: Texture2D
	var amount := 0
	var pace: float
	var lean: float
	var angle: float
	var slots := PackedInt32Array()

	func _init(data: Array, quad: QuadMesh, block: bool):
		lean = data[2]
		if block:
			texture = BLOCK
			sizes.append(Vector2(1, -1) * float(data[1]))
		else:
			_load_frames(data)
		instances.transform_format = MultiMesh.TRANSFORM_2D
		instances.use_custom_data = true
		instances.use_colors = true
		instances.mesh = quad
		instances.visible_instance_count = 0

	func _load_frames(data: Array):
		var loop: Array = Parts.LOOPS[data[0]]
		var track: Dictionary = Cels.CLIPS[loop[0]]
		texture = track.sheet
		pace = float(loop[1]) * 0.20
		angle = -0.12 if loop[0] == Cels.COIN else 0.0
		var scale := float(data[1]) / maxf(track.size.x, track.size.y)
		var uv := Vector2.ONE / texture.get_size()
		for src: Rect2 in track.frames:
			# QuadMesh 使用向上的局部 Y，恢复二维原画的朝向。
			sizes.append(src.size * Vector2(scale, -scale))
			regions.append(Color(src.position.x * uv.x, src.position.y * uv.y, src.size.x * uv.x, src.size.y * uv.y))

	func attach(parent: CanvasItem, mat: ShaderMaterial, tint: Color, label: String):
		var sprite := MultiMeshInstance2D.new()
		sprite.name = label
		sprite.multimesh = instances
		sprite.texture = texture
		sprite.material = mat
		sprite.self_modulate = tint
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		parent.add_child(sprite)

	func begin(capacity: int):
		amount = 0
		if capacity > instances.instance_count:
			var n := maxi(16, nearest_po2(capacity))
			instances.instance_count = n
			instances.visible_instance_count = 0
			if texture != BLOCK:
				slots.resize(n)
				slots.fill(-1)

	func place_block(p: Vector2, clock: float, age: float, carried: bool, extent := 1.0) -> Vector2:
		# 只抬高画面中的方块。吸附从击杀当帧就能生效，落点和收取半径不变。
		var k := sin(clock)
		var height := 12.0 + k * 2.1
		var tilt := k * lean
		var size := 1.0
		if carried:
			height = 4.0
		elif age < 0.38:
			var arc := clampf(age / 0.27, 0.0, 1.0)
			var bounce := clampf((age - 0.27) / 0.11, 0.0, 1.0)
			height += 4.0 * arc * (1.0 - arc) * 23.0 + 4.0 * bounce * (1.0 - bounce) * 4.0
			tilt += (1.0 - arc) * 0.38 * cos(clock - age * 5.0)
			# 先让真实敌肢和白色断甲分开。上抛的高度不随掉落缩小。
			size = 0.01 + 0.99 * smoothstep(0.07, 0.185, age)
		var pose := Transform2D(tilt, sizes[0] * size * extent, 0, p - Vector2(0, height))
		instances.set_instance_transform_2d(amount, pose)
		# 高光按每块独立的时钟从左到右掠过，闪电图案始终朝前。
		instances.set_instance_custom_data(amount, Color(fposmod(clock / 7.5, 1.0), clock, 0))
		instances.set_instance_color(amount, Color(1, 1, 1, 0.89 + 0.11 * k))
		amount += 1
		return pose.origin

	func place(p: Vector2, clock: float, size := 1.0):
		var k := sin(clock)
		var cel := posmod(floori(clock * pace), 8)
		var pose := Transform2D(angle + k * lean, sizes[cel] * size, 0, p + Vector2(0, k * 2.5))
		instances.set_instance_transform_2d(amount, pose)
		if slots[amount] != cel:
			slots[amount] = cel
			instances.set_instance_custom_data(amount, regions[cel])
		instances.set_instance_color(amount, Color(1, 1, 1, 0.90 + 0.10 * k))
		amount += 1

var strips: Array[Strip] = []
var shadow_instances := MultiMesh.new()
var shadow_amount := 0
static var shadow_tex: Texture2D

static func _contact_texture() -> Texture2D:
	if shadow_tex != null:
		return shadow_tex
	var img := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		var dy := (float(y) - 15.5) / 15.5
		for x in 32:
			var dx := (float(x) - 15.5) / 15.5
			var r := sqrt(dx * dx + dy * dy)
			var a := pow(clampf(1.0 - r, 0.0, 1.0), 1.85) * 0.56
			img.set_pixel(x, y, Color(0.03, 0.028, 0.026, a))
	shadow_tex = ImageTexture.create_from_image(img)
	return shadow_tex

func _put_shadow(at: Vector2, span: float, lift: float, opacity := 1.0):
	if shadow_amount >= shadow_instances.instance_count:
		return
	var shrink := clampf(1.0 - maxf(0.0, lift - 8.0) * 0.015, 0.54, 1.0)
	var pose := Transform2D(0.0, Vector2(span * 1.14, -span * 0.48) * shrink, 0.0, at + Vector2(0.0, 4.0))
	shadow_instances.set_instance_transform_2d(shadow_amount, pose)
	shadow_instances.set_instance_color(shadow_amount, Color(1, 1, 1, opacity * shrink))
	shadow_amount += 1

func mount(layer: CanvasItem, light: CanvasItem):
	var block_ink := ShaderMaterial.new()
	block_ink.shader = BLOCK_INK
	var pigment := Folio.ink(Folio.Ink.RELIC).duplicate() as ShaderMaterial
	var energy := light.material.duplicate() as ShaderMaterial
	pigment.set_shader_parameter("drop_atlas", true)
	energy.set_shader_parameter("drop_atlas", true)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE

	shadow_instances.transform_format = MultiMesh.TRANSFORM_2D
	shadow_instances.use_colors = true
	shadow_instances.mesh = quad
	shadow_instances.visible_instance_count = 0
	var shadow_node := MultiMeshInstance2D.new()
	shadow_node.name = "PickUp_Shadows"
	shadow_node.multimesh = shadow_instances
	shadow_node.texture = _contact_texture()
	shadow_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer.add_child(shadow_node)

	for i in TYPES.size():
		var entry: Array = TYPES[i]
		var block := i <= LARGE
		var strip := Strip.new(entry, quad, block)
		strips.append(strip)
		strip.attach(layer, block_ink if block else pigment, entry[3], "PickUp_" + entry[0])
		strip.attach(light, light.material if block else energy, entry[4], "Light_" + entry[0])

func sync(gems: Array, view: Rect2, treasure: Array = [], seconds := 0.0, focus := -1.0):
	if strips.is_empty():
		return
	var padded := view.grow(62)
	var extent := 1.0
	if focus >= 0.0:
		var nearby := 0
		for g: Dictionary in gems:
			if g.xp > 0 and padded.has_point(g.pos):
				nearby += 1
				if nearby >= 48:
					break
		# 密集战场只缩普通能量块，回血药和秘洞宝物保留原尺寸与亮度。
		extent = lerpf(0.86,0.57,maxf(0.76 * focus,smoothstep(12.0,48.0,nearby)))
	var total_cap := gems.size() + treasure.size()
	shadow_amount = 0
	if total_cap > shadow_instances.instance_count:
		shadow_instances.instance_count = maxi(16, nearest_po2(total_cap))
		shadow_instances.visible_instance_count = 0
	for strip in strips:
		strip.begin(total_cap)
	for g: Dictionary in treasure:
		if g.born <= seconds and padded.has_point(g.pos):
			# 宝库自带抛物线，不叠加普通掉落的弹跳。
			if g.copper > 0:
				_put_shadow(g.pos, float(TYPES[COIN][1]), 6.0)
				strips[COIN].place(g.pos, g.bob)
			else:
				var t_kind := LARGE if g.xp >= 16 else MEDIUM
				var t_center := strips[t_kind].place_block(g.pos, g.bob, 1.0, true)
				_put_shadow(g.pos, float(TYPES[t_kind][1]), g.pos.y - t_center.y)
	for g: Dictionary in gems:
		if not padded.has_point(g.pos):
			continue
		if g.heal > 0:
			_put_shadow(g.pos, float(TYPES[TONIC][1]) * 0.92, 6.0)
			strips[TONIC].place(g.pos, g.bob)
			continue
		if g.xp > 0:
			var kind := LARGE if g.xp >= 16 else (MEDIUM if g.xp >= 9 else SMALL)
			var age := seconds - float(g.get("born", -1.0))
			var center := strips[kind].place_block(g.pos, g.bob, age, g.get("magnetized", false), extent)
			_put_shadow(g.pos, float(TYPES[kind][1]) * extent, g.pos.y - center.y, smoothstep(0.05, 0.18, age))
			# 同时带铜币的能量块只记一份奖励，金币贴在右下角。
			if g.copper > 0:
				var corner := Vector2(0.47, 0.40) * float(TYPES[kind][1]) * extent
				strips[COIN].place(center + corner, g.bob, 0.78 * extent * smoothstep(0.07,0.19,age))
		elif g.copper > 0:
			_put_shadow(g.pos, float(TYPES[COIN][1]), 6.0)
			strips[COIN].place(g.pos, g.bob)
	shadow_instances.visible_instance_count = shadow_amount
	for strip in strips:
		strip.instances.visible_instance_count = strip.amount
