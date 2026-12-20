extends SceneTree

## Disposable loopback server only. Start on a fresh port, run "send", flush
## and restart that same server, then run "receive" before the shipment lapses.
## Uses the public client API. No simulation state is injected by the probe.
const COUNT:=30
const B:=preload("res://scripts/adventure/campaign/company_books.gd")
const A:=preload("res://scripts/adventure/campaign/border_affairs.gd")
var clients: Array[CampaignSession]=[]
var state: Dictionary
var path: String
var sender: int
var guild: Array[int]=[]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps=50
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_valid_int() or args[1] not in ["send","receive"]:
		_finish("Use -- PORT send or receive on a disposable loopback server.")
		return
	var fresh:=args[1]=="send"
	path="user://trade-probe-"+args[0]+".bin"
	if FileAccess.file_exists(path)==fresh:
		_finish("Choose a fresh port for send. Reuse only for receive.")
		return
	if fresh:
		state={"profiles":[],"sender":-1}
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
	if fresh:
		if clients[0].world.tick>=250 or clients[0].resting>0:
			_finish("This probe needs a fresh world")
			return
		await _send()
	else:
		sender=state.sender
		_assign()
		await _receive()


func _assign() -> void:
	for i in COUNT:
		if i!=sender:
			guild.append(i)


func _send() -> void:
	for s: CampaignSession in clients:
		s.order("move",Vector2.ZERO,"wheat")
	if not await _wait("wheat"):
		return
	# Everyone bids on the exact same inventory revision.
	for i in COUNT:
		if not _bid(i,"load","wheat"):
			return
	if not await _wait("market"):
		return
	var winners:=0
	for i in COUNT:
		if not _local(i).company.crates.is_empty():
			sender=i
			winners+=1
	if winners!=1:
		_finish("Expected one accepted market quote, got "+str(winners))
		return
	print("SHARED_PRICE_OK clients=",COUNT," accepted=",winners," stale=",COUNT-winners)
	_assign()
	clients[sender].order("resolve",Vector2.ZERO,"wheat",0)
	if not await _wait("relief"):
		return
	if not _bid(sender,"load","wheat") or not await _wait("cargo"):
		return
	if not _bid(sender,"charter","wheat",0) or not await _wait("freight"):
		return
	for i in COUNT:
		var home:="sunspire" if i in [guild[0],guild[1]] else "glen"
		clients[i].order("move",Vector2.ZERO,home)
	if not await _wait("council",80000):
		return
	clients[guild[0]].order("resolve",Vector2.ZERO,"sunspire",0)
	if not await _wait("assembly"):
		return
	if not _bid(guild[0],"pledge","sunspire") or not await _wait("signed"):
		return
	if not _bid(guild[1],"pledge","sunspire") or not await _wait("departure"):
		return
	state.sender=sender
	state.case_id=clients[0].world.council.jobs[0].id
	state.carrier=clients[0].world.council.jobs[0].carrier
	state.coins=_local(sender).gold
	state.reward=_local(sender).company.writ.reward
	state.commercial=clients[0].world.council.ties[0]
	for i in COUNT:
		state.profiles[i].company=_local(i).company
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not f:
		_finish("Cannot retain the disposable test identities")
		return
	f.store_buffer(var_to_bytes(state))
	f.close()
	print("DISPATCH_OK identities=",COUNT," helpers=2 held_boxes=2 carrier=",state.carrier," tick=",clients[0].world.tick)
	_finish()


func _receive() -> void:
	var target: Dictionary=clients[0].world.council.jobs.get(0,{})
	if target.get("id",-1)!=state.case_id or target.backing!=2 or (target.stage==A.MOVING and target.carrier!=state.carrier):
		_finish("Lost an active journey on restart")
		return
	print("RESTORED_TRADE_OK identities=",COUNT," all_private_books=true stage=",target.stage)
	if not await _wait("hearing",120000):
		return
	if not _bid(sender,"fulfill","glen") or not await _wait("delivered"):
		return
	if _local(sender).gold!=state.coins+state.reward or not _local(sender).company.crates.is_empty():
		_finish("Wrong freight debit or reward")
		return
	var old:=[]
	for i in guild.slice(2):
		old.append(_local(i).gold)
		if not _bid(i,"settle","glen"):
			return
	if not await _wait("voted"):
		return
	var agreement: int=clients[0].world.council.ties[0]
	var winners:=0
	for n in old.size():
		if _local(guild[n+2]).gold==old[n]-4:
			winners+=1
		elif _local(guild[n+2]).gold!=old[n]:
			_finish("A rejected order charged its traveler")
			return
	if winners!=1 or not clients.all(func(c: CampaignSession) -> bool: return c.world.council.ties[0]==agreement and c.world.council.briefs[0][6]==state.case_id):
		_finish("A vote or outcome was duplicated or differs between viewers")
		return
	print("SHARED_RULING_OK contenders=",old.size()," paid=",winners," deliveries=",_local(sender).company.delivered," agreement=",agreement," viewers=",COUNT," tick=",clients[0].world.tick)
	_finish()


func _local(i: int) -> Dictionary:
	var client:=clients[i]
	return client.world.parties.get(client.local_id,{})


func _bid(i: int, action: String, site: String, choice:=0) -> bool:
	var client:=clients[i]
	var q:=B.quote(client.world,_local(i),action,site,choice)
	if q.is_empty() or q.blocked!="" or not client.order(action,Vector2.ZERO,site,choice,q.stamp):
		_finish("Local preview rejected "+action+" at "+site+" "+q.get("blocked","unknown"))
		return false
	return true


func _wait(phase: String, timeout:=8500) -> bool:
	var end:=Time.get_ticks_msec()+timeout
	while Time.get_ticks_msec()<end:
		await process_frame
		for s in clients:
			s.poll()
			if not s.error.is_empty():
				_finish(s.error)
				return false
		if not clients.all(func(c: CampaignSession)->bool:return c.ready and c.world.parties.size()>=COUNT+28):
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
		var w:=clients[i].world
		var party:=_local(i)
		var job: Dictionary=w.council.jobs.get(0,{})
		match phase:
			"wheat":
				if party.at!="wheat":
					return false
			"market":
				if party.company.crates.is_empty() and not party.last.contains("行情"):
					return false
			"relief":
				if w.events.has("wheat") or _local(sender).company.trust[0]!=3:
					return false
			"cargo":
				if _local(sender).company.crates.size()!=2:
					return false
			"freight":
				if _local(sender).company.writ.is_empty():
					return false
			"council":
				if w.events.get("sunspire",{}).get("phase","")!="grain" or party.at!=("sunspire" if i in [guild[0],guild[1]] else "glen"):
					return false
			"assembly":
				if job.get("stage",-1)!=A.GATHER:
					return false
			"signed":
				if job.get("backing",-1)!=1 or _local(guild[0]).company.signed[0]!=job.id:
					return false
			"departure":
				if job.get("stage",-1)!=A.MOVING or job.helpers!=2 or not w.parties.has(job.carrier) or _local(guild[1]).company.signed[0]!=job.id:
					return false
			"hearing":
				if job.get("stage",-1)!=A.HEARING:
					return false
			"delivered":
				if _local(sender).company.delivered!=1 or w.council.ties[0]!=state.commercial+5:
					return false
			"voted":
				if not job.is_empty() or w.council.briefs.is_empty() or w.council.briefs[0][6]!=state.case_id:
					return false
	return true


func _finish(message: String="") -> void:
	for s in clients:
		s.close()
	if message!="":
		push_error(message)
	quit(0 if message.is_empty() else 1)
