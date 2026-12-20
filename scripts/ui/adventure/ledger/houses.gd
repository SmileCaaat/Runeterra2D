extends "res://scripts/ui/adventure/ledger/page.gd"

var _links: Array[int]=[]
var _next:=-1
var _offer: Dictionary
var _active: Dictionary
var _tie:=0
var _delivery:=false


func _ready() -> void:
	for i in C.HOUSES.size():
		get_node("House%d"%i).pressed.connect(_choose.bind(i))
	$Previous.pressed.connect(_rotate.bind(-1))
	$Next.pressed.connect(_rotate.bind(1))
	$Market.pressed.connect(_market)
	$Travel.pressed.connect(_travel)
	$Track.pressed.connect(_track)


func _choose(i: int) -> void:
	book.site=p.at if p.at!="" and w.sites[p.at].realm==i else w.seat(i)
	book.edge=-1
	book.refresh()


func _rotate(step: int) -> void:
	book.edge=_links[posmod(_links.find(book.edge)+step,_links.size())]
	book.refresh()


func _market() -> void:
	book.inspect_market(_offer.from,_offer.goods)


func _travel() -> void:
	go(_offer.dest if not _active.is_empty() or p.at==town.id else town.id)


func _track() -> void:
	if not _active.is_empty():
		book.site=_active.dest if p.at==_active.dest else _active.from
		book.edge=_active.edge
		book.refresh()
	else:
		_choose(w.sites[book.nearby()].realm)


func display() -> void:
	_active=p.company.writ
	for i in C.HOUSES.size():
		var row:=get_node("House%d"%i)
		var trust: int=p.company.trust[i]
		row.present(i==town.realm,i,P.land(i),C.HOUSES[i][0],"%s   %+d" % [C.trust_name(trust),trust],P.tint(trust))
	_links=C.neighbors(town.realm)
	if not _links.has(book.edge):
		book.edge=_active.edge if not _active.is_empty() and _active.edge in _links else _links[0]
	_next=C.other(book.edge,town.realm)
	_tie=w.council.ties[book.edge]
	_delivery=not _active.is_empty() and _active.dest==p.at
	if _active.is_empty():
		_offer=A.offer(w,p,town,book.edge)
		order($Accept,"charter",book.edge)
	else:
		_offer=_active
		order($Accept,"fulfill",_active.edge,_active.dest)
	$Track.caption="查运单" if not _active.is_empty() else "看驻地"
	$Market.caption="去备货" if not _active.is_empty() else "查看货栈"
	way($Travel,_offer.dest if not _active.is_empty() or p.at==town.id else town.id,"查看到站地")


func _draw() -> void:
	if w==null or _offer.is_empty():
		return
	var home: Array=C.HOUSES[town.realm]
	headings("行会往来",home[0])
	say("地区",373,249,19,P.MUTED)
	say("地方行会",571,249,19,P.MUTED)
	right("旅团信任",865,249,161,19,P.MUTED)
	rule(317,262)
	say("地方事务与送信能建立信任。",317,851,20,P.TEAL,396)
	plate(town)
	P.seal(self,town.realm,1070,268,24.)
	say(home[1]+"  ·  "+home[2],1034,453,23,P.INK,310,true)
	right(P.land(town.realm)+"   /   "+town.name,1599,451,290,17)
	paragraph(home[5],Rect2(1035,468,560,60),18,P.MUTED)
	rule(1035,530)
	var title: String="%s   ⇄   %s" % [P.land(town.realm),P.land(_next)]
	AtlasArt.write(self,title,Vector2(1091,570),22,P.INK,451,HORIZONTAL_ALIGNMENT_CENTER,true)
	var rank: String="%s  %+d" % [C.tie_name(_tie),_tie]
	var modifier: String=["收购 −3","常价","收购 +2"][C.tier(_tie)+1]
	say(rank+"   ·   "+modifier,1035,614,19,P.tint(_tie),287)
	right("昨日 %d 队通过　%d / %d" % [w.council.yesterday[book.edge],_links.find(book.edge)+1,_links.size()],1597,614,285,18)
	rule(1035,636)
	var name: String=w.sites[_offer.dest].name
	var origin: int=w.sites[_offer.from].realm
	var item: String=C.GOODS[_offer.goods]
	var qty:=B.count(p,_offer.goods,origin,w)
	var prefix: String="可签运单" if _active.is_empty() else "已签运单"
	say("%s    %s × %d → %s" % [prefix,item,C.LOTS,name],1034,676,22,P.INK,566,true)
	var requirement: String="需信任 %d   ·   期限 %d 秒" % [_offer.required,int(C.WRIT_TICKS*OverlandWorld.STEP)]
	if not _active.is_empty():
		requirement="已备 %d 箱   ·   剩余 %s" % [qty,P.remaining(w,_offer.until)]
	elif p.company.next_writ>w.tick:
		requirement="核账还需 "+P.remaining(w,p.company.next_writ)
	say(P.land(origin)+"原产   ·   "+requirement,1034,712,18,P.TEAL)
	if _active.is_empty():
		say("交货得 %d 银  ·  关系 +5" % _offer.reward,1034,767,18,P.MUTED,293)
	else:
		say("仅到站手动交付，留意时限。",1034,767,18,P.MUTED,293)
