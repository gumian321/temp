extends RefCounted
const NativeMath=preload("res://scripts/combat_math_accelerator.gd")
## Keep the original bone paths/weights for Polygon2D, while local-only proxy
## bones evaluate the identical pose without notifying two live skeleton trees.
## The complete palette is uploaded every displayed frame. No animation LOD.
class RigSkinPacket extends RefCounted:
	var source:Skeleton2D
	var polygon:Polygon2D
	var originals:Array[Bone2D]=[]
	var proxies:Array[Bone2D]=[]
	var parents:PackedInt32Array=[]
	var inverse:Array[Transform2D]=[]
	var transforms:Array[Transform2D]=[]
	var notifications:Array=[]
	var source_notify=false
	var rid:RID
	var packet:Array=[]
var rig
var skins:Array[RigSkinPacket]=[]
var forward:Dictionary={}
var backward:Dictionary={}
var prepared=false
var synced=0
var caller_thread=0
var packets:Array=[]
var native_uploads=0
var needs_refresh=false
func _init(owner_rig):rig=owner_rig
func inspect(source:Skeleton2D,polygon:Polygon2D)->RigSkinPacket:
	var count=source.get_bone_count()
	if count<=0:return null
	var result=RigSkinPacket.new();result.source=source;result.polygon=polygon
	var indices:Dictionary={}
	for i in count:
		var bone=source.get_bone(i)
		if bone==null or bone.get_index_in_skeleton()!=i:return null
		indices[bone.get_instance_id()]=i;result.originals.append(bone)
	for i in count:
		var bone=result.originals[i];var parent=bone.get_parent()
		var parent_index=-1 if parent==source else int(indices.get(parent.get_instance_id(),-2))
		if parent_index< -1 or parent_index>=i:return null
		var rest=bone.get_skeleton_rest()
		if not is_finite(rest.determinant()) or is_zero_approx(rest.determinant()):return null
		result.parents.append(parent_index);result.inverse.append(rest.affine_inverse());result.transforms.append(Transform2D.IDENTITY)
	return result
func prepare()->bool:
	if prepared:return true
	if not rig.batch_appendages or rig.appendage_batch==null or not rig.appendage_batch.active:return false
	var body=inspect(rig.skeleton,rig.mesh)
	var limbs=inspect(rig.limb_skeleton,rig.appendage_batch)
	if body==null or limbs==null or body.originals.size()!=rig.bones.size():return false
	for i in body.originals.size():
		if body.originals[i]!=rig.bones[i]:return false
	skins.assign([body,limbs])
	for skin in skins:
		skin.rid=RenderingServer.skeleton_create()
		RenderingServer.skeleton_allocate_data(skin.rid,skin.originals.size(),true)
		skin.source_notify=skin.source.is_transform_notification_enabled()
		skin.source.set_notify_transform(false)
		for original in skin.originals:
			var proxy=Bone2D.new()
			proxy.set_autocalculate_length_and_angle(false);proxy.length=original.length;proxy.rest=original.rest
			# Copy Node2D's scalar pose, not a matrix decomposition. IK reads the
			# previous angle; atan2(matrix) can differ by one float32 unit.
			proxy.position=original.position;proxy.rotation=original.rotation;proxy.scale=original.scale;proxy.skew=original.skew
			skin.proxies.append(proxy)
			forward[original.get_instance_id()]=proxy;backward[proxy.get_instance_id()]=original
			skin.notifications.append([original.is_transform_notification_enabled(),original.is_local_transform_notification_enabled()])
			original.set_notify_transform(false);original.set_notify_local_transform(false)
		skin.packet=[skin.rid,skin.proxies,skin.inverse,skin.parents,Transform2D.IDENTITY,skin.polygon.get_canvas_item()]
		packets.append(skin.packet)
	rig.bones.assign(body.proxies)
	swap_attachments(forward)
	prepared=true
	return true
func tree_changed():needs_refresh=true
func swap_attachments(mapping:Dictionary):
	for items in [rig.legs,rig.wings,rig.feelers]:
		for item in items:
			for key in ["node","lower","wrist","foot"]:
				var node=item.get(key)
				if node is Bone2D and mapping.has(node.get_instance_id()):item[key]=mapping[node.get_instance_id()]
func sync():
	if not prepared or not is_instance_valid(rig) or rig.compact_pose or rig.anatomy_detached:return
	caller_thread=OS.get_thread_caller_id()
	var all_visible=true
	for skin in skins:
		if not skin.source.is_inside_tree() or not skin.polygon.is_visible_in_tree():all_visible=false;break
		if needs_refresh:
			skin.source.set_notify_transform(false)
			for original in skin.originals:original.set_notify_transform(false);original.set_notify_local_transform(false)
		skin.packet[4]=skin.source.global_transform
	if all_visible:
		needs_refresh=false
		var baked=NativeMath.compute(3,packets)
		if baked.size()==1 and int(baked[0])==packets.size():native_uploads+=1;synced+=1;return
	for skin in skins:
		if not skin.source.is_inside_tree() or not skin.polygon.is_visible_in_tree():continue
		RenderingServer.skeleton_set_base_transform_2d(skin.rid,skin.source.global_transform)
		for i in skin.proxies.size():
			var pose=skin.proxies[i].transform
			if skin.parents[i]>=0:pose=skin.transforms[skin.parents[i]]*pose
			skin.transforms[i]=pose
			RenderingServer.skeleton_bone_set_transform_2d(skin.rid,i,pose*skin.inverse[i])
		RenderingServer.canvas_item_attach_skeleton(skin.polygon.get_canvas_item(),skin.rid)
	synced+=1
func dispose(restore:bool=true):
	if prepared and restore and is_instance_valid(rig):
		rig.bones.assign(skins[0].originals)
		swap_attachments(backward)
	for skin in skins:
		if restore and is_instance_valid(skin.source):
			skin.source.set_notify_transform(skin.source_notify)
			for i in skin.originals.size():
				var original=skin.originals[i]
				original.set_notify_transform(skin.notifications[i][0]);original.set_notify_local_transform(skin.notifications[i][1])
				original.position=skin.proxies[i].position;original.rotation=skin.proxies[i].rotation;original.scale=skin.proxies[i].scale;original.skew=skin.proxies[i].skew
			RenderingServer.canvas_item_attach_skeleton(skin.polygon.get_canvas_item(),skin.source.get_skeleton())
		if skin.rid.is_valid():RenderingServer.free_rid(skin.rid)
		for proxy in skin.proxies:proxy.free()
	skins.clear();packets.clear();forward.clear();backward.clear();prepared=false
func _notification(what):
	if what==NOTIFICATION_PREDELETE:
		# The ScriptInstance is already being released here. Avoid dispatching
		# another script method; the live owner normally disposed these first.
		for skin in skins:
			if skin.rid.is_valid():RenderingServer.free_rid(skin.rid)
			for proxy in skin.proxies:proxy.free()
