extends PanelContainer
## 三选一卡片下半部。武器显示本次升级前后与所需被动，被动反查所有真实配方。
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Guide = preload("res://scripts/field_guide.gd")
const UI = preload("res://scripts/game_ui.gd")
const Icons = preload("res://scripts/reboot/reboot_skill_icons.gd")
const GOLD := Color("f0c474")
const MINT := Color("98dfbd")
const SOFT := Color("c6c9c0")

var rows := VBoxContainer.new()

func _init(card: Dictionary, cent):
	name = "EvolutionGuide"
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 166
	var guide: Dictionary = card.guide
	var tint := GOLD if guide.ready else MINT
	add_theme_stylebox_override("panel", UI.flat_style(Color("161815"), Color(tint, 0.5 if guide.ready else 0.16), 5, 10))
	rows.mouse_filter = MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 4)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(rows)
	if card.kind == "active":
		_active(card)
	elif guide.routes.is_empty():
		_support(card, cent)
	elif card.kind == "passive":
		_passive(guide, cent)
	else:
		_weapon(card, cent)

func _line() -> HBoxContainer:
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 6)
	rows.add_child(line)
	return line

func _label(line: Control, value: String, color: Color, px := 15, expand := false) -> Label:
	var label := UI.label(line, value, Vector2.ZERO, px, color)
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	if expand:
		label.size_flags_horizontal = SIZE_EXPAND_FILL
	return label

func _icon(line: Control, id: String, extent: int):
	var img := Icons.view(Icons.texture(id), extent)
	img.custom_minimum_size = img.size
	img.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(img)

func _weapon(card: Dictionary, cent):
	var route: Dictionary = card.guide.routes[0]
	var evo := Catalog.evolution_info(route.evo)
	var weapon := Catalog.weapon_info(route.weapon)
	var passive := Catalog.passive_info(route.passive)
	var has_passive: bool = cent.passives.has(route.passive)
	var line := _line()
	_icon(line, route.evo, 34)
	_label(line, "蜕变 · " + str(evo.name), GOLD, 18, true)
	if card.kind == "evolve":
		_label(line, "已解锁", MINT)
	else:
		var effect := _label(rows, str(evo.desc).trim_prefix("【蜕变超武】"), SOFT, 14)
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line = _line()
	_icon(line, route.weapon, 24)
	_label(line, weapon.name, Guide.PAPER, 15, true)
	var progress := "%d / %d 级" % [route.level, Catalog.MAX_WEAPON_LEVEL]
	if card.kind == "weapon":
		var next := int(route.level) + 1
		var prefix := "" if cent.auto_assembly else ("叠加后 " if route.level > 0 else "挂载后 ")
		progress = prefix + "%d → %d / %d 级" % [route.level, next, Catalog.MAX_WEAPON_LEVEL]
	_label(line, progress, MINT if card.guide.ready else SOFT)
	line = _line()
	_icon(line, route.passive, 24)
	_label(line, passive.name, Guide.PAPER, 15, true)
	var status := "已持有" if has_passive else "缺少 · 需 1 级"
	if not has_passive and cent.passives.size() >= Catalog.MAX_PASSIVES:
		status = "缺少 · 已满槽"
	_label(line, status, MINT if has_passive else Color("ffab8c"))

func _passive(guide: Dictionary, cent):
	var owned: bool = cent.passives.has(guide.routes[0].passive)
	var top := _line()
	_label(top, "可催化的蜕变", GOLD, 16, true)
	_label(top, "已持有" if owned else "本次获得", MINT, 14)
	for route in guide.routes:
		var line := _line()
		var col := MINT if route.level > 0 else Guide.MUTED
		_icon(line, route.weapon, 23)
		_label(line, Catalog.weapon_info(route.weapon).name, col, 14, true)
		var status := "已蜕变" if route.evolved else "未挂载"
		_label(line, "%d / %d 级" % [route.level, Catalog.MAX_WEAPON_LEVEL] if route.level > 0 else status, col, 14)
		_label(line, "→", col)
		_icon(line, route.evo, 23)
		_label(line, Catalog.evolution_info(route.evo).name, GOLD if route.level > 0 else SOFT, 14)

func _active(card: Dictionary):
	_label(rows, "%s · 右键  %d → %d 级" % [Catalog.weapon_info(card.id).name, card.rank, card.rank + 1], GOLD, 16)
	_stat("基础威力", card.before.damage, card.after.damage - card.before.damage)
	_stat("独立冷却", card.before.cooldown, card.after.cooldown - card.before.cooldown, "秒")
	_label(rows, card.guide.hint, GOLD if card.rank == 2 else SOFT, 14)

func _support(card: Dictionary, cent):
	_label(rows, "本次收益", GOLD, 17)
	var stats: Dictionary = cent.stats
	match card.id:
		"magnet_feelers":
			_stat("吸附半径", stats.magnet, 55.0)
			_stat("经验获取", stats.xp_gain * 100.0, 10.0, "%")
		"swift_legs":
			_stat("移动速度", stats.speed, 285.0 * 0.09)
			_stat("冲刺恢复速度", stats.dash_rate * 100.0, 14.0, "%")
		"molt_heart":
			_stat("每秒回血", stats.regen, 2.2)
			_stat("盘绕充能", stats.coil_rate * 100.0, 22.0, "%")
		"nectar":
			_stat("生命", cent.hp, minf(cent.max_hp - cent.hp, cent.max_hp * 0.45))
			_label(rows, "额外获得 25 铜币", SOFT)

func _stat(title: String, old: float, change: float, unit := ""):
	var line := _line()
	_label(line, title, SOFT, 15, true)
	_label(line, "%s%s  →  %s%s" % [snappedf(old, 0.01), unit, snappedf(old + change, 0.01), unit], MINT, 16)
