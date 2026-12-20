extends SceneTree

## Real navigation + scene transitions. The first bout resolves from AI decisions;
## a later loss and a simultaneous knockout exercise both safe-return branches.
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


func _album() -> void:
	var home:=flow.trip
	var key:="scratch-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	flow._visit_world(true)
	flow._open_album(key)
	var path:=ProjectSettings.globalize_path(flow._guest_album)
	_check(not FileAccess.file_exists(path),"fresh visitor has no album")
	flow.trip.leader=Expedition.LEADERS[1]
	flow.trip.enter_city()
	flow.trip.defeated=true
	_check(flow.trip.claim_seal() and not flow.trip.claim_seal(),"guest souvenir granted only once")
	flow._visit_world(false)
	_check(flow.trip==home and home.seals==0 and home.leader==Expedition.LEADERS[0],"guest album never updates local leader or purse")
	flow._visit_world(true)
	flow._open_album(key)
	_check(flow.trip.leader==Expedition.LEADERS[1] and flow.trip.seals==1,"rejoin with previous guest leader and seal")
	_check(flow.trip.location==&"" and not flow.trip.defeated and not flow.trip.chest_open,"a personal album never resumes a live encounter")
	flow._visit_world(false)
	_check(DirAccess.remove_absolute(path)==OK,"clean temporary visitor album")


func _run() -> void:
	flow=root.get_node("GameFlow")
	clock=root.get_node("Campaign")
	_album()
	_check(ProjectSettings.get_setting("application/run/main_scene")==flow.MAP,"adventure starts on the map")
	change_scene_to_file(flow.MAP)
	await scene_changed
	await process_frame
	_check(clock.connected and not flow.enter_city(),"cannot enter at origin")
	current_scene._request("move","sunspire")
	_check(clock.party().mode=="march" and not flow.enter_city(),"cannot enter while marching")
	var timeout := clock.world.tick+250
	while clock.party().at!="sunspire" and clock.world.tick<timeout:
		await process_frame
	_check(clock.party().at=="sunspire","overland destination")
	var anchor: Vector2 = clock.party().pos
	var t := clock.world.tick
	current_scene._request("visit")
	if not await _arrive(flow.CITY):
		await _done()
		return
	_check(get_nodes_in_group("hero_actor").is_empty(),"visual-only exploration")
	var site := current_scene.get_node("Entrance").position as Vector3
	var player := current_scene.get_node("Player") as CharacterBody3D
	_check(player.position==site and current_scene.get_node("Guard").visible,"first entrance")
	_check(not flow.trip.claim_seal(),"chest before victory")
	Input.action_press("battle_move_right")
	Input.action_press("battle_move_down")
	await create_timer(.23).timeout
	Input.action_release("battle_move_down")
	_check(player.position.x>site.x+.25 and player.position.z>site.z+.25,"8-way free walk")
	# Continue diagonally back to the direct lane, then hold right across loading.
	Input.action_press("battle_move_up")
	await create_timer(.23).timeout
	Input.action_release("battle_move_up")
	if not await _arrive(flow.DUEL):
		Input.action_release("battle_move_right")
		await _done()
		return
	Input.action_release("battle_move_right")
	_check(current_scene.running and not current_scene.leader.is_player_controlled(),"automatic start after both ready")
	_check(get_nodes_in_group("hero_actor").size()==2 and not current_scene.has_node("TrainingRosterRuntime"),"clean one-on-one")
	_check(current_scene.leader.get("target")==current_scene.guard and current_scene.guard.get("target")==current_scene.leader,"shared targeting")
	_check(not flow.meet_guard(Vector3.ZERO,Vector2.LEFT),"no duplicate trigger")
	var old_leader: WeakRef=weakref(current_scene.leader)
	var contact := flow.trip.contact
	var bearing := flow.trip.facing
	if not await _arrive(flow.REPORT,90.):
		await _done()
		return
	_check(old_leader.get_ref()==null,"duel freed before report")
	_check(flow.trip.report.outcome==Expedition.WIN,"natural melee victory in the current data")
	_check(flow.trip.report.elapsed>0 and flow.trip.report.damage.friendly>0 and flow.trip.report.damage.enemy>0,"final lifetime totals")
	_check(not flow.report_duel(Expedition.LOSS,0.),"cannot submit twice")
	_clear_combat()
	_check(clock.world.tick>t+100 and clock.party().inside,"world continued in town and arena")
	_check(flow.return_to_city() and not flow.return_to_city(),"one return")
	if not await _arrive(flow.CITY):
		await _done()
		return
	_check(current_scene.get_node("Player").position.is_equal_approx(contact) and current_scene._facing.is_equal_approx(bearing),"contact position and facing restored")
	_check(not current_scene.get_node("Guard").visible and not flow.meet_guard(contact,bearing),"defeated for this visit")
	current_scene.get_node("HUD/Destination").pressed.emit()
	timeout=clock.world.tick+65
	while not flow.trip.chest_open and clock.world.tick<timeout:
		await process_frame
	_check(flow.trip.seals==1 and not flow.trip.claim_seal(),"one seal per cleared visit")
	current_scene.get_node("HUD/ExitAction").pressed.emit()
	if not await _arrive(flow.MAP):
		await _done()
		return
	_check(clock.party().pos==anchor and not clock.party().inside,"party at city on exit")
	_clear_combat()
	current_scene._request("leader","",1)
	current_scene._request("visit")
	if not await _arrive(flow.CITY):
		await _done()
		return
	for verdict: StringName in [Expedition.LOSS,Expedition.DRAW]:
		current_scene.get_node("HUD/Destination").pressed.emit()
		if not await _arrive(flow.DUEL):
			await _done()
			return
		var blue: HeroInstance=current_scene.leader
		var red: HeroInstance=current_scene.guard
		_check(blue.get_combat_unit_definition().id==&"ryze" and blue.get("team")=="friendly" and red.get("team")=="enemy","reverse the matchup")
		current_scene.get_node("BattleHUD/Overlay/Authority").pressed.emit()
		_check(blue.is_player_controlled(),"optional takeover")
		blue.apply_root(.12)
		red.call("force_retarget_hostile")
		await create_timer(.27).timeout
		_check(current_scene.running and not flow.changing,"a temporary control effect is not death")
		blue.call("_die")
		if verdict==Expedition.DRAW:
			red.call("_die")
		if not await _arrive(flow.REPORT):
			await _done()
			return
		_check(flow.trip.report.outcome==verdict,"terminal result "+verdict)
		_clear_combat()
		flow.return_to_city()
		if not await _arrive(flow.CITY):
			await _done()
			return
		await create_timer(.51).timeout
		_check(flow.at(flow.CITY) and current_scene.get_node("Player").position==site and current_scene.get_node("Guard").visible,"safe return without immediate retrigger")
		_clear_combat()
	current_scene.get_node("HUD/ExitAction").pressed.emit()
	if not await _arrive(flow.MAP):
		await _done()
		return
	flow.open_training()
	if not await _arrive(flow.TRAINING):
		await _done()
		return
	_check(current_scene.has_node("Characters/EnemyTargetDummy1") and current_scene.get_node("BattleHUD").get_roster_panel()!=null,"independent training entry")
	current_scene.get_node("Return/Back").pressed.emit()
	if await _arrive(flow.MAP):
		_check(clock.party().pos==anchor and flow.trip.seals==1,"training leaves the visit record alone")
		_clear_combat()
	await _done()


func _done() -> void:
	print("ADVENTURE_LOOP checks=",checks," errors=",errors)
	await preload("res://tests/support/combat_teardown.gd").release(self,current_scene)
	quit(0 if errors.is_empty() else 1)
