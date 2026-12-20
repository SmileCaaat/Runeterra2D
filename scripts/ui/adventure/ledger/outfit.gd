extends "res://scripts/ui/adventure/ledger/page.gd"


func _ready() -> void:
	$Travel.pressed.connect(func() -> void: go(town.id))
	$Market.pressed.connect(func() -> void: book.turn(1))


func display() -> void:
	for i in C.STAFF.size():
		order(get_node("Hire%d"%i),"retain" if p.company.staff[i]==0 else "release",i)
	for i in 3:
		order(get_node("Build%d"%i),"improve",i)
	way($Travel,town.id)


func _draw() -> void:
	if w==null:
		return
	headings(p.name,"车马与营地")
	var box:=Rect2(317,228,566,158)
	AtlasArt.illustration(self,box)
	draw_rect(box,Color("996136"),false,2.)
	AtlasArt.company_flag(self,Vector2(352,259),24.,p.flag)
	say("短约随员   %d / %d" % [B.headcount(p),C.CREW_LIMIT],317,435,25,P.INK,278,true)
	right("预付酬劳  ·  每段 %d 格" % int(C.LEG_LENGTH),884,433,280,18)
	rule(317,454)
	for i in C.STAFF.size():
		var row: Array=C.STAFF[i]
		var y:=509.+i*106
		P.badge(self,6+i,Vector2(356,y-1),73.)
		say(row[0]+"  ·  "+row[1],414,y-6,23,P.INK,259,true)
		var left: int=p.company.staff[i]
		var text: String=row[2]
		say(text,414,y+24,17,P.TEAL,280)
		right("余 %d %s" % [left,row[3]] if left else "%d %s" % [row[5],row[3]],681,y-6,87,17,P.GREEN if left else P.MUTED)
		if i<2:
			rule(317,y+52.)
	status_line()
	var co: Dictionary=p.company
	var lodge: String="尚未落脚" if co.lodge=="" else w.sites[co.lodge].name
	var equipment: Array=[
		["货运驮车","每次加装 3 个货位，最多 10 箱。","载货 %d / %d" % [co.crates.size(),B.capacity(p)]],
		["随行炊具","在线扎营每次采集 2 份口粮，最多 %d 份。" % B.R.camp_limit(p),"已置办" if co.tent else "普通营火"],
		["常驻商站","本区进货每箱省 1 银。迁移会撤掉旧商站。",lodge],
	]
	for i in 3:
		var y:=226.+i*163
		P.badge(self,9+i,Vector2(1087,y+68),96.)
		say(equipment[i][0],1155,y+30,26,P.INK,188,true)
		right(equipment[i][2],1595,y+29,227,18,P.TEAL)
		say(equipment[i][1],1155,y+64,18,P.MUTED,450)
		if i<2:
			rule(1034,y+151)
	rule(1034,712)
	var note:="短约也占旅团名额，按 R 查看名册。离线保留合约，提前解约不退款。"
	if town.id!=p.at:
		note="先到聚落才能招人和置办营具。下线后随员歇脚，不消耗合约。"
	paragraph(note,Rect2(1036,729,550,62),19,P.TEAL)
