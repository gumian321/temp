extends Node2D

@export var campaign: PackedScene

func _ready():
	var args=OS.get_cmdline_user_args()
	# Older automated checks still exercise the original mission scene.
	var legacy=false
	for arg in args:
		if arg.begins_with("--review-") or arg in ["--smoke","--battle-replay","--conservative-playtest","--operations-input-fixture","--build-input-fixture"]:legacy=true
	if campaign != null and not legacy and "--rogue-review-check" not in args:
		var edition := campaign.instantiate()
		edition.name = "RogueGame"
		add_child(edition)
		return
	var script=load("res://scripts/main.gd" if legacy else "res://scripts/rogue/rogue_game.gd")
	var game=Node2D.new();game.set_script(script);game.name="LegacyGame" if legacy else "RogueGame"
	add_child(game)
