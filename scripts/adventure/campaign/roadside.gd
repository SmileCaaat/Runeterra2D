extends RefCounted

## A relief action is a host-owned round trip. Only a party on the ground
## may provision or fight. Payments are issued by the town arrival callback.
const R := preload("res://scripts/adventure/campaign/company_roster.gd")
const C := R.C
const A := preload("res://scripts/adventure/campaign/road_atlas.gd")
const ORDERS := ["pursue","intervene","provision","escort","withdraw"]


static func radius(p: Dictionary) -> float:
	return C.DISTANCE[R.skill(p,C.SCOUT)]


static func nearby(p: Dictionary) -> int:
	var best:=radius(p)
	var index:= -1
	for i in A.SITES.size():
		var distance: float=p.pos.distance_to(A.SITES[i].pos)
		if distance<=best:
			best=distance
			index=i
	return index

## Local risk is fixed at departure. Other companies can help the destination
## while the party is en route without reducing its promised compensation.
static func terms(p: Dictionary, index: int, aid: bool, danger: bool) -> Dictionary:
	var tier: int=A.SITES[index].tier
	var fee:=1+int(tier>=3)
	var base: int=A.PAY[tier]+(5 if danger else 0)
	var pay: int=(ceili(base*.6) if aid else base)+C.BOUNTY[R.skill(p,C.GUARD)]
	if not aid:
		pay+=R.bonus(p,C.PATROL)
	var renown: int=maxi(1,A.RENOWN[tier]-int(aid))
	return {"food":fee+(3+tier if aid else 0),"pay":pay,"fame":renown,
		"trust":1+R.skill(p,C.ENVOY),"safety":4+(0 if aid else R.bonus(p,C.PATROL,true)),"aid":aid,"danger":danger}


## The town ID and index must agree. The network never accepts a payout,
## hit count, formation, movement speed, victory flag or free-form endpoint.
static func quote(w: OverlandWorld, p: Dictionary, action: String, site: String, choice: int) -> Dictionary:
	if not p.has("company") or action not in ORDERS or choice<0 or choice>=A.SITES.size():
		return {}
	var pin: Dictionary=A.SITES[choice]
	if site!=pin.home:
		return {}
	var b: Dictionary=p.company.band
	var job: Dictionary=b.job
	var q:={"action":action,"choice":choice,"site":site,"blocked":"","label":""}
	if action in ["escort","withdraw"]:
		if job.is_empty() or job.index!=choice:
			return {}
		q.label="带队回城" if action=="escort" else "放弃接应"
		if action=="escort":
			if job.phase!="field":
				return {}
			if w.tick<job.start+A.HOLD:
				q.blocked="集结中 · %d 秒" % ceili((job.start+A.HOLD-w.tick)*w.STEP)
		q.stamp=hash([action,site,choice,p.company.version,job.start,job.phase])&0x7fffffff
		return q
	if not job.is_empty() or p.inside:
		q.blocked="请先结束当前行程"
	if action=="pursue":
		q.label="前往求援点"
		if p.mode!="march" and nearby(p)==choice:
			q.blocked="已在现场"
		q.stamp=hash([action,site,choice,p.company.version])&0x7fffffff
		return q
	var aid:=action=="provision"
	q.label="分粮绕行" if aid else "出战清路"
	q.merge(terms(p,choice,aid,w.sites[site].safety<50))
	q.line=R.ready(p,w.tick)
	if b.cooldowns[choice]>w.tick:
		q.blocked="%d 秒后再访" % ceili((b.cooldowns[choice]-w.tick)*w.STEP)
	elif p.mode=="march" or nearby(p)!=choice:
		q.blocked="抵达现场后接应"
	elif p.food<q.food:
		q.blocked="还缺 %d 份口粮" % (q.food-p.food)
	elif not aid and R.filled(q.line)<A.ESCORT_SIZE[pin.tier]:
		q.blocked="至少 %d 人可出战" % A.ESCORT_SIZE[pin.tier]
	q.stamp=hash([action,site,choice,p.company.version,q.danger,q.food,q.pay,q.line])&0x7fffffff
	return q


## A paid detour gets underway immediately. Direct action must first hold
## the site. The return route always goes to the authored relief station.
static func execute(w: OverlandWorld, p: Dictionary, action: String, site: String, choice: int, stamp: int) -> bool:
	var q:=quote(w,p,action,site,choice)
	if q.is_empty() or q.stamp!=stamp:
		return w._reject(p,"求援或出战名单已变，请重新确认。")
	if q.blocked!="":
		return w._reject(p,q.blocked)
	var b: Dictionary=p.company.band
	var pin: Dictionary=A.SITES[choice]
	match action:
		"pursue":
			if not w._march(p,pin.pos,""):
				return w._reject(p,"无法抵达这处求援点。")
			return true
		"withdraw":
			abandon(w,p,"中止接应")
			return true
		"escort":
			if w.tick>=b.job.start+A.TIMEOUT or p.mode!="idle" or nearby(p)!=choice:
				return false
			if not w._march(p,w.sites[site].pos,site):
				return w._reject(p,"归程中断，请重新尝试。")
			b.job.phase="return"
		"intervene","provision":
			if q.aid and not w._march(p,w.sites[site].pos,site):
				return w._reject(p,"无法护送至聚落。")
			if not q.aid:
				p.mode="idle"
			b.job={"phase":"return" if q.aid else "field","index":choice,"line":q.line,
				"start":w.tick,"aid":q.aid,"danger":q.danger}
			p.food-=q.food
	p.company.version+=1
	if b.job.phase=="field":
		CompanyBooks.note(w,p,"赶赴%s救援 · 用粮 %d" % [pin.name,q.food])
	else:
		w._notice(p,"正护送旅人前往%s。" % w.sites[site].name)
	return true


## Once committed, deployed companions need rest even after a retreat. The
## captain remains available. Unused reserves and detour parties can act now.
static func _close(w: OverlandWorld, p: Dictionary, completed: bool) -> void:
	var b: Dictionary=p.company.band
	var job: Dictionary=b.job
	var delay: int=C.RECOVERY[R.skill(p,C.MEDIC)]
	if not job.aid:
		for id: int in job.line:
			if id>0:
				b.rest[id]=w.tick+delay-R.grade(p,id)*20
	b.cooldowns[job.index]=w.tick+(A.COOLDOWN if completed else A.RETRY)
	b.job={}
	p.company.version+=1


## Disconnection and timeouts cannot turn field missions into offline farming.
## Other pre-existing offline plans, such as a mail delivery, remain intact.
static func abandon(w: OverlandWorld, p: Dictionary, reason: String) -> void:
	if p.company.band.job.is_empty():
		return
	_close(w,p,false)
	w.command(p.id,"stop")
	CompanyBooks.note(w,p,reason+" · 未领取酬金")


## The only economic settlement path. It is called after a server-controlled
## route arrives, before any independent mail handoff at the same settlement.
static func arrive(w: OverlandWorld, p: Dictionary, town: Dictionary) -> void:
	var b: Dictionary=p.company.band
	var job: Dictionary=b.job
	if job.is_empty() or job.phase!="return" or A.SITES[job.index].home!=town.id:
		return
	if p.has("since") or w.tick>=job.start+A.TIMEOUT or not w._present(p,town.id):
		abandon(w,p,"接应过期")
		return
	var q:=terms(p,job.index,job.aid,job.danger)
	p.gold+=q.pay
	p.fame+=q.fame
	b.rescued+=1
	CompanyBooks.favor(p,town.realm,q.trust)
	town.safety=mini(100,town.safety+q.safety)
	if not job.aid:
		R.complete(p,C.PATROL)
	town.stock=mini(20,town.stock+1)
	_close(w,p,true)
	for id: int in job.line:
		if not job.aid or id==C.CAPTAIN:
			R.credit(p,id)
	for id: int in b.posts:
		R.credit(p,id)
	CompanyBooks.note(w,p,"护送至%s · 声望 +%d · 信赖 +%d" % [town.name,q.fame,q.trust],q.pay)
	w._announce(town.id,p.name+"护送旅人平安抵达"+town.name+"，治安回升。")


## Saved routes must refer to the same active party, destination and posted
## roster. A recovering member may be absent for the full duration of a job.
static func valid(p: Dictionary, tick: int) -> bool:
	var b: Dictionary=p.company.band
	if not b.get("cooldowns") is PackedInt32Array or b.cooldowns.size()!=A.SITES.size():
		return false
	for until: int in b.cooldowns:
		if until<0 or until>tick+A.COOLDOWN:
			return false
	var job: Dictionary=b.job
	if job.is_empty():
		return true
	if p.inside or p.has("since") or not job.has_all(["phase","index","line","start","aid","danger"]):
		return false
	if not job.index is int or job.index<0 or job.index>=A.SITES.size() or not job.aid is bool or not job.danger is bool:
		return false
	if not job.start is int or job.start<0 or job.start>tick or tick>=job.start+A.TIMEOUT or b.cooldowns[job.index]>job.start:
		return false
	if not job.line is PackedInt32Array or job.line!=R.ready(p,job.start):
		return false
	var pin: Dictionary=A.SITES[job.index]
	if not job.aid and R.filled(job.line)<A.ESCORT_SIZE[pin.tier]:
		return false
	if job.phase=="field":
		return not job.aid and p.mode=="idle" and nearby(p)==job.index
	return job.phase=="return" and (job.aid or tick>=job.start+A.HOLD) and p.mode=="march" and p.target==pin.home and p.step<p.path.size() and p.path[-1]==p.goal
