extends "res://scripts/ui/adventure/company/leaf.gd"


func _ready() -> void:
	$View.pressed.connect(_view)


func _view() -> void:
	book.hide()
	book.locate.emit(C.PEOPLE[id].home,false)


func refresh() -> void:
	super()
	var row: Dictionary=C.PEOPLE[id]
	if R.can_invite(w,p,id,p.at):
		book.bind_offer($Go,offer("recruit",id),"签约入团    %d 银"%row.fee)
	else:
		book.bind_offer($Go,go_to(row.home),"前往"+w.sites[row.home].name)


func _draw() -> void:
	if w==null or id<0:
		return
	var row: Dictionary=C.PEOPLE[id]
	var grade:=R.grade(p,id)
	var here:=R.can_invite(w,p,id,p.at)
	var town: Dictionary=w.sites[row.home]
	tags(row,715,237)
	right("在此可见" if here else "距籍贯约 %d 格" % ceili(p.pos.distance_to(town.pos)),1700,236,20,P.TEAL)
	rule(700,259,1002)
	var panel:=Rect2(714,303,331,482)
	var path:=JourneyArt.bevel(panel,19.)
	draw_colored_polygon(path,Art.LAGOON)
	JourneyArt.rule(self,path,Art.BRASS,3.)
	Art.face(self,Vector2(880,465),285.,id,trip,Art.HONEY)
	centered(title(id),880,669,38,Art.WHITE,313,true)
	centered(row.title,880,715,23,Art.HONEY,313)
	centered("%s  ·  %s" % [C.POSTS[row.post],C.GRADES[grade]],880,756,19,Art.MINT,313)
	say("同行邀约",1097,344,34,P.INK,325,true)
	right("%d 银     /     声望 %d" % [row.fee,row.fame],1691,343,21,P.ALERT if p.gold<row.fee or p.fame<row.fame else P.TEAL)
	paragraph(row.story,Rect2(1097,374,584,114),23,P.MUTED)
	rule(1097,486,586)
	say("营职",1097,540,20,P.MUTED,96)
	say(C.POSTS[row.post]+"    ·    "+C.TALENTS[row.post][grade],1192,540,22,P.TEAL,490)
	say("出战",1097,593,20,P.MUTED,96)
	say(intro(id),1192,593,22,P.INK,490)
	say("行程",1097,645,20,P.MUTED,96)
	say("正式伙伴，签约后由你安排去向。",1192,645,21,P.INK,490)
	rule(1097,673,586)
	var tip: String="在%s拜访。也可以取得当地信赖后，邀请到常驻商站。"%town.name
	if R.headcount(p)>=R.tier(p).size:
		tip="旅团已满。可去营务扩编，或在聚落辞别一位伙伴。"
	elif here:
		tip="已抵达%s，签约后还剩 %d 个同行名额。" % [w.sites[p.at].name,R.tier(p).size-R.headcount(p)-1]
	paragraph(tip,Rect2(1098,697,573,70),20,P.TEAL)
	centered("第 %d 位同行者" % (R.headcount(p)+1) if R.headcount(p)<R.tier(p).size else "本级名额已满",880,843,21,P.MUTED,322)
