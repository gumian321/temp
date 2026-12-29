extends Control
## The lobby illustration, without equipment or extra presentation controls.
const Specimen = preload("res://scripts/field_specimen.gd")
const REFERENCE_SIZE = Vector2(800, 704)
const PIVOT = Vector2(420, 350)
var specimen
var character_id = "centipede"
var rotation_offset = 0.0
var zoom_factor = 1.0
var dragging = false
var transition: Tween

func setup(id: String):
	clip_contents = true; mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_DRAG
	specimen = Specimen.new(); specimen.name = "LobbySpecimen"
	specimen.size = REFERENCE_SIZE; specimen.pivot_offset = PIVOT
	specimen.annotations = false
	specimen.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(specimen); resized.connect(layout_specimen)
	show_character(id)

func show_character(id: String):
	character_id = id; specimen.character_id = id
	rotation_offset = 0.0; zoom_factor = 1.0; dragging = false
	if is_instance_valid(transition): transition.kill()
	specimen.modulate.a = 0
	transition = create_tween(); transition.tween_property(specimen, "modulate:a", 1.0, .24)
	layout_specimen(); specimen.queue_redraw()

func layout_specimen():
	if not is_instance_valid(specimen): return
	var fit = minf(size.x / REFERENCE_SIZE.x, size.y / 680.0)
	specimen.position = size * .5 - PIVOT
	specimen.scale = Vector2.ONE * fit * zoom_factor
	specimen.rotation = rotation_offset

func _gui_input(event):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed; accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_factor = clampf(zoom_factor * (1.08 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.08), .72, 1.3)
			layout_specimen(); accept_event()
	elif event is InputEventMouseMotion and dragging:
		rotation_offset += event.relative.x * .006
		layout_specimen(); accept_event()
