extends "res://tests/test_actor_flight_batch.gd"
func _initialize():
	# This large-coordinate case now validates the shipped actor path. The
	# historical prototype patches a shader section already present in production.
	OS.set_environment("RBPEW_PROTO_ACTOR_CLAMP","0")
	OS.set_environment("RBPEW_PROTO_ACTOR_SCREEN","1")
	OS.set_environment("RBPEW_PROTO_ACTOR_LARGE_SPACE","1")
	OS.set_environment("RBPEW_PROTO_ACTOR_PRODUCTION","1")
	super._initialize()
