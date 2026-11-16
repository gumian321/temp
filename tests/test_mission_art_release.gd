extends SceneTree
const Art=preload("res://scripts/mission_art.gd")
func _initialize():call_deferred("execute")
func execute():
	var paintings:Array=[]
	for i in 6:
		var art=Art.new();art.mission_index=i;art.compact=i!=0
		art.position=Vector2(30+i*210,80);art.size=Vector2(200,340)
		root.add_child(art);paintings.append(art)
	await process_frame;await RenderingServer.frame_post_draw
	var original:Texture2D=paintings[0].texture
	var unowned=weakref(original)
	var before=root.get_texture().get_image().get_data()
	var cached_before=Art.textures.size()
	Art.release_cached_art()
	var live_preserved=Art.textures.is_empty() and is_same(original,paintings[0].texture)
	await process_frame;await RenderingServer.frame_post_draw
	var identical=before==root.get_texture().get_image().get_data()
	original=null
	for painting in paintings:painting.queue_free()
	paintings.clear()
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	var released=unowned.get_ref()==null
	var passed=cached_before==6 and live_preserved and identical and released
	print(JSON.stringify({"passed":passed,"cached_before":cached_before,"live_texture_preserved":live_preserved,"pixels_identical":identical,"detached_texture_released":released,"scope":"Clearing only redundant menu cache preserves active resource identity and full rendered pixels, then allows detached paintings to release. Original images, mipmaps, filters and sizes are unchanged."}))
	quit(0 if passed else 1)
