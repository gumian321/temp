extends RefCounted

const Guide := preload("res://scripts/field_guide.gd")
const UI := preload("res://scripts/game_ui.gd")
const Chrome := preload("res://scripts/open_mine/mine_field_chrome.gd")
const SHEET := Color("#191b19")
const INSET := Color("#20221f")
const EDGE := Color("#383b36")
const GOLD := Color("#e8c388")
const JADE := Color("#9cd9bd")
const DIM := Guide.MUTED

class Seal extends Control:
	var art: Texture2D
	var ink := GOLD
	var locked := false

	func _draw():
		var center := size * .5
		var span := minf(size.x, size.y)
		var sprite: Texture2D = Chrome.texture("lock") if locked else art
		if sprite != null:
			var side := Vector2(sprite.get_size())
			side *= span * (.34 if locked else .82) / maxf(side.x,side.y)
			draw_texture_rect(sprite, Rect2(center - side * .5,side),false,DIM if locked else Color.WHITE)
		else:
			var tip := Vector2(0, span * .11)
			draw_colored_polygon(PackedVector2Array([center-tip,center+tip.orthogonal(),center+tip,center-tip.orthogonal()]), ink)

static func surface(parent: Control, rect: Rect2, edge := EDGE, fill := SHEET) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",UI.flat_style(fill,edge if edge == EDGE else Color(edge,.58),0))
	parent.add_child(panel)
	return panel

static func label(parent: Control, value: String, area: Rect2, px: int, ink := Guide.PAPER, wrap := false) -> Label:
	var node := Guide.label(parent, value, area, px, ink)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		node.clip_text = false
		node.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return node

static func button(parent: Control, value: String, area: Rect2, action: Callable, primary := false, px := 22) -> Button:
	var node := Guide.button(parent, value, area, action, false, px)
	style_button(node, primary)
	return node

static func style_button(node: Button, primary := false, tile := false):
	node.set_meta(&"mine_popup_focus", true)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var active: bool = state in ["hover", "pressed", "hover_pressed"]
		var box: StyleBox
		if tile:
			var fill := INSET if active or primary else SHEET
			box = UI.flat_style(fill,Guide.ACCENT if active or primary else EDGE,0)
		elif primary and state != "disabled":
			box = Guide.Print.skin("alert" if active else "rail",24)
			box.content_margin_top = 4
			box.content_margin_bottom = 4
		else:
			var line := Guide.skin(active)
			line.content_margin_left = 12
			line.content_margin_right = 12
			if state == "disabled": line.bg_color = SHEET
			box = line
		node.add_theme_stylebox_override(state, box)
	node.add_theme_stylebox_override("focus",Guide.focus_skin())
	node.add_theme_color_override("font_disabled_color",DIM)
	node.add_theme_color_override("font_color", Guide.PAPER)
	node.add_theme_color_override("font_hover_color",Color.WHITE)
	node.add_theme_color_override("font_focus_color",Guide.PAPER)
	node.add_theme_color_override("font_pressed_color",Color.WHITE)
	node.clip_text = true
	node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

static func rail(parent: Control, area: Rect2, ink := GOLD, animated := false):
	var line := ColorRect.new()
	line.position = area.position + Vector2(0,area.size.y * .5)
	line.size = Vector2(area.size.x,1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.color = Color(ink,.34)
	parent.add_child(line)
	if animated: UI.Motion.tag(line, .75, Vector2.ZERO, .23)

static func seal(parent: Control, area: Rect2, art: Texture2D, ink := GOLD, locked := false) -> Seal:
	var tile := Seal.new()
	tile.position = area.position
	tile.size = area.size
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tile.art = art
	tile.ink = ink
	tile.locked = locked
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tile)
	return tile
