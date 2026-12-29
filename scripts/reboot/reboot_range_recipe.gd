extends HBoxContainer
## 试验场共用的蜕变说明。等级是蜕变的最低要求，实际试招等级由等级按钮显示。
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Icons = preload("res://scripts/reboot/reboot_skill_icons.gd")
const UI = preload("res://scripts/game_ui.gd")
const Guide = preload("res://scripts/field_guide.gd")
const GOLD := Color("f0c474")
const MINT := Color("98dfbd")

var glyphs: Array[TextureRect] = []
var captions: Array[Label] = []
var weapon_id := ""

func _init(compact := false):
	name = "EvolutionRecipe"
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(392, 72) if compact else Vector2(624, 48)
	alignment = BoxContainer.ALIGNMENT_CENTER if compact else BoxContainer.ALIGNMENT_BEGIN
	add_theme_constant_override("separation", 8 if compact else 10)
	if not compact:
		_text(self, "蜕变条件", 16, GOLD)
	for i in 3:
		if i > 0:
			_text(self, "+" if i == 1 else "→", 21, Guide.MUTED if i == 1 else GOLD)
		var line := HBoxContainer.new()
		line.mouse_filter = MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 6)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		var group: Container = line
		if compact:
			# 挂载页右侧空间比较窄，把名字移到图标下方。
			group = VBoxContainer.new()
			group.mouse_filter = MOUSE_FILTER_IGNORE
			group.custom_minimum_size.x = 104
			group.add_theme_constant_override("separation", 2)
			group.add_child(line)
		add_child(group)
		var extent := 38 if compact else 40
		var image := Icons.view(null, extent)
		image.custom_minimum_size = image.size
		image.size_flags_vertical = SIZE_SHRINK_CENTER
		image.mouse_filter = MOUSE_FILTER_PASS
		line.add_child(image)
		glyphs.append(image)
		var caption := _text(group, "", 15 if compact else 17, GOLD if i == 2 else Guide.PAPER)
		captions.append(caption)
		if i < 2:
			var level := _text(line, "Lv.%d" % Catalog.MAX_WEAPON_LEVEL if i == 0 else "Lv.1", 14, MINT)
			level.add_theme_stylebox_override("normal", UI.flat_style(Color(MINT, 0.09), Color(MINT, 0.24), 3, 3))

func _text(parent: Control, value: String, px: int, tint: Color) -> Label:
	var label := UI.label(parent, value, Vector2.ZERO, px, tint)
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label

func show_weapon(id: String):
	visible = not id.is_empty()
	if not visible or id == weapon_id:
		return
	weapon_id = id
	var info := Catalog.weapon_info(id)
	var passive := Catalog.passive_info(info.evolve_passive)
	var evo := Catalog.evolution_info(info.evolve_id)
	var ids := [id, info.evolve_passive, info.evolve_id]
	var entries := [info, passive, evo]
	for i in 3:
		glyphs[i].texture = Icons.texture(ids[i])
		captions[i].text = entries[i].name
		glyphs[i].tooltip_text = str(entries[i].desc).trim_prefix("【蜕变超武】")
	# 部分新武器也复用了其他系的被动，这里只给出效果和所需等级。
	glyphs[1].tooltip_text = "%s  Lv.1 即可\n%s" % [passive.name, str(passive.desc).get_slice("（", 0)]
