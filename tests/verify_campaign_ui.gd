extends SceneTree

## Use real viewport key and pointer dispatch. Scratch records are isolated
## from the user's journey. No public endpoint or stored identity is needed.
var _errors: Array[String] = []
var _checks:=0
var _clock: CampaignClock
var _flow: JourneyDirector
var _desk: Control
var _book: Control
var _view: AtlasCamera
var _prefix: String


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, reason: String) -> void:
	_checks+=1
	if not ok:
		_errors.append(reason)
		push_error(reason)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


## The view interpolates by delta. Give it simulated seconds, independent
## of rendering cadence on an uncapped headless runner.
func _settle() -> void:
	var limit:=create_timer(3.5)
	while _view.is_flying() and limit.time_left>0:
		await process_frame
	await create_timer(.21).timeout


func _key(code: Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)
		await process_frame


func _click(at: Vector2, button:=MOUSE_BUTTON_LEFT) -> void:
	var pointer:=InputEventMouseMotion.new()
	pointer.position=at
	pointer.global_position=at
	root.push_input(pointer,true)
	await process_frame
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=button
		e.position=at
		e.global_position=at
		e.pressed=down
		root.push_input(e,true)
		await process_frame


func _tap(path: String) -> void:
	var node: Button=_desk.get_node(path)
	_expect(node.is_visible_in_tree() and not node.disabled,"interactive "+path)
	await _click(node.get_global_rect().get_center())


func _arrive(path: String) -> bool:
	for i in 600:
		if _flow.at(path):
			await _frames(2)
			return true
		await process_frame
	_expect(false,"transition to "+path)
	return false


func _run() -> void:
	_clock=root.get_node("Campaign")
	_flow=root.get_node("GameFlow")
	_prefix="user://test-ui-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	_flow.store=CampaignStore.new(_prefix)
	change_scene_to_file(JourneyDirector.MAP)
	await scene_changed
	_desk=current_scene.get_node("Desk")
	_view=current_scene.get_node("Marches")
	_book=_desk.get_node("Logbook")
	await _frames(8)
	_expect(_clock.connected and _clock.session==null and _clock.local_id==1,"solo world with no network")
	await _key(KEY_P)
	_expect(not _desk.get_node("Companions").visible and not _desk.get_node("Online").visible,"local register stays private")
	await _key(KEY_TAB)
	_expect(_view.politics,"political view hotkey")
	var before:=_view.focus
	var distance:=_view.distance
	await _key(KEY_M)
	await _settle()
	_expect(_view.distance>400. and _view.atlas>.9,"full continent at M")
	await _tap("Atlas")
	await _settle()
	_expect(absf(_view.distance-distance)<1.0 and _view.focus.distance_to(before)<1.0,"return to same landscape")
	await _key(KEY_F)
	await _settle()
	_expect(_view.focus.distance_to(_clock.party().pos)<.5,"locate company")
	await _key(KEY_M)
	await _settle()
	var symbols: AtlasSymbols=_desk.get_node("Symbols")
	_expect(symbols._titles.size()==11,"all regional names are selectable")
	for id: String in symbols._titles:
		var label: Rect2=symbols._titles[id]
		_expect(symbols.site_at(label.get_center())==id,"locate "+id+" from regional name")
	if symbols._titles.has("pearl"):
		await _click(symbols._titles.pearl.get_center())
		await _settle()
		_expect(symbols.selected=="pearl" and _view.focus.distance_to(_clock.world.sites.pearl.pos)<1.,"click regional title to inspect the seat")
		await _key(KEY_ESCAPE)
		await _key(KEY_F)
		await _settle()
	await _key(KEY_C)
	_expect(_desk.get_node("Inspect").visible,"open party")
	await _tap("Inspect/Flag")
	await _tap("Flagbook/Cloth/Pick2")
	await _tap("Flagbook/Marks/Pick7")
	await _key(KEY_ESCAPE)
	_expect(not _desk.get_node("Flagbook").visible and _clock.party().flag==0,"cancel leaves the live flag unchanged")
	await _tap("Inspect/Flag")
	await _tap("Flagbook/Cloth/Pick9")
	await _tap("Flagbook/Marks/Pick8")
	await _tap("Flagbook/Apply")
	_expect(not _desk.get_node("Flagbook").visible and _clock.party().flag==105,"commit the new company flag once")
	await _tap("Inspect/OptionB")
	_expect(_flow.trip.leader==Expedition.LEADERS[1],"choose second leader")
	await _key(KEY_ESCAPE)
	_expect(not _desk.get_node("Inspect").visible and not _book.visible,"escape closes panel first")
	await _key(KEY_J)
	_expect(_desk.get_node("Journal").visible,"world chronicle")
	await _tap("Journal/Dispatch0")
	_expect(_desk.get_node("Inspect").visible and not _desk.get_node("Journal").visible,"select a story")
	await _tap("Inspect/Close")
	await _key(KEY_SPACE)
	_expect(_clock.party().mode=="camp","space in open terrain")
	await _key(KEY_ESCAPE)
	_expect(_book.visible and _book.get_node("Load").disabled,"open empty journal")
	var tick:=_clock.world.tick
	await _key(KEY_SPACE)
	await _key(KEY_1)
	await _key(KEY_M)
	await _click(Vector2(150,250),MOUSE_BUTTON_RIGHT)
	_expect(_clock.party().mode=="camp" and _flow.trip.leader==Expedition.LEADERS[1] and _view.desired<110.,"book blocks map input")
	await _tap("Logbook/Plan2")
	await _tap("Logbook/Style")
	await create_timer(.16).timeout
	_expect(_clock.world.tick>tick and _clock.party().plan_id==2 and AtlasArt.ocean,"the world runs behind the journal")
	await _tap("Logbook/Save")
	_expect(_flow.store.exists() and not _book.get_node("Load").disabled,"save on the map")
	await _tap("Logbook/Style")
	await _tap("Logbook/Plan0")
	_expect(_clock.order("flag",Vector2.ZERO,"",10),"different unsaved flag")
	await _tap("Logbook/Return")
	await _key(KEY_TAB)
	await _key(KEY_1)
	_expect(not AtlasArt.ocean and not _view.politics and _flow.trip.leader==Expedition.LEADERS[0],"unsaved changes")
	await _tap("Menu")
	await _tap("Logbook/Load")
	_expect(_clock.party().plan_id==0,"first press only requests confirmation")
	await _tap("Logbook/Load")
	_expect(_view.politics and AtlasArt.ocean and _clock.party().plan_id==2 and _flow.trip.leader==Expedition.LEADERS[1],"full saved journey restored")
	_expect(_clock.party().flag==105,"flag restored with the local journey")
	_book.get_node("Address").text="bad"
	await _tap("Logbook/Host")
	_expect(_clock.session==null and _clock.connected and _book.get_node("Feedback").text.contains("IP"),"invalid host retains journey")
	await _key(KEY_ESCAPE)
	_expect(not _book.visible,"close journal")
	await _key(KEY_F)
	await _settle()
	var pos: Vector2=_clock.party().pos
	var ground:=OverlandWorld.GEO.surface(pos)
	var pixel:=_view.lens.unproject_position(ground)
	_expect(pos.distance_to(_view.point_at(pixel))<.12,"reproject actual terrain")
	var spot:=_view.lens.unproject_position(OverlandWorld.GEO.surface(pos+Vector2(5,0)))
	await _click(spot,MOUSE_BUTTON_RIGHT)
	_expect(_clock.party().mode=="march","right click orders a real march")
	await _key(KEY_SPACE)
	_expect(_clock.party().mode=="idle" and _clock.party().path.is_empty(),"stop walking before camping")
	await _key(KEY_T)
	if await _arrive(JourneyDirector.TRAINING):
		await _key(KEY_ESCAPE)
		if await _arrive(JourneyDirector.MAP):
			_expect(_clock.party().plan_id==2 and _flow.trip.leader==Expedition.LEADERS[1],"training returns to same trip")
	for i in 2:
		var file:=ProjectSettings.globalize_path(_prefix+"-%d.bin" % i)
		if FileAccess.file_exists(file):
			_expect(DirAccess.remove_absolute(file)==OK,"release test journal")
	print("CAMPAIGN_UI checks=",_checks," errors=",_errors)
	await preload("res://tests/support/combat_teardown.gd").release(self,current_scene)
	quit(0 if _errors.is_empty() else 1)
