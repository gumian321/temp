extends Button

const Art = preload("res://scripts/rogue/rogue_gear_art.gd")
const UI = preload("res://scripts/game_ui.gd")
const PRINT = preload("res://scripts/hud_print_art.gd")
const PassiveHint = preload("res://scripts/rogue/rogue_passive_hint.gd")
const FLIGHT_TIME = .46
const PULSE_TIME = 1.45
const EXTENT = Vector2(255, 55)
const SLOT_SIZE = 39.0
const FIRST_SLOT = 15.0
const SLOT_PITCH = 45.0
const BACKPACK_COLUMNS = 5
const BACKPACK_ROWS = 2
const BACKPACK_PADDING = 7.0
const BACKPACK_GRID = Vector2(BACKPACK_COLUMNS - 1, BACKPACK_ROWS - 1) * SLOT_PITCH + Vector2.ONE * SLOT_SIZE
const BACKPACK_KEY_SIZE = Vector2(32, 44)
const BACKPACK_KEY = Rect2(
	Vector2(BACKPACK_PADDING + BACKPACK_GRID.x + 10.0, BACKPACK_PADDING + (BACKPACK_GRID.y - BACKPACK_KEY_SIZE.y) * .5),
	BACKPACK_KEY_SIZE)
const BACKPACK_BODY = Vector2(BACKPACK_KEY.end.x + BACKPACK_PADDING, BACKPACK_GRID.y + BACKPACK_PADDING * 2.0)

var game
var build_key = "E"
var slots: Array[Dictionary] = []
var flights: Array[Dictionary] = []
var pulses: Dictionary = {}
var full_time = 0.0
var passive_buttons: Dictionary = {}

func setup(owner):
	game = owner
	name = "LootTray"
	size = BACKPACK_BODY if game.run.campaign_armory else EXTENT
	flat = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	accessibility_name = ExpeditionText.text("打开装备")
	for style in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	add_theme_stylebox_override("focus", UI.focus_style())
	pressed.connect(game.show_build)
	tooltip_text = ExpeditionText.text("装备 · 点击打开")
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	resized.connect(queue_redraw)
	UI.protect(self)
	UI.Motion.skip(self)
	set_process(false)

func read_reserve(items: Array[Dictionary], key: String):
	if build_key == key and slots == items: return
	var shifted_pulses = {}
	for index in pulses:
		if index >= slots.size(): continue
		var previous = slots[index]
		var target = items.find_custom(func(item): return is_same(item, previous))
		if target >= 0: shifted_pulses[target] = pulses[index]
	pulses = shifted_pulses
	for i in range(flights.size() - 1, -1, -1):
		var flight = flights[i]
		var target = items.find_custom(func(item): return is_same(item, flight.entry))
		if target < 0: flights.remove_at(i)
		else: flight.slot = target
	build_key = key
	slots = items.duplicate()
	sync_passive_slots()
	queue_redraw()

func receive(items: Array[Dictionary]):
	for item in items:
		if item.slot < 0: continue # Automatically equipped passives never fly into a bag slot.
		var point: Vector2 = game.world_layer.world(item.pos) - Vector2(0, 28) * game.world_layer.zoom
		var origin: Vector2 = get_global_transform().affine_inverse() * point
		flights.append({"start": origin, "age": 0.0, "slot": item.slot, "id": item.id, "entry": item.entry})
	sync_passive_slots()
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
		if game.run.campaign_armory:
			flight.slot = game.run.reserve.find_custom(func(entry): return is_same(entry, flight.entry))
			if flight.slot < 0:
				flights.remove_at(i)
				continue
		flight.age += dt
		if flight.age < FLIGHT_TIME: continue
		pulses[flight.slot] = PULSE_TIME
		flights.remove_at(i)
		arrived = true
	if arrived:
		game.audio_system.play(73, Vector2.ZERO, .78, 1.16)
		sync_passive_slots()
	for i in pulses.keys():
		pulses[i] -= dt
		if pulses[i] <= 0.0: pulses.erase(i)
	full_time = maxf(full_time - dt, 0.0)
	set_process(not flights.is_empty() or not pulses.is_empty() or full_time > 0)
	queue_redraw()

func slot_center(index: int) -> Vector2:
	if game.run.campaign_armory:
		var cell = Vector2(index % BACKPACK_COLUMNS, floori(float(index) / BACKPACK_COLUMNS))
		return cell * SLOT_PITCH + Vector2.ONE * (BACKPACK_PADDING + SLOT_SIZE * .5)
	return Vector2(FIRST_SLOT + index * SLOT_PITCH + SLOT_SIZE * .5, size.y * .5)

func sync_passive_slots():
	var hint: PassiveHint = game.battle_hud.passive_hint
	if not is_instance_valid(hint): return
	for index in game.run.reserve_capacity():
		var item: Dictionary = slots[index] if index < slots.size() else {}
		var eligible = PassiveHint.is_passive(item.get("id", "")) and not flights.any(func(flight): return flight.slot == index)
		var button: Button = passive_buttons.get(index)
		if is_instance_valid(button):
			if eligible and button.get_meta("entry") == item: continue
			remove_child(button)
			button.queue_free()
			passive_buttons.erase(index)
		if not eligible: continue
		button = PassiveHint.hit_button(self, "PendingPassive_%d" % index)
		button.set_meta("entry", item)
		button.accessibility_name = Art.Catalog.name_of(item.id)
		button.size = Vector2.ONE * SLOT_SIZE
		button.position = slot_center(index) - button.size * .5
		passive_buttons[index] = button
		hint.bind_button(button, PassiveHint.details.bind(game.run, item.id, item.rank, true))

func _draw():
	if game == null: return
	var campaign: bool = game.run.campaign_armory
	var depot = get_meta(&"convoy_workshop") if has_meta(&"convoy_workshop") else null
	if depot != null:
		draw_style_box(depot.plaque(true, full_time > 0.0, "instrument"),
			Rect2(Vector2.ZERO, BACKPACK_BODY if campaign else size).grow(-1))
	elif campaign:
		var warning = smoothstep(0.0, .45, full_time)
		var edge = Color("576054") if is_hovered() else Color("3f4740")
		var fill = Color("171a17", .94).lerp(Color("35261b", .98), warning * .6)
		Art.frame(self, Rect2(Vector2.ZERO, BACKPACK_BODY).grow(-1.0),
			edge.lerp(Color("eda96e"), warning), fill, 1.25)
	else:
		PRINT.paint(self, "alert" if full_time > 0.0 else "rail", Rect2(Vector2.ZERO, size))
	var lit = not flights.is_empty() or not pulses.is_empty() or full_time > 0.0
	for index in game.run.reserve_capacity():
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
		var cell := Rect2(at - Vector2.ONE * SLOT_SIZE * .5, Vector2.ONE * SLOT_SIZE)
		if depot != null:
			draw_style_box(depot.plaque(true, landing or heat > 0.0, "slot"), cell)
			if rank > 0:
				draw_line(cell.position + Vector2(10, 3), cell.position + Vector2(SLOT_SIZE - 10, 3), rim, 1.5, true)
		else:
			Art.frame(self, cell, Art.BRASS if landing or heat > 0.0 else rim, Color("24241d").lerp(Color("624d2a"), heat))
		Art.emblem(self, Art.texture(game.db, id) if not id.is_empty() else null, at - Vector2(0, 3), 29.0)
		if rank > 0: Art.pips(self, at + Vector2(0, 14), rank, rim, 5.5)
	var key_rect = BACKPACK_KEY if campaign else Rect2(200, 10, 41, 35)
	if depot != null:
		draw_style_box(depot.plaque(true, lit or is_hovered(), "slot"), key_rect)
	else:
		Art.frame(self, key_rect, Art.BRASS if lit or is_hovered() else Art.FAINT, Color("504127") if lit else Art.SHADE)
	var font = UI.font()
	var text_width = font.get_string_size(build_key, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var font_size = int(clampf(18.0 * (key_rect.size.x - 6.0) / maxf(1.0, text_width), 6.0, 18.0))
	var key_baseline = key_rect.get_center().y + (font.get_ascent(font_size) - font.get_descent(font_size)) * .5
	draw_string(font, Vector2(key_rect.position.x, key_baseline), build_key, HORIZONTAL_ALIGNMENT_CENTER, key_rect.size.x, font_size, Art.PAPER)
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
