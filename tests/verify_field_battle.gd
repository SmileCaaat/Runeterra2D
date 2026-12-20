extends SceneTree

## Run the first hire through a real AI battle, then check five seats,
## focus handoff, retreat, a party wipe and host-side expiry.
const F:=preload("res://scripts/adventure/campaign/roadside.gd")
const R:=F.R
var world: OverlandWorld
var p: Dictionary
var flow: JourneyDirector
var clock: CampaignClock
var errors: Array[String]=[]
var checks:=0


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, message: String) -> void:
	checks+=1
	if not value:
		errors.append(message)
		push_error(message)


func _arrive(path: String, limit := 9.0) -> bool:
	var remaining := limit
	while not flow.at(path) and remaining>0:
		await physics_frame
		remaining -= 1./Engine.physics_ticks_per_second
	await process_frame
	var reached := flow.at(path)
	_check(reached,"Expected "+path)
	return reached


func _clear_combat() -> void:
	var cutin := root.get_node("AwakeningCutIn") as AwakeningCutInManager
	_check(not cutin.voice_player.playing and cutin.pending_requests.is_empty() and cutin.active_slots.is_empty(),"cut-in and voice cleared")
	_check(get_nodes_in_group("hero_actor").is_empty() and get_nodes_in_group("combat_target").is_empty(),"old combatants retired")
	_check(root.get_node("CombatStats").snapshot(&"damage").rows.is_empty(),"no carried damage")
	_check(not root.disable_3d,"root rendering available")


func _order(action: String, key: int) -> bool:
	var q: Dictionary
	if action in R.ORDERS:
		q=R.quote(world,p,action,p.at,key)
	else:
		q=F.quote(world,p,action,F.A.SITES[key].home,key)
	return not q.is_empty() and clock.order(action,Vector2.ZERO,q.site,q.choice,q.stamp)


func _walk() -> void:
	for i in 5000:
		if p.mode!="march":
			return
		world.advance()
	_check(false,"route did not complete")


func _run() -> void:
	flow=root.get_node("GameFlow")
	clock=root.get_node("Campaign")
	_check(change_scene_to_file(flow.MAP)==OK,"start on map")
	if not await _arrive(flow.MAP):
		await _done()
		return
	world=clock.world
	p=clock.party()
	_check(clock.order("move",Vector2.ZERO,"wheat"),"first leg")
	_walk()
	_check(_order("recruit",1) and _order("deploy",8),"hire a second fighter")
	_check(_order("pursue",0),"visit shallows")
	_walk()
	var before: int=p.gold
	_check(_order("intervene",0),"begin rescue")
	if not await _arrive(flow.FIELD):
		await _done()
		return
	_check(current_scene.running and current_scene.allies.size()==2 and current_scene.foes.size()==1,"ready from private formation")
	_check(current_scene.get_node("World/Crossroads").visible and not current_scene.get_node("World/Sunspire").visible,"roadside variant")
	_check(current_scene.get_node("World/Ground/GroundMesh").mesh.size==Vector3(64,.5,28),"arena dimensions")
	_check(current_scene.ids==PackedInt32Array([0,1]) and not current_scene.allies[0].is_player_controlled(),"autonomous roster")
	if not await _arrive(flow.RELIEF,55.):
		await _done()
		return
	_clear_combat()
	_check(flow.relief.outcome==Expedition.WIN and flow.relief.damage>0 and flow.relief.health.size()==2,"actual first win")
	_check(p.gold==before and p.company.band.rescued==0,"no silver for exiting a scene")
	for i in 365:
		if not current_scene.get_node("Next").disabled:
			break
		await physics_frame
	current_scene.get_node("Next").pressed.emit()
	if not await _arrive(flow.MAP):
		await _done()
		return
	_walk()
	_check(p.at=="wheat" and p.gold==before+14 and p.company.band.rescued==1 and p.fame==2,"physical hand-off")
	_check(R.filled(R.ready(p,world.tick))==1 and p.company.band.service[1]==1,"companion rests")
	var b: Dictionary=p.company.band
	for i in R.C.RECOVERY[0]:
		world.advance()
	b.rank=3
	b.line=PackedInt32Array([3,0,2,1,4])
	for id in b.line:
		b.joined[id]=1
	flow.trip.leader=&"ryze"
	await _defeat()
	await _withdraw()
	await _expire()
	await _done()


func _enter(id: int) -> bool:
	p.food=10
	_check(_order("pursue",id),"order march")
	_walk()
	_check(_order("intervene",id),"order assembly")
	return await _arrive(flow.FIELD)


func _defeat() -> void:
	var coins: int=p.gold
	if not await _enter(6):
		return
	var roster: Array=current_scene.allies
	var hud: CombatHUD=current_scene.get_node("BattleHUD")
	var control: BattleControlCoordinator=current_scene.get_node("BattleControlCoordinator")
	_check(roster.size()==5 and current_scene.foes.size()==4 and hud.get_friendly_heroes().size()==5,"five on four")
	_check(roster[0].get_combat_unit_definition().id==&"ryze" and roster[3].get_combat_unit_definition().id==&"garen","local role swap")
	for i in roster.size():
		var slot: int=p.company.band.line.find(current_scene.ids[i])
		_check(roster[i].name=="Traveler%d"%slot and roster[i].is_in_group(&"friendly_actor"),"physical seat %d"%slot)
	var key:=InputEventAction.new()
	key.action=&"battle_hero_5"
	key.pressed=true
	control._unhandled_input(key)
	_check(hud.get_selected_hero()==roster[4],"F5 focus")
	control.toggle_control()
	_check(roster[4].is_player_controlled(),"take over companion")
	hud.select_next_hero()
	_check(hud.get_selected_hero()==roster[0] and not roster[4].is_player_controlled(),"cycle to commander")
	roster[0].call("_die")
	await physics_frame
	await physics_frame
	_check(current_scene.running and hud.get_selected_hero()==roster[1],"surviving officer takes focus")
	hud.select_hero(0)
	_check(hud.get_selected_hero()==roster[1],"no focus on fallen")
	for i in range(1,roster.size()):
		roster[i].call("_die")
	if await _arrive(flow.RELIEF):
		_check(flow.relief.outcome==Expedition.LOSS and flow.relief.health.size()==5,"full defeat")
		current_scene.get_node("Next").pressed.emit()
		if await _arrive(flow.MAP):
			_clear_combat()
			_check(p.gold==coins and p.company.band.job.is_empty() and p.mode=="idle","no victory on wipe")


func _withdraw() -> void:
	if not await _enter(1):
		return
	var button: Button=current_scene.get_node("BattleHUD/Overlay/Retreat")
	button.pressed.emit()
	_check(current_scene.running,"one click cannot forfeit")
	button.pressed.emit()
	if await _arrive(flow.RELIEF):
		_check(flow.relief.outcome==&"retreat","retreat report")
		current_scene.get_node("Next").pressed.emit()
		if await _arrive(flow.MAP):
			_clear_combat()
			_check(p.company.band.job.is_empty() and p.company.band.rescued==1,"withdraw without extra claim")


func _expire() -> void:
	if not await _enter(3):
		return
	for i in F.A.TIMEOUT:
		world.advance()
	if await _arrive(flow.MAP):
		_clear_combat()
		_check(p.company.band.job.is_empty() and flow.relief.is_empty() and p.company.band.rescued==1,"map after server timeout")


func _done() -> void:
	print("FIELD_BATTLE checks=",checks," errors=",errors)
	await preload("res://tests/support/combat_teardown.gd").release(self,current_scene)
	quit(0 if errors.is_empty() else 1)
