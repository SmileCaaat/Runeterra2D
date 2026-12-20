extends SceneTree

## Test both the choices shown by the client and the authoritative wire path.
const R := preload("res://scripts/adventure/campaign/company_roster.gd")
const B := preload("res://scripts/adventure/campaign/company_books.gd")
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


func _arrive(site: String) -> void:
	_check(w.command(1,"move",Vector2.ZERO,site),"route to "+site)
	for i in 4000:
		if p.mode!="march":
			break
		w.advance()
	_check(w._present(p,site),"arrive at "+site)


func _offer(action: String, key: int) -> Dictionary:
	if action in R.ORDERS:
		return R.quote(w,p,action,p.at,key)
	return B.quote(w,p,action,p.at,key)


func _take(action: String, key: int) -> bool:
	var q:=_offer(action,key)
	if q.is_empty():
		return false
	var packet:=wire.intent(action,Vector2.ZERO,p.at,key,q.stamp)
	var result:=wire.apply(w,1,packet)
	if result:
		_check(not wire.apply(w,1,packet),"old quote applied twice "+action)
		_check(B.valid(w,p,w.tick),"invalid record after "+action)
	return result


func _run() -> void:
	_check(w.start(true),"bake")
	w.add_traveler(1,"领队")
	p=w.parties[1]
	var b: Dictionary=p.company.band
	_check(R.headcount(p)==1 and R.regulars(p)==1 and R.filled(b.line)==1,"lone captain")
	_check(not _take("recruit",1) and not _take("promote",1) and not _take("appoint",0) and not _take("dismiss",0),"no forged orders")
	_arrive("wheat")
	_check(not _take("recruit",3),"recruit at home only")
	_check(_take("recruit",1) and p.gold==24 and not _take("recruit",1),"old friend once")
	_check(_take("recruit",2) and p.gold==14 and _take("retain",1),"two members and cook")
	_check(R.headcount(p)==4 and R.regulars(p)==3 and not _take("retain",2),"hires share capacity")
	_check(_take("appoint",2) and R.skill(p,R.C.STORES)==1 and not _take("appoint",1),"one office")
	_check(not _take("deploy",6) and b.line[1]==0,"captain seat cannot be taken")
	_check(_take("deploy",5) and _take("deploy",0) and b.line[1]==1 and b.line[0]==0,"swap slots")
	_check(not _take("deploy",13) and _take("deploy",11) and b.posts[R.C.STORES]<0 and not b.line.has(1),"replace and vacate")
	_check(_take("appoint",2) and not b.line.has(2),"move to camp")
	_check(_take("rally",1) and b.line[3]==0 and b.line[1]==1 and b.posts[1]==2,"rear captain, preserve camp")
	_check(_take("rally",0) and b.line[1]==0 and b.line[3]==1,"front captain")
	_check(_take("reserve",1) and not _take("reserve",1) and not _take("reserve",0),"release seat")
	_check(not _take("promote",1),"first rank gate")
	# Isolate the management rules from the first journey's specific income.
	p.gold=500
	p.fame=3
	_check(_take("promote",1) and R.tier(p).size==7 and p.gold==480 and not _take("promote",3),"second charter")
	_check(_take("retain",0) and not _take("retain",2),"short hire limit")
	p.food=20
	_check(w.command(1,"buy",Vector2.ZERO,"wheat") and p.food==22,"supply satchel")
	_check(_take("reserve",2) and p.food==22 and not w.command(1,"buy",Vector2.ZERO,"wheat"),"removing pack loses no stores")
	p.food=12
	_check(_take("appoint",2) and w.command(1,"camp"),"provisions post")
	for i in w.FORAGE:
		w.advance()
	_check(p.food==13 and w.command(1,"stop"),"camp to 16")
	_arrive("sunspire")
	_check(_take("recruit",3) and _take("appoint",3),"forge hire")
	var gold: int=p.gold
	_check(_take("improve",1) and p.gold==gold-10 and b.service[3]==1,"forge first discount")
	_check(_take("improve",0) and _take("improve",0) and R.grade(p,3)==1,"forge promoted")
	_check(_take("dismiss",3) and b.posts[0]==-1 and b.service[3]==3 and _take("recruit",3) and R.grade(p,3)==1,"rejoin remembers service")
	_check(_take("recruit",15) and not _take("recruit",1),"medical candidate")
	p.fame=20
	_check(_take("promote",2) and R.tier(p).size==10 and not _take("promote",3),"requires base and core")
	_check(not _take("recruit",9),"no long-range recruitment")
	_check(not _take("improve",2),"trust for lodge")
	B.favor(p,0,6)
	_check(_take("improve",2) and not _take("recruit",9),"still needs candidate's trust")
	for region in TradeCharter.HOUSES.size():
		B.favor(p,region,6)
	_check(_take("recruit",9) and _take("promote",3) and R.tier(p).size==12,"invite, form guild")
	_check(_take("release",0) and _take("release",1),"free prepaid seats")
	for id: int in [4,5,6,7,8,10]:
		_check(_take("recruit",id),"find member %d" % id)
	_check(R.headcount(p)==12 and not _take("recruit",11) and not _take("retain",0),"overall cap without any hires")
	for id: int in [3,4,9,7,1]:
		_check(_take("appoint",id),"staff %d" % id)
	_check(_take("appoint",5) and not b.posts.has(3),"replace craftsman")
	_check(_take("rally",0) and R.filled(b.line)==5 and R.filled(b.posts)==6,"full line, all officers and one reserve")
	var row:=M.public_roster(w)
	_check(row[1].size()==4 and M.local_orders(p).company.band==b,"roster is private")
	_restore()
	_pre_roster()
	_check(w.sign_out(1),"detach")
	for i in 600:
		w.advance()
	_check(w.sign_in(1) and R.headcount(p)==12 and R.filled(b.line)==5,"offline preserves roster")
	for id in range(1,R.C.PEOPLE.size()):
		if b.joined[id]:
			_check(_take("dismiss",id),"downsize %d" % id)
	_check(R.headcount(p)==1 and R.filled(b.line)==1 and R.tier(p).size==12 and R.filled(b.posts)==0,"can return to one without losing charter")
	print("COMPANY_ROSTER checks=",checks," failures=",failures)
	quit(int(not failures.is_empty()))


func _restore() -> void:
	var data:=w.record().duplicate(true)
	var copy:=OverlandWorld.new()
	_check(copy.start(false) and copy.restore(data.duplicate(true)) and copy.parties[1].company.band==p.company.band,"full save")
	for reason: String in ["duplicate","missing","type","rank","duty","erased","no_leader","extra","rest","id"]:
		var bad:=data.duplicate(true)
		var b: Dictionary=bad.party[1].company.band
		match reason:
			"duplicate": b.line[4]=b.line[3]
			"missing": b.erase("service")
			"type": b.rest=[]
			"rank": b.rank=0
			"duty": b.posts[1]=3
			"erased": bad.party[1].company.erase("band")
			"no_leader": b.line[b.line.find(0)]=-1
			"extra": b.joined[11]=1
			"rest": b.rest[0]=1
			"id": b.line[2]=99
		copy=OverlandWorld.new()
		_check(copy.start(false) and not copy.restore(bad),"invalid saved roster "+reason)


## V4 had prepaid staff and commercial records, but no standing roster. A V5
## save missing the same fields must fail instead of granting a fresh account.
func _pre_roster() -> void:
	var old:=OverlandWorld.new()
	_check(old.start(true),"legacy geography")
	old.add_traveler(1,"旅人")
	old.add_traveler(2,"信使")
	old.parties[2].company.staff[1]=6
	old.parties[2].company.crates.append([1,"wheat",7])
	_check(old.sign_out(2),"legacy resident")
	var data:=old.record().duplicate(true)
	data.party[1].company.erase("band")
	data.absent[2].company.erase("band")
	var upgraded:=OverlandWorld.new()
	_check(upgraded.start(false) and upgraded.restore(data.duplicate(true),false,true),"upgrade real ledger shape")
	var resident: Dictionary=upgraded.absent[2]
	_check(R.headcount(resident)==2 and resident.company.staff[1]==6 and resident.company.crates==[[1,"wheat",7]],"keep hire and crate")
	_check(R.headcount(upgraded.parties[1])==1,"captain without charges")
	upgraded=OverlandWorld.new()
	_check(upgraded.start(false) and not upgraded.restore(data),"no implicit v4 repair")
