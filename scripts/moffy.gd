class_name Moffy
extends Node3D
## Moffy: a large blue butterfly and Qaxlok's sidekick (the artist's own sculpt).
## She flutters along just behind his shoulder, flapping her wings, drifts around him when he stops,
## and now and then says something, in a little speech bubble over her head.

const QUIPS := [
	"Lovely day for being a butterfly. Bit dull for everything else.",
	"Chipper waved at me. Or swatted. Hard to tell.",
	"If you ever need a second opinion, I have two antennae.",
	"I’ve flown round this village nine thousand times. It’s still very nice.",
	"Have you talked to everyone? People love telling wizards their problems.",
	"Your Grimoire’s Quests page might jog your memory.",
]

var player: Node3D
var _model: Node3D
var _wl: Node3D
var _wr: Node3D
var _rest_l := 0.66
var _rest_r := 0.67
var _t := 0.0
var _vel := Vector3.ZERO
var _bubble: Label3D
var _bubble_t := 0.0
var _quip_t := 35.0
var _queue: Array = []

func _ready() -> void:
	var ps := load("res://art/moffy.glb") as PackedScene
	if ps:
		_model = ps.instantiate()
		Toon.apply_to_model(_model)
		_model.scale = Vector3.ONE * 0.85
		add_child(_model)
		_wl = _model.find_child("wingL", true, false) as Node3D
		_wr = _model.find_child("wingR", true, false) as Node3D
	_bubble = Label3D.new()
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.no_depth_test = true
	_bubble.font_size = 30
	_bubble.outline_size = 10
	_bubble.modulate = Color("#173a7a")
	_bubble.outline_modulate = Color("#f3f8ff")
	_bubble.width = 520
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.pixel_size = 0.0035
	_bubble.position = Vector3(0, 0.55, 0)
	_bubble.visible = false
	add_child(_bubble)
	top_level = true

## Say a line (or several, one after another) in her bubble.
func say(lines: Array) -> void:
	_queue.append_array(lines)
	if not _bubble.visible:
		_next_line()

func _next_line() -> void:
	if _queue.is_empty():
		_bubble.visible = false
		return
	var line: String = _queue.pop_front()
	_bubble.text = line
	_bubble.visible = true
	_bubble_t = clampf(2.0 + line.length() * 0.06, 3.0, 8.0)

func _process(delta: float) -> void:
	if player == null:
		return
	_t += delta
	var heading := player.rotation.y
	var moving := (player as CharacterBody3D).velocity.length() > 0.3 if player is CharacterBody3D else false
	# a spot over his left shoulder, a little behind; circling lazily when he stands still
	var side := Vector3(cos(heading), 0, -sin(heading))
	var back := -Vector3(sin(heading), 0, cos(heading))
	var goal := player.global_position + side * 0.75 + back * 0.6 + Vector3(0, 1.55, 0)
	if not moving:
		goal = player.global_position + Vector3(cos(_t * 0.5) * 1.1, 1.5 + sin(_t * 0.9) * 0.15, sin(_t * 0.5) * 1.1)
	goal.y += sin(_t * 2.3) * 0.08
	var to := goal - global_position
	if to.length() > 12.0:
		global_position = goal
	_vel = _vel.lerp(to * 3.0, clampf(delta * 3.0, 0.0, 1.0))
	global_position += _vel * delta
	var flat := Vector3(_vel.x, 0, _vel.z)
	if flat.length() > 0.15:
		rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), clampf(delta * 5.0, 0.0, 1.0))
	rotation.z = clampf(-_vel.x * 0.05, -0.3, 0.3)
	# wings: quick beats when flying, slow open-and-close when hovering
	var speed := 11.0 if _vel.length() > 0.6 else 5.0
	var ang := lerpf(0.12, 1.0, 0.5 + 0.5 * sin(_t * speed))
	if _wl:
		_wl.rotation.z = -(ang - _rest_l)
	if _wr:
		_wr.rotation.z = (ang - _rest_r)
	# speech
	if _bubble.visible:
		_bubble_t -= delta
		if _bubble_t <= 0.0:
			_next_line()
	else:
		_quip_t -= delta
		if _quip_t <= 0.0:
			_quip_t = randf_range(45.0, 80.0)
			say([QUIPS[randi() % QUIPS.size()]])
