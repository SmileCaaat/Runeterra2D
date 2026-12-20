extends "res://scripts/stages/combat_arena.gd"

## The encounter has exactly two authored participants. Only those two death
## flags can end it, regardless of target groups, roots, summons or casts.
var leader: HeroInstance
var guard: HeroInstance
var elapsed := 0.0
var running := false
var _ending := false
var _flow: JourneyDirector


func _enter_tree() -> void:
	_flow = get_node("/root/GameFlow")
	$Characters.process_mode = PROCESS_MODE_DISABLED
	$BattleControlCoordinator.process_mode = PROCESS_MODE_DISABLED
	var melee := $Characters/Garen as HeroInstance
	var mage := $Characters/Ryze as HeroInstance
	leader = melee if _flow.trip.leader==&"garen" else mage
	guard = mage if leader==melee else melee
	leader.set("team","friendly")
	leader.add_to_group(&"player_actor")
	guard.set("team","enemy")
	leader.position = $Markers/PlayerSpawn.position
	guard.position = $Markers/EnemySpawn.position
	mage.set("enabled",true)
	for hero: HeroInstance in [leader,guard]:
		hero.get_node("AIStateLabel").visible = false


func _ready() -> void:
	super()
	set_meta(&"stage_mode",&"encounter")
	process_physics_priority = 1000
	if _flow.trip.encounter!=Expedition.GUARD or active_stage_profile.is_empty():
		push_error("The duel requires an active gate trial. Start from the campaign map.")
		return
	for hero: HeroInstance in [leader,guard]:
		if hero.get_combat_unit_definition()==null or hero.process_mode==PROCESS_MODE_DISABLED or not hero.is_in_group(&"combat_target"):
			push_error("Participant failed to initialize: %s" % hero.name)
			return
	if _flow.changing:
		await _flow.arrived
	if not is_inside_tree():
		return
	$BattleControlCoordinator.wait_for_movement_release()
	$BattleControlCoordinator.process_mode = PROCESS_MODE_INHERIT
	$Characters.process_mode = PROCESS_MODE_INHERIT
	$BattleHUD/Overlay/Authority.pressed.connect($BattleControlCoordinator.toggle_control)
	for hero: HeroInstance in [leader,guard]:
		hero.call(&"force_retarget_hostile")
	running = true


func _physics_process(delta: float) -> void:
	if running:
		elapsed += delta
		_check_deaths()


## A timed cast or a collision callback can resolve after the actors' physics
## callbacks. Sample the end of both batches and defer the verdict exactly once.
func _process(delta: float) -> void:
	super(delta)
	if running:
		_check_deaths()


func _check_deaths() -> void:
	if _ending or (not leader.get("is_dead") and not guard.get("is_dead")):
		return
	_ending = true
	running = false
	$BattleControlCoordinator.process_mode = PROCESS_MODE_DISABLED
	_finish.call_deferred()


func _finish() -> void:
	var a := bool(leader.get("is_dead"))
	var b := bool(guard.get("is_dead"))
	process_mode = PROCESS_MODE_DISABLED
	var result := Expedition.DRAW if a and b else (Expedition.LOSS if a else Expedition.WIN)
	if not _flow.report_duel(result,elapsed):
		push_error("Gate trial could not submit its terminal result")
