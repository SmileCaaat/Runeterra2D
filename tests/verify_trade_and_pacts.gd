extends SceneTree

## Gameplay tests exercise the wire encoder even for competing local actors.
## No map marker, HUD or audio dependency should be needed by the server.
const C := preload("res://scripts/adventure/campaign/trade_charter.gd")
const B := preload("res://scripts/adventure/campaign/company_books.gd")
const A := preload("res://scripts/adventure/campaign/border_affairs.gd")
const M := preload("res://scripts/adventure/campaign/campaign_messages.gd")
var w: OverlandWorld
var codec:=M.new()
var failures: Array[String]=[]
var checks:=0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, why: String) -> void:
	checks+=1
	if not condition:
		push_error(why)
		failures.append(why)


func _run() -> void:
	_market()
	_staff()
	_routes()
	_story()
	_branch()
	_writ()
	_first_journey()
	_abandon()
	_save()
	_legacy()
	_codec()
	_background()
	print("TRADE_AND_PACTS checks=",checks," errors=",failures)
	quit(0 if failures.is_empty() else 1)


func _fresh() -> void:
	w=OverlandWorld.new()
	_check(w.start(true),"host navigation")
	for id in range(1,4):
		w.add_traveler(id,"试行团"+str(id))


func _time(duration: int) -> void:
	for i in duration:
		w.advance()


func _walk(id: int, site: String) -> void:
	_check(w.command(id,"move",Vector2.ZERO,site),"path "+site)
	var party: Dictionary=w.parties[id]
	for i in 6500:
		if party.mode!="march":
			break
		w.advance()
	_check(party.at==site,"arrive at "+site)


func _bid(id: int, action: String, site: String, choice:=0) -> Dictionary:
	return B.quote(w,w.parties[id],action,site,choice)


func _take(id: int, q: Dictionary) -> bool:
	return not q.is_empty() and codec.apply(w,id,codec.intent(q.action,Vector2.ZERO,q.site,q.choice,q.stamp))


func _market() -> void:
	_fresh()
	var p: Dictionary=w.parties[1]
	_check(w.council.stock.size()==378 and w.council.ties.size()==18,"63 independent markets and 18 bilateral routes")
	_check(not _take(1,_bid(1,"load","wheat")) and p.gold==32,"no remote purchases")
	_walk(1,"wheat")
	_walk(2,"wheat")
	_check(not w.command(1,"load",Vector2.ZERO,"wheat",0) and not _take(1,_bid(1,"load","wheat",255)),"stamp and commodity required")
	var order:=_bid(1,"load","wheat")
	var other:=_bid(2,"load","wheat")
	var cost: int=-order.silver
	var units: int=order.trade.units
	_check(_take(1,order) and p.gold==32-cost and p.company.crates==[[0,"wheat",cost]],"purchase only at the displayed price")
	_check(B.inventory(w,w.sites.wheat,0)==units-1,"debit the public store once")
	_check(not _take(1,order) and not _take(2,other) and w.parties[2].gold==32,"stale price and replay rejected")
	_check(_take(2,_bid(2,"load","wheat")),"second trader accepts updated offer")
	var sale:=_bid(1,"unload","wheat")
	_check(sale.silver<cost and _take(1,sale) and not _take(1,sale),"local spread and duplicate sale")
	_check(p.company.profit==sale.silver-cost and p.company.crates.is_empty(),"realized profit uses purchase cost")
	p.gold=500
	for i in 4:
		_check(_take(1,_bid(1,"load","wheat",i)),"mixed load")
	var purse: int=p.gold
	_check(not _take(1,_bid(1,"load","wheat")) and purse==p.gold and B.capacity(p)==4,"no charge for overload")
	_check(_take(1,_bid(1,"improve","wheat",0)) and B.capacity(p)==7 and p.gold==purse-20,"first wagon")
	_check(_take(1,_bid(1,"improve","wheat",0)) and B.capacity(p)==10 and not _take(1,_bid(1,"improve","wheat",0)),"maximum wagon")
	_check(not _take(1,_bid(1,"improve","wheat",2)),"lodge requires reputation")
	B.favor(p,0,6)
	var local_price: int=_bid(1,"load","wheat").trade.buy
	_check(_take(1,_bid(1,"improve","wheat",2)) and _bid(1,"load","wheat").trade.buy==local_price-1,"lodge discounts the area")
	_check(not _take(1,_bid(1,"improve","wheat",2)),"no duplicating a lodge")
	for town: Dictionary in w.sites.values():
		for i in C.GOODS.size():
			var n:=B.inventory(w,town,i)
			if n==0:
				continue
			var ask: int=B.prices(w,p,town,i,town.realm).buy
			B.adjust_stock(w,town,i,-1)
			var bid: int=B.prices(w,p,town,i,town.realm).sell
			_check(ask>bid,"instant buyback at "+town.id+" "+C.GOODS[i])
			B.adjust_stock(w,town,i,1)
	_check(_take(1,_bid(1,"improve","wheat",1)) and w.command(1,"camp"),"put up camp with a stove")
	p.food=3
	_time(w.FORAGE)
	_check(p.food==5,"upgraded cooking while active")
	var home: Dictionary=w.sites.wheat
	B.adjust_stock(w,home,0,-C.CAP)
	_check(not _take(1,_bid(1,"load","wheat",0)),"zero stock")
	home.safety=80
	B.turnover(w)
	_check(B.inventory(w,home,0)==1,"local production")
	B.adjust_stock(w,home,0,C.CAP)
	_check(not _take(1,_bid(1,"unload","wheat",0)),"saturated market rejects excess")
	p.gold=0
	_check(not _take(1,_bid(1,"load","wheat",2)) and p.gold==0,"no overdraft")
	_check(w.command(1,"contract",Vector2.ZERO,"wheat"),"a broke traveler can still deliver mail")


func _staff() -> void:
	_fresh()
	_walk(1,"wheat")
	_walk(2,"wheat")
	var p: Dictionary=w.parties[1]
	var b: Dictionary=w.parties[2]
	_check(_take(1,_bid(1,"retain","wheat",0)) and _take(1,_bid(1,"retain","wheat",1)),"hire guide and cook")
	_check(not _take(1,_bid(1,"retain","wheat",0)) and not _take(1,_bid(1,"retain","wheat",2)) and p.gold==15,"only two slots, no double fee")
	_check(w.command(1,"move",Vector2.ZERO,"glen") and w.command(2,"move",Vector2.ZERO,"glen"),"same route")
	_time(100)
	_check(p.pos.x>b.pos.x and p.company.staff[0]<8 and p.company.staff[1]<10,"paid pace and duties")
	_check(p.food>=b.food and (p.food>b.food or p.hunger<b.hunger),"cook reduces hunger")
	for i in 1300:
		if p.mode!="march" and b.mode!="march":
			break
		w.advance()
	_check(p.at=="glen" and b.at==p.at,"both arrive")
	_check(_take(1,_bid(1,"release","glen",1)) and p.gold==15,"release without refund")
	_check(_take(1,_bid(1,"retain","glen",2)) and p.gold==6,"exchange cook for factor")
	_check(B.prices(w,p,w.sites.glen,0,0).broker==2 and B.prices(w,p,w.sites.glen,0,10).broker==0,"broker needs foreign origin")
	var agreement:=p.company.staff.duplicate() as PackedByteArray
	_check(w.command(1,"move",Vector2.ZERO,"sunspire") and w.sign_out(1),"detach on route")
	_time(450)
	_check(w.sign_in(1) and p.company.staff==agreement and p.gold==6,"no offline pay or staff meter")
	_walk(1,"red")
	_check(p.company.staff[0]==0 and p.company.staff[2]==8,"guide expires, idle factor remains")


func _routes() -> void:
	_fresh()
	var longest:=0
	var slowest:=""
	# All 36 directions must be reachable with normal travel and full food.
	for origin in C.HOUSES.size():
		_check(C.neighbors(origin).size()>=2,"two or more routes per contact")
		for edge in C.neighbors(origin):
			var a: Dictionary=w.sites[w.seat(origin)]
			var z: Dictionary=w.sites[w.seat(C.other(edge,origin))]
			var path:=w.nav.path(a.pos,z.pos)
			var cost:=0.
			for i in range(1,path.size()):
				cost+=path[i-1].distance_to(path[i])*maxf(.55,w.GEO.costs[w.GEO.index(path[i-1])])
			var duration:=ceili(cost/w.SPEED.player/w.STEP)
			_check(path.size()>1 and duration<C.WRIT_TICKS,"route usable before freight deadline "+a.id+" "+z.id)
			if duration>longest:
				longest=duration
				slowest=a.id+" → "+z.id
	print("ROUTES 36 directions longest_ticks=",longest," ",slowest)


func _story() -> void:
	_fresh()
	_walk(1,"wheat")
	_walk(2,"sunspire")
	_walk(3,"sunspire")
	var p: Dictionary=w.parties[1]
	var agent: Dictionary=w.parties[2]
	_check(w.command(1,"resolve",Vector2.ZERO,"wheat",0) and p.company.trust[0]==3,"primary builds local trust")
	for i in 600:
		if w.events.has("sunspire"):
			break
		w.advance()
	_check(w.command(2,"resolve",Vector2.ZERO,"sunspire",0),"a second traveler starts cross-border talks")
	_check(w.council.jobs.has(0),"local decision posted to the source house")
	if not w.council.jobs.has(0):
		return
	var e: Dictionary=w.council.jobs[0]
	_check(e.dest=="glen" and e.source=="sunspire" and e.cause=="grain" and e.stage==A.GATHER,"cause, source and destination")
	var first:=_bid(2,"pledge","sunspire",0)
	var old:=_bid(3,"pledge","sunspire",0)
	var food: int=agent.food
	_check(_take(2,first) and agent.food==food-2 and e.helpers==1,"supply the first load")
	_check(not _take(2,_bid(2,"pledge","sunspire",0)) and not _take(3,old),"one contribution per company, stale backing blocked")
	_check(not _take(3,_bid(3,"pledge","sunspire",1)),"cannot donate imaginary cargo")
	_check(_take(3,_bid(3,"pledge","sunspire",0)) and e.stage==A.MOVING and e.helpers==2 and e.backing==2,"cooperation launches early")
	var carrier: int=e.carrier
	_check(w.parties.has(carrier) and w.parties[carrier].pos==w.sites.sunspire.pos and e.until==0,"physical interregional start")
	var checkpoint:=w.record().duplicate(true)
	var copy:=OverlandWorld.new()
	_check(copy.start(false) and copy.restore(checkpoint) and copy.council.jobs[0].carrier==carrier,"persist in-transit association")
	_check(w.command(1,"move",Vector2.ZERO,"glen"),"send both parties at the same time")
	_walk(2,"glen")
	_check(e.stage==A.MOVING and w.parties[carrier].pos!=w.sites.sunspire.pos,"no instant arrival")
	_check(not _take(2,_bid(2,"settle","glen",0)),"no choosing before arrival")
	if not w.events.has("glen"):
		w._issue("glen")
	var local_id: int=w.events.glen.id
	for i in 1500:
		if e.stage==A.HEARING:
			break
		w.advance()
	_check(e.stage==A.HEARING and not w.parties.has(carrier) and e.until==w.tick+C.ANSWER,"hearing deadline starts on arrival")
	_check(w.events.has("glen") and w.events.glen.id==local_id,"local revision coexists")
	_check(p.at=="glen","first party at hearing too")
	var vote:=_bid(1,"settle","glen",0)
	var oppose:=_bid(2,"settle","glen",1)
	var gold: int=agent.gold
	var before: int=w.council.ties[e.link]
	_check(not vote.is_empty() and vote.silver==-4 and _take(1,vote),"support makes the shared solution cheaper")
	_check(not _take(2,oppose) and agent.gold==gold and not _take(1,vote),"no duplicate decision or silver")
	_check(w.council.ties[e.link]==before+12 and not w.council.jobs.has(0),"bilateral agreement")
	_check(w.events.glen.id==local_id and p.company.trust[0]==5 and p.company.trust[10]==4 and p.fame==14,"personal standings independent from local incident")
	_check(B.prices(w,p,w.sites.glen,0,0).compact==2 and B.prices(w,p,w.sites.sunspire,1,10).compact==2,"agreement opens favorable trade in both directions")

func _branch() -> void:
	_fresh()
	_walk(1,"wheat")
	A.invite(w,"wheat","guild",true,0)
	_check(_take(1,_bid(1,"load","wheat",0)) and _take(1,_bid(1,"pledge","wheat",1)),"donate an actual bolt of cloth")
	var p: Dictionary=w.parties[1]
	var e: Dictionary=w.council.jobs[0]
	_check(p.company.crates.is_empty() and e.backing==2 and e.helpers==1 and e.stage==A.MOVING,"an individual can outfit a whole expedition")
	_walk(1,"glen")
	for i in 1500:
		if e.stage==A.HEARING:
			break
		w.advance()
	var before: int=p.gold
	_check(_take(1,_bid(1,"settle","glen",1)) and p.gold==before+18 and p.company.trust[10]==-5 and p.company.trust[0]==5,"monopoly favors source and penalizes destination")
	_check(C.tier(w.council.ties[0])==-1 and B.prices(w,p,w.sites.glen,0,0).compact==-3,"closed relationship changes current prices")
	_check(_bid(1,"charter","glen",0).blocked!="","disliked visitor needs reputation first")
	_walk(2,"glen")
	_check(_take(2,_bid(2,"charter","glen",0)),"neutral trader can repair wary links")
	A.invite(w,"sunspire","haven",false,0)
	var next: Dictionary=w.council.jobs[0]
	_time(C.ASSEMBLY-1)
	_check(next.stage==A.GATHER,"assembly inclusive")
	_time(1)
	_check(next.stage==A.MOVING,"unfunded convoy leaves on schedule")
	for i in 1400:
		if next.stage==A.HEARING:
			break
		w.advance()
	var old:=_bid(2,"settle","glen",0)
	_time(C.ANSWER-1)
	var ties: int=w.council.ties[0]
	_check(w.council.jobs[0].id==next.id and next.until==w.tick+1,"independent hearing is still live after other local votes")
	_time(1)
	_check(not w.council.jobs.has(0) and not _take(2,old) and w.council.ties[0]==ties-3,"expiry changes both ends, no late payment")


func _writ() -> void:
	_fresh()
	_walk(1,"wheat")
	var p: Dictionary=w.parties[1]
	_check(not _take(1,_bid(1,"charter","wheat",0)) and p.company.writ.is_empty(),"local sponsorship needs standing")
	_check(w.command(1,"resolve",Vector2.ZERO,"wheat",0),"support regional food relief")
	_check(_take(1,_bid(1,"charter","wheat",0)) and not _take(1,_bid(1,"charter","wheat",1)),"one voluntary consignment")
	var reward: int=p.company.writ.reward
	_check(_take(1,_bid(1,"load","wheat")) and _take(1,_bid(1,"load","wheat")),"physically buy contracted goods")
	_walk(1,"glen")
	_check(_take(1,_bid(1,"load","glen")),"second origin for the same goods")
	var before: int=p.gold
	var real: Array=p.company.crates[1]
	p.company.crates[1]=[0,"glen",8]
	_check(not _take(1,_bid(1,"fulfill","glen",0)) and p.gold==before and p.company.crates.size()==3,"wrong origin does not count")
	p.company.crates[1]=real
	var q:=_bid(1,"fulfill","glen",0)
	_check(_take(1,q) and not _take(1,q) and p.company.writ.is_empty() and p.company.delivered==1,"once-only freight payment")
	_check(p.gold==before+reward and p.company.crates.size()==1 and p.company.crates[0][1]=="glen" and p.company.trust[10]==2,"only consume the promised cargo")
	_check(w.council.ties[0]==7 and p.fame==12 and p.company.profit>0,"trade raises agreement and makes a real profit")
	_check(not _take(1,_bid(1,"charter","glen",0)),"guild paperwork delay")


## Replay each branch from the normal starting purse with one traveler.
## These are the six outcomes published in docs/adventure/caravan.md.
func _first_journey() -> void:
	# Gift (-1: wait, 0: food, 1: cloth), ruling, cash, food, fame, tie, destination trust.
	var cases := [
		[-1, 0, 36, 3, 24, 15, 6], [-1, 1, 58, 3, 15, -2, -3],
		[ 0, 0, 38, 1, 26, 17, 6], [ 0, 1, 60, 1, 17, -2, -3],
		[ 1, 0, 34, 3, 26, 19, 6], [ 1, 1, 56, 3, 17, -2, -3],
	]
	var first_hearing: Dictionary = {}
	for row: Array in cases:
		var gift: int = row[0]
		var vote: int = row[1]
		w = OverlandWorld.new()
		_check(w.start(true), "solo host")
		w.add_traveler(1, "远行团")
		var p: Dictionary = w.parties[1]
		_walk(1, "wheat")
		_check(w.command(1, "resolve", Vector2.ZERO, "wheat", 0), "give flour")
		for i in C.LOTS:
			_check(_take(1, _bid(1, "load", "wheat")), "buy the first consignment")
		_check(_take(1, _bid(1, "charter", "wheat")), "sign the cloth writ")
		_walk(1, "sunspire")
		for i in 900:
			if w.events.has("sunspire"):
				break
			w.advance()
		_check(w.command(1, "resolve", Vector2.ZERO, "sunspire", 0), "repair the granary")
		_check(w.council.jobs.has(0), "granary created a hearing")
		if not w.council.jobs.has(0):
			return
		var delegation: Dictionary = w.council.jobs[0]
		if gift == 1:
			_check(_take(1, _bid(1, "load", "sunspire")), "afford the extra cloth at the capital")
		if gift >= 0:
			_check(_take(1, _bid(1, "pledge", "sunspire", gift)), "one voluntary pledge")
		_check(B.count(p, 0, 0, w) == C.LOTS, "keep the two regional crates separate from the gift")
		_walk(1, "glen")
		_check(_take(1, _bid(1, "fulfill", "glen", 0)), "deliver a mixed-site regional load")
		for i in C.ASSEMBLY + 1500:
			if delegation.stage == A.HEARING:
				break
			w.advance()
		_check(delegation.stage == A.HEARING, "the traveler can stay for the real convoy")
		first_hearing[gift] = w.tick
		_check(_take(1, _bid(1, "settle", "glen", vote)), "decide the bridge toll")
		var result := [p.gold, p.food, p.fame, w.council.ties[0], p.company.trust[10]]
		_check(result == row.slice(2), "check first journey cash and standing %s" % [row])
		_check(p.company.profit == 19 and p.company.delivered == 1 and p.company.crates.is_empty(),
			"do not count pledges, repairs or rulings as freight proceeds")
		print("FIRST_JOURNEY gift=", gift, " ruling=", vote, " result=", result,
			" seconds=", w.tick * OverlandWorld.STEP)
	_check(first_hearing[1] < first_hearing[0] and first_hearing[0] < first_hearing[-1],
		"funding the full convoy saves time, and food helps its pace")


func _abandon() -> void:
	_fresh()
	_walk(2,"wheat")
	var p: Dictionary=w.parties[2]
	_check(w.command(2,"resolve",Vector2.ZERO,"wheat",0),"earn goodwill")
	_check(_take(2,_bid(2,"charter","wheat",0)) and _take(2,_bid(2,"load","wheat",0)),"accept then leave")
	var gold: int=p.gold
	_check(w.sign_out(2),"leave during contract")
	_time(C.WRIT_TICKS+400)
	var wakes:=w.offline_steps
	_time(400)
	_check(w.offline_steps==wakes and w.sign_in(2),"no permanent scheduler activity")
	_check(p.company.writ.is_empty() and p.gold==gold and p.company.crates.size()==1 and p.return_log.contains("运单到期"),"no offline disposal or automatic sale")
	_check(p.company.delivered==0 and p.company.trust[0]==3,"no offline political or contract action")


func _save() -> void:
	_fresh()
	_walk(1,"wheat")
	_check(_take(1,_bid(1,"retain","wheat",0)) and _take(1,_bid(1,"load","wheat",1)),"create mutable private account")
	_check(w.command(1,"move",Vector2.ZERO,"red"),"move in v4")
	_time(411)
	var saved:=w.record().duplicate(true)
	var renewed:=OverlandWorld.new()
	_check(renewed.start(false) and renewed.restore(saved.duplicate(true)),"current intact save")
	_check(w.council==renewed.council and w.parties[1].company==renewed.parties[1].company and w.parties[1].strides==renewed.parties[1].strides,"all accounts, gauges and missions survive")
	for field in ["hold","carrier","stamp","position","link","balance","stock","pledge","company","motive"]:
		var bad:=saved.duplicate(true)
		match field:
			"hold": bad.party[1].company.crates.append([17,"glen",2])
			"carrier": bad.party.erase(bad.council.jobs[3].carrier)
			"stamp": bad.council.jobs[3].id=bad.council.serial+1
			"position": bad.party[1].strides=Vector2(NAN,INF)
			"link": bad.council.jobs[3].link=0
			"balance": bad.council.ties[0]=C.BOUND+1
			"stock": bad.council.stock[0]=C.CAP+1
			"pledge": bad.party[1].company.signed[0]=bad.council.serial+1
			"company": bad.party[1].erase("company")
			"motive": bad.council.jobs[3].cause="unwritten"
		var check:=OverlandWorld.new()
		_check(check.start(false) and not check.restore(bad),"reject invalid "+field)


func _legacy() -> void:
	_fresh()
	_walk(2,"wheat")
	_check(w.command(2,"contract",Vector2.ZERO,"wheat") and w.command(2,"plan",Vector2.ZERO,"",w.OFFLINE_MAIL) and w.sign_out(2),"prepare old resident")
	var data:=w.record().duplicate(true)
	data.erase("council")
	for residents: Dictionary in [data.party,data.absent]:
		for member: Dictionary in residents.values():
			member.erase("company")
			member.erase("strides")
	for signature: int in [CampaignStore.ORIGINAL_LAYOUT,CampaignStore.PRE_GAZETTEER,37]:
		var base:="user://legacy-charter-%d-%d" % [OS.get_process_id(),signature]
		var old:=CampaignStore.new(base)
		var names:={"a".repeat(64):2,"b".repeat(64):3}
		var payload:=var_to_bytes({"schema":signature,"world":data,"residents":names,"visit":{"test":"kept"}})
		var file:=FileAccess.open(base+"-1.bin",FileAccess.WRITE)
		file.store_buffer(CampaignStore.PREFIX.to_ascii_buffer())
		file.store_32(1)
		file.store_32(hash(payload)&0xffffffff)
		file.store_buffer(payload)
		file.close()
		var read:=old.read()
		if signature==37:
			_check(read.is_empty() and not old.write(w,names),"unknown schema cannot be overwritten")
		else:
			_check(not read.is_empty() and read.world.absent[2].contract=="ferry" and read.world.absent[2].company.cart==0 and read.visit.test=="kept","known old schema migration")
			if not read.is_empty():
				_check(old.write(read.world,names,read.visit) and old.read().revision==2,"next generation is current format")
		for slot in 2:
			var path:=base+"-%d.bin" % slot
			if FileAccess.file_exists(path):
				_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK,"release isolated fixture")


func _codec() -> void:
	_fresh()
	_walk(1,"wheat")
	_walk(2,"wheat")
	var stock:=B.inventory(w,w.sites.wheat,1)
	B.adjust_stock(w,w.sites.wheat,1,1-stock)
	var a:=_bid(1,"load","wheat",1)
	var b:=_bid(2,"load","wheat",1)
	_check(_take(1,a) and not _take(2,b) and B.inventory(w,w.sites.wheat,1)==0,"only one last crate")
	var peer:=OverlandWorld.new()
	_check(peer.start(false),"view-only world")
	var frames:=codec.frames(w)
	codec.read_roster(peer,M.unpack(M.pack(M.ROSTER,M.public_roster(w))))
	var packet:=M.pack(M.PLACES,M.public_news(w))
	codec.read_news(peer,M.unpack(packet))
	for frame: PackedByteArray in frames:
		codec.move_markers(peer,frame,1)
	peer.parties[1].merge(M.unpack(M.pack(M.PRIVATE,M.local_orders(w.parties[1]))),true)
	_check(not peer.parties[2].has("company") and not peer.parties[1].has("strides") and not peer.parties[2].has("gold"),"private records stay private")
	_check(peer.parties[1].company==w.parties[1].company and peer.council==w.council,"separate market and private payloads")
	var foreign:=B.quote(peer,peer.parties[1],"unload","wheat",1)
	_check(foreign==_bid(1,"unload","wheat",1) and _take(1,foreign),"remote sale uses the same stamp")
	_check(packet.size()<16384 and peer.nav._grid==null,"bounded public snapshot without a viewer grid")
	print("TRADE_WIRE public_bytes=",packet.size()," private_bytes=",M.pack(M.PRIVATE,M.local_orders(w.parties[1])).size())

## A quiet community must not mechanically lock every compact. Run beyond
## day 64, when the first draft had already lost every open route.
func _background() -> void:
	w=OverlandWorld.new()
	_check(w.start(true),"idle community")
	var bounded:=true
	var observed:=false
	var diversity:=[0,0,0]
	for day in 72:
		_time(w.DAY)
		diversity=[0,0,0]
		for value: int in w.council.ties:
			diversity[C.tier(value)+1]+=1
		for n: int in w.council.yesterday:
			observed=observed or n>0
		bounded=bounded and w.council.briefs.size()<=C.BRIEF_SIZE and w.council.jobs.size()<=C.RELAY_LIMIT and w.news.size()<=20
	_check(bounded and observed and w.offline_steps==0,"real merchants keep a bounded world alive")
	_check(diversity.min()>0,"healthy, cautious and neutral trade after 72 unattended days")
	print("IDLE_TRADE days=72 bands=",diversity," dispatches=",w.council.serial)
