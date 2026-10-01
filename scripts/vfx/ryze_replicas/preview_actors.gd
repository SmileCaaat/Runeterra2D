extends Node3D

## Places the hero model and the dummies. Clip names come from the catalog.
## Dummy 0 is the primary target; the other two close a triangle behind it for bouncing skills.

const CASTER_POS := Vector3(0, 0, 3.2)
const DUMMY_POSITIONS: Array[Vector3] = [
	Vector3(0, 0, -3.2),
	Vector3(-1.6, 0, -6.0),
	Vector3(1.6, 0, -6.0),
]

var _caster_model: Node3D
var _caster: AnimationPlayer
var _dummies: Array[AnimationPlayer] = []
var _clips := {}
var _idle := ""
var _dummy_idle := ""
var _dummy_hit := ""
var _shown := ""
var _caster_token := 0
var _dummy_tokens: Array[int] = []


func show_hero(hero: Dictionary) -> void:
	var model_path := str(hero.get("model", ""))
	if model_path == "" or model_path == _shown:
		return
	_shown = model_path
	for child in get_children():
		child.queue_free()
	_caster_model = null
	_caster = null
	_dummies.clear()
	_dummy_tokens.clear()
	_clips = hero.get("clips", {})
	_idle = str(hero.get("idle_clip", ""))
	_dummy_idle = str(hero.get("dummy_idle_clip", ""))
	_dummy_hit = str(hero.get("dummy_hit_clip", ""))
	_caster_model = _spawn(model_path, CASTER_POS, PI)
	_caster = _find_player(_caster_model)
	_loop(_caster, _idle)
	var dummy_path := str(hero.get("dummy", ""))
	if dummy_path != "":
		for pos in DUMMY_POSITIONS:
			var player := _find_player(_spawn(dummy_path, pos, 0.0))
			_dummies.append(player)
			_dummy_tokens.append(0)
			_loop(player, _dummy_idle)


func play_skill(skill_id: String) -> void:
	var clip := str(_clips.get(skill_id, _idle))
	_caster_token += 1
	_play_once(_caster, clip, _idle, func() -> int: return _caster_token)


func play_dummy_hit(index := 0) -> void:
	if index < 0 or index >= _dummies.size():
		return
	_dummy_tokens[index] += 1
	_play_once(_dummies[index], _dummy_hit, _dummy_idle, func() -> int: return _dummy_tokens[index])


func _spawn(path: String, pos: Vector3, yaw: float) -> Node3D:
	var packed := load(path) as PackedScene
	var node := packed.instantiate() as Node3D
	add_child(node)
	node.position = pos
	node.rotation.y = yaw
	return node


func _find_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root
	var found := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	return found


func _loop(player: AnimationPlayer, clip: String) -> void:
	if player == null or clip == "" or not player.has_animation(clip):
		return
	var anim := player.get_animation(clip)
	if anim:
		anim.loop_mode = Animation.LOOP_LINEAR
	player.play(clip)


func _play_once(player: AnimationPlayer, clip: String, back_to: String, current_token: Callable) -> void:
	if player == null or clip == "" or not player.has_animation(clip):
		return
	var token: int = current_token.call()
	var anim := player.get_animation(clip)
	if anim:
		anim.loop_mode = Animation.LOOP_NONE
	player.play(clip)
	player.animation_finished.connect(func(anim_name: StringName) -> void:
		if token != current_token.call() or str(anim_name) != clip:
			return
		_loop(player, back_to)
	, CONNECT_ONE_SHOT)
