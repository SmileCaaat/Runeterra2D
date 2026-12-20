extends SceneTree

## Isolated deterministic community checks. The network and 30-client timing
## probes use separate processes and are described in tools/community/README.md.
const W := preload("res://scripts/adventure/campaign/overland_world.gd")
const M := preload("res://scripts/adventure/campaign/campaign_messages.gd")
const GEO := OverlandRoutes.TERRAIN
var _errors: Array[String] = []
var _checks := 0
var world: OverlandWorld


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_rest()
	_travel()
	_delivery()
	_no_sea_camp()
	_competition()
	_room()
	_checkpoints()
	print("COMMUNITY_SESSION checks=",_checks," errors=",_errors)
	quit(0 if _errors.is_empty() else 1)


func _expect(ok: bool, reason: String) -> void:
	_checks+=1
	if not ok:
		push_error(reason)
		_errors.append(reason)


func _reset(count:=1) -> void:
	world=W.new()
	_expect(world.start(true),"authority starts with a current navigation bake")
	for i in count:
		world.add_traveler(i+2,"试行旅团%d" % i)


func _advance(ticks: int) -> void:
	for i in ticks:
		world.advance()


func _walk(id: int, town: String) -> void:
	_expect(world.command(id,"move",Vector2.ZERO,town),"send travel order to "+town)
	for i in 4000:
		if world.parties[id].at==town:
			break
		world.advance()
	_expect(world.parties[id].at==town,"reached "+town)


func _rest() -> void:
	_reset()
	var p: Dictionary=world.parties[2]
	var start: Vector2=p.pos
	_expect(not world.command(2,"plan",Vector2.ZERO,"",-1) and not world.command(2,"plan",Vector2.ZERO,"",3),"bounded offline plan")
	_expect(world.command(2,"move",Vector2.ZERO,"sunspire"),"start a trip before resting")
	_expect(world.command(2,"plan",Vector2.ZERO,"",W.OFFLINE_REST),"switch to camp")
	_expect(world.sign_out(2) and not world.sign_out(2),"one handoff")
	_expect(world.absent[2].pos==start and p.path.is_empty() and p.step==0,"camp removes the route")
	_expect(not world.command(2,"move",Vector2.ZERO,"red") and not M.public_roster(world).has(2),"no offline input or moving public marker")
	_advance(W.FORAGE-1)
	_expect(p.food==9 and world.offline_steps==0,"sleep until due")
	_advance(W.FORAGE*2+1)
	_expect(p.food==12 and p.pos==start and p.gold==32,"resting costs no currency")
	var jobs:=world.offline_steps
	_advance(2500)
	_expect(jobs==3 and world.offline_steps==jobs and world._wakeups.is_empty(),"full camp consumes zero scheduled updates")
	_expect(world.sign_in(2) and not world.sign_in(2),"reconnect once")
	_expect(p.return_log.contains("口粮 +3") and world.parties[2].id==2 and not p.has("off_tick"),"private recap preserved")
	_expect(world.command(2,"camp") and p.return_log.contains("口粮 +3"),"recap survives next order")


func _travel() -> void:
	_reset()
	var p: Dictionary=world.parties[2]
	var start: Vector2=p.pos
	_expect(p.plan_id==W.OFFLINE_TRAVEL and world.command(2,"move",Vector2.ZERO,"sunspire"),"continue is default")
	_expect(world.sign_out(2),"detach on the road")
	_advance(12)
	_expect(p.pos==start and world.offline_steps==0,"no per-frame movement offline")
	_expect(world.sign_in(2) and p.pos!=start and p.target=="sunspire","partial interval on reconnect")
	_expect(world._wakeups.is_empty(),"cancel prior wakeup")
	var mid: Vector2=p.pos
	_expect(world.sign_out(2),"second disconnect")
	_advance(W.SLOW_STEP)
	_expect(p.pos!=mid and world.offline_steps==2,"exactly one more checkpoint")
	_advance(350)
	_expect(p.at=="sunspire" and not p.inside and p.mode=="camp","arrive without visiting")
	_expect(world.sign_in(2) and p.pos==world.sites.sunspire.pos,"return at the gates")
	_expect(world.command(2,"visit") and world.sign_out(2),"drop during visit")
	_expect(not p.inside and world.sign_in(2) and world.command(2,"visit"),"city can be entered again")


func _delivery() -> void:
	_reset(3)
	for id in [2,3,4]:
		_walk(id,"wheat")
		_expect(world.command(id,"contract",Vector2.ZERO,"wheat"),"one courier contract")
		_expect(world.command(id,"plan",Vector2.ZERO,"",W.OFFLINE_MAIL if id==2 else W.OFFLINE_REST),"mail is opt in")
		_expect(world.sign_out(id),"detach with commission")
	_advance(300)
	var courier: Dictionary=world.absent[2]
	var rest: Dictionary=world.absent[3]
	_expect(courier.at=="ferry" and courier.gold==50 and courier.fame==3 and courier.contract=="","letter delivered offline exactly once")
	_expect(rest.at=="wheat" and rest.gold==32 and rest.contract=="ferry","rest plan never accepts a route")
	_expect(world.events.has("wheat") and world.events.wheat.phase=="","no one chose a story while away")
	_advance(1700)
	_expect(world.sign_in(2) and courier.return_log.contains("投递成功"),"private delivery notice")
	_expect(world.sign_in(3) and rest.contract=="" and rest.return_log.contains("信件过期"),"deadline during rest")
	_expect(courier.gold==50 and rest.gold==32 and rest.fame==0,"no repeated or late payment")
	_expect(world.command(2,"plan",Vector2.ZERO,"",W.OFFLINE_MAIL) and world.sign_out(2),"mail with empty satchel")
	_advance(170)
	_expect(courier.at=="ferry" and courier.mode=="camp" and courier.gold==50,"no automatic second contract")


func _no_sea_camp() -> void:
	_reset()
	var water: Vector2=GEO.passages[0][GEO.passages[0].size()>>1]
	_expect(world.command(2,"move",water),"travel onto a shipping lane")
	var p: Dictionary=world.parties[2]
	for i in 5000:
		if p.mode!="march":
			break
		world.advance()
	_expect(p.pos==water and not world.command(2,"camp"),"no camp in open water")
	_expect(world.sign_out(2) and p.mode=="idle" and p.wake==0,"no offline foraging on the sea")
	var food: int=p.food
	_advance(500)
	_expect(world.sign_in(2) and p.food==food and p.return_log.contains("停航"),"sea supplies unchanged")


func _competition() -> void:
	_reset(2)
	_walk(2,"wheat")
	_walk(3,"wheat")
	var codec:=M.new()
	var revision:int=world.events.wheat.id
	var claim:=codec.intent("resolve",Vector2.ZERO,"wheat",0,revision)
	_expect(claim.size()==16 and not codec.apply(world,3,claim.slice(0,11)),"fixed size order")
	_expect(not codec.apply(world,2,codec.intent("resolve",Vector2.ZERO,"wheat",0,revision+1)),"wrong event revision")
	_expect(codec.apply(world,2,claim) and not codec.apply(world,3,claim),"serialize a shared decision")
	_expect(world.parties[3].last.contains("已经变化") and world.parties[3].fame==0 and world.parties[2].fame==8,"loser informed, no duplicate reward")
	_expect(codec.intent("award",Vector2.ZERO,"",1,-1).is_empty(),"only registered actions")
	_expect(not codec.apply(world,3,codec.intent("visit",Vector2.ZERO,"sunspire",0,-1)),"presence cannot be faked by naming a city")
	_expect(codec.apply(world,3,codec.intent("move",Vector2(500,500),"red",0,-1)) and world.parties[3].goal==world.sites.red.pos,"authored destination beats injected coordinates")


func _room() -> void:
	_reset(30)
	_advance(230)
	_expect(world.events.size()==9,"30 players see three regional calls in one cycle")
	for id in range(2,32):
		_expect(world.command(id,"move",Vector2.ZERO,"red"),"traveler route")
	_advance(3)
	var original_flags:={}
	for i in range(2,32):
		original_flags[world.parties[i].flag]=true
	_expect(original_flags.size()==30,"a full launch cohort receives distinct flags")
	_expect(not world.command(2,"flag",Vector2.ZERO,"",-1) and not world.command(2,"flag",Vector2.ZERO,"",144),"reject unknown flag catalogue indexes")
	var peer:=W.new()
	_expect(peer.start(false) and peer.nav._grid==null,"viewing a world needs no local A* grid")
	# Trigger a second packet with 32 user slots plus active traffic.
	world.add_traveler(32,"第三十一支")
	world.add_traveler(33,"第三十二支")
	world._send_convoy(world.sites.wheat,0)
	var codec:=M.new()
	var roster: Dictionary=M.unpack(M.pack(M.ROSTER,M.public_roster(world)))
	codec.read_roster(peer,roster)
	codec.read_news(peer,M.unpack(M.pack(M.PLACES,M.public_news(world))))
	peer.parties[2].merge(M.unpack(M.pack(M.PRIVATE,M.local_orders(world.parties[2]))),true)
	var frames:=codec.frames(world)
	_expect(frames.size()==2 and frames[0].size()<=1100 and frames[1].size()<=1100,"bounded multi-frame body")
	for frame in frames:
		codec.move_markers(peer,frame,2)
	var accurate:=true
	var private:=true
	for id: int in world.parties:
		var remote: Dictionary=peer.parties[id]
		accurate=accurate and remote.pos.distance_to(world.parties[id].pos)<.013 and remote.target==world.parties[id].target
		if id!=2:
			for field: String in ["gold","plan","path","contract","food","return_log","plan_id"]:
				private=private and not remote.has(field)
	_expect(accurate and peer.events==world.events,"both chunks and news apply")
	_expect(private and peer.parties[2].gold==32 and peer.parties[2].path.size()>1,"receive owner-only fields")
	var flag:=codec.intent("flag",Vector2.ZERO,"",143,-1)
	_expect(codec.apply(world,2,flag) and not codec.apply(world,3,codec.intent("flag",Vector2.ZERO,"",144,-1)),"validate shared flag orders")
	codec.read_roster(peer,M.unpack(M.pack(M.ROSTER,M.public_roster(world))))
	_expect(peer.parties[2].flag==143 and peer.parties[3].flag==W.initial_flag(3) and peer.parties[2].food==9,"update a known flag without replacing the private record")
	_advance(4)
	var newer:=codec.frames(world)
	_expect(codec.move_markers(peer,newer[0],2) and not codec.move_markers(peer,frames[0],2) and peer.tick==world.tick,"late frame cannot rewind a party")
	for id in range(2,34):
		_expect(world.sign_out(id),"detach scheduled work")
	_expect(world.parties.size()==29 and M.public_news(world)[3]==32,"offline residents counted without map entries")
	var start_size:=world.events.size()
	_advance(157)
	_expect(world.events.size()==start_size,"offline residents cannot increase event demand")


func _checkpoints() -> void:
	_reset(2)
	var base:="user://test-community-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var store:=CampaignStore.new(base)
	var roster:={"first".sha256_text():2,"second".sha256_text():3}
	_expect(not store.exists() and store.read(true).is_empty(),"clean scratch world")
	_expect(world.command(2,"move",Vector2.ZERO,"red") and world.command(3,"move",Vector2.ZERO,"wheat"),"two routes before restart")
	_advance(4)
	_expect(world.command(3,"stop") and world.parties[3].step==0,"stopping clears stale waypoint")
	_expect(world.command(2,"flag",Vector2.ZERO,"",137),"choose community flag")
	_expect(world.sign_out(2),"persist one offline party")
	_advance(23)
	var tick:=world.tick
	var wake:int=world.absent[2].wake
	_expect(store.write(world,roster),"write generation 1")
	_advance(32)
	_expect(store.write(world,roster),"write generation 2")
	var newest:=store.read(true)
	_expect(not newest.is_empty() and newest.revision==2 and newest.world.tick==world.tick,"read newest compatible generation")
	if not newest.is_empty():
		_expect(newest.world.absent[2].flag==137,"flag retained across absence and server restart")
		_expect(newest.world.absent.size()==2 and newest.world.parties.size()==28,"online guests detach on restore")
		_expect(newest.world.sign_in(3) and newest.world.parties[3].pos==world.parties[3].pos,"stopped party restored")
	_expect(store.read(false).is_empty(),"separate local and dedicated saves")
	# Corrupt only this process's own temporary records.
	var latest:=FileAccess.open(base+"-0.bin",FileAccess.WRITE)
	latest.store_8(0)
	latest.close()
	var previous:=store.read(true)
	_expect(not previous.is_empty() and previous.revision==1 and previous.world.tick==tick,"truncate latest and recover the prior generation")
	if not previous.is_empty():
		var restored: OverlandWorld=previous.world
		_expect(restored.absent[2].wake==wake and restored._wakeups[wake].count(2)==1,"rebuild offline checkpoint once")
		var before: Vector2=restored.absent[2].pos
		for i in wake-tick:
			restored.advance()
		_expect(restored.absent[2].pos!=before,"offline job resumes after restart")
	var other:=FileAccess.open(base+"-1.bin",FileAccess.WRITE)
	other.store_8(0)
	other.close()
	_expect(store.read(true).is_empty() and not store.write(world,roster),"cannot silently replace two broken files")
	for n in 2:
		_expect(DirAccess.remove_absolute(ProjectSettings.globalize_path(base+"-%d.bin" % n))==OK,"release scratch record")
