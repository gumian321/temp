extends "res://tests/test_native_pack_locals.gd"
func make_accelerator():
	var accelerator=Accelerator.new();accelerator.use_native_edge_pack=true;return accelerator
func extra_valid(accelerator)->bool:
	return accelerator._has_pack and accelerator._native_packs>0 and accelerator._kernel.call(&"pack_edges",[null]).is_empty() and accelerator._kernel.call(&"pack_edges",[{}]).is_empty()
func report_path()->String:return "res://artifacts/native-edge-pack-report.json"
