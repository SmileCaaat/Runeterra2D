extends "res://scripts/ui/adventure/company/leaf.gd"


func _ready() -> void:
	for i in book.WINDOW:
		var button: Button=get_node("Row%d"%i)
		button.pressed.connect(_pick.bind(i))
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)
	$Left.pressed.connect(book.browse.bind(-1))
	$Right.pressed.connect(book.browse.bind(1))


func _pick(slot: int) -> void:
	if slot+book.first<book.rows.size():
		book.pick(book.rows[slot+book.first])


func refresh() -> void:
	super()
	var count: int=book.rows.size()
	$Left.disabled=book.first==0
	$Right.disabled=book.first+book.WINDOW>=count
	for i in book.WINDOW:
		var button: Button=get_node("Row%d"%i)
		button.visible=book.first+i<count
		if button.visible:
			var key: int=book.rows[book.first+i]
			button.accessibility_name=F.A.SITES[key].name if book.tab==book.FIELD else title(key)


func _draw() -> void:
	if w==null:
		return
	var field: bool=book.tab==book.FIELD
	var hiring: bool=book.tab==book.RECRUIT
	say("各地求援" if field else ("可访伙伴" if hiring else "旅团名册"),193,239,29,P.INK,216,true)
	var side: String="共 %d 处"%book.rows.size() if field else ("待访 %d 人"%book.rows.size() if hiring else "正式 %d   短约 %d"%[R.regulars(p),CompanyBooks.headcount(p)])
	right(side,612,236,19,P.TEAL,210)
	rule(194,255,418)
	for i in book.WINDOW:
		var button: Button=get_node("Row%d"%i)
		if not button.visible:
			continue
		var key: int=book.rows[book.first+i]
		var rect:=button.get_rect().grow(-2.)
		var at:=rect.position+Vector2(45,45)
		var selected:=key==id
		var hot:=selected or button.is_hovered()
		if hot:
			var path:=JourneyArt.bevel(rect,9.)
			draw_colored_polygon(path,Art.LAGOON if selected else Color("eec77788"))
			JourneyArt.rule(self,path,Art.BRASS if selected else AtlasArt.RULE,1.4)
		elif i!=book.WINDOW-1:
			rule(204,rect.end.y+2.,399)
		var head:=Art.WHITE if selected else P.INK
		var body:=Art.MINT if selected else P.TEAL
		var note:=Art.HONEY if selected else P.MUTED
		if field:
			var pin: Dictionary=F.A.SITES[key]
			var at_site: bool=F.nearby(p)==key and p.mode!="march"
			var distance:=ceili(p.pos.distance_to(pin.pos))
			P.seal(self,w.sites[pin.home].realm,at.x,at.y,29.)
			var line: String=F.A.THREAT[pin.tier]
			if b.cooldowns[key]>w.tick:
				line="休整中 · "+P.remaining(w,b.cooldowns[key])
			elif b.job.get("index",-1)==key:
				line="护送中"
			say(pin.name,280,at.y-4.,22,head,213,true)
			say(line,280,at.y+25.,18,body,290)
			right("现场" if at_site else "%d 格" % distance,605,at.y+7.,19,note,110)
		else:
			var person: Dictionary=C.PEOPLE[key]
			var caption:=job(key)
			var line: String=people(key)
			if hiring:
				caption="%d 银"%person.fee
				var local:=R.can_invite(w,p,key,p.at)
				line=C.POSTS[person.post]+" · "+(w.sites[person.home].name if not local else "可在此签约")
			elif rest(key)!="":
				line=rest(key)
			Art.face(self,at,63.,key,trip,Art.HONEY if selected else Art.BRASS)
			say(title(key),280,at.y-4.,24,head,194,true)
			say(line,280,at.y+25.,18,body,327)
			right(caption,605,at.y-2.,19,note,147)
	centered("%d    /    %d" % [1+floori(book.first/float(book.WINDOW)),ceili(book.rows.size()/float(book.WINDOW))],408,884,21,P.MUTED,195)
