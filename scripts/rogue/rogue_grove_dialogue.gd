extends ColorRect

const Guide = preload("res://scripts/field_guide.gd")
const UI = preload("res://scripts/game_ui.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const PORTRAIT = preload("res://assets/ui_field/grove_operator.png")
const GOLD = Color("ffd27c")

var game
var card: Panel
var speaker: Label
var line: Label
var portrait: TextureRect
var equip: Button
var later: Button
var reading = 0.0
var pad_prompt = false

func setup(owner_game):
	game = owner_game
	UI.Motion.skip(self)
	color = Color(.035, .047, .045, .47)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = Panel.new()
	card.size = Vector2(346, 130)
	card.add_theme_stylebox_override("panel", UI.flat_style(Color("212724"), Color("807860"), 7))
	add_child(card)
	speaker = Guide.label(card, ExpeditionText.text("我"), Rect2(26, 16, 294, 29), 18, GOLD)
	line = Guide.label(card, ExpeditionText.text("怎么这么硬？"), Rect2(16, 48, 314, 59), 30)
	speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resized.connect(_center_card)
	_center_card()

func _center_card():
	var fit = minf(1.0, minf((size.x - 24.0) / card.size.x, (size.y - 24.0) / card.size.y))
	card.scale = Vector2.ONE * maxf(.1, fit)
	card.position = (size - card.size * card.scale) * .5

func _process(dt: float):
	reading += dt
	if reading >= 1.65: _show_operator()

func _show_operator():
	if portrait != null: return
	set_process(false)
	card.size = Vector2(820, 278)
	_center_card()
	portrait = TextureRect.new()
	portrait.texture = PORTRAIT
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.position = Vector2(5, 8)
	portrait.size = Vector2(224, 228)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(portrait)
	UI.Motion.reveal(portrait, 0.0, Vector2(-14, 0), .22)
	Guide.rule(card, Rect2(230, 20, 2, 200), Color("6f7565"))
	speaker.text = ExpeditionText.text("巢穴通讯员")
	speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	speaker.position = Vector2(253, 20)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	line.add_theme_font_size_override("font_size", 20)
	line.position = Vector2(253, 61)
	line.size = Vector2(535, 146)
	equip = Guide.button(card, "", Rect2(253, 212, 314, 48), _open_equipment, true, 22)
	later = Guide.button(card, ExpeditionText.text("继续战斗"), Rect2(588, 212, 198, 48), game.show_game, false, 18)
	_update_key()

func _update_key():
	pad_prompt = game.joy_ui
	var element = Catalog.element_caption(game.run.grove_counter_element())
	line.text = ExpeditionText.text("它披的是%s晶甲。换%s武器，一击就能打碎！") % [Catalog.element_caption(game.run.grove_enemy_element), element]
	line.text += ExpeditionText.text("\n打开装备，把入口拾到的武器装到身上。")
	equip.text = ExpeditionText.text("A　打开装备") if pad_prompt else ExpeditionText.text("E　打开装备")

func _open_equipment():
	game.show_game()
	game.show_build()

func handle_input(event: InputEvent, key: int) -> bool:
	var pad_press = event is InputEventJoypadButton and event.pressed
	if key == KEY_ESCAPE or (pad_press and event.button_index == JOY_BUTTON_B):
		game.show_game()
		return true
	if portrait == null:
		if key in [KEY_SPACE, KEY_ENTER] or (pad_press and event.button_index == JOY_BUTTON_A):
			_show_operator()
			return true
		return false
	if pad_prompt != game.joy_ui: _update_key()
	if event is InputEventKey and event.pressed and not event.is_command_or_control_pressed() and not event.shift_pressed and not event.alt_pressed:
		if key == KEY_E:
			_open_equipment()
			return true
	if pad_press and event.button_index == JOY_BUTTON_A:
		_open_equipment()
		return true
	return false
