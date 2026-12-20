extends "res://tools/journey_capture/first_day.gd"

## Replay from a generated checkpoint. Only the initial load uses the store.
## Show the actual result, including a retreat when the formation loses.
func _itinerary() -> void:
	var prefix:=""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--guild="):
			prefix=arg.trim_prefix("--guild=")
	if not _expect(prefix.is_absolute_path() and not prefix.contains("://"),"use --guild=<absolute checkpoint prefix>"):
		return
	var prior:=director.store
	director.store=CampaignStore.new(prefix)
	var message:=director.load_journey()
	director.store=prior
	var p:=clock.party()
	var b: Dictionary=p.company.band
	if not _expect(p.at=="halls" and b.rank==3 and b.joined.count(1)==12,"guild checkpoint / "+message):
		return
	var start_gold: int=p.gold
	var saved: int=b.rescued
	_note("halls · %d silver · fame %d"%[start_gold,p.fame])
	await _hold(1.46)
	_note("muster R")
	await _key(KEY_R)
	await _hold(4.15)
	await _map("Hall/Tab2")
	await _hold(3.19)
	await _map("Hall/Tab3",.41)
	await _hold(2.97)
	if not _expect(current_scene.get_node("Desk/Hall").picked==6,"fortress request"):
		return
	await _map("Hall/Field/Travel")
	await _arrive("")
	await _hold(1.04)
	await _map("Hall/Field/Combat")
	await _stage(JourneyDirector.FIELD)
	if _fail or not _expect(current_scene.allies.size()==5 and current_scene.foes.size()==4,"five versus four"):
		return
	await _stage(JourneyDirector.RELIEF)
	if _fail:
		return
	_note("field outcome "+str(director.relief))
	var won:bool=director.relief.outcome==Expedition.WIN
	await _hold(4.43)
	await _tap("Next")
	await _stage(JourneyDirector.MAP)
	if _fail:
		return
	if won:
		await _arrive("halls")
		if not _expect(p.gold>start_gold and b.rescued==saved+1,"guild payment"):
			return
	else:
		await _hold(.9)
	await _hold(1.47)
	await _key(KEY_R)
	await _hold(3.55)
	print("FULL_PARTY_COMPLETE silver=",p.gold," reports=",b.rescued," cues=",_seen)
	_note("finish")
	await _finish(0)
