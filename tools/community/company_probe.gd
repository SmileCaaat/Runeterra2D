extends SceneTree

## Isolated ENet exercise against a disposable loopback server. The probe
## sends only requests exposed to normal clients. No combat scene is needed
## to verify shared route progress and privacy across a dedicated restart.
const COUNT:=30
const F:=preload("res://scripts/adventure/campaign/roadside.gd")
const R:=F.R
var clients: Array[CampaignSession]=[]
var state: Dictionary
var path: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps=50
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_valid_int() or args[1] not in ["send","receive"]:
		_finish("Use -- PORT send or receive on a disposable loopback server.")
		return
	var fresh:=args[1]=="send"
	path="user://roster-probe-"+args[0]+".bin"
	if FileAccess.file_exists(path)==fresh:
		_finish("Choose a fresh port for send. Reuse only for receive.")
		return
	if fresh:
		state={"profiles":[]}
	else:
		state=bytes_to_var(FileAccess.get_file_as_bytes(path))
	for i in COUNT:
		var w:=OverlandWorld.new()
		var client:=CampaignSession.new()
		if fresh:
			state.profiles.append({"token":Crypto.new().generate_random_bytes(32)})
		if not w.start(false) or not client.open(w,"127.0.0.1:"+args[0],false,state.profiles[i].token):
			_finish("Client setup failed")
			return
		clients.append(client)
	if not await _wait("lobby",12000):
		return
	for i in COUNT:
		if fresh:
			state.profiles[i].id=clients[i].local_id
		elif state.profiles[i].id!=clients[i].local_id or _local(i).company!=state.profiles[i].company:
			_finish("Party or accounts changed across restart at "+str(i))
			return
	if not fresh:
		print("RESTORED_COMPANY_OK residents=",COUNT," private_records=true tick=",clients[0].world.tick)
		_finish()
		return
	for client in clients:
		client.order("move",Vector2.ZERO,"wheat")
	if not await _wait("village"):
		return
	for step: Array in [["recruit",1],["recruit",2],["deploy",8],["appoint",2],["pursue",0]]:
		for i in COUNT:
			if not _send(i,step[0],step[1]):
				return
		if not await _wait(step[0]+str(step[1])):
			return
	for i in COUNT:
		var action: String="provision" if i%3==0 else "intervene"
		if not _send(i,action,0):
			return
	if not await _wait("assembled",18000):
		return
	for i in COUNT:
		if i%3!=0 and not _send(i,"withdraw" if i%3==2 else "escort",0):
			return
	if not await _wait("returned",18000):
		return
	var earnings:=0
	var completed:=0
	for i in COUNT:
		var owner:=_local(i)
		var logbook: Dictionary=owner.company
		var b: Dictionary=logbook.band
		var recovered: bool=i%3!=2
		if (owner.gold!=14+state.profiles[i].pay or b.joined.count(1)!=3
			or b.service[2]!=int(recovered) or b.service[1]!=int(i%3==1)
			or b.rescued!=int(recovered) or b.line[3]!=1 or b.posts[1]!=2):
			_finish("Wrong settlement, contract or service at "+str(i)+" gold="+str(owner.gold))
			return
		state.profiles[i].company=logbook
		earnings+=owner.gold-14
		completed+=b.rescued
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not f:
		_finish("Cannot retain the disposable test identities")
		return
	f.store_buffer(var_to_bytes(state))
	f.close()
	print("COMPANY_ENET_OK identities=",COUNT," recruits=",COUNT*2," settled=",completed," withdrawn=",COUNT-completed," earned=",earnings," tick=",clients[0].world.tick)
	_finish()


func _local(i: int) -> Dictionary:
	var client:=clients[i]
	return client.world.parties.get(client.local_id,{})


## Send every financial/formation offer twice. A duplicate may be rejected
## but cannot charge or grant twice, start another trip or reset recovery.
func _send(i: int, action: String, key: int) -> bool:
	var s:=clients[i]
	var p:=_local(i)
	var q:=R.quote(s.world,p,action,p.at,key) if action in R.ORDERS else F.quote(s.world,p,action,"wheat",key)
	if q.is_empty() or q.blocked!="":
		_finish("Cannot submit "+action+" at "+str(i)+" "+q.get("blocked","?"))
		return false
	if action in ["intervene","provision"]:
		state.profiles[i].pay=q.pay if i%3!=2 else 0
	for repeat in (1 if action=="pursue" else 2):
		if not s.order(action,Vector2.ZERO,q.site,key,q.stamp):
			_finish("Order failed "+action)
			return false
	return true


func _wait(phase: String, timeout:=12500) -> bool:
	var end:=Time.get_ticks_msec()+timeout
	while Time.get_ticks_msec()<end:
		await process_frame
		for s in clients:
			s.poll()
			if not s.error.is_empty():
				_finish(s.error)
				return false
		if not clients.all(func(c: CampaignSession)->bool:return c.ready and c.world.parties.size()>=COUNT+28 and c.world.parties.get(c.local_id,{}).has("company")):
			continue
		for i in COUNT:
			var s:=clients[i]
			var other: Dictionary=s.world.parties.get(clients[(i+1)%COUNT].local_id,{})
			if other.has("company") or other.has("gold") or other.has("path"):
				_finish("Foreign private book leaked")
				return false
		if _ready_for(phase):
			return true
	_finish("Timeout "+phase+" tick="+str(clients[0].world.tick))
	return false


func _ready_for(phase: String) -> bool:
	for i in COUNT:
		var party:=_local(i)
		var b: Dictionary=party.company.band
		match phase:
			"village":
				if party.at!="wheat":
					return false
			"recruit1","recruit2":
				if not b.joined[int(phase.right(1))]:
					return false
			"deploy8":
				if b.line[3]!=1:
					return false
			"appoint2":
				if b.posts[1]!=2:
					return false
			"pursue0":
				if party.mode!="idle" or F.nearby(party)!=0:
					return false
			"assembled":
				if i%3==0:
					if b.rescued!=1:
						return false
				elif b.job.get("phase")!="field" or clients[i].world.tick<b.job.start+F.A.HOLD+2:
					return false
			"returned":
				if not b.job.is_empty() or party.mode!="idle" or b.cooldowns[0]==0:
					return false
	return true


func _finish(message: String="") -> void:
	for s in clients:
		s.close()
	if message!="":
		push_error(message)
	quit(0 if message.is_empty() else 1)
