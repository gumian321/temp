extends Node
## Short, interruptible print-like reveals. Nothing ticks after an animation ends.
const PAPER = Color("e8e4d8")
const ACCENT = Color("e95279")
var screen_id = ""
var targets: Array = []
var tagged_only := false

static func tag(control: Control, order: float = 0, offset: Vector2 = Vector2(0, 14), duration: float = .42):
	control.set_meta(&"ui_motion_entry", {"order": order, "offset": offset, "duration": duration})
	return control

static func skip(control: Control):
	control.set_meta(&"ui_motion_skip", true)

static func mount(reference: WeakRef, id: String, only_tagged := false):
	var page = reference.get_ref()
	if not page is Control or not page.is_inside_tree() or page.is_queued_for_deletion(): return
	if page.has_meta(&"ui_screen_motion"): return
	var motion = load("res://scripts/ui_motion.gd").new()
	motion.name = "UIScreenMotion"; motion.screen_id = id
	motion.tagged_only = only_tagged
	page.set_meta(&"ui_screen_motion", motion); page.add_child(motion)
	# Layout callbacks and Container sorting get the first deferred pass.
	motion.start.call_deferred(page)

func start(page: Control):
	if not page.is_inside_tree() or page.is_queued_for_deletion(): return
	collect(page)
	for i in targets.size():
		var item: Dictionary = targets[i]
		var control: Control = item.control
		var spec: Dictionary = control.get_meta(&"ui_motion_entry", {})
		var height = maxf(page.get_viewport_rect().size.y, 1)
		var delay = float(spec.get("order", clampf(control.get_global_rect().position.y / height, 0, 1) * 3)) * .055
		var offset: Vector2 = spec.get("offset", Vector2(0, 10))
		# Fitting roots, graph pan, live HUDs and Container-managed positions
		# remain owned by their layout/input code throughout the reveal.
		if item.surface or control.get_parent() is Container: offset = Vector2.ZERO
		reveal(control, delay, offset, float(spec.get("duration", .36)), item.surface)
	page.set_meta(&"ui_motion_target_count", targets.size())

func collect(node: Node):
	if node is Control:
		if not node.is_visible_in_tree() or node.has_meta(&"ui_motion_skip"): return
		var decorative: bool = node.mouse_filter == Control.MOUSE_FILTER_IGNORE and not node is BaseButton
		if node.has_meta(&"ui_motion_entry") and (not tagged_only or decorative):
			targets.append({"control": node, "surface": false}); return
		if not tagged_only:
			if node is BaseButton or node is Label or node is RichTextLabel or node is TextureRect or node is Range or node is VideoStreamPlayer or node is ScrollContainer or node is GridContainer:
				targets.append({"control": node, "surface": false}); return
			if node is Panel or node is PanelContainer:
				targets.append({"control": node, "surface": true})
			if node is ColorRect and (node.size.x <= 3 or node.size.y <= 3):
				rule_reveal(node); return
	for child in node.get_children(): collect(child)

static func animation(control: Node) -> Tween:
	var tween = control.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_ignore_time_scale(true)
	return tween

static func fade(item: CanvasItem, duration: float = .22):
	var previous = item.get_meta(&"ui_fade_tween") if item.has_meta(&"ui_fade_tween") else null
	if is_instance_valid(previous): previous.kill()
	item.modulate.a = .25
	var tween = animation(item)
	tween.tween_property(item,"modulate:a",1.0,duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	item.set_meta(&"ui_fade_tween",tween)

static func reveal(control: Control, delay: float = 0, offset: Vector2 = Vector2(0, 12), duration: float = .32, surface: bool = false) -> Tween:
	var property = "self_modulate:a" if surface else "modulate:a"
	var state_key = &"ui_surface_reveal" if surface else &"ui_reveal_state"
	var previous: Dictionary = control.get_meta(state_key, {})
	if not previous.is_empty() and is_instance_valid(previous.tween) and previous.tween.is_running():
		previous.tween.kill()
		if previous.moved: control.position = previous.position
		control.set_indexed(NodePath(previous.property), previous.alpha)
	var at = control.position
	var alpha: float = control.get_indexed(NodePath(property))
	var moved = not offset.is_zero_approx()
	control.set_indexed(NodePath(property), 0.0)
	if moved: control.position = at + offset
	var tween = animation(control).set_parallel(true)
	tween.tween_property(control, property, alpha, minf(duration, .28)).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if moved: tween.tween_property(control, "position", at, duration).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	control.set_meta(state_key, {"tween": tween, "position": at, "alpha": alpha, "property": property, "moved": moved})
	return tween

static func finish(control: Control):
	for key in [&"ui_reveal_state", &"ui_surface_reveal"]:
		var state: Dictionary = control.get_meta(key, {})
		if state.is_empty() or not is_instance_valid(state.tween) or not state.tween.is_running(): continue
		state.tween.kill()
		if state.moved: control.position = state.position
		control.set_indexed(NodePath(state.property), state.alpha)

static func rule_reveal(line: Control, delay: float = .03):
	if line.has_meta(&"ui_rule_tween"): return
	var original = line.scale
	var axis = "scale:x" if line.size.x > line.size.y else "scale:y"
	line.set_indexed(NodePath(axis), 0.0)
	var tween = animation(line)
	tween.tween_property(line, axis, original.x if line.size.x > line.size.y else original.y, .58).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	line.set_meta(&"ui_rule_tween", tween)

static func count(label: Label, value: int, prefix: String = "", delay: float = .24, duration: float = .8):
	# Keep the exact semantic value on the production Label throughout.
	label.text = prefix + str(value)
	label.set_meta(&"ui_count_target", value)
	var display = Label.new(); display.name = "AnimatedValue"
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.set_meta(&"ui_motion_skip", true); display.set_meta(&"game_ui", true)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	display.horizontal_alignment = label.horizontal_alignment; display.vertical_alignment = label.vertical_alignment
	display.add_theme_font_size_override("font_size", label.get_theme_font_size("font_size"))
	display.add_theme_color_override("font_color", label.get_theme_color("font_color"))
	display.text = prefix + "0"; label.visible_characters = 0; label.add_child(display)
	var tween = animation(display)
	tween.tween_method(func(amount: float): display.text = prefix + str(roundi(amount)), 0.0, float(value), duration).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): label.visible_characters = -1; display.queue_free())

static func bind_button(reference: WeakRef):
	var button = reference.get_ref()
	if not button is BaseButton or not button.is_inside_tree() or button.is_queued_for_deletion() or button.has_meta(&"ui_interaction"): return
	var effect = Interaction.new()
	effect.name = "UIInteraction"; effect.button = button
	effect.set_meta(&"game_ui", true); effect.set_meta(&"ui_motion_skip", true)
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.set_meta(&"ui_interaction", effect); button.add_child(effect)
	if effect.has_printed_skin() and not button.has_meta(&"convoy_workshop") and not button.has_meta(&"mine_popup_focus"):
		# The artwork already defines its contour. A native rectangular focus box
		# would add an unrelated frame around its transparent corners.
		button.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
		button.add_theme_color_override("font_focus_color", ACCENT)

class Interaction extends Control:
	static var immediate=OS.has_feature("web") or OS.get_environment("RBPEW_COMPACT_CANVAS")=="1"
	var button: BaseButton
	var over = false
	var focus = false
	var hover = 0.0:
		set(value): hover = value; queue_redraw()
	var pressure = 0.0:
		set(value): pressure = value; queue_redraw()
	var hover_tween: Tween
	var press_tween: Tween
	var was_disabled = false
	func has_printed_skin()->bool:
		if not button is Button:return false
		for state in ["normal","hover","pressed","hover_pressed"]:
			if button.get_theme_stylebox(state) is StyleBoxTexture:return true
		return false
	func _ready():
		button.mouse_entered.connect(func(): over = true; refresh())
		button.mouse_exited.connect(func(): over = false; refresh())
		button.focus_entered.connect(func(): focus = true; refresh())
		button.focus_exited.connect(func(): focus = false; refresh())
		button.button_down.connect(func(): press(1.0))
		button.button_up.connect(func(): press(0.0))
		button.visibility_changed.connect(func():
			if not button.is_visible_in_tree(): over = false; focus = false; reset()
			else: focus = button.has_focus(); refresh())
		was_disabled = button.disabled; button.draw.connect(sync_disabled)
		resized.connect(queue_redraw)
		focus = button.has_focus(); over = button.get_rect().has_point(button.get_parent().get_local_mouse_position()) if button.get_parent() is Control else false
		refresh()
	func reset():
		if is_instance_valid(hover_tween): hover_tween.kill()
		if is_instance_valid(press_tween): press_tween.kill()
		hover = 0; pressure = 0
	func sync_disabled():
		if was_disabled == button.disabled: return
		was_disabled = button.disabled
		if was_disabled: reset()
		else: focus = button.has_focus(); refresh()
	func refresh():
		if is_instance_valid(hover_tween): hover_tween.kill()
		if button.disabled: hover = 0; pressure = 0; return
		var goal = 1.0 if over or focus else 0.0
		if is_equal_approx(hover, goal): return
		if immediate: hover=goal; return
		hover_tween = create_tween()
		hover_tween.set_ignore_time_scale(true)
		hover_tween.tween_property(self, "hover", goal, .2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	func press(value: float):
		if is_instance_valid(press_tween): press_tween.kill()
		if immediate: pressure=value; return
		press_tween = create_tween()
		press_tween.set_ignore_time_scale(true)
		press_tween.tween_property(self, "pressure", value, .07 if value > 0 else .24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	func _draw():
		if not is_instance_valid(button) or button.disabled or has_printed_skin(): return
		var span=minf(40,maxf(0,size.x-24))
		var start=Vector2((size.x-span)*.5,size.y-5)
		if hover > .001:draw_line(start,start+Vector2(span*hover,0),Color(ACCENT,.9*hover),2,true)
		if pressure > .001:draw_line(start,start+Vector2(span,0),Color(PAPER,.85*pressure),3,true)
