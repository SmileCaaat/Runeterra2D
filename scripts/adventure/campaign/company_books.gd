class_name CompanyBooks
extends RefCounted

## Only the authority mutates inventory. Views use the same quotes as the
## host, including exact public scarcity and private costs. No combat stats.
const C := preload("res://scripts/adventure/campaign/trade_charter.gd")
const R := preload("res://scripts/adventure/campaign/company_roster.gd")
const ORDERS := ["load","unload","retain","release","improve","charter","fulfill","pledge","settle"]
const WAGON := 0
const TENT := 1
const LODGE := 2


## Private record. A crate is [goods index, original site ID, silver paid].
## Preserve acquisition order so a sale always consumes the displayed lot.
static func open() -> Dictionary:
	var trust:=PackedInt32Array()
	trust.resize(C.HOUSES.size())
	return {"version":0,"crates":[],"staff":PackedByteArray([0,0,0]),"cart":0,"tent":false,
		"lodge":"","trust":trust,"signed":trust.duplicate(),"writ":{},"next_writ":0,"ledger":[],
		"profit":0,"delivered":0,"band":R.create()}


## Only completed 16-cell stretches consume prepaid service. The partial
## leg is host-only, preventing new private network frames per movement tick.
## Offline travel grants no paid staff benefits and never renews a contract.
static func pace(p: Dictionary) -> float:
	return 1.18 if not p.has("since") and p.company.staff[0]>0 else 1.0


static func march(w: OverlandWorld, p: Dictionary, distance: float) -> float:
	var crew: PackedByteArray=p.company.staff
	if p.has("since") or (crew[0]==0 and crew[1]==0):
		return distance
	var ration:=distance
	for i in 2:
		if crew[i]==0:
			continue
		var start: float=p.strides[i]
		if i==1:
			ration-=minf(distance,C.LEG_LENGTH*crew[i]-start)*.35
		var progress:=start+distance
		while progress>=C.LEG_LENGTH and crew[i]>0:
			progress-=C.LEG_LENGTH
			crew[i]-=1
		p.strides[i]=progress if crew[i]>0 else 0.0
		if crew[i]==0:
			note(w,p,"%s走完约定路程，可在聚落续雇。" % C.STAFF[i][0])
	return ration


static func capacity(p: Dictionary) -> int:
	return 4+3*p.company.cart


static func headcount(p: Dictionary) -> int:
	var count:=0
	for left: int in p.company.staff:
		if left>0:
			count+=1
	return count


## The public stock vector is separate from the food reserve. Native goods
## regenerate and wanted goods are consumed first. No jobs run per sleeper.
static func initial_stock(w: OverlandWorld) -> PackedByteArray:
	var values:=PackedByteArray()
	for town: Dictionary in w.sites.values():
		for goods in C.GOODS.size():
			values.append(_target(town,goods))
	return values


static func _target(town: Dictionary, goods: int) -> int:
	var home: Array=C.HOUSES[town.realm]
	var base:=8 if home[3]==goods else (1 if home[4]==goods else 4)
	return base+(town.slot+goods)%3


static func _index(town: Dictionary, goods: int) -> int:
	return town.slot*C.GOODS.size()+goods


static func inventory(w: OverlandWorld, town: Dictionary, goods: int) -> int:
	return w.council.stock[_index(town,goods)]


static func adjust_stock(w: OverlandWorld, town: Dictionary, goods: int, change: int) -> void:
	var index:=_index(town,goods)
	w.council.stock[index]=clampi(w.council.stock[index]+change,0,C.CAP)


## One pass at each market hour. A troubled town cannot simply recreate all
## its exports. Saturated buyers consume surplus even during a local crisis.
static func turnover(w: OverlandWorld) -> void:
	for town: Dictionary in w.sites.values():
		for goods in C.GOODS.size():
			var actual:=inventory(w,town,goods)
			var target:=_target(town,goods)
			if actual>target:
				adjust_stock(w,town,goods,-1)
			elif actual<target and (town.safety>=50 or w.tick%900==0):
				adjust_stock(w,town,goods,1)


static func count(p: Dictionary, goods: int, from_realm: int, w: OverlandWorld) -> int:
	var total:=0
	for lot: Array in p.company.crates:
		if lot[0]==goods and (from_realm<0 or w.sites[lot[1]].realm==from_realm):
			total+=1
	return total


static func first(p: Dictionary, goods: int) -> Array:
	for lot: Array in p.company.crates:
		if lot[0]==goods:
			return lot
	return []


## Remove only crates named on the consignment. A price quote never removes
## anything, including a failed or expired order. Returns historical cost.
static func consume(w: OverlandWorld, p: Dictionary, goods: int, units: int, origin: int=-1) -> int:
	var cost:=0
	for lot: Array in p.company.crates.duplicate():
		if lot[0]==goods and (origin<0 or w.sites[lot[1]].realm==origin):
			cost+=lot[2]
			p.company.crates.erase(lot)
			units-=1
			if units==0:
				break
	return cost


## Cargo from outside the region carries the bilateral tariff and, if present,
## the factor's bonus. Neither applies to reselling local stock to itself.
static func prices(w: OverlandWorld, p: Dictionary, town: Dictionary, goods: int, origin: int=-1) -> Dictionary:
	var home: Array=C.HOUSES[town.realm]
	var supply:=inventory(w,town,goods)
	var local:= -2 if home[3]==goods else (3 if home[4]==goods else 0)
	var scarcity:=floori((6-supply)*.5)
	var risk: int=int(town.safety<50)+int(town.stock<3)
	var mid: int=C.BASE[goods]+local+scarcity+risk
	var esteem:=C.tier(p.company.trust[town.realm])
	var lodge: int=int(p.company.lodge!="" and w.sites[p.company.lodge].realm==town.realm)
	var foreign: bool=origin>=0 and origin!=town.realm
	var edge:=C.index(town.realm,origin) if foreign else -1
	var band:=C.tier(w.council.ties[edge]) if edge>=0 else 0
	var compact:=2 if band>0 else (-3 if band<0 else 0)
	var bonus:=2 if foreign and p.company.staff[2]>0 else 0
	var merchant:=R.bonus(p,R.C.TRADE,true) if foreign else 0
	return {"units":supply,"buy":maxi(2,mid+2-esteem-lodge),"sell":maxi(1,mid-2+compact+bonus+merchant),
		"compact":compact,"broker":bonus,"merchant":merchant,"local":local,"risk":risk,"demand":scarcity,"discount":esteem+lodge}


## Preview one crate at the best regional seat, not an automatic target.
## Quotes can change while travelling as other companies trade.
static func destination(w: OverlandWorld, p: Dictionary, goods: int, source: String) -> Dictionary:
	var result:={"site":"","price":0}
	var origin: int=w.sites[source].realm
	for region in C.HOUSES.size():
		if region==origin:
			continue
		var seat: String=w.seat(region)
		var estimate:=prices(w,p,w.sites[seat],goods,origin)
		if estimate.units<C.CAP and estimate.sell>result.price:
			result={"site":seat,"price":estimate.sell}
	return result


## Money, standing and ledger entries are private. Do not put costs, a
## traveler's inventory, or individual contribution IDs in public dispatches.
static func note(w: OverlandWorld, p: Dictionary, line: String, silver:=0) -> void:
	var log: Array=p.company.ledger
	log.push_front([w.tick,line,silver])
	if log.size()>C.LOG_SIZE:
		log.pop_back()
	w._notice(p,line+("　%+d 银" % silver if silver!=0 else ""))


static func favor(p: Dictionary, realm: int, change: int) -> void:
	p.company.trust[realm]=clampi(p.company.trust[realm]+change,-C.BOUND,C.BOUND)


## A short-lived quote includes only facts which can change the promised
## transaction. No client ever supplies a price, reward, reputation or party.
## Empty means an unknown site, action or catalogue index.
static func quote(w: OverlandWorld, p: Dictionary, action: String, site: String, choice: int) -> Dictionary:
	if not p.has("company") or not w.sites.has(site) or choice<0 or choice>255:
		return {}
	var town: Dictionary=w.sites[site]
	var co: Dictionary=p.company
	var q:={"action":action,"site":site,"choice":choice,"blocked":"","label":"","silver":0,"key":0}
	match action:
		"load","unload":
			if choice>=C.GOODS.size():
				return {}
			var lot:=first(p,choice)
			var trade:=prices(w,p,town,choice,w.sites[lot[1]].realm if not lot.is_empty() else -1)
			q.key=trade.units
			q.trade=trade
			if action=="load":
				q.label="买入一箱"
				q.silver=-trade.buy
				if co.crates.size()>=capacity(p):
					q.blocked="驮车已满"
				elif trade.units<=0:
					q.blocked="本地断货"
			else:
				q.label="卖出一箱"
				q.silver=trade.sell
				if lot.is_empty():
					q.blocked="车上无货"
				elif trade.units>=C.CAP:
					q.blocked="货栈已满"
		"retain","release":
			if choice>=C.STAFF.size():
				return {}
			if action=="retain":
				q.silver=-C.STAFF[choice][4]
				q.label="雇用"+C.STAFF[choice][0]
				if co.staff[choice]>0:
					q.blocked="正在同行"
				elif R.headcount(p)>=R.tier(p).size:
					q.blocked="旅团已满，请先扩编"
				elif headcount(p)>=C.CREW_LIMIT:
					q.blocked="随行席位已满"
			else:
				q.label="解约 · 不退预付"
				if co.staff[choice]==0:
					q.blocked="尚未雇用"
			q.key=co.staff[choice]
		"improve":
			match choice:
				WAGON:
					q.label="扩建驮车"
					if co.cart>=C.CART.size():
						q.blocked="驮车已满级"
					else:
						q.silver=-C.CART[co.cart]
				TENT:
					q.label="添置炊具"
					q.silver=-C.TENT
					if co.tent:
						q.blocked="炊具已置办"
				LODGE:
					q.label="设立商站" if co.lodge=="" else "迁移商站"
					q.silver=-C.LODGE if co.lodge=="" else -C.MOVE_LODGE
					if co.lodge!="" and w.sites[co.lodge].realm==town.realm:
						q.blocked="本区已有商站"
					elif C.tier(co.trust[town.realm])!=1:
						q.blocked="需信赖 %d" % C.TREATY_AT
				_:
					return {}
			if choice!=LODGE and q.silver<0:
				q.silver+=R.C.SAVINGS[R.skill(p,R.C.FORGE)]
		"charter","fulfill","pledge","settle":
			if not BorderAffairs.describe(w,p,town,q):
				return {}
		_:
			return {}
	if q.blocked=="" and p.gold+q.silver<0:
		q.blocked="银币不足"
	if not co.band.job.is_empty():
		q.blocked="请先完成野外接应"
	elif p.get("inside",true) or p.mode=="march" or p.at!=site:
		q.blocked="抵达后办理"
	q.stamp=hash([action,site,choice,co.version,q.silver,q.key])&0x7fffffff
	return q


## All machine roles call this once through OverlandWorld.command. The host
## recomputes price and capacity first. A replay cannot spend a second time.
static func execute(w: OverlandWorld, p: Dictionary, action: String, site: String, choice: int, stamp: int) -> bool:
	if not w._present(p,site):
		return w._reject(p,"请先抵达办理地点。")
	var q:=quote(w,p,action,site,choice)
	if q.is_empty():
		return false
	if stamp<0 or q.stamp!=stamp:
		return w._reject(p,"行情或委托已经变化，请重新查看。")
	if not q.blocked.is_empty():
		return w._reject(p,q.blocked)
	var town: Dictionary=w.sites[site]
	var co: Dictionary=p.company
	co.version+=1
	p.gold+=q.silver
	match action:
		"load":
			adjust_stock(w,town,choice,-1)
			co.crates.append([choice,site,-q.silver])
			note(w,p,"在%s购入%s" % [town.name,C.GOODS[choice]],q.silver)
		"unload":
			adjust_stock(w,town,choice,1)
			co.profit+=q.silver-consume(w,p,choice,1)
			if q.trade.broker>0:
				co.staff[2]-=1
			note(w,p,"在%s售出%s" % [town.name,C.GOODS[choice]],q.silver)
		"retain","release":
			co.staff[choice]=C.STAFF[choice][5] if action=="retain" else 0
			if choice<2:
				p.strides[choice]=0.0
			note(w,p,q.label if action=="retain" else C.STAFF[choice][0]+"已离队",q.silver)
		"improve":
			match choice:
				WAGON: co.cart+=1
				TENT: co.tent=true
				LODGE: co.lodge=site
			if choice!=LODGE:
				R.credit(p,co.band.posts[R.C.FORGE])
			note(w,p,q.label+(" · "+town.name if choice==LODGE else ""),q.silver)
		_:
			BorderAffairs.commit(w,p,town,q)
	return true

## A current-format save must be complete. Only the store may supply fresh
## accounts while migrating v3. Reject unknown items, origins and assignments.
static func valid(w: OverlandWorld, p: Dictionary, tick: int) -> bool:
	if not p.get("company") is Dictionary or not p.get("strides") is Vector2:
		return false
	if not p.strides.is_finite() or p.strides.x<0 or p.strides.y<0 or p.strides.x>=C.LEG_LENGTH or p.strides.y>=C.LEG_LENGTH:
		return false
	var co: Dictionary=p.company
	if not co.has_all(open().keys()):
		return false
	for key: String in ["version","cart","next_writ","profit","delivered"]:
		if not co[key] is int:
			return false
	if co.version<0 or co.cart<0 or co.cart>C.CART.size() or co.next_writ<0 or co.delivered<0:
		return false
	if not co.tent is bool or not co.lodge is String or (co.lodge!="" and not w.sites.has(co.lodge)):
		return false
	if not co.staff is PackedByteArray or co.staff.size()!=C.STAFF.size() or headcount(p)>C.CREW_LIMIT:
		return false
	for i in co.staff.size():
		if co.staff[i]>C.STAFF[i][5] or (i<2 and co.staff[i]==0 and p.strides[i]!=0.0):
			return false
	for key: String in ["trust","signed"]:
		if not co[key] is PackedInt32Array or co[key].size()!=C.HOUSES.size():
			return false
	for i in C.HOUSES.size():
		if absi(co.trust[i])>C.BOUND or co.signed[i]<0 or co.signed[i]>w.council.serial:
			return false
	if not co.crates is Array or co.crates.size()>capacity(p) or not co.ledger is Array or co.ledger.size()>C.LOG_SIZE:
		return false
	for lot: Variant in co.crates:
		if not lot is Array or lot.size()!=3 or not lot[0] is int or lot[0]<0 or lot[0]>=C.GOODS.size() or not w.sites.has(lot[1]) or not lot[2] is int or lot[2]<1:
			return false
	for row: Variant in co.ledger:
		if not row is Array or row.size()!=3 or not row[0] is int or row[0]<0 or row[0]>tick or not row[1] is String or not row[2] is int:
			return false
	return R.valid(p,tick) and co.writ is Dictionary and BorderAffairs.valid_writ(w,p,co.writ)
