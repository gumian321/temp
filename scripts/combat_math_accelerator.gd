extends RefCounted
## Optional exact math only. Failed loads/unsupported platforms retain GDScript.
const DESCRIPTOR="native_runtime/combat_math/combat_math.gdextension"
static var kernel:RefCounted
static var attempted=false
static func ready()->bool:
	if attempted:return kernel!=null
	attempted=true
	var version=Engine.get_version_info()
	if OS.get_name()!="Windows" or Engine.get_architecture_name()!="x86_64" or int(version.major)!=4 or int(version.minor)!=6 or int(version.patch)!=3:return false
	if Vector2(16777216.0,0).x+1.0==Vector2(16777217.0,0).x:return false
	if not ClassDB.class_exists(&"CombatMathKernel"):
		var base=OS.get_executable_path().get_base_dir() if OS.has_feature("template") else ProjectSettings.globalize_path("res://")
		var path=base.path_join(DESCRIPTOR)
		if not FileAccess.file_exists(path):return false
		var status=GDExtensionManager.load_extension(path)
		if status not in [GDExtensionManager.LOAD_STATUS_OK,GDExtensionManager.LOAD_STATUS_ALREADY_LOADED]:return false
	if ClassDB.class_exists(&"CombatMathKernel"):kernel=ClassDB.instantiate(&"CombatMathKernel")
	return kernel!=null and kernel.has_method(&"compute")
static func compute(operation:int,input:Array)->Array:
	return kernel.call(&"compute",operation,input) if ready() else []
