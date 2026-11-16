extends Button

const Art = preload("res://scripts/rogue/rogue_gear_art.gd")
const UI = preload("res://scripts/game_ui.gd")
const PRINT = preload("res://scripts/hud_print_art.gd")
const FLIGHT_TIME = .46
const PULSE_TIME = 1.45
const EXTENT = Vector2(255, 55)
const SLOT_SIZE = 39.0
const FIRST_SLOT = 15.0
const SLOT_PITCH = 45.0

var game
var build_key = "E"
var slots: Array[Dictionary] = []
var flights: Array[Dictionary] = []
var pulses: Dictionary = {}
var full_time = 0.0

func setup(owner):
	game = owner
	name = "LootTray"
	size = EXTENT
	flat = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	accessibility_name = "打开装备"
	for style in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	add_theme_stylebox_override("focus", UI.focus_style())
	pressed.connect(game.show_build)
	tooltip_text = "装备 · 点击打开"
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	resized.connect(queue_redraw)
	UI.protect(self)
	UI.Motion.skip(self)
	set_process(false)

func read_reserve(items: Array[Dictionary], key: String):
	if build_key == key and slots == items: return
	build_key = key
	slots = items.duplicate()
	queue_redraw()

func receive(items: Array[Dictionary]):
	for item in items:
		var origin: Vector2 = game.world_layer.world(item.pos) - Vector2(0, 28) * game.world_layer.zoom - global_position
		flights.append({"start": origin, "age": 0.0, "slot": item.slot, "id": item.id})
	set_process(true)
	queue_redraw()

func blocked():
	full_time = PULSE_TIME
	set_process(true)
	queue_redraw()

func _process(dt: float):
	var arrived = false
	for i in range(flights.size() - 1, -1, -1):
		var flight = flights[i]
		flight.age += dt
		if flight.age < FLIGHT_TIME: continue
		pulses[flight.slot] = PULSE_TIME
		flights.remove_at(i)
		arrived = true
	if arrived: game.audio_system.play(73, Vector2.ZERO, .78, 1.16)
	for i in pulses.keys():
		pulses[i] -= dt
		if pulses[i] <= 0.0: pulses.erase(i)
	full_time = maxf(full_time - dt, 0.0)
	set_process(not flights.is_empty() or not pulses.is_empty() or full_time > 0)
	queue_redraw()

func slot_center(index: int) -> Vector2:
	return Vector2(FIRST_SLOT + index * SLOT_PITCH + SLOT_SIZE * .5, size.y * .5)

func _draw():
	if game == null: return
	PRINT.paint(self, "alert" if full_time > 0.0 else "rail", Rect2(Vector2.ZERO, size))
	var lit = not flights.is_empty() or not pulses.is_empty() or full_time > 0.0
	for index in game.run.RESERVE_CAPACITY:
		var at = slot_center(index)
		var landing = flights.any(func(flight): return int(flight.slot) == index)
		var rank = 0
		var rim = Art.FAINT
		var id = ""
		if index < slots.size() and not landing:
			id = slots[index].id
			rank = slots[index].rank
			rim = Art.tint(id).lerp(Art.PAPER, .32)
		var heat: float = float(pulses.get(index, 0.0)) / PULSE_TIME
		Art.frame(self, Rect2(at - Vector2.ONE * SLOT_SIZE * .5, Vector2.ONE * SLOT_SIZE),
			Art.BRASS if landing or heat > 0.0 else rim, Color("24241d").lerp(Color("624d2a"), heat))
		Art.emblem(self, Art.texture(game.db, id) if not id.is_empty() else null, at - Vector2(0, 3), 29.0)
		if rank > 0: Art.pips(self, at + Vector2(0, 14), rank, rim, 5.5)
	var key_rect = Rect2(200, 10, 41, 35)
	Art.frame(self, key_rect, Art.BRASS if lit or is_hovered() else Art.FAINT, Color("504127") if lit else Art.SHADE)
	var font = UI.font()
	var text_width = font.get_string_size(build_key, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var font_size = int(clampf(18.0 * (key_rect.size.x - 6.0) / maxf(1.0, text_width), 6.0, 18.0))
	draw_string(font, key_rect.position + Vector2(0, 18 + font_size * .32), build_key, HORIZONTAL_ALIGNMENT_CENTER, key_rect.size.x, font_size, Art.PAPER)
	for flight in flights:
		var age = clampf(flight.age / FLIGHT_TIME, 0.0, 1.0)
		var target = slot_center(flight.slot)
		var start: Vector2 = flight.start
		var control = start.lerp(target, .48) + Vector2(0, -minf(135, start.distance_to(target) * .26))
		var at = start.bezier_interpolate(control, control, target, age)
		var tail = start.bezier_interpolate(control, control, target, maxf(age - .15, 0.0))
		var tint = Art.tint(flight.id).lerp(Art.PAPER, .38)
		draw_line(tail, at, Color(tint, .44), lerpf(9, 3, age), true)
		draw_circle(at, lerpf(28, 14, age), Color(tint, .18), true, -1, true)
		Art.emblem(self, Art.texture(game.db, flight.id), at, lerpf(56, 28, age))
