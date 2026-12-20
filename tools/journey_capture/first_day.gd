extends SceneTree

## A fresh solo playthrough. The only driver is viewport input. Wait on
## observed arrivals and combat results, never mutate the clock, wallet,
## roster, damage, campaign or scene after the normal initial load.
const POINTER:=preload("res://tools/journey_capture/cursor.tscn")
var fps:=60.
var cursor: Control
var director: JourneyDirector
var clock: CampaignClock
var sound: Node
var _start:=0
var _fail:=false
var _done:=false
var _seen:={}


func _initialize() -> void:
	call_deferred("_start_trip")


func _note(label: String) -> void:
	print("SHOT    %07.2f    %s"%[(Engine.get_process_frames()-_start)/fps,label])


func _expect(ok: bool, subject: String) -> bool:
	if not ok and not _fail:
		_fail=true
		push_error("Rehearsal interrupted at "+subject)
		_note("STOP "+subject)
		_finish(1)
	return ok


func _finish(code: int) -> void:
	if _done:
		return
	_done=true
	sound.finish_playback()
	await preload("res://tests/support/combat_teardown.gd").release(self)
	for i in 16:
		await process_frame
	quit(code)


func _hold(seconds: float) -> void:
	for i in roundi(fps*seconds):
		if _fail:
			break
		await process_frame


func _key(code: Key) -> void:
	if _fail:
		return
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)
		await process_frame


func _point(at: Vector2, seconds:=.63) -> void:
	var from: Vector2=cursor.point
	var steps:=maxi(1,roundi(seconds*fps))
	var bend:=from.direction_to(at).orthogonal()*minf(35.,at.distance_to(from)*.107)
	for i in range(1,steps+1):
		var ratio:=float(i)/steps
		var motion:=InputEventMouseMotion.new()
		var pos:=from.lerp(at,smoothstep(0.,1.,ratio))+bend*sin(PI*ratio)
		motion.position=pos
		motion.global_position=pos
		motion.relative=pos-cursor.point
		cursor.move(pos)
		root.push_input(motion,true)
		await process_frame


func _click(at: Vector2, speed:=.63, button:=MOUSE_BUTTON_LEFT) -> void:
	if _fail:
		return
	await _point(at,speed)
	await _hold(.118)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=button
		e.position=at
		e.global_position=at
		e.pressed=down
		cursor.press(down)
		root.push_input(e,true)
		await _hold(.092)


func _tap(path: String, speed:=.63) -> void:
	if _fail:
		return
	var b:=current_scene.get_node_or_null(path) as Button
	if not _expect(b!=null and b.is_visible_in_tree() and not b.disabled,path):
		return
	_note(path)
	await _click(b.get_global_rect().get_center(),speed)


func _map(path: String, speed:=.59) -> void:
	await _tap("Desk/"+path,speed)


func _site(key: String, direct: bool) -> void:
	if _fail:
		return
	var icons: AtlasSymbols=current_scene.get_node("Desk/Symbols")
	if not _expect(icons._boxes.has(key),"off-screen "+key):
		return
	var target: Vector2=icons._boxes[key].get_center()
	if not _expect(icons.site_at(target)==key,"site "+key):
		return
	_note("inspect "+key)
	await _click(target,.72,MOUSE_BUTTON_RIGHT if direct else MOUSE_BUTTON_LEFT)


func _arrive(site: String) -> void:
	if _fail:
		return
	for i in int(90*fps):
		if clock.party().mode!="march":
			break
		await process_frame
	var p:=clock.party()
	_expect(p.at==site and p.mode=="idle","stop at "+site+" vs "+p.at)
	_note("arrived "+site+" · %d silver · fame %d"%[p.gold,p.fame])
	await _hold(.76)


func _stage(path: String, limit:=90.) -> void:
	if _fail:
		return
	for i in int(fps*limit):
		if director.at(path):
			break
		await process_frame
	_expect(director.at(path),"enter "+path)
	_note(path.get_file())


func _start_trip() -> void:
	clock=root.get_node("Campaign")
	director=root.get_node("GameFlow")
	sound=director.get_node("Sound")
	if not _expect(OS.get_cmdline_user_args().has("--preview-audio"),"use -- --preview-audio for neutral local sound settings"):
		return
	for arg: String in OS.get_cmdline_user_args():
		if not _expect(not arg.begins_with("--world-"),"solo demonstration only"):
			return
		if arg.begins_with("--fps="):
			fps=clampf(float(arg.get_slice("=",1)),24.,60.)
	var layer:=POINTER.instantiate()
	root.add_child(layer)
	cursor=layer.get_node("Pointer")
	sound.cue_played.connect(func(key: StringName) -> void: _seen[key]=_seen.get(key,0)+1)
	change_scene_to_file(JourneyDirector.MAP)
	await scene_changed
	_start=Engine.get_process_frames()
	await _itinerary()


## Begin once the map, cursor and neutral audio settings are ready. Each
## itinerary drives the visible UI and tears down its own final scene.
func _itinerary() -> void:
	var p:=clock.party()
	if not _expect(p.gold==32 and p.company.band.joined.count(1)==1,"fresh journey"):
		return
	_note("first light")
	await _hold(2.2)
	await _map("Atlas")
	await _hold(2.66)
	await _map("Politics",.42)
	await _hold(2.1)
	await _key(KEY_TAB)
	await _hold(.52)
	await _key(KEY_M)
	await _hold(1.8)
	await _site("wheat",false)
	await _hold(1.48)
	await _map("Inspect/Action")
	await _arrive("wheat")
	await _hold(.56)
	await _map("Inspect/OptionA")
	await _hold(1.21)
	await _map("Inspect/Find")
	await _hold(1.84)
	await _map("Hall/Recruit/Go",.81)
	await _hold(1.33)
	await _map("Hall/Line/Slot3")
	await _hold(1.21)
	await _map("Hall/Tab0")
	await _hold(1.64)
	await _map("Hall/Recruit/Go")
	await _hold(.91)
	await _map("Hall/Line/Assign",.48)
	await _hold(1.13)
	await _map("Hall/Tab2")
	await _hold(2.45)
	_expect(p.company.band.posts[1]==2 and p.company.band.line[3]==1,"duty and line")
	await _map("Hall/Tab3",.38)
	await _hold(2.35)
	await _map("Hall/Field/Travel")
	await _arrive("")
	await _hold(1.02)
	await _map("Hall/Field/Combat")
	await _stage(JourneyDirector.FIELD,6.)
	await _stage(JourneyDirector.RELIEF)
	if _fail:
		return
	_note("field outcome "+str(director.relief))
	if not _expect(director.relief.outcome==Expedition.WIN,"convoy safe"):
		return
	await _hold(4.04)
	await _tap("Next")
	await _stage(JourneyDirector.MAP)
	await _arrive("wheat")
	await _hold(1.36)
	_expect(p.company.band.rescued==1 and p.gold>=20,"payment and return")
	await _key(KEY_R)
	await _hold(.64)
	await _map("Hall/Tab2")
	await _hold(1.76)
	await _map("Hall/Camp/Advance")
	await _hold(.95)
	await _map("Hall/Camp/Advance",.048)
	await _hold(2.18)
	await _map("Hall/Tab4")
	await _hold(2.12)
	await _map("Hall/Work/Select1")
	await _hold(1.17)
	await _map("Hall/Work/Select1",.048)
	await _hold(1.7)
	await _map("Hall/Close")
	await _hold(.96)
	if not _expect(p.company.band.rank==1 and p.company.band.vocation==1,"chartered patrol"):
		return
	await _capital()
	if _fail:
		return
	print("JOURNEY_CAPTURE complete  cues=",_seen)
	_note("finish")
	await _finish(0)


func _capital() -> void:
	await _site("sunspire",true)
	await _arrive("sunspire")
	await _hold(1.43)
	await _map("Inspect/Action")
	await _stage(JourneyDirector.CITY,6.)
	await _hold(2.8)
	await _tap("HUD/Destination")
	await _stage(JourneyDirector.DUEL,20.)
	await _stage(JourneyDirector.REPORT)
	if _fail:
		return
	_note("duel "+str(director.trip.report.outcome))
	await _hold(3.94)
	await _tap("Ledger/Return")
	await _stage(JourneyDirector.CITY)
	if director.trip.defeated:
		await _hold(.76)
		await _tap("HUD/Destination")
		for i in int(10*fps):
			await process_frame
			if director.trip.chest_open:
				break
		_expect(director.trip.chest_open,"open chest")
		_note("seal")
		await _hold(1.58)
	await _hold(2.)
