extends PanelContainer

const UI = preload("res://scripts/game_ui.gd")
const Gear = preload("res://scripts/rogue/rogue_gear_art.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")

const SCOPES = {
	"carapace": "保护头部和相连体节",
	"haste": "加快头弹和主动武器的攻击频率",
	"critical": "作用于头弹和主动武器",
	"conductor": "强化雷系技能，包括雷步电链",
	"static": "冲刺时触发",
	"hemorrhage": "让刃系攻击附加出血，并强化对流血目标的伤害",
	"infection": "染毒敌虫死亡时触发毒爆",
	"mire": "扩大毒潭，强化减速",
	"mark": "强化虫群对精英和首领的攻击",
	"swarm": "强化猎虫和巢刺",
	"vitality": "强化头部生命",
	"stride": "提高移动速度",
	"magnet": "在头部附近吸附战利品",
	"salve": "拾取生命晶片或修复甲片时生效",
}

var source: Control
var pinned = false
var read_details: Callable
var heading: Label
var body: Label

static func is_passive(id: String) -> bool:
	return Catalog.card(id).get("kind", "") == "passive"

static func details(run, id: String, rank: int, pending: bool = false) -> String:
	if rank <= 0 or not is_passive(id): return ""
	var effect = Catalog.effect(id, rank, run.expedition)
	if id == "magnet" and run.uses_gold(): effect = ExpeditionText.text("金币吸附半径 +%d") % (55 * rank)
	if id == "static": effect = ExpeditionText.text("每次冲刺释放 %d 条电链") % (mini(rank, Catalog.PATTERN_LEVELS) + 1)
	var title = ExpeditionText.text("%s · %d 阶") % [Catalog.name_of(id), rank]
	if pending: title += ExpeditionText.text(" · 待装")
	var scope: String = ExpeditionText.text(SCOPES.get(id, ""))
	if pending: scope = ExpeditionText.text("安装后生效。") + scope
	return "%s\n%s\n%s" % [title, effect, scope]

static func hit_button(parent: Control, node_name: String) -> Button:
	var button = Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	parent.add_child(button)
	return button

func _ready():
	name = "PassiveHint"
	theme = UI.theme()
	add_theme_stylebox_override("panel", UI.flat_style(Color("1b1d19"), Color(Gear.GREEN, .55), 3, 12))
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 40
	UI.Motion.skip(self)
	var column = VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	heading = UI.label(column, "", Vector2.ZERO, 19, Gear.GREEN)
	body = UI.label(column, "", Vector2.ZERO, 16, Gear.PAPER)
	body.custom_minimum_size.x = 272.0
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	resized.connect(_place)
	clear()

func bind_button(button: Button, describe: Callable):
	button.tooltip_text = ""
	button.mouse_entered.connect(_preview.bind(button, describe))
	button.mouse_exited.connect(_leave.bind(button))
	button.pressed.connect(_pin.bind(button, describe))

func _preview(button: Button, describe: Callable):
	if not pinned and not get_viewport().gui_is_dragging(): _show_for(button, describe, false)

func _leave(button: Button):
	if not pinned and source == button: clear()

func _pin(button: Button, describe: Callable):
	if pinned and source == button: clear()
	else: _show_for(button, describe, true)

func _show_for(button: Button, describe: Callable, keep_open: bool):
	source = button
	read_details = describe
	pinned = keep_open
	_update_content()
	if not is_instance_valid(source): return
	show()
	set_process(true)
	_place()

func _update_content():
	var text: String = read_details.call() if read_details.is_valid() else ""
	if text.is_empty():
		clear()
		return
	var parts = text.split("\n", true, 1)
	if heading.text == parts[0] and body.text == parts[1]: return
	heading.text = parts[0]
	body.text = parts[1]
	reset_size()

func clear():
	hide()
	source = null
	read_details = Callable()
	pinned = false
	set_process(false)

func _process(_dt: float):
	if not is_instance_valid(source) or not source.is_visible_in_tree():
		clear()
		return
	_update_content()
	_place()

func _input(event: InputEvent):
	if not pinned or not is_visible_in_tree() or not is_instance_valid(source): return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local: Vector2 = source.get_global_transform_with_canvas().affine_inverse() * event.position
		if not Rect2(Vector2.ZERO, source.size).has_point(local): clear()

func _place():
	if not is_instance_valid(source): return
	var parent = get_parent_control()
	var to_parent = parent.get_global_transform_with_canvas().affine_inverse()
	var anchor: Rect2 = (to_parent * source.get_global_transform_with_canvas()) * Rect2(Vector2.ZERO, source.size)
	var area = parent.size
	var x = anchor.end.x + 10.0
	if x + size.x + 8.0 > area.x: x = anchor.position.x - size.x - 10.0
	position = Vector2(clampf(x, 8.0, maxf(8.0, area.x - size.x - 8.0)),
		clampf(anchor.get_center().y - size.y * .5, 8.0, maxf(8.0, area.y - size.y - 8.0)))
