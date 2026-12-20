class_name BorderAffairs
extends RefCounted

const Books := preload("res://scripts/adventure/campaign/company_books.gd")

## The shared council has no Node references or private travelers. One active
## dispatch per originating house, bounded globally. A public case can receive
## independent support, but only one final vote at its destination.
const C := preload("res://scripts/adventure/campaign/trade_charter.gd")
const GATHER := 0
const MOVING := 1
const HEARING := 2
const STAGES := ["筹备","在途","待裁决"]
const SUPPORT := 2


## Called for both guest layout and authoritative world construction.
static func create(w: OverlandWorld) -> Dictionary:
	var ties:=PackedInt32Array()
	var trips:=PackedInt32Array()
	trips.resize(C.HOUSES.size())
	var traffic:=PackedByteArray()
	traffic.resize(C.LINKS.size())
	for link: Array in C.LINKS:
		ties.append(link[2])
	return {"stock":Books.initial_stock(w),"ties":ties,"trips":trips,"jobs":{},"serial":0,"briefs":[],
		"traffic":traffic,"yesterday":traffic.duplicate()}


## Commercial arrivals are bounded per day, not per party. This is the
## previous actual stop rather than an intended waypoint merchants skipped.
static func crossing(w: OverlandWorld, origin: String, destination: String) -> int:
	if not w.sites.has(origin) or not w.sites.has(destination):
		return -1
	return C.index(w.sites[origin].realm,w.sites[destination].realm)


static func report(w: OverlandWorld, edge: int) -> void:
	if edge>=0:
		w.council.traffic[edge]=mini(255,w.council.traffic[edge]+1)


## At dawn, yesterday's successful trade and safe, stocked seats move each
## compact one point towards a sustainable level. An unattended continent
## cannot spiral into universal hostility just because votes time out.
static func daybreak(w: OverlandWorld) -> void:
	var board: Dictionary=w.council
	board.yesterday=board.traffic.duplicate()
	board.traffic.fill(0)
	for edge in C.LINKS.size():
		var pair: Array=C.LINKS[edge]
		var goal: int=pair[2]+mini(4,board.yesterday[edge]*2)
		for realm: int in [pair[0],pair[1]]:
			var town: Dictionary=w.sites[w.seat(realm)]
			if town.safety<45 or town.stock<2:
				goal-=1
			elif town.safety>=65 and town.stock>=5:
				goal+=1
		var before: int=board.ties[edge]
		var after:=int(move_toward(before,goal,1))
		if C.tier(before)!=C.tier(after):
			_shift(w,edge,after-before,w.seat(pair[0]),"驿路结算")
		else:
			board.ties[edge]=after


## Initial calls let a new traveler inspect other regions before dealing with
## a local story. Older checkpoints receive them only on the first migration.
static func seed(w: OverlandWorld) -> void:
	invite(w,"cape","watch",false,5)
	invite(w,"corsair","guild",true,10)


## A local decision carries its motive and host settlement across the border.
## Two urgent calls from one origin cannot displace each other's recipients.
## Further decisions still affect political trust, recorded in the public log.
static func invite(w: OverlandWorld, site: String, cause: String, private_deal: bool, preferred: int=-1) -> void:
	var board: Dictionary=w.council
	var source: int=w.sites[site].realm
	var options:=C.neighbors(source)
	var edge: int=preferred if preferred in options else options[board.trips[source]%options.size()]
	if board.jobs.has(source) or board.jobs.size()>=C.RELAY_LIMIT:
		if board.jobs.has(source):
			edge=board.jobs[source].link
		_shift(w,edge, -2 if private_deal else 2,site,"地方议决")
		return
	var target:=C.other(edge,source)
	board.serial+=1
	board.trips[source]+=1
	var entry:={"id":board.serial,"link":edge,"source":site,"dest":w.seat(target),"cause":cause,
		"private_deal":private_deal,"stage":GATHER,"until":w.tick+C.ASSEMBLY,"backing":0,
		"carrier":0,"helpers":0}
	board.jobs[source]=entry
	w._announce(site,"「%s」筹备前往%s，可捐粮或捐货。" % [C.LINKS[edge][3],w.sites[entry.dest].name])


## Called once per tick after local event expiry. Silence still has a cost.
## Activity is capped independently of population and time spent offline.
static func advance(w: OverlandWorld) -> void:
	var board: Dictionary=w.council
	for source: int in board.jobs.keys():
		var e: Dictionary=board.jobs[source]
		if e.stage==MOVING or w.tick<e.until:
			continue
		if e.stage==GATHER:
			_depart(w,e,source)
		else:
			var town: Dictionary=w.sites[e.dest]
			town.stock=maxi(0,town.stock-1)
			town.safety=maxi(0,town.safety-3)
			_shift(w,e.link,-3 if e.backing==0 else -1,e.dest,"错过会期",e.id)
			board.jobs.erase(source)
	# Keep the routes alive even when nobody visits a secondary incident.
	if w.tick%700==0 and board.jobs.size()<2:
		var home:=floori(w.tick/700.0)%C.HOUSES.size()
		var reasons:=C.LEGACIES.keys()
		invite(w,w.seat(home),reasons[board.serial%reasons.size()],false)


static func _depart(w: OverlandWorld, e: Dictionary, source: int) -> void:
	var town: Dictionary=w.sites[e.source]
	var kind: String="patrol" if e.cause=="watch" else "merchant"
	var traveler:=w._party(w._next_id,kind,C.HOUSES[source][0]+"使团",town.pos)
	traveler.cargo={"phase":"compact","origin":town.name,"house":source,"serial":e.id}
	if not w._march(traveler,w.sites[e.dest].pos,e.dest):
		push_error("Unreachable interregional caravan %s to %s" % [e.source,e.dest])
		w.council.jobs.erase(source)
		return
	w.parties[traveler.id]=traveler
	w._next_id-=1
	e.carrier=traveler.id
	e.stage=MOVING
	e.until=0
	w._announce(e.source,"%s启程 · %s出资，前往%s。" % [C.LINKS[e.link][3],str(e.helpers)+" 团" if e.helpers else "行会",w.sites[e.dest].name])


## Profile uses the current compact so a mid-journey diplomatic action can
## reopen a road. This scales actual route speed, never teleports a caravan.
static func speed(w: OverlandWorld, cargo: Dictionary) -> float:
	var e: Dictionary=w.council.jobs[cargo.house]
	return 1.25+C.tier(w.council.ties[e.link])*.25+e.backing*.08


## The actual traveler's arrival starts the deadline. A local incident at the
## same stop keeps its revision and its separate claim.
static func arrive(w: OverlandWorld, traveler: Dictionary, town: Dictionary) -> void:
	var cargo: Dictionary=traveler.cargo
	var e: Dictionary=w.council.jobs.get(cargo.house,{})
	if e.is_empty() or e.id!=cargo.serial or e.stage!=MOVING or e.carrier!=traveler.id or e.dest!=town.id:
		push_error("Orphan interregional dispatch at "+town.id)
		return
	e.stage=HEARING
	e.carrier=0
	e.until=w.tick+C.ANSWER
	town.stock=mini(20,town.stock+e.backing)
	town.safety=mini(100,town.safety+e.helpers*2)
	Books.adjust_stock(w,town,C.HOUSES[cargo.house][3],e.backing)
	w._announce(town.id,"「%s」抵达，%s等你主持议事。" % [C.LINKS[e.link][3],C.HOUSES[town.realm][1]])


## Front-to-back reading order with actions before journeys. Keep selection
## by origin + serial when another dispatch moves between stages.
static func list(w: OverlandWorld) -> Array:
	var entries: Array=w.council.jobs.values()
	entries.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.stage!=b.stage:
			return [1,2,0][a.stage]<[1,2,0][b.stage]
		return a.id<b.id)
	return entries


## Resolve a place to the dispatch it currently serves. When several share
## a target, a live vote has priority over an approaching party.
static func at(w: OverlandWorld, site: String) -> int:
	if site=="":
		return -1
	var result:=-1
	var rank:=-1
	for origin: int in w.council.jobs:
		var entry: Dictionary=w.council.jobs[origin]
		if station(entry)==site:
			var score: int=[1,0,2][entry.stage]
			if score>rank:
				result=origin
				rank=score
	return result


static func station(e: Dictionary) -> String:
	return e.source if e.stage==GATHER else e.dest


## Button choice is a compact (house, branch) pair. The version binds to the
## dispatch itself, not a local event, even if both use the same settlement.
static func describe(w: OverlandWorld, p: Dictionary, town: Dictionary, q: Dictionary) -> bool:
	var co: Dictionary=p.company
	if q.action=="charter" or q.action=="fulfill":
		return _describe_writ(w,p,town,q)
	var origin: int=q.choice>>1
	var branch: int=q.choice&1
	if not w.council.jobs.has(origin):
		return false
	var e: Dictionary=w.council.jobs[origin]
	if station(e)!=town.id or e.stage==MOVING:
		return false
	q.key=[e.id,e.stage,e.backing]
	q.origin=origin
	q.branch=branch
	if q.action=="pledge" and e.stage==GATHER:
		q.label="捐 2 口粮" if branch==0 else "捐 1 箱"+C.GOODS[C.HOUSES[origin][3]]
		if co.signed[origin]==e.id:
			q.blocked="已署名出资"
		elif branch==0 and p.food<2:
			q.blocked="口粮不足"
		elif branch==1 and Books.count(p,C.HOUSES[origin][3],-1,w)<1:
			q.blocked="缺少指定货物"
	elif q.action=="settle" and e.stage==HEARING:
		q.label=C.RULINGS[e.link][branch]
		q.silver=-(8-2*e.backing+int(e.private_deal)*2) if branch==0 else 14+e.backing*2
	else:
		return false
	if w.tick>=e.until:
		q.blocked="已过期"
	return true


## Only after Books.execute has rechecked still-visible conditions.
static func commit(w: OverlandWorld, p: Dictionary, town: Dictionary, q: Dictionary) -> void:
	if q.action=="charter" or q.action=="fulfill":
		_commit_writ(w,p,town,q)
		return
	var e: Dictionary=w.council.jobs[q.origin]
	if q.action=="pledge":
		if q.branch==0:
			p.food-=2
		else:
			Books.consume(w,p,C.HOUSES[q.origin][3],1)
		e.backing=mini(SUPPORT,e.backing+q.branch+1)
		e.helpers+=1
		p.company.signed[q.origin]=e.id
		Books.favor(p,q.origin,2)
		p.fame+=2
		Books.note(w,p,"%s · %s，声望 +2" % [C.LINKS[e.link][3],q.label])
		if e.backing>=SUPPORT:
			_depart(w,e,q.origin)
		else:
			w._announce(town.id,p.name+"为"+C.LINKS[e.link][3]+"捐了口粮。")
		return
	var choice:=settlement(e,q.branch)
	p.fame+=choice.fame
	Books.favor(p,q.origin,choice.home)
	Books.favor(p,town.realm,choice.away)
	var start: Dictionary=w.sites[e.source]
	start.safety=clampi(start.safety+choice.origin_safety,0,100)
	town.stock=clampi(town.stock+choice.stock,0,20)
	town.safety=clampi(town.safety+choice.safety,0,100)
	Books.adjust_stock(w,town,C.HOUSES[q.origin][3],2 if q.branch==0 else -2)
	_shift(w,e.link,choice.tie,town.id,p.name+" · "+q.label,e.id,q.branch)
	w.council.jobs.erase(q.origin)
	Books.note(w,p,"%s · %s，声望 %+d" % [C.LINKS[e.link][3],q.label,choice.fame],q.silver)


## The public-spirited vote helps both houses. The monopoly enriches the
## traveler and wins the source merchants' favor at the destination's expense.
static func settlement(e: Dictionary, branch: int) -> Dictionary:
	var motive: Array=C.LEGACIES[e.cause]
	if branch==0:
		return {"fame":6,"home":2,"away":4,"tie":8+e.backing*2,"stock":motive[4],
			"safety":motive[5],"origin_safety":3}
	return {"fame":-3,"home":3,"away":-5,"tie":-9,"stock":-2,"safety":-6,"origin_safety":-1}


static func _shift(w: OverlandWorld, edge: int, delta: int, site: String, reason: String, case_id:=0, branch:=-1) -> void:
	var board: Dictionary=w.council
	var before: int=board.ties[edge]
	var after:=clampi(before+delta,-C.BOUND,C.BOUND)
	board.ties[edge]=after
	board.briefs.push_front([w.tick,edge,site,reason,after-before,after,case_id,branch])
	if board.briefs.size()>C.BRIEF_SIZE:
		board.briefs.pop_back()
	w._announce(site,"%s，%s %+d · %s" % [reason,C.LINKS[edge][3],after-before,C.tie_name(after)])


## A voluntary freight job. Deliver two crates purchased in the issuing region,
## not merely matching goods sourced elsewhere. The host locks the payout on
## acceptance. A wary neighbour still accepts peace shipments with lower trust.
static func offer(w: OverlandWorld, p: Dictionary, town: Dictionary, edge: int) -> Dictionary:
	var other:=C.other(edge,town.realm)
	var goods: int=C.HOUSES[town.realm][3]
	var band:=C.tier(w.council.ties[edge])
	var price: int=C.BASE[goods]*C.LOTS+16+(4 if band>0 else 0)+Books.R.bonus(p,Books.R.C.TRADE)
	return {"edge":edge,"from":town.id,"dest":w.seat(other),"goods":goods,"reward":price,
		"required":0 if band<0 else 3,"until":w.tick+C.WRIT_TICKS}


static func _describe_writ(w: OverlandWorld, p: Dictionary, town: Dictionary, q: Dictionary) -> bool:
	var edge: int=q.choice
	if edge>=C.LINKS.size() or not edge in C.neighbors(town.realm):
		return false
	var co: Dictionary=p.company
	var active: Dictionary=co.writ
	if q.action=="charter":
		var proposal:=offer(w,p,town,edge)
		q.writ=proposal
		q.key=[proposal.required,proposal.reward,co.next_writ]
		q.label="签下运单"
		if not active.is_empty():
			q.blocked="尚有运单"
		elif w.tick<co.next_writ:
			q.blocked="行会核账中"
		elif co.trust[town.realm]<proposal.required:
			q.blocked="本地信任需 %d" % proposal.required
	else:
		if active.is_empty() or active.dest!=town.id or active.edge!=edge:
			return false
		var from: int=w.sites[active.from].realm
		q.key=active.until
		q.silver=active.reward
		q.label="交付 %d 箱" % C.LOTS
		if active.until<=w.tick:
			q.blocked="运单已到期"
		elif Books.count(p,active.goods,from,w)<C.LOTS:
			q.blocked="原产货物不足"
		elif Books.inventory(w,town,active.goods)+C.LOTS>C.CAP:
			q.blocked="货栈已满"
	return true


static func _commit_writ(w: OverlandWorld, p: Dictionary, town: Dictionary, q: Dictionary) -> void:
	var co: Dictionary=p.company
	if q.action=="charter":
		co.writ=q.writ
		Books.note(w,p,"签下运单 · 送往"+w.sites[q.writ.dest].name)
		return
	var active: Dictionary=co.writ
	var from: int=w.sites[active.from].realm
	co.profit+=q.silver-Books.consume(w,p,active.goods,C.LOTS,from)
	Books.adjust_stock(w,town,active.goods,C.LOTS)
	town.stock=mini(20,town.stock+2)
	town.safety=mini(100,town.safety+2)
	co.delivered+=1
	Books.R.complete(p,Books.R.C.TRADE)
	co.writ={}
	co.next_writ=w.tick+C.INVOICE_DELAY
	p.fame+=4
	Books.favor(p,from,2)
	Books.favor(p,town.realm,2)
	_shift(w,q.choice,5,town.id,p.name+"交付"+C.GOODS[active.goods])
	Books.note(w,p,"%s收到货，声望 +4" % town.name,q.silver)


## No simulation wakeup is scheduled solely for an expired freight job.
## A sleeping company clears it exactly once on return, keeping its goods.
static func expire(w: OverlandWorld, p: Dictionary) -> void:
	if not p.company.writ.is_empty() and w.tick>=p.company.writ.until:
		p.company.writ={}
		p.company.version+=1
		Books.note(w,p,"运单到期，货物仍在车上。")


static func valid_writ(w: OverlandWorld, p: Dictionary, active: Dictionary) -> bool:
	if active.is_empty():
		return true
	if not active.has_all(["edge","from","dest","goods","reward","until","required"]) or not w.sites.has(active.from) or not w.sites.has(active.dest):
		return false
	var origin: int=w.sites[active.from].realm
	var target: int=w.sites[active.dest].realm
	var item: int=C.HOUSES[origin][3]
	var fee: int=C.BASE[item]*C.LOTS+16+Books.R.bonus(p,Books.R.C.TRADE)
	return active.edge is int and active.edge>=0 and C.index(origin,target)==active.edge and w.seat(target)==active.dest and active.goods==item and active.reward in [fee,fee+4] and active.until is int and active.until>0 and active.required in [0,3]


## Validate public counters and pair each in-transit case with exactly one
## real moving token before a checkpoint can replace the live simulation.
static func valid(w: OverlandWorld, board: Dictionary, traffic: Dictionary, tick: int) -> bool:
	if not board.has_all(["stock","ties","trips","serial","jobs","briefs","traffic","yesterday"]):
		return false
	if not board.stock is PackedByteArray or board.stock.size()!=w.sites.size()*C.GOODS.size():
		return false
	for value: int in board.stock:
		if value>C.CAP:
			return false
	if not board.ties is PackedInt32Array or board.ties.size()!=C.LINKS.size() or not board.trips is PackedInt32Array or board.trips.size()!=C.HOUSES.size():
		return false
	for key: String in ["traffic","yesterday"]:
		if not board[key] is PackedByteArray or board[key].size()!=C.LINKS.size():
			return false
	for value: int in board.ties:
		if absi(value)>C.BOUND:
			return false
	if not board.serial is int or board.serial<0 or not board.jobs is Dictionary or board.jobs.size()>C.RELAY_LIMIT or not board.briefs is Array or board.briefs.size()>C.BRIEF_SIZE:
		return false
	var total:=0
	for value: int in board.trips:
		if value<0:
			return false
		total+=value
	if total!=board.serial:
		return false
	for row: Variant in board.briefs:
		if not row is Array or row.size()!=8 or not row[0] is int or row[0]<0 or row[0]>tick or not row[1] is int or row[1]<0 or row[1]>=C.LINKS.size() or not w.sites.has(row[2]) or not row[3] is String or not row[4] is int or not row[5] is int or absi(row[5])>C.BOUND or not row[6] is int or row[6]<0 or row[6]>board.serial or row[7] not in [-1,0,1]:
			return false
	var bound:={}
	var seen:={}
	for origin: Variant in board.jobs:
		if not origin is int or not board.jobs[origin] is Dictionary:
			return false
		var e: Dictionary=board.jobs[origin]
		if not e.has_all(["source","dest","cause","private_deal"]):
			return false
		for key: String in ["id","link","until","stage","backing","helpers","carrier"]:
			if not e.get(key) is int:
				return false
		if not w.sites.has(e.source) or not w.sites.has(e.dest) or w.sites[e.source].realm!=origin or not C.LEGACIES.has(e.cause) or not e.private_deal is bool:
			return false
		var target: int=w.sites[e.dest].realm
		if e.link<0 or e.link!=C.index(origin,target) or e.dest!=w.seat(target) or e.id<=0 or e.id>board.serial or seen.has(e.id):
			return false
		seen[e.id]=true
		if e.helpers<0 or e.helpers>e.backing or e.backing>SUPPORT or e.stage not in [GATHER,MOVING,HEARING]:
			return false
		if e.stage!=MOVING:
			if e.carrier!=0 or e.until<=tick or (e.stage==GATHER and e.backing>=SUPPORT):
				return false
			continue
		var car: Variant=traffic.get(e.carrier)
		if e.carrier>=0 or not car is Dictionary or car.get("target")!=e.dest or car.get("mode")!="march" or not car.get("cargo") is Dictionary or e.until!=0:
			return false
		if car.cargo.get("phase")!="compact" or car.cargo.get("house")!=origin or car.cargo.get("serial")!=e.id:
			return false
		bound[e.carrier]=true
	for id: Variant in traffic:
		var car: Variant=traffic[id]
		if car is Dictionary and car.has("cargo"):
			if not car.cargo is Dictionary or not car.cargo.has_all(["phase","origin"]):
				return false
			if not IncidentBook.CONSEQUENCES.has(car.cargo.phase) and not bound.has(id):
				return false
	return true
