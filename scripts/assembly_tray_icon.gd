extends Button
const UI=preload("res://scripts/game_ui.gd")
const Gear=preload("res://scripts/rogue/rogue_gear_art.gd")
var builder
var target:Dictionary={}
var payload:Dictionary={}
var selected=false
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
		if not Gear.Catalog.card(id).is_empty(): line += " · %d 阶" % int(payload.rank)
		UI.label(self, caption, Vector2(60, 4), 22, Gear.PAPER).name = "OrganName"
		UI.label(self, line, Vector2(60, 37), 18, Gear.tint(id)).name = "OrganKind"
		accessibility_name = caption + " " + line
		tooltip_text = accessibility_name

func _draw():
	if payload.has("rank"):
		var highlighted = selected or has_focus() or is_hovered()
		var rim = Gear.BRASS if highlighted else Gear.tint(payload.id).lerp(Gear.PAPER, .30)
		Gear.frame(self, Rect2(Vector2.ONE, size - Vector2.ONE * 2), rim,
			Color("393022") if selected else Gear.SHADE, 2.5 if highlighted else 1.5)
		Gear.emblem(self, item_texture, Vector2(31, size.y * .5), 54)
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
func _notification(what):
	if what==NOTIFICATION_DRAG_END and is_instance_valid(builder):builder.end_drag()
