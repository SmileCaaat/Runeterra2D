extends SceneTree

## Integration probe for a disposable, loopback-only test world. One headless
## driver creates 30 separate ENet clients. Never point it at a live world.
const COUNT:=30
const STOPS:=["pearl","bridge","temple","corsair","chapel","isle","red","sunport","copper","veil"]
var sessions: Array[CampaignSession]=[]
var profiles: Array=[]
var endpoint:=""
var restore:=false
var started:=0
var error:=""
var key_path:=""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps=40
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_valid_int() or args[1] not in ["run","restore","arrivals"]:
		push_error("Use -- PORT run, restore or arrivals on a disposable local test world.")
		quit(2)
		return
	endpoint="127.0.0.1:"+args[0]
	restore=args[1]!="run"
	var strict:=args[1]=="arrivals"
	key_path="user://test-load-"+args[0]+".bin"
	if restore:
		if not FileAccess.file_exists(key_path):
			_finish("Missing prior test identity file")
			return
		profiles=bytes_to_var(FileAccess.get_file_as_bytes(key_path))
	elif FileAccess.file_exists(key_path):
		_finish("Choose a fresh test port to avoid changing an existing test journey")
		return
	for i in COUNT:
		var w:=OverlandWorld.new()
		if not w.start(false):
			_finish("missing terrain")
			return
		if not restore:
			profiles.append({"key":Crypto.new().generate_random_bytes(32)})
		var peer:=CampaignSession.new()
		if not peer.open(w,endpoint,false,profiles[i].key):
			_finish(peer.error)
			return
		sessions.append(peer)
	started=Time.get_ticks_msec()
	if not await _wait("ready",10000):
		return
	var ids:={}
	for i in COUNT:
		var s:=sessions[i]
		var owner:=s.local_id
		if ids.has(owner) or (restore and owner!=profiles[i].id):
			_finish("Party ownership changed across sessions")
			return
		ids[owner]=true
		profiles[i].id=owner
		for p: Dictionary in s.world.parties.values():
			if p.id!=owner and (p.has("gold") or p.has("food") or p.has("path")):
				_finish("A client received another party's private data")
				return
	print("ONLINE ",ids.size()," tick=",sessions[0].world.tick)
	if restore:
		var deliveries:=0
		var arrived:=0
		var landed:=0
		var anchored:=0
		for i in COUNT:
			var p:=_local(sessions[i])
			if p.flag!=profiles[i].flag:
				_finish("Flag not restored")
				return
			if p.plan_id!=profiles[i].plan:
				_finish("Plan not restored")
				return
			if i<10 and p.gold==profiles[i].gold+18 and p.contract=="" and p.at=="ferry":
				deliveries+=1
			if i>=10 and i<20 and p.at==STOPS[i%STOPS.size()] and p.target.is_empty():
				arrived+=1
			if i>=10 and i<20 and p.pos.distance_to(profiles[i].pos)<4.:
				_finish("Travel plan did not progress")
				return
			if i>=20 and p.pos.distance_to(profiles[i].pos)>2.:
				_finish("Camp plan moved too far")
				return
			# The intermediate restore only proves progress. A ship waiting at sea
			# is allowed to stop, but must never forage as if it were camped on land.
			if p.mode=="camp" and p.food==12 and not OverlandWorld.GEO.lanes[OverlandWorld.GEO.index(p.pos)]:
				landed+=1
			if p.mode=="idle" and OverlandWorld.GEO.lanes[OverlandWorld.GEO.index(p.pos)]:
				anchored+=1
		if deliveries!=10:
			_finish("Missed deliveries "+str(deliveries))
			return
		if strict and (arrived!=10 or landed+anchored!=COUNT):
			_finish("Incomplete offline plan. Destinations %d/10, full camps %d, stopped at sea %d" % [arrived,landed,anchored])
			return
		print("RECONNECT_OK identical_ids=",ids.size()," delivered=",deliveries," progressed=10 rested=10 flags=30")
		if strict:
			print("ARRIVALS_OK exact_targets=",arrived," full_camps=",landed," stopped_at_sea=",anchored)
		_finish()
		return
	for s: CampaignSession in sessions:
		s.order("move",Vector2.ZERO,"wheat")
	if not await _wait("village",10000):
		return
	for s: CampaignSession in sessions:
		s.order("resolve",Vector2.ZERO,"wheat",0)
	if not await _wait("claimed",6000):
		return
	var winners:=0
	for i in COUNT:
		var s:=sessions[i]
		if _local(s).fame==8:
			winners+=1
		var plan:=2 if i<10 else (1 if i<20 else 0)
		profiles[i].flag=143-i
		s.order("flag",Vector2.ZERO,"",profiles[i].flag)
		profiles[i].plan=plan
		s.order("plan",Vector2.ZERO,"",plan)
		if i<10:
			s.order("contract",Vector2.ZERO,"wheat")
		else:
			s.order("move",Vector2.ZERO,STOPS[i%STOPS.size()])
	if winners!=1:
		_finish("Expected one winner, got "+str(winners))
		return
	print("CONTEST_OK submissions=",COUNT," winners=",winners)
	var since:=Time.get_ticks_msec()
	while Time.get_ticks_msec()-since<30000:
		await process_frame
		if not _pump():
			return
	var rx:=0
	for i in COUNT:
		var p:=_local(sessions[i])
		rx+=sessions[i].bytes_received
		var public: Dictionary=sessions[(i+1)%COUNT].world.parties[p.id]
		if profiles[i].flag!=p.flag or public.flag!=p.flag:
			_finish("Company flag was not replicated")
			return
		profiles[i].gold=p.gold
		profiles[i].pos=p.pos
		if profiles[i].plan!=p.plan_id or (i<10 and p.contract!="ferry") or (i>=10 and p.mode!="march"):
			_finish("Plan missing for client "+str(i))
			return
	var file:=FileAccess.open(key_path,FileAccess.WRITE)
	file.store_buffer(var_to_bytes(profiles))
	file.close()
	print("SUSTAIN_OK clients=",COUNT," ms=",Time.get_ticks_msec()-started," rx_bytes=",rx," tick=",sessions[0].world.tick)
	_finish()


func _local(s: CampaignSession) -> Dictionary:
	return s.world.parties.get(s.local_id,{})


func _pump() -> bool:
	for s: CampaignSession in sessions:
		s.poll()
		if not s.error.is_empty():
			_finish(s.error)
			return false
	return true


func _wait(phase: String, timeout: int) -> bool:
	var until:=Time.get_ticks_msec()+timeout
	var all_done:=0
	while Time.get_ticks_msec()<until:
		await process_frame
		if not _pump():
			return false
		all_done=0
		for s: CampaignSession in sessions:
			if not s.ready:
				continue
			match phase:
				"ready":
					if s.world.parties.size()>=COUNT+28:
						all_done+=1
				"village":
					if _local(s).at=="wheat":
						all_done+=1
				"claimed":
					# News is reliable while marker frames are replaceable. Wait for both.
					if not s.world.events.has("wheat") and s.world.parties.values().any(func(p: Dictionary) -> bool: return p.id>1 and p.get("fame",0)==8):
						all_done+=1
		if all_done==COUNT:
			return true
	_finish("timeout during %s: %d/%d" % [phase,all_done,COUNT])
	return false


func _finish(problem: String="") -> void:
	for peer: CampaignSession in sessions:
		peer.close()
	if not problem.is_empty():
		push_error(problem)
	quit(0 if problem.is_empty() else 1)
