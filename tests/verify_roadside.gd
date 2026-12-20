extends SceneTree

## Host-only tests. No visual client is required to prove location, ownership,
## timing, one-shot payout, restoration, or the economics of a detour.
const F := preload("res://scripts/adventure/campaign/roadside.gd")
const R := F.R
const M := preload("res://scripts/adventure/campaign/campaign_messages.gd")
var w:=OverlandWorld.new()
var wire:=M.new()
var p: Dictionary
var failures: Array[String]=[]
var checks:=0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks+=1
	if not condition:
		failures.append(label)
		push_error(label)


func _step(n: int) -> void:
	for i in n:
		w.advance()


func _walk(traveler: Dictionary) -> void:
	for i in 5000:
		if traveler.mode!="march":
			break
		w.advance()
	_check(traveler.mode=="idle","travel finitely")


func _packet(who: Dictionary, action: String, id: int) -> PackedByteArray:
	var site: String=F.A.SITES[id].home
	var q:=F.quote(w,who,action,site,id)
	if q.is_empty():
		return PackedByteArray()
	return wire.intent(action,Vector2(99,88),site,id,q.stamp)


func _do(action: String, id:=0, who:=1) -> bool:
	return wire.apply(w,who,_packet(w.parties[who],action,id))


func _order(action: String, choice: int) -> bool:
	var q:=R.quote(w,p,action,p.at,choice)
	return not q.is_empty() and wire.apply(w,1,wire.intent(action,Vector2.ZERO,p.at,choice,q.stamp))


func _copy() -> OverlandWorld:
	var copy:=OverlandWorld.new()
	_check(copy.start(false) and copy.restore(w.record().duplicate(true)),"checkpoint")
	return copy


func _run() -> void:
	_check(w.start(true),"world")
	w.add_traveler(1,"赤帆")
	w.add_traveler(2,"碧帆")
	p=w.parties[1]
	var regions:={}
	for pin: Dictionary in F.A.SITES:
		var town: Dictionary=w.sites[pin.home]
		regions[town.realm]=true
		var outward:=w.nav.path(town.pos,pin.pos)
		var back:=w.nav.path(pin.pos,town.pos)
		_check(outward.size()>1 and back.size()>1 and back[-1]==town.pos and outward[-1]==pin.pos,"two-way "+pin.name)
		_check(pin.pos.distance_to(town.pos)>R.C.DISTANCE.back(),"no remote reward "+pin.name)
	_check(regions.size()==TradeCharter.HOUSES.size(),"coverage")
	_start()
	_detour()
	_officers()
	_timeouts()
	_all_routes()
	print("ROADSIDE checks=",checks," failures=",failures)
	quit(int(not failures.is_empty()))


func _start() -> void:
	var b: Dictionary=p.company.band
	_check(not _do("intervene") and not w.command(1,"escort",Vector2.ZERO,"wheat"),"must attend")
	_check(not w.command(1,"pursue",Vector2.ZERO,"wheat",255,0),"no invalid pins")
	_check(_do("pursue") and _do("pursue",0,2),"head to same pin")
	_check(not _do("intervene") and p.goal==F.A.SITES[0].pos,"no engagement mid-route or forged goal")
	_walk(p)
	_walk(w.parties[2])
	var case:=_packet(p,"intervene",0)
	var stale:=case.duplicate()
	stale[3]=1
	_check(not wire.apply(w,1,stale),"index and location must match")
	var food: int=p.food
	_check(wire.apply(w,1,case) and not wire.apply(w,1,case) and p.food==food-1,"charge once")
	_check(_do("intervene",0,2),"other resident may help")
	_check(R.filled(b.job.line)==1 and b.job.phase=="field","lone traveler line")
	_check(not _do("escort") and not _do("provision") and not _order("deploy",0),"locked assembly")
	_check(not w.command(1,"move",Vector2.ZERO,"wheat") and not w.command(1,"camp") and not w.command(1,"stop"),"cannot evade encounter")
	var c:=_copy()
	_check(c.parties[1].company.band.job.is_empty() and c.parties[1].gold==32 and c.absent[2].company.band.job.is_empty(),"host restart no phantom action")
	var malformed:=w.record().duplicate(true)
	malformed.party[1].company.band.job.line[2]=9
	c=OverlandWorld.new()
	_check(c.start(false) and not c.restore(malformed),"reject forged encounter")
	_step(F.A.HOLD)
	var escort:=_packet(p,"escort",0)
	_check(wire.apply(w,1,escort) and not wire.apply(w,1,escort) and p.gold==32,"no payout from client orders")
	_check(_do("withdraw",0,2) and not _do("escort",0,2) and w.parties[2].gold==32,"independent retreat")
	c=_copy()
	_check(c.parties[1].company.band.job.phase=="return","restore ongoing escort")
	for step in 200:
		if c.parties[1].mode!="march":
			break
		c.advance()
	_check(c.parties[1].gold==46,"restored route settles")
	var safety: int=w.sites.wheat.safety
	_walk(p)
	_check(p.at=="wheat" and p.gold==46 and p.fame==2 and b.rescued==1 and p.company.trust[0]==1,"pay on village arrival")
	_check(w.sites.wheat.safety==mini(100,safety+4) and b.service[0]==1,"shared safety and private credit")
	_check(not wire.apply(w,1,escort) and not wire.apply(w,1,case) and p.gold==46,"one receipt")
	_check(_do("pursue"),"same pin is reachable")
	_walk(p)
	_check(not _do("intervene") and not _do("provision"),"shared retry lock for both methods")


func _detour() -> void:
	_step(F.A.COOLDOWN)
	p.food=3
	_check(not _do("provision"),"must pay extra for detour")
	p.food=8
	w.sites.wheat.safety=60
	var before:=_packet(p,"provision",0)
	w.sites.wheat.safety=40
	_check(not wire.apply(w,1,before) and p.food==8,"fresh quote on change of risk")
	var reward:=F.terms(p,0,true,true)
	_check(_do("provision") and p.food==4 and p.mode=="march" and p.gold==46,"detour needs real route")
	w.sites.wheat.safety=92
	_walk(p)
	_check(p.gold==46+reward.pay and p.fame==3 and p.company.band.rescued==2,"locked risk pay after detour")
	_check(_do("pursue",1,2),"second team starts")
	var other: Dictionary=w.parties[2]
	_walk(other)
	other.food=12
	_check(_do("provision",1,2) and w.sign_out(2),"disconnect escort")
	_step(300)
	_check(w.sign_in(2) and other.gold==32 and other.company.band.job.is_empty(),"no offline relief payout")


func _officers() -> void:
	var b: Dictionary=p.company.band
	p.gold=300
	p.fame=24
	for id in [1,2]:
		_check(_order("recruit",id),"recruit home")
	_check(_order("promote",1),"first promotion")
	p.company.lodge="wheat"
	for i in TradeCharter.HOUSES.size():
		p.company.trust[i]=6
	for id in [4,7,9,5]:
		_check(_order("recruit",id),"recruit "+str(id))
	_check(_order("promote",2) and _order("promote",3),"promotion chain")
	for id in [4,7,9,1]:
		_check(_order("appoint",id),"post "+str(id))
	_check(_order("deploy",13) and _order("deploy",25) and R.filled(b.line)==3,"three in formation")
	_check(_do("pursue",1),"to woods")
	_walk(p)
	p.pos+=Vector2(2,0)
	p.goal=p.pos
	_check(F.nearby(p)==1 and _order("reserve",4) and F.nearby(p)==-1 and _order("appoint",4),"scout reach")
	p.food=8
	var pay:=F.terms(p,1,false,w.sites.ferry.safety<50)
	var gold: int=p.gold
	_check(_do("intervene",1) and R.filled(b.job.line)==3,"scout opening")
	_step(F.A.HOLD)
	_check(_do("escort",1),"return")
	_walk(p)
	_check(pay.pay>=22 and pay.trust==2 and p.company.trust[0]==8 and p.gold==gold+pay.pay,"guard and envoy terms")
	_check(b.service[2]==1 and b.service[5]==1 and b.rest[2]==w.tick+240 and b.rest[5]==b.rest[2],"deployed rest plus medic")
	_check(b.service[4]==1 and b.service[1]==1 and b.service[9]==1 and b.service[7]==1 and b.rest[9]==0,"credit on duty")
	_check(R.filled(R.ready(p,w.tick))==1 and not _order("appoint",2),"recovering companions cannot work")
	_check(_order("reserve",2) and _order("dismiss",2) and b.rest[2]>w.tick,"rest follows contract")
	_step(240)
	_check(R.filled(R.ready(p,w.tick))==2 and _order("recruit",4)==false,"recovered in original slot")


func _timeouts() -> void:
	_check(_do("pursue",3),"timeout site")
	_walk(p)
	p.food=12
	var coins: int=p.gold
	_check(_do("intervene",3),"accept")
	_step(F.A.TIMEOUT)
	_check(p.company.band.job.is_empty() and p.gold==coins and p.mode=="idle" and not _do("escort",3),"timeout without reward")
	_check(w.command(1,"camp"),"free after timeout")


func _all_routes() -> void:
	_step(F.A.COOLDOWN)
	for i in F.A.SITES.size():
		var pin: Dictionary=F.A.SITES[i]
		_check(_do("pursue",i),"route "+pin.name)
		_walk(p)
		p.food=18
		var total: int=p.company.band.rescued
		_check(_do("provision",i),"detour "+pin.name)
		_walk(p)
		_check(p.at==pin.home and p.company.band.rescued==total+1 and F.valid(p,w.tick),"settle "+pin.name)
