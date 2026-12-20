extends SceneTree

## Run against a new disposable loopback server with -- PORT [screenshot-prefix].
## One live game viewport and 29 ENet sessions verify actual mouse gestures,
## public flags, watch permissions and device-only guest progress.
var args:=OS.get_cmdline_user_args()
var clock:CampaignClock
var party_id:int
var clients:Array[CampaignSession]=[]
var desk
var gallery
var shots:=true
var identity:=Crypto.new().generate_random_bytes(32)
var errors:Array[String]=[]


func _initialize() -> void:
	call_deferred("_run")


func _process(_delta: float) -> bool:
	for peer in clients:
		peer.poll()
	return false


func _wait_for(seconds:float) -> void:
	var end=Time.get_ticks_msec()+ceil(seconds*1000.)
	while Time.get_ticks_msec()<end:await process_frame


func _shot(what: String) -> void:
	if shots:
		for j in 4:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[1]+"-"+what+".png")


func _assert(value: bool, why: String) -> void:
	if value: print("OK ",why)
	else:
		push_error(why)
		errors.append(why)


func _press(key: Key) -> void:
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=key
		e.pressed=down
		root.push_input(e,true)
		await process_frame


func _tap(path: String) -> void:
	var button=desk.get_node(path)
	var spot=button.get_global_rect().get_center()
	var m=InputEventMouseMotion.new()
	m.position=spot
	m.global_position=spot
	root.push_input(m,true)
	await process_frame
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		e.position=spot
		e.global_position=spot
		root.push_input(e,true)
		await process_frame


func _run() -> void:
	if args.size() not in [1,2] or not args[0].is_valid_int() or not CampaignSession.endpoint_error("127.0.0.1:"+args[0]).is_empty():
		push_error("Expected a fresh loopback test port and optional screenshot path")
		quit(2)
		return
	Engine.max_fps=50
	shots=args.size()==2 and DisplayServer.get_name()!="headless"
	clock=root.get_node("Campaign")
	change_scene_to_file("res://scenes/adventure/world_map.tscn")
	await scene_changed
	desk=current_scene.get_node("Desk")
	gallery=desk.get_node("Companions")
	var address:="127.0.0.1:"+args[0]
	if not clock.share(address,false,identity):
		push_error(clock.status)
		quit(2)
		return
	var until:=Time.get_ticks_msec()+11000
	while not clock.connected and Time.get_ticks_msec()<until:
		await process_frame
	if not clock.connected or not clock.is_guest() or clock.local_id!=2 or clock.resting_count()!=0:
		push_error("Requires an empty disposable world. "+clock.status)
		quit(2)
		return
	var flow: JourneyDirector=root.get_node("GameFlow")
	var album:=ProjectSettings.globalize_path(flow._guest_album)
	var owner:=clock.local_id
	var stops=["sunspire","glen","ice","deer","steel","coppice","ferry","sentinel","wheat","rook","vine","reeds","pearl","halls","red","ruin","heath","watch","wells","silver","mist","gulls","bridge","chapel","marsh","border","long","ash","cape"]
	for i in 29:
		var w=OverlandWorld.new()
		w.start(false)
		var s=CampaignSession.new()
		_assert(s.open(w,clock.address,false,Crypto.new().generate_random_bytes(32)),"peer "+str(i))
		clients.append(s)
		await process_frame
	until=Time.get_ticks_msec()+8000
	while Time.get_ticks_msec()<until and (clock.world.parties.size()!=58 or not clients.all(func(s):return s.ready)):
		await process_frame
	print("clients_ready=",clients.filter(func(s):return s.ready).size()," active=",clock.world.parties.size())
	_assert(clock.world.parties.size()==58 and clients.all(func(s):return s.ready),"30 real clients and 28 NPCs")
	for i in 29:
		clients[i].order("move",Vector2.ZERO,stops[i])
		if i in [4,6]:clients[i].order("camp")
	await _wait_for(3.3)
	await _press(KEY_P)
	_assert(gallery.visible and gallery._pages==3,"keyboard P / 3 pages")
	await _shot("open")
	await _tap("Companions/Next")
	await _tap("Companions/Next")
	_assert(gallery._page==2 and gallery.get_node("Next").disabled and gallery.get_node("Row9").visible,"last page w/ 10 parties")
	await _shot("last")
	party_id=gallery.get_node("Row9").get_meta("party")
	await _tap("Companions/Row9")
	await _wait_for(1.)
	_assert(not gallery.visible and current_scene._watch==party_id and current_scene._follow,"click watches public id")
	await _shot("focus")
	await _press(KEY_SPACE)
	await _wait_for(.55)
	_assert(clock.party().mode=="camp" and clock.world.parties[party_id].mode=="march","camera target never receives our order")
	await _shot("march")
	for s in clients:
		if s.local_id==party_id:
			s.close()
			break
	await _wait_for(1.)
	_assert(not current_scene._follow and not clock.world.parties.has(party_id) and clock.resting_count()==1,"release offline subject")
	await _tap("Online")
	_assert(gallery.visible and gallery._ids.size()==29,"click register, 29 online")
	await _shot("return")
	await _press(KEY_ESCAPE)
	await _press(KEY_F)
	await _wait_for(.6)
	_assert(not gallery.visible and current_scene._watch==0 and current_scene._follow,"back to my party")
	await _shot("home")
	await _press(KEY_C)
	await _tap("Inspect/Flag")
	await _tap("Flagbook/Cloth/Pick1")
	await _tap("Flagbook/Marks/Pick4")
	await _shot("flag")
	await _tap("Flagbook/Apply")
	await _wait_for(.65)
	_assert(clock.party().flag==49 and clients[1].world.parties[clock.local_id].flag==49,"guest publishes custom heraldry")
	await _press(KEY_ESCAPE)
	await _press(KEY_P)
	await _shot("own")
	await _press(KEY_ESCAPE)
	await _press(KEY_2)
	_assert(flow.trip.leader==Expedition.LEADERS[1],"guest picks the second leader")
	clock.disconnect_world()
	await _wait_for(.5)
	_assert(not clock.is_guest() and not desk.get_node("Online").visible and not clock.party().inside,"local journey restored")
	_assert(flow.trip.leader==Expedition.LEADERS[0],"local leader stays local")
	_assert(clock.share(address,false,identity),"reconnect previous traveler")
	until=Time.get_ticks_msec()+10500
	while not clock.connected and Time.get_ticks_msec()<until:
		await process_frame
	_assert(clock.connected and clock.local_id==owner and clock.party().flag==49 and flow.trip.leader==Expedition.LEADERS[1],"server flag and client leader restored together")
	if clock.connected:
		await _press(KEY_ESCAPE)
		await _shot("recap")
		await _press(KEY_ESCAPE)
	for s in clients:
		s.close()
	clock.disconnect_world()
	if not album.is_empty() and FileAccess.file_exists(album):
		_assert(DirAccess.remove_absolute(album)==OK,"release disposable album")
	print("CROWD_OK errors=",errors)
	await preload("res://tests/support/combat_teardown.gd").release(self,current_scene)
	quit(0 if errors.is_empty() else 1)
