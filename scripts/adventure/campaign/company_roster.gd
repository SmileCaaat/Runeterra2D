extends RefCounted

## The server holds a small, fixed-length private record per resident. Unit
## scenes, party faces and the local choice of protagonist stay on the client.
const C := preload("res://scripts/adventure/campaign/company_charter.gd")
const Roads := preload("res://scripts/adventure/campaign/road_atlas.gd")
const ORDERS := ["recruit","dismiss","appoint","reserve","deploy","rally","promote","vocation"]


## Keep service and readiness by permanent ID even after parting ways. Paying
## for a second contract can never be used to reset a member's recovery.
static func create() -> Dictionary:
	var joined:=PackedByteArray()
	joined.resize(C.PEOPLE.size())
	joined[C.CAPTAIN]=1
	var record:=PackedInt32Array()
	record.resize(C.PEOPLE.size())
	var history:=PackedInt32Array()
	history.resize(C.JOBS.size())
	var line:=PackedInt32Array()
	line.resize(C.POSITIONS.size())
	line.fill(C.VACANT)
	line[1]=C.CAPTAIN
	var posts:=PackedInt32Array()
	posts.resize(C.POSTS.size())
	posts.fill(C.VACANT)
	return {"rank":0,"joined":joined,"service":record,"rest":record.duplicate(),"posts":posts,
		"vocation":C.VACANT,"review":0,"history":history,
		"line":line,"job":{},"rescued":0,"cooldowns":Roads.cooldowns()}


static func tier(p: Dictionary) -> Dictionary:
	return C.RANKS[p.company.band.rank]


static func regulars(p: Dictionary) -> int:
	return p.company.band.joined.count(1)


## Prepaid followers share the overall limit even though they cannot fight.
static func headcount(p: Dictionary) -> int:
	var total:=regulars(p)
	for left: int in p.company.staff:
		total+=int(left>0)
	return total


## Officers and short-term staff both eat. Express partial consumption in
## the original 32-cell units so changing headcount preserves progress.
static func ration_span(p: Dictionary) -> int:
	var count:=headcount(p)
	for i in C.RANKS.size():
		if count<=C.RANKS[i].size:
			return C.RATION_SPAN[i]
	push_error("Cannot provision a roster larger than its largest charter")
	return 0


static func standing(p: Dictionary, job: int) -> int:
	var count: int=p.company.band.history[job]
	return int(count>=C.EXPERIENCE[1])+int(count>=C.EXPERIENCE[2])


## Apply the pre-completion grade to the current delivery. Any new grade
## earned by the settlement only affects future quotes.
static func bonus(p: Dictionary, job: int, extra:=false) -> int:
	if p.company.band.vocation!=job:
		return 0
	var row: Dictionary=C.JOBS[job]
	var level:=standing(p,job)
	return row.effect[level] if extra else row.cash[level]


static func complete(p: Dictionary, job: int) -> void:
	var b: Dictionary=p.company.band
	if b.vocation==job:
		b.history[job]=mini(b.history[job]+1,C.LIMIT)


static func filled(seats: PackedInt32Array) -> int:
	return seats.size()-seats.count(C.VACANT)


static func grade(p: Dictionary, id: int) -> int:
	var merit: int=p.company.band.service[id]
	return int(merit>=C.SERVICE[1])+int(merit>=C.SERVICE[2])


## Zero for vacant, 1..3 for an officer. A deployed member never works a post.
static func skill(p: Dictionary, office: int) -> int:
	var id: int=p.company.band.posts[office]
	return 0 if id==C.VACANT else grade(p,id)+1


static func camp_limit(p: Dictionary) -> int:
	return C.CAMP[skill(p,C.STORES)]


static func ration_limit(p: Dictionary) -> int:
	return C.PACK[skill(p,C.STORES)]


## Award service to a present member. Vacant posts are quietly skipped.
static func credit(p: Dictionary, id: int) -> void:
	if id>=0:
		var service: PackedInt32Array=p.company.band.service
		service[id]=mini(C.LIMIT,service[id]+1)


## The captain can never be unavailable. A resting member keeps a seat in
## the saved formation but is omitted from this outing's muster.
static func ready(p: Dictionary, tick: int) -> PackedInt32Array:
	var result: PackedInt32Array=p.company.band.line.duplicate()
	for i in result.size():
		if result[i]>=0 and p.company.band.rest[result[i]]>tick:
			result[i]=C.VACANT
	return result


## An appointment or placement always vacates this member's previous duty.
static func _vacate(b: Dictionary, id: int) -> void:
	for seats: PackedInt32Array in [b.line,b.posts]:
		var index:=seats.find(id)
		if index>=0:
			seats[index]=C.VACANT


## Rebuilding only draws from the active line and bench, preserving officers.
## Choice 0 or 1 tells the arranger which local template belongs to the lead.
static func arrangement(p: Dictionary, tick: int, lead: int) -> PackedInt32Array:
	var b: Dictionary=p.company.band
	var seats: PackedInt32Array=b.line.duplicate()
	seats.fill(C.VACANT)
	var pool: Array[int]=[C.CAPTAIN]
	for i: int in b.line:
		if i>0 and b.rest[i]<=tick:
			pool.append(i)
	for i in range(1,C.PEOPLE.size()):
		if b.joined[i] and not b.posts.has(i) and b.rest[i]<=tick and not pool.has(i):
			pool.append(i)
	for i in range(mini(tier(p).front,pool.size())):
		var id:=pool[i]
		var melee: bool=(id==lead) if id<=C.COMPANION else C.PEOPLE[id].kit=="garen"
		for slot: int in ([1,0,2,3,4] if melee else [3,4,1,2,0]):
			if seats[slot]==C.VACANT:
				seats[slot]=id
				break
	return seats


## A lodge can invite a known contact once that contact's house trusts the
## company. Everyone is always available at their own home settlement.
static func can_invite(w: OverlandWorld, p: Dictionary, id: int, site: String) -> bool:
	var source: String=C.PEOPLE[id].home
	return site==source or (site!="" and site==p.company.lodge and p.company.trust[w.sites[source].realm]>=TradeCharter.TREATY_AT)


## deploy encodes permanent member ID * 5 + destination. Dragging an active
## fighter onto another swaps the two. A new fighter replaces the occupant
## on the bench, except that no incoming fighter can displace the captain.
static func quote(w: OverlandWorld, p: Dictionary, action: String, site: String, choice: int) -> Dictionary:
	if not p.has("company") or choice<0 or choice>255 or (site!="" and not w.sites.has(site)):
		return {}
	var b: Dictionary=p.company.band
	var rank:=tier(p)
	var q:={"action":action,"site":site,"choice":choice,"label":"","blocked":"","silver":0,"other":-1}
	if action=="vocation":
		if choice>=C.JOBS.size():
			return {}
		q.label="转为"+C.JOBS[choice].name
		if b.vocation==choice:
			q.blocked="正在经营"
		elif b.rank<1:
			q.blocked="需升至驿路旅团"
		elif b.review>w.tick:
			q.blocked="%d 秒后可改行" % ceili((b.review-w.tick)*w.STEP)
		elif not p.company.writ.is_empty() or p.contract!="":
			q.blocked="先完成运单或驿信"
		elif p.at!=site or site=="":
			q.blocked="抵达聚落后登记"
	elif action=="promote":
		if choice!=b.rank+1 or choice>=C.RANKS.size():
			return {}
		var following: Dictionary=C.RANKS[choice]
		q.label="升为"+following.title
		q.silver=-following.silver
		if p.fame<following.fame:
			q.blocked="还需 %d 声望" % (following.fame-p.fame)
		elif regulars(p)<following.core:
			q.blocked="需 %d 位正式成员（含团长）" % following.core
		elif following.lodge and p.company.lodge=="":
			q.blocked="先在商账设立商站"
		elif site=="" or p.at!=site:
			q.blocked="请到聚落登记"
	elif action=="rally":
		if choice>1:
			return {}
		q.label="自动列阵"
		q.line=arrangement(p,w.tick,choice)
		if b.line==q.line:
			q.blocked="当前已是推荐阵型"
	else:
		var id:=floori(choice/float(C.POSITIONS.size())) if action=="deploy" else choice
		if id>=C.PEOPLE.size() or (id==C.CAPTAIN and action!="deploy"):
			return {}
		var row: Dictionary=C.PEOPLE[id]
		if action!="recruit" and not b.joined[id]:
			return {}
		match action:
			"recruit":
				q.label="签约入团"
				q.silver=-row.fee
				if b.joined[id]:
					q.blocked="已经同行"
				elif headcount(p)>=rank.size:
					q.blocked="旅团已满，可先扩编或解约"
				elif p.fame<row.fame:
					q.blocked="还需 %d 声望" % (row.fame-p.fame)
				elif p.at!=site or not can_invite(w,p,id,site):
					q.blocked="请到%s拜访" % w.sites[row.home].name
			"dismiss":
				q.label="辞别伙伴"
				if site=="" or p.at!=site:
					q.blocked="请回聚落辞别"
			"appoint":
				q.label="任命"+C.POSTS[row.post]
				q.other=b.posts[row.post]
				if q.other==id:
					q.blocked="已在任"
				elif b.rest[id]>w.tick:
					q.blocked="休整中"
				elif q.other<0 and filled(b.posts)>=rank.posts:
					q.blocked="营职已满，请先卸任或扩编"
			"reserve":
				q.label="调至候补"
				if not b.line.has(id) and not b.posts.has(id):
					q.blocked="已在候补"
			"deploy":
				var slot:=choice%C.POSITIONS.size()
				q.label="编入"+C.POSITIONS[slot]
				q.other=b.line[slot]
				if q.other==id:
					q.blocked="已在此位"
				elif b.rest[id]>w.tick:
					q.blocked="休整中"
				elif not b.line.has(id):
					if q.other==C.CAPTAIN:
						q.blocked="先移动团长"
					elif q.other<0 and filled(b.line)>=rank.front:
						q.blocked="战阵已满，可替换伙伴"
			_:
				return {}
	if q.blocked=="" and p.gold+q.silver<0:
		q.blocked="银币不足"
	if p.inside or p.mode=="march" or not b.job.is_empty():
		q.blocked="请在行程结束后整队"
	q.stamp=hash([action,choice,site,p.company.version,q.silver,q.get("line",[])])&0x7fffffff
	return q


## Applied once by OverlandWorld after resolving the requested issuer.
static func execute(w: OverlandWorld, p: Dictionary, action: String, site: String, choice: int, stamp: int) -> bool:
	var q:=quote(w,p,action,site,choice)
	if q.is_empty() or q.stamp!=stamp:
		return w._reject(p,"名册已发生变化，请重新确认。")
	if q.blocked!="":
		return w._reject(p,q.blocked)
	if action in ["recruit","dismiss","promote","vocation"] and not w._present(p,site):
		return false
	var b: Dictionary=p.company.band
	var note: String=q.label
	match action:
		"vocation":
			b.vocation=choice
			b.review=w.tick+w.DAY
		"promote":
			b.rank=choice
		"rally":
			b.line=q.line
		"deploy":
			var slot:=choice%C.POSITIONS.size()
			var id:=floori(choice/float(C.POSITIONS.size()))
			var previous: int=b.line.find(id)
			_vacate(b,id)
			if previous>=0:
				b.line[previous]=q.other
			b.line[slot]=id
			note=C.PEOPLE[id].name+" · "+note
		_:
			var row: Dictionary=C.PEOPLE[choice]
			_vacate(b,choice)
			if action=="recruit":
				b.joined[choice]=1
			elif action=="dismiss":
				b.joined[choice]=0
			elif action=="appoint":
				b.posts[row.post]=choice
			note=row.name+" · "+note
	p.company.version+=1
	p.gold+=q.silver
	CompanyBooks.note(w,p,note,q.silver)
	return true


## Validate each occupied seat across both arrays, including ownership, job
## eligibility and the permanent presence of a single commander in the line.
static func valid(p: Dictionary, tick: int) -> bool:
	if not p.company.get("band") is Dictionary:
		return false
	var b: Dictionary=p.company.band
	if not b.has_all(create().keys()) or not b.rank is int or b.rank<0 or b.rank>=C.RANKS.size():
		return false
	if not b.joined is PackedByteArray or b.joined.size()!=C.PEOPLE.size() or b.joined[0]!=1:
		return false
	if not b.job is Dictionary or not b.rescued is int or b.rescued<0:
		return false
	if not b.vocation is int or b.vocation<C.VACANT or b.vocation>=C.JOBS.size():
		return false
	if not b.review is int or b.review<0 or b.review>tick+OverlandWorld.DAY:
		return false
	if (b.vocation!=C.VACANT and b.rank<1) or (b.vocation==C.VACANT)!=(b.review==0):
		return false
	if not b.history is PackedInt32Array or b.history.size()!=C.JOBS.size():
		return false
	for amount: int in b.history:
		if amount<0 or amount>C.LIMIT or (b.vocation==C.VACANT and amount!=0):
			return false
	for key: String in ["service","rest","line","posts"]:
		if not b[key] is PackedInt32Array:
			return false
	if b.service.size()!=C.PEOPLE.size() or b.rest.size()!=C.PEOPLE.size() or b.rest[0]!=0:
		return false
	for id in C.PEOPLE.size():
		if b.joined[id]>1 or b.service[id]<0 or b.service[id]>C.LIMIT or b.rest[id]<0 or b.rest[id]>tick+C.RECOVERY[0]:
			return false
	var rank:=tier(p)
	if headcount(p)>rank.size or b.line.size()!=C.POSITIONS.size() or b.posts.size()!=C.POSTS.size():
		return false
	if not b.line.has(C.CAPTAIN) or filled(b.line)>rank.front or filled(b.posts)>rank.posts:
		return false
	var seated:={}
	for id: int in b.line+b.posts:
		if id==C.VACANT:
			continue
		if id<0 or id>=C.PEOPLE.size() or b.joined[id]!=1 or seated.has(id):
			return false
		seated[id]=true
	for i in b.posts.size():
		var id: int=b.posts[i]
		if id!=C.VACANT and (C.PEOPLE[id].post!=i or b.rest[id]>tick):
			return false
	return true
