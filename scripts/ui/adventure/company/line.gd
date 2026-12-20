extends "res://scripts/ui/adventure/company/leaf.gd"

const SLOT_COUNT:=5
var _quotes: Array[Dictionary]=[]


func _ready() -> void:
	for i in SLOT_COUNT:
		var seat: Button=get_node("Slot%d"%i)
		seat.mouse_entered.connect(queue_redraw)
		seat.mouse_exited.connect(queue_redraw)


func refresh() -> void:
	super()
	_quotes.clear()
	var lead:=Expedition.LEADERS.find(trip.leader)
	book.bind_offer($Auto,offer("rally",lead))
	var leader:=id==0
	var office: int=C.PEOPLE[id].post
	var old: bool=b.posts.has(id)
	$Fire.visible=not leader
	$Reserve.visible=not leader
	$Assign.visible=not leader and not old
	if not leader:
		var confirm: String="卸任后，本团将失去%s的营职加成。"%title(id) if old else ""
		book.bind_offer($Reserve,offer("reserve",id),"卸任，转候补" if old else "调至候补",confirm)
		book.bind_offer($Fire,offer("dismiss",id),"辞别"+title(id),"辞别%s不返还签约费。再会时可重新签约，资历保留。"%title(id))
		if not old:
			var post:=offer("appoint",id)
			var warn: String=""
			if post.other>=0:
				warn="任命后，%s会转入候补。"%title(post.other)
			elif b.line.has(id):
				warn="任职后，%s将离开战阵。"%title(id)
			book.bind_offer($Assign,post,"任命"+C.POSTS[office],warn)
	for i in SLOT_COUNT:
		var cell: Button=get_node("Slot%d"%i)
		var q:=offer("deploy",id*SLOT_COUNT+i)
		var reason: String=""
		var label: String=q.label
		if q.other>=0 and q.other!=id:
			if b.line.has(id):
				label="与%s换位"%title(q.other)
			else:
				reason="替换后，%s会转入候补。"%title(q.other)
				label="替换"+title(q.other)
		if old:
			reason="%s将卸任%s并出战。"%[title(id),C.POSTS[office]]+reason
		q.tip=label
		book.bind_offer(cell,q,label,reason)
		cell.accessibility_name=C.POSITIONS[i]+" · "+cell.tooltip_text
		_quotes.append(q)


func _draw() -> void:
	if w==null or id<0:
		return
	var rank:=R.tier(p)
	say("野外战阵",698,238,29,P.INK,190,true)
	var ready:=R.filled(R.ready(p,w.tick))
	right("在阵 %d / %d     可出战 %d 人" % [R.filled(b.line),rank.front,ready],1274,237,21,P.TEAL,360)
	rule(697,256,580)
	var board:=Rect2(697,276,578,466)
	var path:=JourneyArt.bevel(board,15.)
	draw_colored_polygon(path,Color("235e60"))
	JourneyArt.rule(self,path,Art.BRASS,2.)
	# A stitched five-point line follows the actual X/Z formation.
	var joins:=[[3,0],[3,1],[3,4],[4,1],[4,2],[0,1],[1,2]]
	for link in joins:
		var a: Vector2=get_node("Slot%d"%link[0]).get_rect().get_center()
		var d: Vector2=get_node("Slot%d"%link[1]).get_rect().get_center()
		draw_dashed_line(a,d,Color("8ea987"),2.3,7.)
	say("后排",771,335,22,Art.HONEY,130,true)
	say("向右迎敌   →",778,700,19,Art.MINT,205)
	for i in SLOT_COUNT:
		_seat(i)
	var message: String="先点左侧成员，再点阵位。前排接敌，后排施法。"
	for i in SLOT_COUNT:
		var slot: Button=get_node("Slot%d"%i)
		if slot.get_rect().has_point(get_local_mouse_position()):
			message="%s    ·    %s" % [C.POSITIONS[i],_quotes[i].blocked if slot.disabled else _quotes[i].tip]
	say(message,699,784,19,P.TEAL,587)
	rule(1346,256,382)
	centered(title(id),1531,240,30,P.INK,347,true)
	Art.face(self,Vector2(1531,364),162.,id,trip,Art.BRASS)
	centered(people(id),1531,491,21,P.MUTED,383)
	centered(intro(id),1531,533,20,P.TEAL,383)
	var grade:=R.grade(p,id)
	var history: String="%s    ·    资历 %d"%[C.GRADES[grade],b.service[id]]
	if grade<C.GRADES.size()-1:
		history+=" / %d"%C.SERVICE[grade+1]
	centered(history,1531,583,21,P.INK,380)
	var now:=rest(id) if rest(id)!="" else job(id)
	centered(now,1531,629,23,P.TEAL if rest(id)=="" else P.ALERT,385,true)
	rule(1354,655,354)
	if id==0:
		paragraph("团长可以调整站位，始终随队出战。按 F1 选中团长，若在战斗中倒下，控制会交给存活的伙伴。",Rect2(1364,686,331,156),21,P.MUTED)
		say("大地图按 1 / 2 更换领队",1364,849,20,P.TEAL,335)
	else:
		centered(C.TALENTS[C.PEOPLE[id].post][grade],1531,702,20,P.TEAL,390)
		if b.posts.has(id):
			centered("在任中，调入战阵将卸任。",1531,775,20,P.MUTED,373)
	if id==0:
		centered("团长必须在阵",1128,853,20,P.MUTED,249)


func _seat(i: int) -> void:
	var button: Button=get_node("Slot%d"%i)
	var box:=button.get_rect()
	var key: int=b.line[i]
	var hover:=button.is_hovered() and not button.disabled
	var border:=Art.HONEY if key==id or hover else Color("81a99a")
	var path:=JourneyArt.bevel(box,13.)
	draw_colored_polygon(path,Color("327a75") if hover else (Color("173840") if key>=0 else Color("194d52")))
	JourneyArt.rule(self,path,border,2.8 if key==id else 1.5)
	var center:=box.get_center()
	if key<0:
		centered(C.POSITIONS[i],center.x,center.y-8,22,Art.WHITE,200,true)
		centered("空位" if button.disabled else "＋  编入",center.x,center.y+30,18,Art.MINT,204)
		return
	var assigned: String=C.POSITIONS[i]
	var status:=rest(key)
	var order:=Art.Profiles.fighters(R.ready(p,w.tick)).find(key)
	var loc:=center-Vector2(54,13)
	Art.face(self,loc,74.,key,trip,border,Color.WHITE if status=="" else Color("967c72"))
	centered(title(key),center.x+42.,center.y-20,21,Art.WHITE,109,true)
	centered("F%d"%(order+1) if order>=0 else "休整",center.x+42.,center.y+9,18,border,104)
	centered(assigned if status=="" else status,center.x,center.y+48.,17,Art.MINT,205)
