extends Button
const UI=preload("res://scripts/game_ui.gd")
const Guide=preload("res://scripts/field_guide.gd")
const Gear=preload("res://scripts/rogue/rogue_gear_art.gd")
var builder
var target:Dictionary={}
var payload:Dictionary={}
var selected=false
var merge_target=false
var item_texture: Texture2D
func setup(owner,t,p):
	builder=owner;target=t;payload=p;flat=true
	for state in ["normal","hover","pressed","focus"]:add_theme_stylebox_override(state,StyleBoxEmpty.new())
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	pressed.connect(func():builder.click(target,payload))
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	if payload.has("rank"):
		var id: String = payload.id
		item_texture = Gear.texture(builder.db, id)
		var caption: String = builder.game.run.gear_name(id)
		var line = Gear.kind_label(id)
		if not Gear.Catalog.card(id).is_empty(): line += ExpeditionText.text(" · %d 阶") % int(payload.rank)
		var text_width := custom_minimum_size.x - 62.0
		var name_label := Guide.label(self, "", Rect2(52, 1, text_width, 45), 16, Gear.PAPER)
		name_label.name = "OrganName"
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		builder.db.bind_gear_text(name_label, &"text", caption)
		Guide.label(self, line, Rect2(52, 45, text_width, 21), 14, Gear.tint(id)).name = "OrganKind"
		builder.db.bind_gear_text(self, &"accessibility_name", caption + " " + line)
		builder.db.bind_gear_text(self, &"tooltip_text", caption + " " + line)

func _draw():
	if payload.has("rank"):
		var highlighted = selected or has_focus() or is_hovered() or merge_target
		var rim = Gear.GREEN if merge_target else (Gear.BRASS if highlighted else Gear.tint(payload.id).lerp(Gear.PAPER, .30))
		Gear.frame(self, Rect2(Vector2.ONE, size - Vector2.ONE * 2), rim,
			Color("393022") if selected else Gear.SHADE, 2.5 if highlighted else 1.5)
		Gear.emblem(self, item_texture, Vector2(26, size.y * .5), 44)
		return
	var texture = builder.db.core_sprite(builder.db.asset(payload.id))
	if texture!=null:
		var extent=preload("res://scripts/blue_ink.gd").fitted_size(texture,Vector2(58,58))
		draw_texture_rect(texture,Rect2(size/2-extent/2,extent),false)
	if selected or has_focus() or is_hovered():draw_arc(size/2,30,0,TAU,40,UI.TEAL,2,true)
func _get_drag_data(_at):
	if payload.has("rank") and Gear.Catalog.card(payload.id).is_empty(): return null
	var preview=preload("res://scripts/chain_drag_preview.gd").new();preview.builder=builder
	if not payload.has("rank"): preview.texture=builder.db.core_sprite(builder.db.asset(payload.id))
	set_drag_preview(preview);builder.begin_drag(payload.duplicate());return payload.duplicate()

func _can_drop_data(_at: Vector2, data) -> bool:
	if not payload.has("rank") or not builder.game.run.campaign_armory or not data is Dictionary: return false
	builder.hover_mount(target)
	return builder.can_drop(target, data)

func _drop_data(_at: Vector2, data):
	builder.drop(target, data)

func _notification(what):
	if what==NOTIFICATION_DRAG_END and is_instance_valid(builder):builder.end_drag()
