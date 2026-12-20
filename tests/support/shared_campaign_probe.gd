extends SceneTree

## Run twice on a loopback port, with --world-host and --world-join. The host
## actually enters the local city, fights and returns while the guest responds
## to a crisis and follows the convoy. No scene or clock is faked.
var clock: CampaignClock
var flow: JourneyDirector
var guest := false
var second := 0
var host_entry := -1
var ordered := false
var entered := false
var contacted := false
var saw_duel_march := false
var saw_delivery := false
var resolved := false
var followed := false
var decided := false
var returned := false
var leaving := false
var finished := false
var started := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	started = Time.get_ticks_msec()
	clock = root.get_node("Campaign")
	flow = root.get_node("GameFlow")
	change_scene_to_file(flow.MAP)
	await scene_changed
	guest = clock.local_id!=1
	while Time.get_ticks_msec()-started < 62000:
		await process_frame
		if not clock.connected:
			continue
		var w := clock.world
		if second==0:
			for id: int in w.parties:
				if id>1:
					second = id
			if second==0:
				continue
		if not w.parties.has(second):
			if finished and not guest:
				await _finish()
				return
			break
		if not ordered and flow.at(flow.MAP):
			current_scene._request("move","wheat" if guest else "sunspire")
			ordered = true
		if w.parties[1].inside and host_entry<0:
			host_entry=w.tick
		var visitor: Dictionary = w.parties[second]
		if guest:
			if not resolved and visitor.at=="wheat":
				resolved = clock.order("resolve",Vector2.ZERO,"wheat",0)
			if host_entry>0 and visitor.fame==8 and not followed and w.tick>host_entry+35:
				current_scene._request("move","sunspire")
				followed = true
			if visitor.at=="sunspire" and w.events.has("sunspire") and w.events.sunspire.phase=="grain" and not decided:
				decided=clock.order("resolve",Vector2.ZERO,"sunspire",0)
				print("GUEST_SECOND_CHOICE tick=", w.tick, " host in city=", w.parties[1].inside)
			if decided and visitor.fame==14 and not w.parties[1].inside and not w.events.has("sunspire") and flow.at(flow.MAP):
				await create_timer(.7).timeout
				await _finish()
				return
			continue
		if not entered and clock.party().at=="sunspire" and flow.at(flow.MAP):
			current_scene._request("visit")
			entered=true
		if flow.at(flow.CITY) and not contacted:
			current_scene.get_node("HUD/Destination").pressed.emit()
			contacted=true
		if flow.at(flow.DUEL) and current_scene.running and not saw_duel_march and visitor.mode=="march" and visitor.fame==8 and visitor.pos.distance_to(w.sites.wheat.pos)>1.0:
			saw_duel_march=true
			print("HOST_DUEL_AND_GUEST_MARCH tick=",w.tick," guest position=",visitor.pos)
		if clock.party().inside and visitor.fame==14 and visitor.at=="sunspire":
			saw_delivery=true
		if flow.at(flow.REPORT) and saw_duel_march and not returned:
			print("HOST_REPORT ",flow.trip.report.outcome," tick=",w.tick)
			returned = flow.return_to_city()
		if returned and flow.at(flow.CITY) and not leaving and saw_delivery:
			current_scene.get_node("HUD/ExitAction").pressed.emit()
			leaving=true
		if leaving and flow.at(flow.MAP) and not clock.party().inside and saw_delivery and saw_duel_march:
			finished=true
	push_error("World sharing failed. tick=%d guest=%s inside=%d duel=%s delivery=%s" % [clock.world.tick,guest,host_entry,saw_duel_march,saw_delivery])
	quit(1)


func _finish() -> void:
	print("TWO_PLAYERS_OK guest=",guest," tick=",clock.world.tick," position=",clock.party().pos," fame=",clock.party().fame)
	await preload("res://tests/support/combat_teardown.gd").release(self,current_scene)
	quit(0)
