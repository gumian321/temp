extends "res://tests/test_skill_growth_run.gd"
func execute():
	var manifest_path=OS.get_environment("RBPEW_GROWTH_SOURCE_MANIFEST")
	if manifest_path.is_empty():manifest_path="res://backup/releases/Centipede-Windows/source-manifest.json"
	var expected=JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not expected is Dictionary:printerr("ERROR: Expected an exported runtime source manifest");quit(2);return
	var observed:Dictionary={}
	for path in expected:observed[path]=FileAccess.get_sha256(source_path(path))
	var passed=observed==expected
	print(JSON.stringify({"passed":passed,"fingerprints":observed.size(),"missing":observed.keys().filter(func(k):return observed[k].is_empty())}));quit(0 if passed else 1)
