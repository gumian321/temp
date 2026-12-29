extends Node
## Repaint on native draw/visibility/rect/color changes; keep GUI in its original tree.
var source:CanvasItem
var source_viewport:Viewport
var viewport:SubViewport
var display:Node2D
var original_parent:RID
var targets:Array=[]
var color_targets:Array=[]
var updates=0
var last_update_frame=-1
var enabled=true
var target_colors=PackedColorArray()
var excluded:Array=[]
var live_parent=RID()
var original_live_parents:Array=[]
var live_transforms:Array=[]
var live_colors:Array=[]
var live_filters:Array=[]
var coverage_signature:Array=[]
var coverage_size=Vector2i(-1,-1)
var coverage_scale=Vector2.ZERO
class Display extends Node2D:
	var texture:Texture2D
	var regions:Array=[]
	func _draw():
		for rect in regions:draw_texture_rect_region(texture,rect,rect,Color.WHITE,false,false)
func setup(item:CanvasItem,live_items:Array=[],follow_children:bool=false):
	source=item;set_meta("game_ui",true);process_mode=Node.PROCESS_MODE_ALWAYS
	source_viewport=source.get_viewport()
	excluded=live_items
	viewport=SubViewport.new();viewport.world_2d=World2D.new();viewport.transparent_bg=true;viewport.disable_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(viewport)
	display=Display.new()
	preload("res://scripts/game_ui.gd").protect(display)
	var shader=Shader.new();shader.code="shader_type canvas_item; render_mode unshaded, blend_premul_alpha;"
	var material=ShaderMaterial.new();material.shader=shader;display.material=material
	display.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;display.texture=viewport.get_texture()
	source.get_parent().add_child(display)
	original_parent=source.get_parent().get_canvas_item() if source.get_parent() is CanvasItem and not source.top_level else source.get_canvas()
	display.top_level=source.top_level;display.z_index=source.z_index;display.z_as_relative=source.z_as_relative
	display.show_behind_parent=source.show_behind_parent
	if not excluded.is_empty():
		live_parent=RenderingServer.canvas_item_create();RenderingServer.canvas_item_set_parent(live_parent,original_parent)
		RenderingServer.canvas_item_set_transform(live_parent,source.get_transform())
		RenderingServer.canvas_item_set_draw_index(display.get_canvas_item(),source.get_index())
		RenderingServer.canvas_item_set_draw_index(live_parent,source.get_index()+1)
		for child in excluded:
			original_live_parents.append(child.get_parent().get_canvas_item())
			live_transforms.append(null);live_colors.append(null)
			live_filters.append(child.texture_filter)
			if child.texture_filter==CanvasItem.TEXTURE_FILTER_PARENT_NODE:child.texture_filter=source.texture_filter
			RenderingServer.canvas_item_set_parent(child.get_canvas_item(),live_parent)
			child.draw.connect(sync_live_items)
		sync_live_items()
		if source.has_method(&"set_live_fill_layer"):source.set_live_fill_layer(true)
	RenderingServer.canvas_item_set_parent(source.get_canvas_item(),viewport.world_2d.canvas)
	collect(source)
	color_targets=source.redraw_cache_color_targets() if source.has_method(&"redraw_cache_color_targets") else targets
	for node in color_targets:target_colors.append(node.modulate);target_colors.append(node.self_modulate)
	if follow_children:get_tree().node_added.connect(observe_new_control)
	resize_cache();source_viewport.size_changed.connect(resize_cache)
	source.visibility_changed.connect(sync_visible)
	source.set_meta(&"canvas_redraw_cache",self)
	sync_visible()
func collect(node:Node):
	if node in excluded:return
	if node is CanvasItem:
		node.draw.connect(invalidate);node.item_rect_changed.connect(invalidate);node.visibility_changed.connect(invalidate);targets.append(node)
	for child in node.get_children():collect(child)
func observe_new_control(node:Node):
	if not node is CanvasItem or not is_instance_valid(source) or not source.is_ancestor_of(node) or node in targets:return
	node.draw.connect(invalidate);node.item_rect_changed.connect(invalidate);node.visibility_changed.connect(invalidate)
	node.tree_exited.connect(invalidate)
	targets.append(node)
	if not is_same(targets,color_targets):color_targets.append(node)
	target_colors.append(node.modulate);target_colors.append(node.self_modulate)
	invalidate()
func invalidate():
	if not enabled or not is_inside_tree() or not is_instance_valid(source) or not source.is_visible_in_tree():return
	# UPDATE_ONCE is consumed inside RenderingServer; its public property can
	# still read ONCE afterward. Count actual requests by frame, not that getter.
	var frame=Engine.get_process_frames()
	if last_update_frame!=frame:updates+=1;last_update_frame=frame
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	refresh_coverage()
	for live in excluded:live.queue_redraw()
func resize_cache():
	# remove_child precedes queue_free when changing screens. The old cache
	# must stop observing native window resizes during that deferred teardown.
	if not is_inside_tree() or not is_instance_valid(source) or not source.is_inside_tree():return
	var final=source_viewport.get_final_transform()
	# Window ViewportTexture.get_size() applies the canvas stretch again on
	# some native sizes (e.g. 960x600 becomes 640x400). Derive physical pixels
	# from the logical visible rectangle once; never scale a texture's size twice.
	viewport.size=Vector2i((source_viewport.get_visible_rect().size*final.get_scale()).round()).max(Vector2i.ONE)
	# Window letterbox offset belongs to the final screen blit, not the
	# viewport texture. Its pixels already exclude those black margins.
	viewport.global_canvas_transform=Transform2D(final.x,final.y,Vector2.ZERO)
	display.position=Vector2.ZERO;display.scale=Vector2.ONE/final.get_scale()
	refresh_coverage()
	invalidate()
func refresh_coverage():
	var regions:Array=[source.get_viewport_rect()]
	if source.has_method(&"redraw_cache_regions"):regions=source.redraw_cache_regions()
	elif source.has_meta(&"redraw_cache_regions"):regions=source.get_meta(&"redraw_cache_regions").call()
	var factor=source.get_viewport().get_final_transform().get_scale()
	if coverage_signature==regions and coverage_size==viewport.size and coverage_scale==factor:return
	coverage_signature=regions;coverage_size=viewport.size;coverage_scale=factor
	var clipped:Array=[];var xs:Array=[];var ys:Array=[]
	for area in regions:
		var lo=(area.position*factor).floor().max(Vector2.ZERO)
		var hi=(area.end*factor).ceil().min(Vector2(viewport.size))
		if hi.x<=lo.x or hi.y<=lo.y:continue
		clipped.append(Rect2(lo,hi-lo))
		for x in [lo.x,hi.x]:
			if x not in xs:xs.append(x)
		for y in [lo.y,hi.y]:
			if y not in ys:ys.append(y)
	xs.sort();ys.sort()
	# Disjoint horizontal runs cover the union. Overlapping UI bounds must not
	# composite semi-transparent edge pixels twice.
	var tiles:Array=[]
	for row in range(ys.size()-1):
		var start=-1.0
		for col in range(xs.size()-1):
			var point=Vector2((xs[col]+xs[col+1])*.5,(ys[row]+ys[row+1])*.5)
			var covered=clipped.any(func(rect):return rect.has_point(point))
			if covered and start<0:start=xs[col]
			if not covered and start>=0:tiles.append(Rect2(start,ys[row],xs[col]-start,ys[row+1]-ys[row]));start=-1
		if start>=0:tiles.append(Rect2(start,ys[row],xs[-1]-start,ys[row+1]-ys[row]))
	display.regions=tiles;display.queue_redraw()
func detach():
	set_enabled(false)
	for node in targets:
		if is_instance_valid(node) and node.draw.is_connected(invalidate):node.draw.disconnect(invalidate)
	if is_instance_valid(source_viewport) and source_viewport.size_changed.is_connected(resize_cache):source_viewport.size_changed.disconnect(resize_cache)
	RenderingServer.canvas_item_set_parent(source.get_canvas_item(),original_parent)
	display.queue_free();queue_free()
func set_enabled(value:bool):
	enabled=value
	if not is_instance_valid(source) or not source.is_inside_tree():return
	RenderingServer.canvas_item_set_parent(source.get_canvas_item(),viewport.world_2d.canvas if enabled else original_parent)
	for i in excluded.size():
		var child=excluded[i]
		if not is_instance_valid(child):continue
		RenderingServer.canvas_item_set_parent(child.get_canvas_item(),live_parent if enabled else original_live_parents[i])
		live_transforms[i]=null;live_colors[i]=null
		if not enabled:
			RenderingServer.canvas_item_set_transform(child.get_canvas_item(),child.get_transform())
			RenderingServer.canvas_item_set_modulate(child.get_canvas_item(),child.modulate)
			RenderingServer.canvas_item_set_visible(child.get_canvas_item(),child.visible)
			child.texture_filter=live_filters[i]
		elif live_filters[i]==CanvasItem.TEXTURE_FILTER_PARENT_NODE:child.texture_filter=source.texture_filter
	if enabled:sync_live_items()
	if source.has_method(&"set_live_fill_layer"):source.set_live_fill_layer(enabled)
	if not enabled:viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	sync_visible();invalidate()
func sync_visible():
	if is_instance_valid(display):display.visible=enabled and is_instance_valid(source) and source.is_visible_in_tree()
	if live_parent.is_valid():RenderingServer.canvas_item_set_visible(live_parent,enabled and source.is_visible_in_tree())
func _process(_dt):
	if not enabled or not is_instance_valid(source):return
	sync_live_items()
	for i in color_targets.size():
		var node=color_targets[i]
		if not is_instance_valid(node):continue
		var tint:Color=node.modulate;var self_tint:Color=node.self_modulate
		if target_colors[i*2]!=tint or target_colors[i*2+1]!=self_tint:
			target_colors[i*2]=tint;target_colors[i*2+1]=self_tint;invalidate()
func sync_live_items():
	if not enabled or not live_parent.is_valid():return
	RenderingServer.canvas_item_set_transform(live_parent,source.get_transform())
	RenderingServer.canvas_item_set_modulate(live_parent,source.modulate)
	for i in excluded.size():
		var item=excluded[i]
		if not is_instance_valid(item):continue
		RenderingServer.canvas_item_set_visible(item.get_canvas_item(),item.is_visible_in_tree())
		var pose=source.get_global_transform().affine_inverse()*item.get_global_transform()
		var tint:Color=item.modulate
		var ancestor=item.get_parent()
		while ancestor is CanvasItem and ancestor!=source:
			tint*=ancestor.modulate;ancestor=ancestor.get_parent()
		# Control can rewrite its local RenderingServer transform during text
		# layout even when its Node transform is unchanged. Reassert the lifted
		# transform on draw as well as process, including that same frame.
		RenderingServer.canvas_item_set_transform(item.get_canvas_item(),pose)
		RenderingServer.canvas_item_set_modulate(item.get_canvas_item(),tint)
func _exit_tree():
	if is_instance_valid(source_viewport) and source_viewport.size_changed.is_connected(resize_cache):source_viewport.size_changed.disconnect(resize_cache)
	for i in excluded.size():
		var child=excluded[i]
		if is_instance_valid(child) and child.is_inside_tree():
			RenderingServer.canvas_item_set_parent(child.get_canvas_item(),original_live_parents[i])
			RenderingServer.canvas_item_set_transform(child.get_canvas_item(),child.get_transform())
			RenderingServer.canvas_item_set_modulate(child.get_canvas_item(),child.modulate)
			RenderingServer.canvas_item_set_visible(child.get_canvas_item(),child.visible)
			child.texture_filter=live_filters[i]
	if live_parent.is_valid():RenderingServer.free_rid(live_parent);live_parent=RID()
	if is_instance_valid(source) and source.is_inside_tree():RenderingServer.canvas_item_set_parent(source.get_canvas_item(),original_parent)
	if is_instance_valid(display) and not display.is_queued_for_deletion():display.queue_free()
static func attach(item:CanvasItem,live_items:Array=[],follow_children:bool=false):
	if DisplayServer.get_name()=="headless":return null
	if item.has_meta(&"canvas_redraw_cache"):return item.get_meta(&"canvas_redraw_cache")
	var cache=load("res://scripts/canvas_redraw_cache.gd").new();item.add_child(cache);cache.setup(item,live_items,follow_children);return cache

