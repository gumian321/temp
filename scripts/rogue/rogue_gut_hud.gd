extends Control

const Digestion = preload("res://scripts/rogue/rogue_digestion.gd")
const ExpeditionText = preload("res://scripts/rogue/expedition_text.gd")
const UI = preload("res://scripts/game_ui.gd")

const PANEL_HEIGHT := 44.0
const SLOT_SIZE := 18.0
const SLOT_GAP := 4.0

var game
var _state: Dictionary = {}
var _action_text := ""
var _recipe_text := ""
var _shield_text := ""
var _overstuffed := false

func setup(owner_game) -> void:
	game = owner_game
	name = "GutHUD"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 4
	layout_panel()

func layout_panel() -> void:
	if game == null or not is_instance_valid(game.battle_hud) or not is_instance_valid(game.panel): return
	var skill_rect: Rect2 = game.battle_hud.skill_panel_rect()
	var width := minf(296.0, maxf(236.0, skill_rect.size.x + 44.0))
	var panel_size: Vector2 = game.panel.size
	var x := clampf((panel_size.x - width) * 0.5, 16.0, maxf(16.0, panel_size.x - width - 16.0))
	var y := maxf(8.0, skill_rect.position.y - PANEL_HEIGHT - 6.0)
	position = Vector2(x, y)
	size = Vector2(width, PANEL_HEIGHT)
	queue_redraw()

func gut_panel_rect() -> Rect2:
	return Rect2(position, size)

func visible_texts() -> Array[String]:
	var out: Array[String] = []
	if not _action_text.is_empty(): out.append(_action_text)
	if not _recipe_text.is_empty(): out.append(_recipe_text)
	if not _shield_text.is_empty(): out.append(_shield_text)
	return out

func refresh() -> void:
	if game == null or game.run == null or game.run.digestion == null:
		visible = false
		return
	var show_hud: bool = game.screen == "game" and not game.radar_mode and not game.run.base_refit
	visible = show_hud
	if not show_hud: return
	_state = game.run.digestion.hud_state(game.run)
	_overstuffed = bool(_state.get("overstuffed", false))
	var boluses: Array = _state.get("boluses", [])
	var count := boluses.size()
	var key_hint := "RB" if game.joy_ui else ExpeditionText.text("右键")
	if count == 0:
		var cd := float(_state.get("chomp_cooldown", 0.0))
		if cd > 0.05:
			_action_text = "%s %.1fs" % [key_hint, cd]
		else:
			_action_text = ExpeditionText.text("%s 重咬") % key_hint
	elif _overstuffed:
		_action_text = ExpeditionText.text("%s 过载 ×%d") % [key_hint, count]
	else:
		_action_text = ExpeditionText.text("%s 反刍 ×%d") % [key_hint, count]
	var r_title: String = str(_state.get("recipe_title", ""))
	var r_left: float = float(_state.get("recipe_left", 0.0))
	if not r_title.is_empty() and r_left > 0.05:
		_recipe_text = "%s %.1fs" % [r_title, r_left]
	else:
		_recipe_text = ""
	var shield := float(_state.get("temp_shield", 0.0))
	_shield_text = (ExpeditionText.text("护盾 %d") % ceili(shield)) if shield > 0.5 else ""
	queue_redraw()

func _draw() -> void:
	if not visible: return
	var rect := Rect2(Vector2.ZERO, size)
	var bg := Color("241815", 0.92) if _overstuffed else Color("141715", 0.90)
	var border := Color("ff8c52", 0.95) if _overstuffed else Color("4a5449", 0.88)
	draw_rect(rect, bg)
	draw_rect(rect, border, false, 1.6)
	var font := UI.font()
	var boluses: Array = _state.get("boluses", [])
	var capacity: int = int(_state.get("capacity", Digestion.MAX_BOLUSES))
	# 1. Draw the 5 living stomach bolus slots on the left.
	var slot_x := 10.0
	var slot_y := (size.y - SLOT_SIZE) * 0.5 + 4.0
	for i in capacity:
		var cell := Rect2(Vector2(slot_x + float(i) * (SLOT_SIZE + SLOT_GAP), slot_y), Vector2(SLOT_SIZE, SLOT_SIZE))
		draw_rect(cell, Color("1f241f", 0.95))
		draw_rect(cell, Color("444e44", 0.90), false, 1.2)
		if i < boluses.size():
			var bolus: Dictionary = boluses[i]
			var col: Color = bolus.color
			var remain := clampf(1.0 - float(bolus.progress), 0.0, 1.0)
			var fill := Rect2(cell.position + Vector2(2.0, 2.0 + (SLOT_SIZE - 4.0) * (1.0 - remain)),
				Vector2(SLOT_SIZE - 4.0, maxf(2.0, (SLOT_SIZE - 4.0) * remain)))
			draw_rect(fill, Color(col, 0.88))
			draw_rect(cell.grow(-1.0), Color(col.lightened(0.32), 0.92), false, 1.3)
			var mark := _trait_glyph(str(bolus.trait))
			draw_string(font, cell.position + Vector2(4.0, SLOT_SIZE - 4.0), mark, HORIZONTAL_ALIGNMENT_LEFT, SLOT_SIZE, 11, Color("121412"))
	# 2. Draw recent 3-meal recipe pips cleanly above the 5 stomach slots.
	var meals: Array = _state.get("meal_buffer", [])
	var pip_y := 5.0
	for m_idx in Digestion.MAX_MEAL_BUFFER:
		var pip := Rect2(Vector2(10.0 + float(m_idx) * 16.0, pip_y), Vector2(12.0, 4.0))
		var pip_col := Color("333a33", 0.9)
		if m_idx < meals.size():
			pip_col = meals[m_idx].color
		draw_rect(pip, pip_col)
	# 3. Draw active recipe or shield badge in the upper-right / top band.
	if not _recipe_text.is_empty():
		var r_col: Color = _state.get("recipe_color", Color("ffd86b"))
		var r_width := minf(size.x - 74.0, font.get_string_size(_recipe_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 10.0)
		var pill := Rect2(Vector2(64.0, 2.0), Vector2(r_width, 13.0))
		draw_rect(pill, Color("1d1a16", 0.94))
		draw_rect(pill, Color(r_col, 0.88), false, 1.0)
		draw_string(font, pill.position + Vector2(5.0, 10.0), _recipe_text, HORIZONTAL_ALIGNMENT_LEFT, r_width - 8.0, 11, r_col)
	elif not _shield_text.is_empty():
		var s_width := font.get_string_size(_shield_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 10.0
		var s_pill := Rect2(Vector2(64.0, 2.0), Vector2(s_width, 13.0))
		draw_rect(s_pill, Color("242016", 0.94))
		draw_rect(s_pill, Color("f0c670", 0.9), false, 1.0)
		draw_string(font, s_pill.position + Vector2(5.0, 10.0), _shield_text, HORIZONTAL_ALIGNMENT_LEFT, s_width - 8.0, 11, Color("f5d68a"))
	# 4. Draw dynamic RMB / Q action badge on the right side of the panel.
	var action_x := slot_x + float(capacity) * (SLOT_SIZE + SLOT_GAP) + 8.0
	var action_rect := Rect2(Vector2(action_x, 16.0), Vector2(maxf(72.0, size.x - action_x - 8.0), 22.0))
	var loaded := not boluses.is_empty()
	var ready := loaded or float(_state.get("chomp_cooldown", 0.0)) <= 0.05
	var pill_bg := Color("432215", 0.96) if _overstuffed else (Color("213121", 0.95) if loaded else Color("1d211e", 0.95))
	var pill_edge := Color("ff9e52") if _overstuffed else (Color("9de67c") if loaded else (Color("a7b3a2") if ready else Color("4a5149")))
	draw_rect(action_rect, pill_bg)
	draw_rect(action_rect, pill_edge, false, 1.3)
	var text_col := Color("ffe5a6") if _overstuffed else (Color("d7f7c8") if loaded else (Color("e8e6d8") if ready else Color("858b82")))
	draw_string(font, action_rect.position + Vector2(6.0, 15.0), _action_text, HORIZONTAL_ALIGNMENT_LEFT, action_rect.size.x - 10.0, 12, text_col)

static func _trait_glyph(trait_id: String) -> String:
	match trait_id:
		"flesh": return "M"
		"frenzy": return "S"
		"volley": return "V"
		"chitin": return "A"
		"egg": return "E"
		"apex", "boss_chunk": return "★"
		_: return "•"
