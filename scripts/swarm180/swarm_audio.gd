extends Node
## 音乐只跟随实战时间。声音只在本场景生效，不改系统或全局总线。
const SCORE = preload("res://assets/swarm180/hunt.ogg")
# 原始采样、声压修正、最短触发间隔。将同一帧击破的整群虫子归为一次声音。
const FX := {
	"gem":[preload("res://assets/swarm180/sfx/gem.wav"),-8.0,0.060],
	"pip":[preload("res://assets/swarm180/sfx/pip.wav"),-17.0,0.145],
	"crack":[preload("res://assets/swarm180/sfx/crack.wav"),-8.0,0.108],
	"gulp":[preload("res://assets/swarm180/sfx/gulp.wav"),-5.0,0.135],
	"needle":[preload("res://assets/swarm180/sfx/needle.wav"),-10.0,0.182],
	"shell":[preload("res://assets/swarm180/sfx/shell.wav"),-6.0,0.235],
	"hurt":[preload("res://assets/swarm180/sfx/hurt.wav"),-5.0,0.262],
	"sweep":[preload("res://assets/swarm180/sfx/sweep.wav"),-19.0,0.390],
	"feast":[preload("res://assets/swarm180/sfx/feast.wav"),-9.0,1.32],
	"grow":[preload("res://assets/swarm180/sfx/grow.wav"),-11.0,0.41],
}
const VOLUME := -12.0
var score := AudioStreamPlayer.new()
var pool: Array[AudioStreamPlayer] = []
var last := {}
var muted := false
var consecutive := 0
var rng := RandomNumberGenerator.new()

func _ready():
	add_child(score)
	score.volume_db = VOLUME
	score.stream = SCORE
	for i in 18:
		var voice := AudioStreamPlayer.new()
		pool.append(voice)
		add_child(voice)

func begin():
	last.clear()
	for voice in pool: voice.stop()
	score.stop()
	score.stream_paused = false
	score.play()

func hold(value: bool, battle_time: float):
	if not (score.playing or score.stream_paused): return
	var resuming := not value and score.stream_paused
	score.stream_paused = value
	# Readjust only at the break between a draft and combat, never during movement.
	if resuming and absf(score.get_playback_position()-battle_time)>0.33:
		score.seek(battle_time)

func end():
	score.stop()

func toggle():
	muted = not muted
	score.volume_db = -80.0 if muted else VOLUME
	if muted:
		for voice in pool: voice.stop()
	else:
		play("gem")

func play(kind: String):
	if muted or not FX.has(kind): return
	var clock := Time.get_ticks_usec()*0.000001
	var wait: float = clock-last.get(kind,-3.0)
	var info: Array = FX[kind]
	if wait < info[2]: return
	last[kind] = clock
	for voice in pool:
		if voice.playing: continue
		voice.stream = info[0]
		voice.volume_db = info[1]
		var pitch := rng.randf_range(0.93,1.065)
		if kind == "gem":
			consecutive = mini(7,consecutive+1) if wait<0.30 else 0
			pitch = 0.97+consecutive*0.055 + rng.randf_range(-0.015,0.015)
		elif kind == "sweep":
			pitch *= 1.34
		elif kind in ["grow","feast"]:
			pitch = 1.0
		voice.pitch_scale = pitch
		voice.play()
		return
