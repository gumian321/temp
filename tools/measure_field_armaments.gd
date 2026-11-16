extends SceneTree
## Measure generated sprites without changing their pixels.
func _initialize():
	var report:Dictionary={}
	var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://assets/field_armaments/generation.json"))
	for entry in manifest.assets:
		var image=Image.load_from_file("res://"+entry.target)
		var mask=BitMap.new();mask.create_from_image_alpha(image,.20)
		var bounds:Array=[]
		for polygon in mask.opaque_to_polygons(Rect2i(Vector2i.ZERO,image.get_size()),1):
			var rect=Rect2(polygon[0],Vector2.ZERO)
			for point in polygon:rect=rect.expand(point)
			if rect.get_area()>2000:bounds.append([int(rect.position.x),int(rect.position.y),int(rect.size.x),int(rect.size.y)])
		var alpha_points:Array=[]
		for point in [Vector2i(0,0),Vector2i(512,512),Vector2i(500,100),Vector2i(50,200),Vector2i(1000,500)]:
			alpha_points.append({"at":str(point),"pixel":str(image.get_pixelv(point))})
		report[entry.key]={"size":[image.get_width(),image.get_height()],"alpha_corner":image.get_pixel(0,0).a,"bounds":bounds,"samples":alpha_points}
	DirAccess.make_dir_recursive_absolute("res://artifacts/ui-polish-20261030")
	FileAccess.open("res://artifacts/ui-polish-20261030/atlas-bounds.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit()
