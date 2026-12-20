extends "res://scripts/stages/combat_arena.gd"

## Each outing owns a fresh set of transient, scene-authored combat actors.
## Host data contains only stable character IDs and camp assignments. There
## are no private stat overrides and client input still uses the coordinator.
const F := preload("res://scripts/adventure/campaign/roadside.gd")
const Profiles := preload("res://scripts/adventure/member_profiles.gd")
const KITS := {
	&"garen":preload("res://scenes/units/garen.tscn"),
	&"ryze":preload("res://scenes/units/ryze.tscn"),
	&"crab":preload("res://scenes/units/scuttle_crab.tscn"),
}
const ENEMY_ORDER := [1,0,2,3,4]
## Presentation palettes are local to this instance. Terrain collision and
## focus limits remain those of the shared HD-2D arena profile.
const TERRAIN_PAINT:=[
	["b6936e","508457","a0a38c","578a42","81684c","8cbaca"],
	["9baebe","c2d8df","8397b4","80b0b3","748ea7","c3dcea"],
	["aa795f","826d3e","897573","774f3e","9c6351","c5836e"],
	["d3a670","af8a48","d1935c","bd9945","cf844d","f1ca8c"],
	["5f5e7d","315768","626685","245b60","4a4663","4fb3b4"],
	["9f8157","397f56","6a9680","39885e","578068","a3d9b9"],
]
const BIOME:=[0,1,2,0,3,1,5,5,0,4,0]
var ids:=PackedInt32Array()
var allies: Array[HeroInstance]=[]
var foes: Array[CharacterBody3D]=[]
var pin: Dictionary
var running:=false
var elapsed:=0.0
var _flow: JourneyDirector
var _clock: CampaignClock
var _complete:=false
var _retreat_until:=0.0
var _prepared:=false


func _enter_tree() -> void:
	_flow=get_node("/root/GameFlow")
	_clock=get_node("/root/Campaign")
	$Characters.process_mode=PROCESS_MODE_DISABLED
	$BattleControlCoordinator.process_mode=PROCESS_MODE_DISABLED
	if _flow.relief.is_empty() or not _active():
		push_error("Field battle requires a confirmed roadside intervention")
		return
	var line: PackedInt32Array=_flow.relief.line
	pin=F.A.SITES[_flow.relief.index]
	ids=Profiles.fighters(line)
	for id in ids:
		var actor:=_spawn(Profiles.kit(id,_flow.trip),line.find(id),true) as HeroInstance
		if not actor:
			return
		allies.append(actor)
	for i in pin.foes.size():
		var enemy:=_spawn(StringName(pin.foes[i]),ENEMY_ORDER[i],false)
		if not enemy:
			return
		foes.append(enemy)
	_prepared=true


func _spawn(kit: StringName, slot: int, friendly: bool) -> CharacterBody3D:
	var marker: Marker3D=$Markers.get_node_or_null(("Left" if friendly else "Right")+str(slot))
	if not KITS.has(kit) or not marker:
		push_error("Missing field participant or seat %s %s" % [kit,slot])
		return null
	var actor:=KITS[kit].instantiate() as CharacterBody3D
	if not actor or (kit!=&"crab" and not actor is HeroInstance):
		push_error("Invalid field kit %s" % kit)
		if actor:
			actor.free()
		return null
	actor.name=("Traveler" if friendly else "Roadblock")+str(slot)
	actor.position=marker.position
	if actor is HeroInstance:
		actor.set("team","friendly" if friendly else "enemy")
		if friendly:
			actor.add_to_group(&"player_actor")
		if kit==&"ryze":
			actor.set("enabled",true)
		actor.get_node("AIStateLabel").visible=false
	else:
		actor.get_node("StateLabel").visible=false
	$Characters.add_child(actor)
	return actor


func _active() -> bool:
	if not _clock.connected or _clock.party().is_empty():
		return false
	var current: Dictionary=_clock.party().company.band.job
	return current.get("phase","")=="field" and current.index==_flow.relief.index and current.start==_flow.relief.start


func _ready() -> void:
	super()
	set_meta(&"stage_mode",&"encounter")
	process_physics_priority=1000
	if not _prepared or active_stage_profile.is_empty():
		return
	_landscape()
	for actor: CharacterBody3D in allies+foes:
		if not actor.is_in_group(&"combat_target") or actor.process_mode==PROCESS_MODE_DISABLED:
			push_error("Field participant failed to initialize: %s" % actor.name)
			_prepared=false
			return
		if actor is HeroInstance:
			if actor.get_combat_unit_definition()==null:
				push_error("Missing field unit definition: %s" % actor.name)
				_prepared=false
				return
			actor.call(&"force_retarget_hostile")
		else:
			var lane:=PackedVector3Array([$Markers/Right0.position,$Markers/Right2.position])
			actor.call(&"configure_route",lane,$Markers/Right1.position)
	$BattleHUD/Overlay/Authority.pressed.connect($BattleControlCoordinator.toggle_control)
	$BattleHUD/Overlay/Retreat.pressed.connect(_ask_retreat)
	if _flow.changing:
		await _flow.arrived
	if not is_inside_tree() or not _active():
		return
	$BattleControlCoordinator.wait_for_movement_release()
	$BattleControlCoordinator.process_mode=PROCESS_MODE_INHERIT
	$Characters.process_mode=PROCESS_MODE_INHERIT
	running=true


func _landscape() -> void:
	var realm: int=_clock.world.sites[pin.home].realm
	var palette: Array=TERRAIN_PAINT[BIOME[realm]]
	var road: ShaderMaterial=$World/Ground/GroundMesh.material_override
	road.set_shader_parameter(&"shallow",pin.foes.has("crab"))
	for i in 3:
		road.set_shader_parameter([&"soil",&"turf",&"rock"][i],Color(palette[i]))
	for mesh: MeshInstance3D in [$World/Crossroads/Banks,$World/Crossroads/Wildflowers]:
		var paint:=mesh.material_override as ShaderMaterial
		paint.set_shader_parameter(&"leaves",Color(palette[3]))
		paint.set_shader_parameter(&"clay",Color(palette[4]))
		paint.set_shader_parameter(&"haze",Color(palette[5]))
	var env: WorldEnvironment=$Environment
	env.environment=env.environment.duplicate()
	env.environment.fog_light_color=Color(palette[5])
	if realm==9:
		env.environment.fog_depth_begin=26.
		env.environment.fog_depth_end=55.


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and running:
		_ask_retreat()
		get_viewport().set_input_as_handled()


func _ask_retreat() -> void:
	if not running:
		return
	if _retreat_until>elapsed:
		_complete=true
		running=false
		_finish.call_deferred(&"retreat")
	else:
		_retreat_until=elapsed+3.
		$BattleHUD/Overlay/Retreat.caption="再按一次撤退"


func _process(delta: float) -> void:
	if _flow.changing or _complete:
		return
	if not _prepared or not _active():
		_complete=true
		$BattleControlCoordinator.process_mode=PROCESS_MODE_DISABLED
		$Characters.process_mode=PROCESS_MODE_DISABLED
		if _clock.connected and _active():
			var q:=F.quote(_clock.world,_clock.party(),"withdraw",pin.home,_flow.relief.index)
			if not q.is_empty():
				_clock.order(q.action,Vector2.ZERO,q.site,q.choice,q.stamp)
		_flow.leave_field()
		return
	super(delta)
	if running:
		_check_participants()


func _physics_process(delta: float) -> void:
	if running:
		elapsed+=delta
		if _retreat_until>0.0 and _retreat_until<=elapsed:
			_retreat_until=0.
			$BattleHUD/Overlay/Retreat.caption="撤退  Esc"
		_check_participants()


## Monsters return to the river before disappearing. Count that state as a
## defeat immediately. No combat groups, summons or lingering projectiles can
## add participants. A dead commander alone does not terminate the outing.
func _check_participants() -> void:
	if _complete:
		return
	var available:= -1
	for i in allies.size():
		if not allies[i].get("is_dead"):
			available=i
			break
	if available>=0 and _opposition():
		if _hud.get_selected_hero().get("is_dead"):
			_hud.select_hero(available)
		return
	_complete=true
	running=false
	$BattleControlCoordinator.process_mode=PROCESS_MODE_DISABLED
	_finish.call_deferred(&"")


func _opposition() -> bool:
	for actor: CharacterBody3D in foes:
		if not is_instance_valid(actor):
			continue
		if actor is HeroInstance:
			if not actor.get("is_dead"):
				return true
		elif actor.call(&"is_targetable"):
			return true
	return false


func _finish(outcome: StringName) -> void:
	if not is_inside_tree() or _flow.changing:
		return
	process_mode=PROCESS_MODE_DISABLED
	var standing:=false
	var health:={}
	for i in allies.size():
		health[ids[i]]=float(allies[i].call("get_health_ratio"))
		standing=standing or not allies[i].get("is_dead")
	if outcome==&"":
		outcome=Expedition.WIN if standing else (Expedition.LOSS if _opposition() else Expedition.DRAW)
	if not _flow.field_result(outcome,elapsed,health):
		push_error("Missing field report or invalid journey state")
