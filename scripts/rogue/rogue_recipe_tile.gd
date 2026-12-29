extends Control

const Gear = preload("res://scripts/rogue/rogue_gear_art.gd")
const Guide = preload("res://scripts/field_guide.gd")
const UI = preload("res://scripts/game_ui.gd")
const Run = preload("res://scripts/rogue/rogue_run.gd")
const Link = Run.LinkRequirement

var db
var pair: Array
var ranks: Vector2i
var condition: int
var linked: bool
var partner_in_tray: bool
var action_button: Button

const ACTION_BOUNDS = Rect2(264, 84, 102, 29)

func setup(source, recipe: Dictionary, parts: Array, levels: Vector2i, state: int, active: bool, in_tray: bool, element: String,
		minimum_rank: int = Run.LINK_MIN_RANK, names: Array = []):
	db = source
	pair = parts
	ranks = levels
	condition = state
	linked = active
	partner_in_tray = in_tray
	custom_minimum_size = Vector2(0, 119)
	mouse_filter = MOUSE_FILTER_PASS
	var title = ExpeditionText.text(recipe.title) if element.is_empty() else ExpeditionText.text("%s系 · %s") % [element, ExpeditionText.text(recipe.title)]
	Guide.label(self, title, Rect2(15, 2, 351, 29), 16, Gear.PAPER)
	requirement_label("LinkAdjacency", ExpeditionText.text("挂点相邻"), condition in [Link.RANK, Link.READY], 34)
	if minimum_rank > 1:
		requirement_label("LinkRank", ExpeditionText.text("任一节达到 %d 阶") % minimum_rank,
			maxi(ranks.x, ranks.y) >= minimum_rank, 60)
	if names.is_empty(): names = [Gear.Catalog.name_of(pair[0]), Gear.Catalog.name_of(pair[1])]
	db.bind_gear_text(self, &"tooltip_text", "%s + %s\n%s" % [names[0], names[1], ExpeditionText.text(recipe.effect)])
	resized.connect(queue_redraw)

func requirement_label(id: String, caption: String, met: bool, y: float):
	var row = Guide.label(self, caption, Rect2(180, y, 186, 25), 15, Gear.GREEN if met else UI.MUTED)
	row.name = id

func action(key: String, activate: Callable, fuse: Callable):
	if fuse.is_valid():
		action_button = create_button("ChangeFusion", ExpeditionText.text("二合"), fuse, ExpeditionText.text("合并两节体节"))
	elif condition == Link.READY and not linked:
		action_button = create_button("Activate_" + key, ExpeditionText.text("启用联动"), activate, ExpeditionText.text("启用这组技能联动"))

func create_button(id: String, caption: String, callback: Callable, tip: String) -> Button:
	var button = Button.new()
	button.name = id
	button.text = caption
	button.flat = true
	button.accessibility_name = tip
	for style in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	button.position = ACTION_BOUNDS.position
	button.size = ACTION_BOUNDS.size
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.tooltip_text = tip
	button.add_theme_stylebox_override("focus", UI.focus_style())
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Gear.GREEN)
	button.pressed.connect(callback)
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	add_child(button)
	UI.Motion.skip(button)
	return button

func _draw():
	if db == null: return
	var border = Color(Gear.GREEN, .60) if linked else Color(Gear.FAINT, .62)
	Gear.frame(self, Rect2(Vector2.ZERO, size), border, Color("222c24") if linked else Color("20221e"))
	var first = Vector2(44, 58)
	var second = Vector2(150, 58)
	var bridge = first.lerp(second, .5)
	draw_line(first + Vector2(23, 0), second - Vector2(23, 0), Gear.GREEN if linked else Color(Gear.FAINT, .62), 3 if linked else 1, true)
	paint_slot(first, pair[0], ranks.x, ranks.x == 0)
	paint_slot(second, pair[1], ranks.y, ranks.y == 0)
	if linked:
		draw_circle(bridge, 5, Gear.GREEN, true, -1, true)
	else:
		match condition:
			Link.MISSING_PART:
				if partner_in_tray: Gear.arrow(self, bridge + Vector2(0, 11), bridge - Vector2(0, 10), Gear.BRASS, 2.0)
				else:
					draw_line(bridge + Vector2(-6, 0), bridge + Vector2(6, 0), Gear.FAINT, 2, true)
					draw_line(bridge + Vector2(0, -6), bridge + Vector2(0, 6), Gear.FAINT, 2, true)
			Link.ADJACENCY:
				Gear.arrow(self, bridge - Vector2(23, 0), bridge - Vector2(5, 0), Gear.BRASS, 2.2)
				Gear.arrow(self, bridge + Vector2(23, 0), bridge + Vector2(5, 0), Gear.BRASS, 2.2)
			Link.RANK:
				for offset in [Vector2(0, 4), Vector2(0, -5)]:
					draw_polyline(PackedVector2Array([bridge + offset + Vector2(-7, 4), bridge + offset - Vector2(0, 3),
						bridge + offset + Vector2(7, 4)]), Gear.BRASS, 2.5, true)
	if is_instance_valid(action_button):
		var glow = Gear.GREEN if action_button.is_hovered() else Color(Gear.GREEN, .55)
		Gear.frame(self, action_button.get_rect(), glow, Color("2d392a"))

func paint_slot(at: Vector2, id: String, rank: int, missing: bool):
	var color = Gear.tint(id).lerp(Gear.PAPER, .35)
	var rim = (Gear.BRASS if partner_in_tray else Gear.FAINT) if missing else color
	Gear.frame(self, Rect2(at - Vector2.ONE * 23, Vector2.ONE * 46), rim)
	var opacity = (.62 if partner_in_tray else .28) if missing else 1.0
	Gear.emblem(self, Gear.texture(db, id), at, 38.0, Color(1, 1, 1, opacity))
	Gear.rank_badge(self, at + Vector2(0, 25), rank, rim, 14)
