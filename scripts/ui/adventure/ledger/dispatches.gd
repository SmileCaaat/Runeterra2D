extends "res://scripts/ui/adventure/ledger/page.gd"

var _event: Dictionary={}
var _rows: Array=[]
var _station:=""
var _reply: Array=[]
var _recent: Array=[]


func _ready() -> void:
	for i in C.RELAY_LIMIT:
		get_node("Case%d"%i).pressed.connect(_choose.bind(i))
	$Travel.pressed.connect(func() -> void: go(_station))
	$Locate.pressed.connect(func() -> void: book.navigate(_station,false))
	$Pacts.pressed.connect(_pacts)
	$Letters.pressed.connect(_letter)


func _choose(i: int) -> void:
	if i<_rows.size():
		var e: Dictionary=_rows[i]
		book.origin=w.sites[e.source].realm
		book.case_id=e.id
		book.refresh()


func _letter() -> void:
	if _recent.is_empty():
		return
	var index:=_recent.find(_reply)
	book.case_id=_recent[(index+1)%_recent.size()][6]
	book.refresh()


func _pacts() -> void:
	if not _reply.is_empty():
		book.site=_reply[2]
		book.edge=_reply[1]
	elif not _event.is_empty():
		book.site=_event.source
		book.edge=_event.link
	book.turn(2)


func display() -> void:
	_event={}
	_reply=[]
	_recent.clear()
	for line: Array in w.council.briefs:
		if line[6]>0:
			_recent.append(line)
			if line[6]==book.case_id:
				_reply=line
	$Letters.visible=not _recent.is_empty()
	$Letters.caption="读回信" if _reply.is_empty() else "下一封回信"
	_rows=A.list(w)
	for e: Dictionary in _rows:
		if e.id==book.case_id:
			_event=e
			break
	if _event.is_empty() and not _rows.is_empty() and _reply.is_empty():
		_event=_rows[0]
		for e: Dictionary in _rows:
			if A.station(e)==p.at:
				_event=e
				break
		book.origin=w.sites[_event.source].realm
		book.case_id=_event.id
	for i in C.RELAY_LIMIT:
		var row:=get_node("Case%d"%i)
		row.visible=i<_rows.size()
		if not row.visible:
			continue
		var e: Dictionary=_rows[i]
		var end: Dictionary=w.sites[e.dest]
		var route: String=w.sites[e.source].name+"  →  "+end.name
		var status: String=A.STAGES[e.stage]
		var time: String=P.remaining(w,e.until) if e.stage!=A.MOVING else "正在赶路"
		if p.at==A.station(e) and e.stage!=A.MOVING:
			status="本地 · "+status
		row.present(e.id==book.case_id,end.realm,C.LINKS[e.link][3],route,status,[P.TEAL,P.MUTED,P.ALERT][e.stage],time)
	$Locate.visible=not _event.is_empty() or not _reply.is_empty()
	$Travel.visible=$Locate.visible
	$A.visible=not _event.is_empty() and _event.stage!=A.MOVING
	$B.visible=$A.visible
	if not _reply.is_empty():
		_station=_reply[2]
		way($Travel,_station,"查看当地")
		return
	if _event.is_empty():
		return
	_station=A.station(_event)
	way($Travel,_station,"查看当地")
	if _event.stage==A.MOVING:
		return
	for side in 2:
		var choice: int=book.origin*2+side
		var button: Button=$A if side==0 else $B
		if _event.stage==A.GATHER:
			order(button,"pledge",choice,_station,"支持 +%d   ·   信任 +2" % (side+1))
		else:
			var terms:=A.settlement(_event,side)
			order(button,"settle",choice,_station,"关系 %+d   ·   声望 %+d" % [terms.tie,terms.fame])
			button.tooltip_text+="\n出发地信任 %+d，目的地信任 %+d\n当地余粮 %+d，治安 %+d" % [terms.home,terms.away,terms.stock,terms.safety]


func _draw() -> void:
	if w==null:
		return
	var title: String=C.LINKS[_event.link][3] if not _event.is_empty() else "等候来信"
	headings("各地使团",title if _reply.is_empty() else "回信  ·  "+C.LINKS[_reply[1]][3])
	say("跨区来信   /   %d 支使团" % _rows.size(),317,251,20,P.TEAL)
	right("全服共享",882,251,236,18)
	rule(317,267)
	if _rows.is_empty():
		AtlasArt.illustration(self,Rect2(317,302,566,186))
	if _rows.is_empty() and _reply.is_empty():
		plate(town)
		paragraph("使者都在休整。完成地方事务，跟随到站的车队，处理下一次请求，就有机会发起邻区会谈。",Rect2(1035,461,547,141),22,P.MUTED)
	elif _rows.size() in [1,2,3,4]:
		var base:=305.+_rows.size()*85.
		say("路上见闻",321,base,23,P.INK,359,true)
		paragraph("筹备时可捐粮或捐货。使团上路后，别的旅团也能赶到目的地接手，最先确认的裁决生效。",Rect2(320,base+23,546,107),19,P.MUTED)
	say("每团署名一次　·　满两份支持提前出发",318,850,19,P.TEAL,397)
	if not _reply.is_empty():
		_draw_reply()
		return
	if _event.is_empty():
		return
	var start: Dictionary=w.sites[_event.source]
	var end: Dictionary=w.sites[_event.dest]
	var contact: Array=C.HOUSES[end.realm]
	var stage: int=_event.stage
	var motive: Array=C.LEGACIES[_event.cause]
	plate(end)
	P.seal(self,start.realm,1070,267,23.)
	P.seal(self,end.realm,1565,267,23.)
	say(contact[1]+"来信  ·  "+motive[0],1034,458,24,P.INK,405,true)
	right("%d / %d 支持" % [_event.backing,A.SUPPORT],1599,456,160,19,P.TEAL)
	var story: String=C.LINKS[_event.link][4]+("  商人还带来了一份独家契约。" if _event.private_deal else "  "+motive[1])
	paragraph(story,Rect2(1035,485,566,122),21,P.INK)
	rule(1034,608)
	var location: String="筹备于 "+start.name if stage==A.GATHER else ("前往 "+end.name if stage==A.MOVING else end.name+" 等待裁决")
	say(location,1035,650,21,P.TEAL,370)
	if stage==A.MOVING:
		paragraph("使团正在赶路，抵达后才开始计时。你可以先在目的地买卖货物，或处理当地的其他委托。",Rect2(1035,684,555,99),20,P.MUTED)
	else:
		right("余 "+P.remaining(w,_event.until),1598,650,205,19,P.ALERT)
		if p.at!=_station:
			say("抵达当地即可办理。",1034,687,17,P.MUTED)
		elif stage==A.GATHER:
			say("捐货能独自备齐车队。两种方式都增加 2 声望。",1034,687,17,P.MUTED)
		else:
			say("调解增加两地信任。偏袒商人会损失目的地信任。",1034,687,17,P.MUTED)


## Keep the conclusion on the right page when a meeting closes, even if
## another party voted. Never replace a button under the pointer with a
## different meeting. The same letter may be read later from any place.
func _draw_reply() -> void:
	var destination: Dictionary=w.sites[_reply[2]]
	var edge: int=_reply[1]
	var ruling: int=_reply[7]
	var outcome: String=C.RULINGS[edge][2+ruling] if ruling>=0 else "会期已过。双方各自收回了印信，只留下一页无人署名的协定。"
	plate(destination)
	P.seal(self,destination.realm,1070,267,23.)
	say(destination.name+"  ·  "+C.HOUSES[destination.realm][1]+"回信",1035,457,24,P.INK,559,true)
	paragraph("「"+outcome+"」",Rect2(1035,486,562,123),23,P.INK)
	rule(1034,620)
	say(_reply[3],1034,667,23,P.TEAL,540,true)
	var route: String=P.land(C.LINKS[edge][0])+"   –   "+P.land(C.LINKS[edge][1])
	say(route,1035,718,20,P.MUTED,332)
	right("关系 %+d   ·   %s" % [_reply[4],C.tie_name(_reply[5])],1599,718,225,20,P.tint(_reply[4]))
	say("从左页选另一支使团，可继续查看尚未结束的事务。",1034,771,18,P.MUTED)
