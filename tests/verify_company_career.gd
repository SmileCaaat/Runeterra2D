extends SceneTree

## Play the entire career by sending normal intents from the starting purse.
## The solver may wait or camp. It never edits a character, site, clock, money
## or cargo record. Previews probe affordability but never apply a free gain.
const F:=preload("res://scripts/adventure/campaign/roadside.gd")
const B:=preload("res://scripts/adventure/campaign/company_books.gd")
const R:=F.R
const C:=R.C
var w:=OverlandWorld.new()
var p: Dictionary
var errors: Array[String]=[]
var checks:=0
var letters:=0
var camps:=0
var places:={}


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, task: String) -> void:
	checks+=1
	if not ok and errors.size()<8:
		errors.append(task)
		push_error("%d: %s at %s / %d silver / %d food / %s" % [w.tick,task,p.get("at",""),p.get("gold",0),p.get("food",0),p.get("last","")])


func _order(action: String, key:=0) -> void:
	if not errors.is_empty():
		return
	var q: Dictionary
	if action in R.ORDERS:
		q=R.quote(w,p,action,p.at,key)
	elif action in F.ORDERS:
		q=F.quote(w,p,action,F.A.SITES[key].home,key)
	elif action in B.ORDERS:
		q=B.quote(w,p,action,p.at,key)
	else:
		_expect(w.command(1,action,Vector2.ZERO,p.at,key),action)
		return
	_expect(not q.is_empty() and q.blocked=="" and w.command(1,action,Vector2.ZERO,q.site,key,q.stamp),action+" "+str(key)+" "+q.get("blocked","missing"))


func _walk() -> void:
	for i in 5000:
		if p.mode!="march":
			break
		w.advance()
	_expect(p.mode=="idle" and B.valid(w,p,w.tick),"route and account")


func _rest() -> void:
	if not errors.is_empty():
		return
	camps+=1
	var target:=R.camp_limit(p)
	_order("camp")
	for i in w.FORAGE*target+5:
		if p.food>=target:
			break
		w.advance()
	_expect(p.food>=target,"refill")
	_order("stop")


func _visit(site: String) -> void:
	if not errors.is_empty():
		return
	if p.at!=site:
		var path:=w.nav.path(p.pos,w.sites[site].pos)
		var length:=0.0
		for i in range(1,path.size()):
			length+=path[i-1].distance_to(path[i])
		if p.contract=="" and p.food<3+ceili(length/19.):
			_rest()
		_expect(w.command(1,"move",Vector2.ZERO,site),"march "+site)
		_walk()
		_expect(p.at==site,"reach "+site)
	places[w.sites[site].realm]=true


func _post() -> void:
	if not errors.is_empty():
		return
	if p.food<5:
		_rest()
	_order("contract")
	var prior: int=p.gold
	_visit(p.contract)
	letters+=1
	_expect(p.contract=="" and p.gold>prior,"on-time mail")


func _aid(pin: int) -> void:
	if not errors.is_empty():
		return
	_rest()
	_order("pursue",pin)
	_walk()
	_order("provision",pin)
	_walk()
	_expect(p.at==F.A.SITES[pin].home,"deliver by detour")


func _hire(id: int) -> void:
	_visit(C.PEOPLE[id].home)
	_order("recruit",id)


func _status() -> void:
	print("CHARTER ",R.tier(p).title," at ",p.at," seconds=",.1*w.tick," members=",R.regulars(p)," silver=",p.gold," grain=",p.food," fame=",p.fame," letters=",letters)


## Reach a full company using the normal starting purse, contracts, and travel.
## Stop before the alternative careers reset this world.
func _first_route() -> void:
	_expect(w.start(true),"world")
	w.add_traveler(1,"风向旅团")
	p=w.parties[1]
	_expect(p.gold==32 and p.food==9 and R.headcount(p)==1,"fresh traveler")
	_hire(1)
	_order("deploy",8)
	_order("resolve")
	_order("load")
	_order("load")
	_order("charter")
	_visit("glen")
	_order("fulfill")
	_hire(14)
	_order("appoint",14)
	_status()
	_visit("wheat")
	_order("promote",1)
	_post()
	_hire(4)
	_order("appoint",4)
	_aid(0)
	_hire(2)
	_status()
	_aid(1)
	_visit("sunspire")
	for i in 3:
		_post()
	_order("promote",2)
	_order("appoint",2)
	_hire(3)
	_order("appoint",3)
	_status()
	for i in 8:
		_post()
	_order("improve",B.LODGE)
	_order("promote",3)
	_order("improve",B.TENT)
	_hire(15)
	_order("appoint",15)
	_status()
	for i in 6:
		_post()
	_hire(5)
	_hire(6)
	_order("appoint",6)
	_hire(7)
	_hire(8)
	_hire(12)
	_order("rally")
	_status()
	var b: Dictionary=p.company.band
	_expect(b.rank==3 and p.company.lodge!="" and p.company.tent and p.company.delivered==1 and b.rescued==2,"trade, aid, camp and guild")
	_expect(R.headcount(p)==12 and R.filled(b.line)==5 and R.filled(b.posts)==6 and R.filled(R.ready(p,w.tick))==5,"full company")
	var copy:=OverlandWorld.new()
	_expect(copy.start(false) and copy.restore(w.record().duplicate(true)) and copy.parties[1].company==p.company,"endgame checkpoint")


func _run() -> void:
	_first_route()
	print("COMPANY_CAREER checks=",checks," regions=",places.size()," camps=",camps," letters=",letters," elapsed_s=",.1*w.tick," errors=",errors)
	if errors.is_empty():
		_trade_patrol()
	if errors.is_empty():
		_mail_duty()
	print("CAREER TOTAL checks=",checks," errors=",errors)
	quit(int(not errors.is_empty()))



func _freight(i: int) -> void:
	if not errors.is_empty():
		return
	_visit("wheat")
	while w.tick<p.company.next_writ:
		w.advance()
	_order("load")
	_order("load")
	var before: int=p.gold
	_order("charter")
	if not errors.is_empty():
		return
	var locked: Dictionary=p.company.writ
	var supplement: int=[6,6,10,10,10,14][mini(5,i)]
	_expect(R.bonus(p,C.TRADE)==supplement and locked.reward-supplement in [32,36],"signed bonus")
	_expect(R.quote(w,p,"vocation",p.at,C.PATROL).blocked!="","can't change during freight")
	_visit("glen")
	var town: Dictionary=w.sites.glen
	_expect(B.prices(w,p,town,0,w.sites.wheat.realm).merchant==R.standing(p,C.TRADE)+1 and B.prices(w,p,town,0,town.realm).merchant==0,"foreign goods only")
	_order("fulfill")
	_expect(p.gold==before+locked.reward and p.company.band.history[0]==i+1,"locked payout")


## Run the host's half of a field outing. The actual fight is exercised by
## verify_field_battle and is deliberately absent on a standalone host.
func _guard(index: int, i: int) -> void:
	if not errors.is_empty():
		return
	_rest()
	while w.tick<p.company.band.cooldowns[index]:
		w.advance()
	_order("pursue",index)
	_walk()
	var pay:=F.terms(p,index,false,w.sites[F.A.SITES[index].home].safety<50)
	var detour:=F.terms(p,index,true,false)
	_expect(pay.safety==[6,6,8,8,8,10][mini(5,i)] and detour.safety==4,"armed work only")
	var before: int=p.gold
	_order("intervene",index)
	for tick in F.A.HOLD:
		w.advance()
	_order("escort",index)
	_walk()
	_expect(p.at==F.A.SITES[index].home and p.gold==before+pay.pay and p.company.band.history[C.PATROL]==i+1,"guard credit")


func _trade_patrol() -> void:
	w=OverlandWorld.new()
	places.clear()
	letters=0
	camps=0
	_expect(w.start(true),"second world")
	w.add_traveler(1,"峡路旅团")
	p=w.parties[1]
	var b: Dictionary=p.company.band
	_hire(1)
	_order("deploy",8)
	_order("resolve")
	_order("load")
	_order("load")
	_order("charter")
	_visit("glen")
	_order("fulfill")
	_order("promote",1)
	_order("vocation",C.TRADE)
	_expect(R.quote(w,p,"vocation",p.at,C.PATROL).blocked!="" and b.review==w.tick+w.DAY,"cooling period")
	for i in 6:
		_freight(i)
	_status()
	_hire(14)
	_hire(2)
	_order("appoint",2)
	_order("promote",2)
	_expect(R.ration_span(p)==32,"small group travels lightly even at a high rank")
	_order("improve",B.LODGE)
	_order("vocation",C.PATROL)
	_expect(R.bonus(p,C.TRADE)==0 and R.standing(p,C.TRADE)==2,"keep history on changing jobs")
	_aid(0)
	_expect(b.history[C.PATROL]==0,"no patrol credit for a detour")
	_hire(4)
	_expect(R.ration_span(p)==26,"five on foot")
	_hire(3)
	_order("appoint",3)
	_order("improve",B.TENT)
	_order("appoint",14)
	_order("appoint",4)
	var pins:=[0,1,3,1,0,3]
	for i in pins.size():
		_guard(pins[i],i)
	_status()
	_order("promote",3)
	_hire(15)
	_order("appoint",15)
	_hire(5)
	_expect(R.ration_span(p)==22,"eight on foot")
	_hire(6)
	_order("appoint",6)
	_hire(7)
	_hire(8)
	_hire(12)
	_order("rally")
	_status()
	_expect(R.ration_span(p)==18 and R.headcount(p)==12 and R.filled(b.line)==5 and R.filled(b.posts)==6,"twelve without carrying letters")
	_expect(b.history==PackedInt32Array([6,6,0]) and letters==0 and B.valid(w,p,w.tick),"two complete specializations")
	print("COMPANY_PATROL regions=",places.size()," camps=",camps," letters=",letters," elapsed_s=",.1*w.tick," history=",b.history)



func _mail_duty() -> void:
	var b: Dictionary=p.company.band
	for field: String in ["review","history","vocation"]:
		var bad:=p.duplicate(true)
		bad.company.band[field]={"review":w.tick+w.DAY+1,"history":PackedInt32Array([-1,0,0]),"vocation":3}[field]
		_expect(not R.valid(bad,w.tick),"malformed "+field)
	_order("vocation",C.MAIL)
	_order("plan",w.OFFLINE_MAIL)
	for i in 6:
		if not errors.is_empty():
			return
		if p.food<7:
			_rest()
		var before: int=p.gold
		var add: int=[3,3,5,5,5,7][i]
		if i!=2:
			_post()
		else:
			_order("contract")
			var dest: String=p.contract
			_expect(w.sign_out(1),"offline mail")
			for n in 1520:
				w.advance()
			_expect(w.sign_in(1) and p.at==dest and p.contract=="","offline promotion delivered")
		_expect(p.gold==before+C.LETTER_PAY+add and b.history[C.MAIL]==i+1,"grade applies on next letter")
	_expect(b.history==PackedInt32Array([6,6,6]) and B.valid(w,p,w.tick),"three independent records")
	var copy:=OverlandWorld.new()
	_expect(copy.start(false) and copy.restore(w.record().duplicate(true)) and copy.parties[1].company==p.company,"career restore")
