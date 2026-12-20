extends "res://scripts/ui/adventure/ledger/page.gd"


func _ready() -> void:
	$Reports.pressed.connect(func() -> void: book.turn(3))
	$Market.pressed.connect(func() -> void: book.turn(1))


func _draw() -> void:
	if w==null:
		return
	headings("旅团收支","商路纪事")
	var co: Dictionary=p.company
	say("售货毛利  %+d 银" % co.profit,317,254,23,P.tint(co.profit),289,true)
	right("完成运单  %d 笔" % co.delivered,882,254,249,21)
	rule(317,274)
	if co.ledger.is_empty():
		AtlasArt.illustration(self,Rect2(317,316,566,187))
		paragraph("账本还没有落笔。去溪谷村接信，或者买一箱细麻布，旅途的第一笔收支就会记在这里。",Rect2(322,545,546,150),21,P.MUTED)
	for i in co.ledger.size():
		var row: Array=co.ledger[i]
		var y: float=309.+i*41.
		say(row[1],321,y,18,P.INK,449)
		right("%+d 银" % row[2] if row[2]!=0 else "—",878,y,112,19,P.tint(row[2]))
		if i<C.LOG_SIZE-1:
			rule(319,y+13,560)
	say("毛利含已交运单，扣除对应货物进价。",317,850,19,P.MUTED,565)
	say("全服共享   /   最近 %d 条商路变化" % C.BRIEF_SIZE,1034,253,21,P.TEAL)
	rule(1034,273)
	if w.council.briefs.is_empty():
		plate_empty()
	for i in w.council.briefs.size():
		var line: Array=w.council.briefs[i]
		var link: Array=C.LINKS[line[1]]
		var y: float=305.+i*51.
		P.seal(self,link[0],1056,y-3,13.)
		say(P.land(link[0])+"  –  "+P.land(link[1]),1083,y+3,17,P.INK,221,true)
		say(line[3],1312,y+3,16,P.MUTED,176)
		right("%+d  ·  %s" % [line[4],C.tie_name(line[5])],1596,y+4,109,17,P.tint(line[4]))
		if i<C.BRIEF_SIZE-1:
			rule(1035,y+20)


func plate_empty() -> void:
	AtlasArt.postcard(self,Rect2(1034,316,566,187),town)
	paragraph("远方还没有送来新的协议。使团做出的决定、驿路结算和运单交付，都会改变两地的关系。",Rect2(1035,545,550,150),21,P.MUTED)
