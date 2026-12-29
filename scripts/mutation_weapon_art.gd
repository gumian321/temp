extends RefCounted
static var atlases:Dictionary={}
static var textures:Dictionary={}
static var regions:Dictionary={}
static func texture(key:String,cell:int=0)->Texture2D:
	var id=key+":"+str(cell)
	if textures.has(id):return textures[id]
	if not atlases.has(key):
		var path="res://assets/field_armaments/"+key+"_atlas.png"
		if not ResourceLoader.exists(path):return null
		atlases[key]=load(path)
	var atlas:Texture2D=atlases[key]
	var size=atlas.get_size()/2.0
	var origin=Vector2(cell%2,cell/2)*size
	var region=Rect2(origin,size)
	# Generated sprite positions are measured per batch, including whole pods,
	# detached splashes and blades which do not fit a nominal half-sheet cell.
	if regions.is_empty():regions=JSON.parse_string(FileAccess.get_file_as_string("res://data/field_armament_regions.json"))
	if regions.has(key):
		var rect:Array=regions[key][cell]
		region=Rect2(rect[0],rect[1],rect[2],rect[3])
	origin=region.position;size=region.size
	var pixels=atlas.get_image()
	if pixels!=null:
		var used=pixels.get_region(Rect2i(region)).get_used_rect()
		if used.has_area():region=Rect2(origin+Vector2(used.position),Vector2(used.size)).grow(1).intersection(Rect2(origin,size))
	var result=AtlasTexture.new();result.atlas=atlas;result.region=region;result.filter_clip=true
	textures[id]=result
	return result
static func sprite(canvas,key:String,cell:int,at:Vector2,size:Vector2,rotation:float=0.0,tint:Color=Color.WHITE):
	var image=texture(key,cell)
	if image==null:return
	var extent=image.get_size();extent*=minf(size.x/extent.x,size.y/extent.y)
	canvas.draw_set_transform(at,rotation)
	canvas.draw_texture_rect(image,Rect2(-extent*.5,extent),false,tint)
	canvas.draw_set_transform(Vector2.ZERO)
