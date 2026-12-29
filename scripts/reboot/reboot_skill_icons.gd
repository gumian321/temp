extends RefCounted
## 选牌、图鉴、装配和实战都按同一项技能 ID 取图。极简骨刻墨绘风下，粉白手绘木刻刀触直接在深渊黑曜底上高对比裸绘，零程序几何外圈。
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Parts = preload("res://scripts/reboot/reboot_parts.gd")

static func _compute_layout(btn: Button, extent: float, box_size: Vector2, emphasis: float) -> Vector3:
	var span: float = minf(extent, minf(box_size.x, box_size.y))
	var pos: Vector2 = box_size * 0.5
	if btn != null:
		var normal_box: StyleBox = btn.get_theme_stylebox("normal")
		var left_m: float = normal_box.get_margin(SIDE_LEFT) if normal_box != null else 6.0
		pos.x = left_m + 0.5 * float(btn.get_theme_constant("icon_max_width"))
		span *= 0.88 + 0.095 * emphasis
	return Vector3(pos.x, pos.y, span)

# 保留签名兼容外部调用；彻底取消几何圆环与八角框，让粉白木刻轮廓直接锐利呈现在黑曜底板上。
static func draw_medallion(_c: CanvasItem, _pos: Vector2, _span: float, _id: String, _phase := 0.0, _emphasis := 0.0) -> void:
	pass

class Detail extends Control:
	var clock := 0.0
	var last_tick := -1
	var button: Button
	var image: TextureRect
	var extent: float
	var emphasis := 0.0

	func _init(host: Control, span: float):
		name = "Detail"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		button = host as Button
		image = host as TextureRect
		extent = span
		material = Folio.ink(Folio.Ink.PORTRAIT if (image and image.texture and image.texture is AtlasTexture and image.texture.atlas == Folio.FACES) else Folio.Ink.SKILL)
		host.add_child(self)
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		visibility_changed.connect(func(): set_process(is_visible_in_tree()))

	func _process(delta: float):
		clock += delta
		var tick := int(clock * 24.0)
		if last_tick == tick:
			return
		last_tick = tick
		emphasis = move_toward(emphasis, 1.0 if button and button.is_hovered() else 0.0, 0.21)
		queue_redraw()

	func _draw():
		var tex: Texture2D = button.icon if button else (image.texture if image else null)
		if not tex or not Folio.REGIONS.has(tex.resource_name):
			return
		var target_ink := Folio.ink(Folio.Ink.PORTRAIT if (tex is AtlasTexture and (tex as AtlasTexture).atlas == Folio.FACES) else Folio.Ink.SKILL)
		if material != target_ink:
			material = target_ink
		var id := tex.resource_name
		var phase := clock + float(id.hash() % 173) * 0.043
		var span: float = minf(extent, minf(size.x, size.y))
		var pos: Vector2 = size * 0.5
		if button != null:
			var normal_box: StyleBox = button.get_theme_stylebox("normal")
			var left_m: float = normal_box.get_margin(SIDE_LEFT) if normal_box != null else 6.0
			pos.x = left_m + 0.5 * float(button.get_theme_constant("icon_max_width"))
			span *= 0.88 + 0.095 * emphasis
		var strength := 0.58 if span <= 32 else 0.96
		if button:
			strength = 0.44 + emphasis * 0.72
		Parts.fit(self, id, pos, span, phase, 0.0, Color.WHITE, strength)

static func animate_button(b: Button, bound: int):
	var sz := b.icon.get_size()
	b.add_theme_constant_override("icon_max_width", maxi(1, floori(bound * minf(1.0, sz.x / sz.y))))
	if b.has_node("Detail"):
		return
	for key in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_color_override("icon_" + key + "_color", Color.TRANSPARENT)
	Detail.new(b, bound)

static func texture(id: String) -> AtlasTexture:
	return Folio.texture(id)

static func for_segment(seg: Dictionary) -> AtlasTexture:
	var evolved: String = seg.get("evolved", "")
	return texture(seg.id if evolved.is_empty() else evolved)

static func view(icon: Texture2D, extent: float) -> TextureRect:
	var image := TextureRect.new()
	image.texture = icon
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.size = Vector2.ONE * extent
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.self_modulate = Color.TRANSPARENT
	Detail.new(image, extent)
	return image

static func draw_mount(canvas: CanvasItem, at: Vector2, extent: float, seg: Dictionary, t := 0.0):
	var burst := float(seg.get("pulse", 0.0))
	Parts.fit(canvas, for_segment(seg).resource_name, at, extent, t, 0.0, Color.WHITE, 0.70 + burst * 0.8)
