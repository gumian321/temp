extends RefCounted
## Ordered 2D triangles with a shared, paged sprite atlas. Every texture page
## uses the same material, so switching artwork never splits a draw.
const PAGE_SIZE=1024
const PAGES=12
const MAX_SPRITE=256
const MAX_SHEET=504
const MUTABLE_TILE=128
const MUTABLE_COUNT=64
static var quad_indices=PackedInt32Array([0,1,2,0,2,3])
const UV=[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
const SHADER=preload("res://shaders/compact_canvas.gdshader")
static var atlas:Texture2DArray
static var pages:Array[Image]=[]
static var shelves:Array[Vector3i]=[]
static var regions:Dictionary={}
static var glyph_regions:Dictionary={}
static var text_layouts:Dictionary={}
static var mutable_slots:Dictionary={}
static var changed:Dictionary={}
static var input_images:Dictionary={}
static var white_uv=Vector2.ONE*.5/PAGE_SIZE

var target:CanvasItem
var material:ShaderMaterial
var transform=Transform2D.IDENTITY
var vertices=PackedVector2Array()
var uv=PackedVector2Array()
var colors=PackedColorArray()
var glyph_parameters=PackedFloat32Array()
var indices=PackedInt32Array()
var mesh:ArrayMesh

static func initialize():
	if atlas!=null:return
	var blank=Image.create_empty(PAGE_SIZE,PAGE_SIZE,false,Image.FORMAT_RGBA8)
	var layers:Array[Image]=[]
	pages.resize(PAGES)
	pages[0]=blank.duplicate()
	pages[0].set_pixel(0,0,Color.WHITE)
	for i in PAGES:
		layers.append(pages[0] if i==0 else blank)
		shelves.append(Vector3i(0,2 if i==0 else 0,0))
	atlas=Texture2DArray.new()
	atlas.create_from_images(layers)

static func allocate(size:Vector2i)->Vector3i:
	for page in range(PAGES-1):
		var row=shelves[page]
		if row.x+size.x>PAGE_SIZE:row=Vector3i(0,row.y+row.z,0)
		if row.y+size.y>PAGE_SIZE:continue
		var spot=Vector3i(row.x,row.y,page)
		shelves[page]=Vector3i(row.x+size.x,row.y,maxi(row.z,size.y))
		return spot
	return Vector3i(-1,-1,-1)

static func region_for(texture:Texture2D)->Rect2:
	var uid=texture.get_instance_id()
	if regions.has(uid):return regions[uid]
	var source:Texture2D=texture.atlas if texture is AtlasTexture else texture
	var key=source.get_instance_id()
	if not input_images.has(key):input_images[key]=source.get_image()
	var image:Image=input_images[key]
	if image==null or image.is_empty():return Rect2()
	var cropped=image.get_region(Rect2i(texture.region)) if texture is AtlasTexture else image.duplicate()
	if cropped.is_compressed() and cropped.decompress()!=OK:return Rect2()
	cropped.clear_mipmaps()
	cropped.convert(Image.FORMAT_RGBA8)
	var limit=MAX_SPRITE if texture is AtlasTexture else MAX_SHEET
	var scale=minf(1.0,float(limit)/maxi(cropped.get_width(),cropped.get_height()))
	var size=Vector2i((Vector2(cropped.get_size())*scale).round()).max(Vector2i.ONE)
	if size!=cropped.get_size():cropped.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
	var rect=store_image(cropped)
	regions[uid]=rect
	return rect

static func store_image(image:Image)->Rect2:
	var size=image.get_size()
	var slot=allocate(size+Vector2i(4,4))
	if slot.z<0:
		push_warning("Compact canvas atlas is full")
		return Rect2()
	var at=Vector2i(slot.x,slot.y)+Vector2i(2,2)
	if pages[slot.z]==null:pages[slot.z]=Image.create_empty(PAGE_SIZE,PAGE_SIZE,false,Image.FORMAT_RGBA8)
	var page=pages[slot.z]
	page.blit_rect(image,Rect2i(Vector2i.ZERO,size),at)
	# Keep linear filtering inside the source rectangle at each atlas edge.
	var rect=Rect2((Vector2(at)+Vector2.ONE*.5)/PAGE_SIZE+Vector2(slot.z,0),Vector2(size-Vector2i.ONE)/PAGE_SIZE)
	changed[slot.z]=true
	return rect

func begin(canvas:CanvasItem):
	initialize()
	target=canvas
	if material==null:
		material=ShaderMaterial.new()
		material.shader=SHADER
		material.set_shader_parameter("sprites",atlas)
		target.material=material
	transform=Transform2D.IDENTITY
	vertices.clear();uv.clear();colors.clear();glyph_parameters.clear();indices.clear()

func finish():
	for page in changed:atlas.update_layer(pages[page],page)
	changed.clear()
	input_images.clear()
	mesh=null
	if not indices.is_empty():
		var data=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=vertices
		data[Mesh.ARRAY_TEX_UV]=uv
		data[Mesh.ARRAY_COLOR]=colors
		data[Mesh.ARRAY_INDEX]=indices
		var format=0
		if not glyph_parameters.is_empty():
			glyph_parameters.resize(vertices.size()*4)
			data[Mesh.ARRAY_CUSTOM0]=glyph_parameters
			format=Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},format)
		target.draw_mesh(mesh,null)
	target=null

func draw_set_transform(at:Vector2,angle:float=0.0,scale:Vector2=Vector2.ONE):
	transform=Transform2D(angle,scale,0,at)

func draw_set_transform_matrix(value:Transform2D):
	transform=value

func draw_texture(texture:Texture2D,at:Vector2,tint:Color=Color.WHITE):
	draw_texture_rect(texture,Rect2(at,texture.get_size()),false,tint)

func draw_texture_rect(texture:Texture2D,rect:Rect2,_tile:bool,tint:Color=Color.WHITE):
	if texture==null or tint.a<=0:return
	quad(rect,region_for(texture),tint)

func draw_mutable_texture(texture:Texture2D,rect:Rect2,tint:Color,dirty:bool,fallback:Texture2D):
	var uid=texture.get_instance_id()
	var frame=Engine.get_process_frames()
	if not mutable_slots.has(uid):
		var index=mutable_slots.size()
		if index==MUTABLE_COUNT:
			var oldest_frame=frame
			var oldest=-1
			for key in mutable_slots:
				if int(mutable_slots[key].frame)<oldest_frame:
					oldest=key
					oldest_frame=int(mutable_slots[key].frame)
			if oldest<0:
				draw_texture_rect(fallback,rect,false,tint)
				return
			index=mutable_slots[oldest].index
			mutable_slots.erase(oldest)
		mutable_slots[uid]={"index":index,"frame":frame}
		dirty=true
	var entry:Dictionary=mutable_slots[uid]
	entry.frame=frame
	var at=Vector2i(entry.index%8,entry.index/8)*MUTABLE_TILE+Vector2i(2,2)
	var tile_size=MUTABLE_TILE-4
	if dirty:
		var image=texture.get_image()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(tile_size,tile_size,Image.INTERPOLATE_BILINEAR)
		if pages[-1]==null:pages[-1]=Image.create_empty(PAGE_SIZE,PAGE_SIZE,false,Image.FORMAT_RGBA8)
		pages[-1].blit_rect(image,Rect2i(0,0,tile_size,tile_size),at)
		changed[PAGES-1]=true
	quad(rect,Rect2((Vector2(at)+Vector2.ONE*.5)/PAGE_SIZE+Vector2(PAGES-1,0),Vector2.ONE*(tile_size-1)/PAGE_SIZE),tint)

func draw_texture_rect_region(texture:Texture2D,rect:Rect2,source:Rect2,tint:Color=Color.WHITE,_transpose:bool=false,_clip:bool=true):
	if texture==null or tint.a<=0:return
	var region=region_for(texture)
	var size=texture.get_size()
	quad(rect,Rect2(region.position+source.position/size*region.size,source.size/size*region.size),tint)

func quad(rect:Rect2,region:Rect2,tint:Color,glyph:Vector3=Vector3.ZERO):
	if region.position==Vector2.ZERO:return
	var first=vertices.size()
	for corner in UV:
		vertices.append(transform*(rect.position+rect.size*corner))
		uv.append(region.position+region.size*corner)
		colors.append(tint)
	if glyph.z>0:
		# MSDF range/stroke belongs to this glyph, never to neighboring sprites.
		glyph_parameters.resize(vertices.size()*4)
		for i in range(first,vertices.size()):
			glyph_parameters[i*4]=glyph.x
			glyph_parameters[i*4+1]=glyph.y
			glyph_parameters[i*4+2]=glyph.z
	for index in quad_indices:indices.append(first+index)

func draw_triangle_array(order:PackedInt32Array,points:PackedVector2Array,tints:PackedColorArray,coords:PackedVector2Array,texture:Texture2D=null):
	var first=vertices.size()
	var region=region_for(texture) if texture!=null else Rect2(white_uv,Vector2.ZERO)
	if region.position==Vector2.ZERO:return
	for i in points.size():
		vertices.append(transform*points[i])
		uv.append(region.position+region.size*coords[i] if not coords.is_empty() else white_uv)
		colors.append(Color.WHITE if tints.is_empty() else tints[0] if tints.size()==1 else tints[i])
	for index in order:indices.append(first+index)

func draw_polygon(points:PackedVector2Array,tints:PackedColorArray,coords:PackedVector2Array=PackedVector2Array(),texture:Texture2D=null):
	var order=quad_indices if points.size()==4 and texture!=null else Geometry2D.triangulate_polygon(points)
	if not order.is_empty():draw_triangle_array(order,points,tints,coords,texture)

func draw_colored_polygon(points:PackedVector2Array,tint:Color):
	draw_polygon(points,PackedColorArray([tint]))

func draw_rect(rect:Rect2,tint:Color,filled:bool=true,width:float=1.0,_aa:bool=false):
	if tint.a<=0 or not rect.has_area():return
	if filled:quad(rect,Rect2(white_uv,Vector2.ZERO),tint)
	else:draw_polyline(PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y),rect.position]),tint,width)

func draw_line(a:Vector2,b:Vector2,tint:Color,width:float=1.0,_aa:bool=false):
	var across=(b-a).normalized().orthogonal()*maxf(.5,width*.5)
	if across.is_zero_approx() or tint.a<=0:return
	draw_triangle_array(quad_indices,PackedVector2Array([a-across,b-across,b+across,a+across]),PackedColorArray([tint]),PackedVector2Array(),null)

func draw_polyline(points:PackedVector2Array,tint:Color,width:float=1.0,_aa:bool=false):
	for i in range(1,points.size()):draw_line(points[i-1],points[i],tint,width)

func draw_multiline(points:PackedVector2Array,tint:Color,width:float=1.0,_aa:bool=false):
	for i in range(1,points.size(),2):draw_line(points[i-1],points[i],tint,width)

func draw_arc(at:Vector2,radius:float,start:float,end:float,count:int,tint:Color,width:float=1.0,_aa:bool=false):
	var points=PackedVector2Array()
	for i in maxi(2,count):points.append(at+Vector2.from_angle(lerpf(start,end,float(i)/maxi(1,count-1)))*radius)
	draw_polyline(points,tint,width)

func draw_circle(at:Vector2,radius:float,tint:Color,filled:bool=true,width:float=1.0,_aa:bool=false):
	if not filled:
		draw_arc(at,radius,0,TAU,20,tint,width)
		return
	var points=PackedVector2Array()
	for i in 16:points.append(at+Vector2.from_angle(i*TAU/16.0)*radius)
	draw_colored_polygon(points,tint)

static func layout_text(font:Font,value:String,size:int,outline:int=0)->Dictionary:
	var key=[font.get_instance_id(),value,size,outline]
	if text_layouts.has(key):return text_layouts[key]
	if text_layouts.size()>=256:text_layouts.erase(text_layouts.keys()[0])
	var line=TextLine.new()
	line.add_string(value,font,size)
	var server=TextServerManager.get_primary_interface()
	var pen=0.0
	var items:Array=[]
	for glyph in server.shaped_text_get_glyphs(line.get_rid()):
		var rid:RID=glyph.font_rid
		var glyph_id:int=glyph.index
		if rid.is_valid():
			var msdf=server.font_is_multichannel_signed_distance_field(rid)
			var font_size=Vector2i(int(glyph.font_size),0 if msdf else outline)
			server.font_render_glyph(rid,font_size,glyph_id)
			var glyph_size=server.font_get_glyph_size(rid,font_size,glyph_id)
			var glyph_uv=server.font_get_glyph_uv_rect(rid,font_size,glyph_id)
			if glyph_size.x>0 and glyph_size.y>0 and glyph_uv.has_area():
				var cache_size=Vector2i(server.font_get_msdf_size(rid),0) if msdf else font_size
				var glyph_key=[rid,glyph_id,cache_size]
				if not glyph_regions.has(glyph_key):
					var texture_index=server.font_get_glyph_texture_idx(rid,font_size,glyph_id)
					var image=server.font_get_texture_image(rid,font_size,texture_index)
					if image!=null:
						var crop=image.get_region(Rect2i(glyph_uv))
						crop.convert(Image.FORMAT_RGBA8)
						var region=store_image(crop)
						if region.position!=Vector2.ZERO:
							# Font UVs include their own distance/alpha padding. Preserve
							# native texel edges rather than shrinking a glyph by a texel.
							region.position-=Vector2.ONE*.5/PAGE_SIZE
							region.size+=Vector2.ONE/PAGE_SIZE
							glyph_regions[glyph_key]=region
				if glyph_regions.has(glyph_key):
					var origin=Vector2(pen,0)+Vector2(glyph.offset)+server.font_get_glyph_offset(rid,font_size,glyph_id)
					var parameters=Vector3.ZERO
					if msdf:parameters=Vector3(server.font_get_msdf_pixel_range(rid),outline*float(cache_size.x)/maxi(1,font_size.x),1)
					items.append([Rect2(origin,glyph_size),glyph_regions[glyph_key],parameters])
		pen+=float(glyph.advance)*int(glyph.repeat)
	var layout={"items":items,"width":line.get_line_width()}
	text_layouts[key]=layout
	return layout

func draw_string(font:Font,at:Vector2,value:String,align:HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT,width:float=-1,size:int=16,tint:Color=Color.WHITE):
	if value.is_empty() or tint.a<=0:return
	draw_text_layout(layout_text(font,value,size),at,align,width,tint)

func draw_text_layout(layout:Dictionary,at:Vector2,align:HorizontalAlignment,width:float,tint:Color):
	if width>0 and align!=HORIZONTAL_ALIGNMENT_LEFT:
		at.x+=maxf(0,width-float(layout.width))*(.5 if align==HORIZONTAL_ALIGNMENT_CENTER else 1.0)
	for item in layout.items:
		var rect:Rect2=item[0]
		rect.position+=at
		quad(rect,item[1],tint,item[2])

func draw_string_outline(font:Font,at:Vector2,value:String,align:HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT,width:float=-1,size:int=16,outline:int=2,tint:Color=Color.WHITE):
	if value.is_empty() or tint.a<=0 or outline<=0:return
	draw_text_layout(layout_text(font,value,size,outline),at,align,width,tint)
