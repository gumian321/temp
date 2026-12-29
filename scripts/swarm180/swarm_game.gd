extends Node
## 只在这个场景处理输入。所有玩法时间由 60 Hz 战斗步进驱动，读牌和暂停不扣时。
const Run = preload("res://scripts/swarm180/swarm_run.gd")
const World = preload("res://scripts/swarm180/swarm_world.gd")
const HUD = preload("res://scripts/swarm180/swarm_hud.gd")
const Audio = preload("res://scripts/swarm180/swarm_audio.gd")
const STEP := 1.0/60.0
const MOVEMENT_KEYS := [KEY_W,KEY_A,KEY_S,KEY_D,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]
const ENTER_KEYS := [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
const NUMBER_KEYS := [KEY_1,KEY_2,KEY_3,KEY_KP_1,KEY_KP_2,KEY_KP_3]
var world := World.new()
var hud := HUD.new()
var audio := Audio.new()
var run: Run
var drag := false
var pointer := Vector2.ZERO
var accumulator := 0.0
var mode := "title"

func _ready():
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	get_window().title = "蜕壳录 · 百足夜宴    /    03:00"
	add_child(world)
	add_child(audio)
	add_child(hud)
	get_window().focus_exited.connect(_blur)
	get_viewport().size_changed.connect(_resize)
	world.hide()
	hud.switch("title")

func _resize():
	if run != null: world.sync(0.0)

func _blur():
	if mode=="play": _set_mode("pause")

func _set_mode(page: String):
	mode = page
	drag = false
	accumulator = 0.0
	hud.switch(page)
	if run != null: audio.hold(page in ["choose","pause"],run.elapsed)
	if page in ["result","title"]: audio.end()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func start(value: int = 0):
	run = Run.new(value)
	run.sound.connect(audio.play)
	run.choose.connect(_choose)
	run.finished.connect(_finish)
	hud.run = run
	world.bind_run(run)
	_set_mode("play")
	audio.begin()

func _title():
	world.bind_run(null)
	hud.run = null
	run = null
	_set_mode("title")

func _choose():
	_set_mode("choose")

func _finish():
	_set_mode("result")

func _select(i: int):
	if mode != "choose" or hud.age<0.12: return
	if run.pick(i):
		_set_mode("play")
		world.sync(0.0)

func _action(action: String):
	if action.begins_with("pick"):
		_select(int(action.right(1)))
		return
	match action:
		"play": start()
		"pause": _set_mode("pause")
		"resume": _set_mode("play")
		"restart":
			if hud.age>=0.2: start()

func _keyboard(key: int):
	match key:
		KEY_F11:
			var window := get_window()
			window.mode = Window.MODE_WINDOWED if window.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			return
		KEY_M:
			audio.toggle()
			hud.muted = audio.muted
			hud.volume_notice = hud.clock
			return
	match mode:
		"title":
			if key in ENTER_KEYS or key in MOVEMENT_KEYS: start()
			elif key == KEY_ESCAPE: get_tree().quit()
		"play":
			if key == KEY_ESCAPE or key == KEY_P: _set_mode("pause")
		"choose":
			if key in NUMBER_KEYS:
				_select(NUMBER_KEYS.find(key)%3)
			elif key in ENTER_KEYS:
				_select(hud.focus)
			elif key in [KEY_LEFT,KEY_RIGHT]:
				hud.focus = posmod(hud.focus + (-1 if key==KEY_LEFT else 1),3)
		"pause":
			if key==KEY_T: _title()
			elif key==KEY_R: start()
			elif key in [KEY_ESCAPE,KEY_P] or key in ENTER_KEYS: _set_mode("play")
		"result":
			if key==KEY_T or key==KEY_ESCAPE: _title()
			elif (key==KEY_R or key in ENTER_KEYS) and hud.age>=0.2: start()

func _input(event: InputEvent):
	if event is InputEventKey:
		if not event.pressed or event.echo or event.alt_pressed or event.ctrl_pressed or event.meta_pressed: return
		var physical: int = event.physical_keycode
		_keyboard(physical if physical in MOVEMENT_KEYS or event.keycode==KEY_NONE else event.keycode)
	elif event is InputEventMouseMotion:
		pointer = event.position
		hud.hover(pointer)
		Input.set_default_cursor_shape(Input.CURSOR_ARROW if hud.hot.is_empty() else Input.CURSOR_POINTING_HAND)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		pointer = event.position
		drag = false
		if event.pressed:
			var action := hud.action_at(pointer)
			if action != "": _action(action)
			elif mode=="play": drag = true
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_A: _keyboard(KEY_ENTER)
			JOY_BUTTON_START: _keyboard(KEY_ENTER if mode=="title" else KEY_P)
			JOY_BUTTON_DPAD_LEFT: _keyboard(KEY_LEFT)
			JOY_BUTTON_DPAD_RIGHT: _keyboard(KEY_RIGHT)
			JOY_BUTTON_B:
				if mode in ["pause","result"]: _keyboard(KEY_ESCAPE)

func _axis(neg: Key, pos: Key, arrow_neg: Key, arrow_pos: Key) -> int:
	return int(Input.is_physical_key_pressed(pos) or Input.is_key_pressed(arrow_pos)) - int(Input.is_physical_key_pressed(neg) or Input.is_key_pressed(arrow_neg))

func intent() -> Vector2:
	var dir := Vector2(_axis(KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT), _axis(KEY_W,KEY_S,KEY_UP,KEY_DOWN))
	if not dir.is_zero_approx(): return dir.normalized()
	if drag:
		var delta := world.screen_to_world(pointer) - run.centipede.head
		return (delta/36.0).limit_length() if delta.length() > 9.0 else Vector2.ZERO
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var pad := pads[0]
		var stick := Vector2(Input.get_joy_axis(pad,JOY_AXIS_LEFT_X),Input.get_joy_axis(pad,JOY_AXIS_LEFT_Y))
		if stick.length()>0.21: return stick.limit_length()
		dir = Vector2(int(Input.is_joy_button_pressed(pad,JOY_BUTTON_DPAD_RIGHT))-int(Input.is_joy_button_pressed(pad,JOY_BUTTON_DPAD_LEFT)),int(Input.is_joy_button_pressed(pad,JOY_BUTTON_DPAD_DOWN))-int(Input.is_joy_button_pressed(pad,JOY_BUTTON_DPAD_UP)))
	return dir.limit_length()

func simulate(dt: float, direction: Vector2):
	if mode!="play": return
	accumulator += minf(dt,0.25)
	var advanced := 0.0
	while accumulator+1.0e-9>=STEP and mode=="play":
		accumulator -= STEP
		run.step(STEP, direction)
		advanced += STEP
	if advanced>0.0:
		world.sync(advanced)

func _process(dt: float):
	hud.advance(dt)
	if mode=="play": simulate(dt,intent())
