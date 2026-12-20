class_name OverlandWorld
extends RefCounted

const Books := preload("res://scripts/adventure/campaign/company_books.gd")

## Host-owned world state. No SceneTree, UI, hero instances or real-time timers.
## One fixed step advances all parties, including when a visitor is in a duel.
const Band := preload("res://scripts/adventure/campaign/company_roster.gd")
const Field := preload("res://scripts/adventure/campaign/roadside.gd")
const GEO := OverlandRoutes.TERRAIN
const STEP := 0.1
const DAY := 2400
const OPEN_TOWN := "sunspire"
const OFFLINE_REST := 0
const OFFLINE_TRAVEL := 1
const OFFLINE_MAIL := 2
## A public flag is a catalogue index only. No uploaded images or text cross
## the wire. Colours and stitched designs are interpreted on the client.
const FLAG_COUNT := 144
const SLOW_STEP := 50
const FORAGE := 160
const OFFLINE_PLANS := ["就地休整","走完当前路线","送完手中信件"]
## Local reserves recover in safe places between shipments. Villages grow
## their own grain, while forts and mines depend more on the trade routes.
const RESERVE := {"city":6, "village":10, "wood":6, "port":6, "abbey":5, "fort":4, "mine":4}
const ROLES := {"merchant":"商队", "patrol":"巡骑", "raider":"劫掠队"}
const SPEED := {"player":2.72, "merchant":1.15, "patrol":1.52, "raider":1.38}
const CARAVANS := [
	["wheat","sunspire","ferry","sheep","glen"],
	["harbor","orchard","coppice","sentinel","sunspire"],
	["silver","deer","ice","ridge","wheat"],
	["wells","chapel","gale","halls","red"],
	["red","border","steel","reed","pearl"],
	["deep","heath","cape","salt","corsair"],
	["watch","sunport","wind","bridge","song"],
	["hill","oasis","copper","earth","sunport"],
	["stone","long","hawk","isle","rook"],
	["pearl","soft","bamboo","cove","corsair"],
	["mist","veil","ruin","mist","corsair"],
	["spire","sunspire","wheat","harbor","sunport"],
	["sentinel","ferry","glen","marsh","ford"],
	["cape","gulls","song","ash","reeds"],
]
const RAIDS := [["coppice","orchard","harbor"],["marsh","embers","watch"],["rook","wreck","corsair"]]
var nav := OverlandRoutes.new()
var tick := 0
var sites := {}
var parties := {}
## Resting travelers are excluded from both the frame loop and the wire roster.
var absent := {}
var offline_steps := 0
var _wakeups := {}
var news: Array = []
var events := {}
## Shared inventory, agreements and public cases. No traveler finances here.
var council := {}
var _provinces: Array = []
var _next_id := -1
var _serial := 0


## Build deterministic geography on every peer. Only the host creates traffic.
func start(authority: bool) -> bool:
	if not (nav.bake() if authority else nav.validate()):
		return false
	for realm: Array in GEO.geography.realms:
		_provinces.append([])
	for raw: Array in GEO.geography.sites:
		var point := Vector2(raw[4],raw[5])
		if not nav.passable(point):
			push_error("Unreachable site %s" % raw[1])
			return false
		var r := int(raw[3])
		sites[raw[0]] = {"id":raw[0],"name":raw[1],"slot":sites.size(),"kind":raw[2],"realm":r,"pos":point,"stock":8,"safety":72}
		_provinces[r].append(raw[0])
	if not TradeCharter.valid(GEO.geography.realms):
		push_error("Trade houses or border links do not match the map")
		return false
	if not Band.C.valid(sites):
		push_error("Invalid roster home, post or formation template")
		return false
	if not Field.A.valid_sites(self):
		push_error("Invalid roadside destination, enemy group or location")
		return false
	council=BorderAffairs.create(self)
	if not authority:
		return true
	for list: Array in CARAVANS:
		_spawn("merchant",list)
	for list: Array in _provinces:
		_spawn("patrol",list)
	for list: Array in RAIDS:
		_spawn("raider",list)
	for place: String in ["silver","red","hawk","corsair","bridge","wheat"]:
		_issue(place)
	BorderAffairs.seed(self)
	return true


## A positive stable party ID is assigned by the host, independently of the
## connection. Negative IDs belong to simulation traffic and never submit orders.
func add_traveler(id: int, title: String) -> void:
	if id < 1 or parties.has(id) or absent.has(id):
		return
	var start_pos: Array = GEO.geography.start
	var p := _party(id,"player",title,Vector2(start_pos[0],start_pos[1]))
	p.flag=initial_flag(id)
	p.company=Books.open()
	p.strides=Vector2.ZERO
	p.merge({"gold":32, "food":9, "fame":0, "hunger":0.0, "inside":false, "contract":"", "contract_until":0, "last":"", "updated":0, "return_log":"", "plan_id":OFFLINE_TRAVEL})
	parties[id] = p


## Keep each of the first 32 arrivals visually distinct. A host retains its
## original dawn star. The same derivation upgrades pre-flag saves.
static func initial_flag(id: int) -> int:
	return ((id-1)*17)%FLAG_COUNT


func _party(id: int, kind: String, title: String, pos: Vector2) -> Dictionary:
	return {"id":id,"kind":kind,"name":title,"pos":pos,"dir":Vector2.RIGHT,"goal":pos,
		"at":"","target":"","mode":"idle","wait":0,"path":PackedVector2Array(),"step":0,"plan":[],"leg":0}


func _spawn(role: String, plan: Array) -> void:
	var place: Dictionary = sites[plan[0]]
	var p := _party(_next_id,role,place.name+ROLES[role],place.pos)
	p.plan = plan.duplicate()
	p.at = plan[0]
	p.wait = (absi(_next_id)*3)%27
	parties[_next_id] = p
	_next_id -= 1
	if absi(_next_id)%2 == 0:
		_dispatch(p)
		# Stagger starting locations along the same valid paths used at runtime.
		for n in range(20+absi(_next_id)*7%98):
			if p.mode != "march":
				break
			_step_party(p)


## All local and remote orders pass through this host check. A location name
## must resolve to the authored coordinate, never a position supplied by a peer.
## Company orders require the stamp from the quote actually shown to the
## traveler. A different offer is rejected even if the new cost is affordable.
func command(peer: int, order: String, point := Vector2.ZERO, site := "", choice := 0, stamp := -1) -> bool:
	var p: Dictionary = parties.get(peer,{})
	if p.is_empty() or p.kind != "player" or not point.is_finite():
		return false
	if order == "leave":
		if not p.inside:
			return false
		p.inside = false
		return true
	if p.inside:
		return false
	if order in Field.ORDERS:
		return Field.execute(self,p,order,site,choice,stamp)
	if not p.company.band.job.is_empty() and order not in ["flag","plan"]:
		return _reject(p,"接应中，请先送抵聚落或放弃接应。")
	if order in Band.ORDERS:
		return Band.execute(self,p,order,site,choice,stamp)
	if order in Books.ORDERS:
		return Books.execute(self,p,order,site,choice,stamp)
	match order:
		"flag":
			if choice<0 or choice>=FLAG_COUNT:
				return false
			p.flag=choice
			_notice(p,"新团旗已经挂上了。")
			return true
		"plan":
			if choice<0 or choice>=OFFLINE_PLANS.size():
				return false
			p.plan_id=choice
			_notice(p,"离线安排　"+OFFLINE_PLANS[choice])
			return true
		"move":
			if not site.is_empty() and not sites.has(site):
				return false
			var dest: Vector2 = point.round() if site.is_empty() else sites[site].pos
			if site.is_empty():
				for candidate: Dictionary in sites.values():
					if candidate.pos == dest:
						site = candidate.id
						break
			if not _march(p,dest,site):
				return _reject(p,"山势或水域阻断了去路，请改选陆地或港口。")
			return true
		"stop","camp":
			if order=="camp" and GEO.lanes[GEO.index(p.pos)]:
				return _reject(p,"航道上无法扎营采粮，请先靠岸。")
			p.mode = "camp" if order == "camp" and p.mode != "camp" else "idle"
			p.wait = tick+FORAGE
			p.path = PackedVector2Array()
			p.step = 0
			p.target = ""
			p.goal = p.pos
			return true
		"visit":
			if p.at != OPEN_TOWN or p.mode == "march":
				return false
			p.inside = true
			p.mode = "idle"
			return true
		"buy":
			if not _present(p,site):
				return false
			var town: Dictionary = sites[site]
			var price := grain_price(town)
			var supply: int=Band.ration_limit(p)
			if p.gold < price or town.stock < 2 or p.food+2>supply:
				return _reject(p,"检查粮价、当地余粮和行囊空位。最多携带 %d 份口粮。" % supply)
			p.gold -= price
			p.food += 2
			town.stock -= 2
			Books.note(self,p,"在%s买入两份口粮" % town.name,-price)
			return true
		"resolve":
			return _resolve(p,site,choice)
		"contract":
			if not _present(p,site) or not p.contract.is_empty():
				return false
			return _courier(p,site)
	return false


## First authored settlement in each region is its seat for dispatches and
## full-map navigation. The display name can change without breaking the ID.
func seat(region: int) -> String:
	return _provinces[region][0]


## Supply depletion raises the price for the next player until a delivery arrives.
func grain_price(town: Dictionary) -> int:
	return clampi(11-int(town.stock*.5),3,11)


## A count of game minutes, independent of the host computer's wall clock.
func minute() -> int:
	return 8*60 + floori(float(tick)*1440.0/DAY)


func _present(p: Dictionary, site: String) -> bool:
	return sites.has(site) and p.at == site and p.mode != "march" and p.pos.distance_to(sites[site].pos)<.01


func _march(p: Dictionary, end: Vector2, site: String) -> bool:
	var points := nav.path(p.pos,end,p.id<0)
	if points.is_empty():
		return false
	p.path = points
	p.step = 1 if p.pos.is_equal_approx(points[0]) else 0
	p.target = site
	p.at = ""
	p.goal = end
	p.mode = "march"
	if p.step >= points.size():
		_arrive(p)
	return true


func _dispatch(p: Dictionary) -> void:
	p.leg = (p.leg+1)%p.plan.size()
	var dest: String = p.plan[p.leg]
	# Patrols answer local trouble. Merchants bypass a bandit-threatened stop.
	if p.kind == "patrol":
		for candidate: String in p.plan:
			if events.has(candidate) and candidate != p.at:
				dest = candidate
				break
	elif p.kind == "merchant" and sites[dest].safety < 50 and p.plan.size()>2:
		p.leg = (p.leg+1)%p.plan.size()
		dest = p.plan[p.leg]
	if p.kind=="merchant":
		p.trade_link=BorderAffairs.crossing(self,p.at,dest)
	if not _march(p,sites[dest].pos,dest):
		push_error("Invalid trade leg %s -> %s" % [p.at,dest])
		p.mode = "blocked"


## Tick fixed steps, never scale the world by a single player's menu or encounter.
func advance() -> void:
	tick += 1
	for p: Dictionary in parties.values():
		if p.id>0 and not p.company.band.job.is_empty() and tick>=p.company.band.job.start+Field.A.TIMEOUT:
			Field.abandon(self,p,"接应过期")
		if p.mode == "march":
			_step_party(p)
		elif p.id < 0 and p.mode == "idle" and p.wait <= tick:
			_dispatch(p)
		elif p.mode == "camp" and p.wait <= tick:
			var gathered:=2 if p.company.tent else 1
			var cap: int=Band.camp_limit(p)
			p.food = mini(cap,p.food+gathered) if p.food<cap else p.food
			p.wait = tick+FORAGE
		if p.id>0 and not p.company.writ.is_empty():
			BorderAffairs.expire(self,p)
		if p.id>0 and not p.contract.is_empty() and tick>=p.contract_until:
			p.contract = ""
			_notice(p,"投递期限已过，委托人另寻了信使。")
	if _wakeups.has(tick):
		var ready: Array = _wakeups[tick]
		_wakeups.erase(tick)
		for id: int in ready:
			if absent.has(id):
				var p: Dictionary = absent[id]
				_offline_step(p)
				_schedule(p)
	_tick_events()
	BorderAffairs.advance(self)
	if tick%DAY==0:
		BorderAffairs.daybreak(self)
	if tick%300 == 0:
		Books.turnover(self)
		for s: Dictionary in sites.values():
			var reserve: int = RESERVE[s.kind]
			if s.stock>reserve or s.safety<50:
				s.stock = maxi(0,s.stock-1)
			elif s.stock<reserve and tick%600==0 and not events.has(s.id):
				s.stock += 1
			s.safety = int(move_toward(s.safety,65,1))


func _step_party(p: Dictionary, seconds := STEP) -> void:
	var speed := float(SPEED[p.kind])
	if p.id>0:
		speed *= Books.pace(p)
		if p.food==0:
			speed *= .57
	elif p.has("cargo") and p.cargo.phase=="compact":
		speed *= BorderAffairs.speed(self,p.cargo)
	elif p.get("trade_link",-1)>=0:
		speed *= 1.0+TradeCharter.tier(council.ties[p.trade_link])*.12
	if not p.target.is_empty() and sites[p.target].safety<50:
		speed *= .8
	var previous: Vector2 = p.pos
	var budget := seconds*speed
	var traveled := 0.0
	while budget>0 and p.step<p.path.size():
		var cost := maxf(.55,GEO.costs[GEO.index(p.pos)])
		var dest: Vector2 = p.path[p.step]
		var distance := minf(p.pos.distance_to(dest),budget/cost)
		p.pos = p.pos.move_toward(dest,distance)
		traveled += distance
		budget -= distance*cost
		if p.pos.is_equal_approx(dest):
			p.step += 1
		else:
			break
	var offset: Vector2 = p.pos - previous
	if not offset.is_zero_approx():
		p.dir = offset.normalized()
	if p.id>0:
		var span:=Band.ration_span(p)
		if span<=0:
			return
		var base:=float(Band.C.RATION_SPAN[0])
		p.hunger += Books.march(self,p,traveled)*base/float(span)
		if p.hunger>=base:
			p.hunger -= base
			p.food = maxi(0,p.food-1)
	if p.step>=p.path.size():
		_arrive(p)


func _arrive(p: Dictionary) -> void:
	p.pos = p.goal
	p.at = p.target
	p.target = ""
	p.mode = "idle"
	p.path = PackedVector2Array()
	p.step = 0
	if p.at.is_empty():
		return
	var town: Dictionary = sites[p.at]
	if p.id>0:
		var escort: bool=not p.company.band.job.is_empty()
		if escort:
			Field.arrive(self,p,town)
		if p.contract == p.at:
			var pay:=Band.C.LETTER_PAY+Band.bonus(p,Band.C.MAIL)
			p.gold += pay
			p.fame += 3
			town.safety = mini(100,town.safety+2)
			_announce(p.at,p.name+"送来驿报，治安回升。")
			p.contract = ""
			var thanks:=1+Band.skill(p,Band.C.ENVOY)+Band.bonus(p,Band.C.MAIL,true)
			Band.complete(p,Band.C.MAIL)
			Books.favor(p,town.realm,thanks)
			Band.credit(p,p.company.band.posts[Band.C.ENVOY])
			Books.note(self,p,"信件送抵%s，声望 +3，信赖 +%d" % [town.name,thanks],pay)
		elif not escort:
			_notice(p,"抵达%s" % town.name)
		return
	if p.has("cargo"):
		_receive_convoy(p,town)
		return
	p.wait = tick + 35 + absi(p.id)%30
	match p.kind:
		"merchant":
			BorderAffairs.report(self,p.get("trade_link",-1))
			town.stock = mini(20,town.stock+3)
		"patrol":
			town.safety = mini(100,town.safety+6)
		"raider":
			town.safety = maxi(0,town.safety-15)
			town.stock = maxi(0,town.stock-2)
			if town.safety<50:
				_announce(town.id,"劫掠队洗劫仓库，部分商队改道。")


func _courier(p: Dictionary, site: String) -> bool:
	var options: Array = _provinces[sites[site].realm]
	var destination: String = options[(options.find(site)+1)%options.size()]
	p.contract = destination
	p.contract_until = tick+1450
	_notice(p,"接下信使委托，前往%s送信。" % sites[destination].name)
	return true


## Route a consequence physically. Outlying settlements send word to their
## regional seat. The seat in turn reaches out to the nearest outlying stop.
## Only normal road and shipping cells can carry a convoy to its destination.
func _send_convoy(town: Dictionary, choice: int) -> void:
	var phase := IncidentBook.aftermath(town.realm,choice)
	var action: Array = IncidentBook.CONSEQUENCES[phase]
	var destinations: Array = _provinces[town.realm]
	var target: Dictionary = sites[seat(town.realm)]
	if target.id == town.id:
		target = sites[destinations[1]]
		for key: String in destinations:
			var candidate: Dictionary = sites[key]
			if key!=town.id and town.pos.distance_to(candidate.pos)<town.pos.distance_to(target.pos):
				target=candidate
	var convoy := _party(_next_id,action[1],town.name+action[0],town.pos)
	convoy.cargo = {"phase":phase,"origin":town.name}
	if not _march(convoy,target.pos,target.id):
		push_error("Unreachable convoy destination %s" % target.name)
		return
	parties[_next_id] = convoy
	_next_id -= 1
	_announce(town.id,"%s启程前往%s" % [action[0],target.name])


## An existing local event owns its deadline and revision. Deliver the cargo
## even in that case, but never displace the decision another party is reading.
func _receive_convoy(convoy: Dictionary, town: Dictionary) -> void:
	parties.erase(convoy.id)
	var cargo: Dictionary = convoy.cargo
	if cargo.phase=="compact":
		BorderAffairs.arrive(self,convoy,town)
		return
	var effect: Array = IncidentBook.CONSEQUENCES[cargo.phase]
	town.stock = clampi(town.stock+effect[2],0,20)
	town.safety = clampi(town.safety+effect[3],0,100)
	if events.has(town.id):
		_announce(town.id,convoy.name+"抵达。")
		return
	_issue(town.id,cargo.phase,cargo.origin)


func _issue(site: String, phase := "", origin := "") -> void:
	if events.has(site):
		return
	_serial += 1
	var town: Dictionary = sites[site]
	events[site] = {"id":_serial,"until":tick+1200+(_serial*79)%460,"site":site,"phase":phase,"origin":origin}
	if phase.is_empty():
		town.stock = maxi(0,town.stock-4)
		town.safety = maxi(0,town.safety-17)
	var story := IncidentBook.story(events[site],town.realm)
	_announce(site,story[0])


func _tick_events() -> void:
	for site: String in events.keys():
		if events[site].until>tick:
			continue
		var event: Dictionary = events[site]
		events.erase(site)
		var town: Dictionary = sites[site]
		town.safety = maxi(0,town.safety-13)
		town.stock = maxi(0,town.stock-2)
		if event.phase.is_empty():
			_announce(site,"求援无人回应，治安与补给下降。")
			_send_convoy(town,-1)
		else:
			_announce(site,IncidentBook.story(event,town.realm)[2])
			if council.jobs.size()<2:
				BorderAffairs.invite(self,site,event.phase,true)
	var phase:=tick%230
	if phase not in [0,75,115,155]:
		return
	var present:=0
	for id: int in parties:
		if id>0 and not parties[id].inside:
			present+=1
	# Two or three regional calls per cycle for a populated map. Never run
	# extra rounds for disconnected residents, NPCs or local arena scenes.
	if phase==115 and (present<8 or present>=20):
		return
	if phase in [75,155] and present<20:
		return
	var limit:=10+mini(10,floori(present/3.))
	if events.size()>=limit:
		return
	var zone:=floori(tick/230.0)
	if phase!=0:
		zone+=4 if phase<155 else 8
	var places: Array = _provinces[zone%_provinces.size()]
	for i in places.size():
		var candidate: String=places[(_serial+i)%places.size()]
		if not events.has(candidate):
			_issue(candidate)
			break


func _resolve(p: Dictionary, site: String, choice: int) -> bool:
	if not _present(p,site) or not events.has(site) or choice not in [0,1] or tick>=events[site].until:
		return false
	var town: Dictionary = sites[site]
	var event: Dictionary = events[site]
	var option: Array = IncidentBook.offer(town.realm,event.phase)[choice]
	if p.gold+option[1] < 0 or p.food+option[2] < 0:
		return _reject(p,"银币或口粮不足，先在附近补给。")
	p.gold += option[1]
	p.food += option[2]
	p.fame += option[3]
	town.stock = clampi(town.stock+option[4],0,20)
	town.safety = clampi(town.safety+option[5],0,100)
	events.erase(site)
	var result := String(IncidentBook.STORIES[town.realm][2]) if event.phase.is_empty() and choice==0 else String(option[0])
	_announce(site,"%s · %s" % [p.name,result])
	Books.favor(p,town.realm,3 if choice==0 else (-3 if option[3]<0 else 1))
	if event.phase.is_empty():
		_send_convoy(town,choice)
	else:
		BorderAffairs.invite(self,site,event.phase,choice==1 and option[3]<0)
	Books.note(self,p,"%s　声望 %+d" % [result,option[3]],option[1])
	return true


func _notice(p: Dictionary, message: String) -> void:
	p.last = message
	p.updated = tick


func _reject(p: Dictionary, message: String) -> bool:
	_notice(p,message)
	return false


func _announce(site: String, message: String) -> void:
	news.push_front({"site":site,"text":message,"minute":minute()})
	if news.size()>20:
		news.pop_back()


## Detaching never creates an autonomous hero. Only an explicit delivery may
## choose a new route. No offline decision can spend money or claim an event.
func sign_out(id: int) -> bool:
	if id<=0 or not parties.has(id):
		return false
	var p: Dictionary = parties[id]
	p.inside = false
	Field.abandon(self,p,"离线中止接应")
	if p.plan_id==OFFLINE_MAIL and not p.contract.is_empty():
		if not _march(p,sites[p.contract].pos,p.contract):
			push_error("Cannot dispatch an accepted courier contract")
			return false
	elif p.plan_id!=OFFLINE_TRAVEL or p.mode!="march":
		command(id,"stop")
	if p.mode!="march" and not GEO.lanes[GEO.index(p.pos)]:
		p.mode="camp"
		p.wait=tick+FORAGE
	p.left_mail=p.contract
	p.since=tick
	p.off_tick=tick
	p.left_gold=p.gold
	p.left_food=p.food
	p.left_fame=p.fame
	parties.erase(id)
	absent[id]=p
	_schedule(p)
	return true


## A scheduled checkpoint consumes at most five seconds of route. A resting
## party with full forage reserves and no deadline costs no simulation ticks.
func _schedule(p: Dictionary) -> void:
	var due := 0
	if p.mode=="march":
		due=tick+SLOW_STEP
	elif p.mode=="camp" and p.food<12:
		due=maxi(tick+1,p.wait)
	if not p.contract.is_empty():
		due=mini(due,p.contract_until) if due>0 else p.contract_until
	p.wake=due
	if due>0:
		if not _wakeups.has(due):
			_wakeups[due]=[]
		_wakeups[due].append(p.id)


func _offline_step(p: Dictionary) -> void:
	offline_steps+=1
	if not p.contract.is_empty() and tick>p.contract_until:
		p.contract=""
	if p.mode=="march" and tick>p.off_tick:
		_step_party(p,(tick-p.off_tick)*STEP)
		if p.mode!="march" and not GEO.lanes[GEO.index(p.pos)]:
			p.mode="camp"
			p.wait=tick+FORAGE
	if p.mode=="camp" and p.wait<=tick and p.food<12:
		p.food+=1
		p.wait=tick+FORAGE
	if not p.contract.is_empty() and tick>=p.contract_until:
		p.contract=""
	p.off_tick=tick


## Finish the fractional checkpoint once. Reconnecting restores the same
## position, supplies, destination and commission, never another starting purse.
func sign_in(id: int) -> bool:
	if not absent.has(id) or parties.has(id):
		return false
	var p: Dictionary = absent[id]
	if _wakeups.has(p.wake):
		_wakeups[p.wake].erase(id)
		if _wakeups[p.wake].is_empty():
			_wakeups.erase(p.wake)
	if p.off_tick!=tick:
		_offline_step(p)
	absent.erase(id)
	parties[id]=p
	var expired: bool=not p.company.writ.is_empty() and tick>=p.company.writ.until
	BorderAffairs.expire(self,p)
	var seconds:=int((tick-p.since)*STEP)
	var elapsed:="%d 秒" % seconds if seconds<60 else "%d 分" % floori(seconds/60.)
	var event: String="沿途行军" if p.mode=="march" else ("停航" if GEO.lanes[GEO.index(p.pos)] else "休整")
	if p.get("left_mail","")!="" and p.contract=="":
		event="投递成功" if p.gold>p.left_gold else "信件过期"
	elif p.at!="" and p.plan_id==OFFLINE_TRAVEL:
		event="抵达"+sites[p.at].name
	p.return_log="离线 %s  ·  %s\n银币 %+d　口粮 %+d　声望 %+d" % [elapsed,event,p.gold-p.left_gold,p.food-p.left_food,p.fame-p.left_fame]
	if expired:
		p.return_log+="　运单到期，留货。"
	_notice(p,p.return_log.replace("\n","　"))
	for field: String in ["since","off_tick","left_gold","left_food","left_fame","left_mail","wake"]:
		p.erase(field)
	return true


## Export only simulation values. The caller serializes immediately and never
## retains references to live containers. Map meshes and the A* grid are absent.
func record() -> Dictionary:
	var labels:={}
	var values:=PackedByteArray()
	for place: Dictionary in sites.values():
		labels[place.id]=place.name
		values.append(place.stock)
		values.append(place.safety)
	return {"tick":tick,"party":parties,"absent":absent,"values":values,"labels":labels,"council":council,"events":events,"news":news,"next":_next_id,"serial":_serial}


## Localized names can change independently of routes and save identity.
## Relabel existing convoys and dispatches, preserving event revisions, targets
## and resident names. All movement and contracts use stable IDs throughout.
func _relabel(previous: Dictionary) -> void:
	for key: String in previous:
		if not sites.has(key) or previous[key]==sites[key].name or previous[key]=="":
			continue
		var old: String=previous[key]
		var label: String=sites[key].name
		for p: Dictionary in parties.values():
			if p.id<0 and p.name.begins_with(old):
				p.name=label+p.name.trim_prefix(old)
			if p.get("cargo",{}).get("origin","")==old:
				p.cargo.origin=label
		for e: Dictionary in events.values():
			if e.origin==old:
				e.origin=label
		for item: Dictionary in news:
			item.text=item.text.replace(old,label)


## Apply a compatible record to a fresh, empty world. Restored client slots
## are detached once so a restarted host never has phantom online players.
func restore(data: Dictionary, legacy := false, pre_roster := false) -> bool:
	if not nav.bake():
		return false
	if not data.has_all(["tick","party","absent","values","events","news","next","serial"]):
		return false
	if not data.party is Dictionary or not data.absent is Dictionary or not data.events is Dictionary or not data.news is Array:
		return false
	if not data.values is PackedByteArray or data.values.size()!=sites.size()*2:
		return false
	if not data.tick is int or not data.next is int or not data.serial is int or data.tick<0 or data.next>=0 or data.serial<0 or data.news.size()>20:
		return false
	if legacy:
		if data.has("council"):
			return false
	else:
		if not data.get("council") is Dictionary or not BorderAffairs.valid(self,data.council,data.party,data.tick):
			return false
		council=data.council
	for index in data.values.size():
		if data.values[index]>(20 if index%2==0 else 100):
			return false
	for key: Variant in data.events:
		if not sites.has(key) or not data.events[key] is Dictionary:
			return false
		var e: Dictionary=data.events[key]
		if not e.has_all(["phase","origin","id","until","site"]) or e.site!=key or e.until<=data.tick:
			return false
		if e.phase!="" and not IncidentBook.CONSEQUENCES.has(e.phase):
			return false
	var count:=0
	for table: Dictionary in [data.party,data.absent]:
		for id: Variant in table:
			if not id is int or id==0 or not table[id] is Dictionary:
				return false
			var p: Dictionary=table[id]
			if not p.has_all(["id","pos","kind","name","mode","path","plan","target","at","step","dir","goal","wait","leg"]) or p.id!=id:
				return false
			if not SPEED.has(p.kind) or not p.pos is Vector2 or not nav.passable(p.pos) or p.mode not in ["idle","march","camp"]:
				return false
			# The first prototype retained the last waypoint on a stopped party.
			if p.mode=="camp" and GEO.lanes[GEO.index(p.pos)]:
				p.mode="idle"
			if p.mode!="march" and p.path is PackedVector2Array and p.path.is_empty():
				p.step=0
			if not p.path is PackedVector2Array or p.step<0 or p.step>p.path.size() or (p.target!="" and not sites.has(p.target)) or (p.at!="" and not sites.has(p.at)):
				return false
			if id>0 and (p.kind!="player" or not p.has_all(["gold","food","inside","fame","contract","contract_until","last","updated","plan_id","hunger"])):
				return false
			if id>0:
				if legacy:
					if p.has("company") or p.has("strides"):
						return false
					p.company=Books.open()
					p.strides=Vector2.ZERO
				elif pre_roster:
					if not p.get("company") is Dictionary or p.company.has("band"):
						return false
					p.company.band=Band.create()
				if not Books.valid(self,p,data.tick) or not Field.valid(p,data.tick):
					return false
				if p.plan_id not in [OFFLINE_REST,OFFLINE_TRAVEL,OFFLINE_MAIL] or (p.contract!="" and not sites.has(p.contract)):
					return false
				if not p.has("flag"):
					p.flag=initial_flag(id)
				if not p.flag is int or p.flag<0 or p.flag>=FLAG_COUNT:
					return false
				if not p.has("return_log"):
					p.return_log=""
			if p.has("trade_link") and (not p.trade_link is int or p.trade_link< -1 or p.trade_link>=TradeCharter.LINKS.size() or p.kind!="merchant"):
				return false
			if id<0 and not p.has("cargo"):
				count+=1
	if count!=CARAVANS.size()+RAIDS.size()+_provinces.size():
		return false
	for id: int in data.absent:
		if id<2 or data.party.has(id) or not data.absent[id].has_all(["off_tick","since","wake","left_food","left_gold","left_fame"]):
			return false
	tick=data.tick
	parties=data.party
	events=data.events
	news=data.news
	absent=data.absent
	_relabel(data.get("labels",{}))
	_next_id=data.next
	_serial=data.serial
	var i:=0
	for s: Dictionary in sites.values():
		s.stock=data.values[i]
		s.safety=data.values[i+1]
		i+=2
	for p: Dictionary in absent.values():
		var due: int=p.wake
		if due<=0:
			continue
		if not _wakeups.has(due):
			_wakeups[due]=[]
		_wakeups[due].append(p.id)
	if parties.has(1) and parties[1].company.band.job.get("phase","")=="field":
		Field.abandon(self,parties[1],"离开战场")
	for id: int in parties.keys():
		if id>1:
			sign_out(id)
	return true
