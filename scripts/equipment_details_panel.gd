extends PanelContainer
const UI=preload("res://scripts/game_ui.gd")

var status_only = false
var image: TextureRect
var title: Label
var role: Label
var condition: Label
var current_rank: Label
var element: Label
var stats: Label
var description: Label

func _ready():
	theme = UI.theme()
	UI.protect(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UI.flat_style(Color("191b18"), Color(UI.MUTED,.45), 0, 16))
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 22)
	add_child(row)
	if status_only:
		condition = add_label(row, 20, 284)
		current_rank = add_label(row, 20, 220)
		element = add_label(row, 20, 100)
		element.hide()
		return
	image = TextureRect.new()
	image.custom_minimum_size = Vector2(92, 82)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(image)
	var heading := VBoxContainer.new()
	heading.size_flags_vertical = SIZE_SHRINK_CENTER
	heading.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(heading)
	title = add_label(heading, 23, 248)
	role = add_label(heading, 16, 248)
	condition = add_label(heading, 16, 248)
	stats = add_label(row, 17, 288)
	var explanation := VBoxContainer.new()
	explanation.size_flags_horizontal = SIZE_EXPAND_FILL
	explanation.size_flags_vertical = SIZE_SHRINK_CENTER
	explanation.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(explanation)
	description = add_label(explanation, 18, 0)
	hide()

func present(info: Dictionary):
	if status_only:
		condition.text = ExpeditionText.text("被动已生效") if info.get("passive", false) else ExpeditionText.text("当前耐久 %s") % info.get("durability", "—/—")
		if info.get("passive", false) and info.get("pending", false): condition.text = ExpeditionText.text("待装被动")
		current_rank.text = info.get("rank_text", ExpeditionText.text("%s %s 阶") % [info.get("rank_prefix", ExpeditionText.text("当前")), str(info.get("tier", "—"))])
		element.text = info.get("element", "")
		element.visible = not element.text.is_empty()
		if element.visible: element.add_theme_color_override("font_color", info.element_color)
		return
	visible = not info.is_empty()
	if not visible:
		return
	image.texture = info.texture
	title.text = info.title
	role.text = info.role
	role.add_theme_color_override("font_color", info.role_color)
	var tier = int(info.get("tier", 1))
	var detail: String = info.get("condition", ExpeditionText.text("%d 阶   ·   甲壳 %s") % [tier, info.get("health", "—")])
	var durability: String = info.get("durability", "")
	if not durability.is_empty(): detail = durability + "  ·  " + detail
	condition.text = detail
	stats.text = info.get("stats", "")
	if tier > 1 and not info.has("condition"):
		if not stats.text.is_empty():
			stats.text += "\n"
		stats.text += ExpeditionText.text("合成攻击 ×%.2f") % pow(2.2, tier - 1)
	stats.visible = not stats.text.is_empty()
	description.text = info.description

func add_label(parent: Control, font_size: int, width: float) -> Label:
	var label := Label.new()
	label.custom_minimum_size = Vector2(width, 0)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
