extends "res://scripts/ui/adventure/company/leaf.gd"

const CRESTS:=[0,1,6,9]
const MARKS:=[7,9,1,8,10,0]
var _suggestions:=PackedInt32Array()


func _ready() -> void:
	for slot in C.POSTS.size():
		var cell: Button=get_node("Post%d"%slot)
		cell.pressed.connect(_staff.bind(slot))
		cell.mouse_entered.connect(queue_redraw)
		cell.mouse_exited.connect(queue_redraw)
	$Books.pressed.connect(_books)


func _books() -> void:
	book.hide()
	book.books_requested.emit()


func _staff(slot: int) -> void:
	var key:=_suggestions[slot]
	book.turn(book.LINE if b.joined[key] else book.RECRUIT,key)


## Prioritize the incumbent, a qualified member on the bench, then a
## deployed member, and finally the closest eligible recruitment contact.
func _suggest(slot: int) -> int:
	if b.posts[slot]>=0:
		return b.posts[slot]
	var best:=INF
	var key:= -1
	for k in range(1,C.PEOPLE.size()):
		var row: Dictionary=C.PEOPLE[k]
		if row.post!=slot:
			continue
		var cost: float=p.pos.distance_to(w.sites[row.home].pos)
		if b.joined[k]:
			cost= -20.+float(b.line.has(k))+5.*float(b.rest[k]>w.tick)
		elif R.can_invite(w,p,k,p.at):
			cost= -1.
		if cost<best:
			best=cost
			key=k
	return key


func refresh() -> void:
	super()
	_suggestions.clear()
	for slot in C.POSTS.size():
		var key:=_suggest(slot)
		_suggestions.append(key)
		var cell: Button=get_node("Post%d"%slot)
		cell.tooltip_text=("查看" if b.joined[key] else "拜访")+title(key)+"  ·  "+C.POSTS[slot]
		cell.accessibility_name=cell.tooltip_text
	if b.rank==C.RANKS.size()-1:
		book.bind_offer($Advance,{},"已是最高等级")
	else:
		var after: Dictionary=C.RANKS[b.rank+1]
		book.bind_offer($Advance,offer("promote",b.rank+1),"登记扩编    ·    %d 银"%after.silver,"将支付 %d 银，扩编为%s。"%[after.silver,after.title])


func _draw() -> void:
	if w==null:
		return
	var rank:=R.tier(p)
	say("旅团发展",192,239,28,P.INK,238,true)
	right("当前  ·  "+rank.title,616,238,20,P.TEAL)
	rule(190,258,431)
	for i in C.RANKS.size():
		var stage: Dictionary=C.RANKS[i]
		var y:=282.+i*126
		var here: bool=b.rank==i
		var ink:=Art.WHITE if here else P.INK
		if here:
			draw_colored_polygon(JourneyArt.bevel(Rect2(180,y-12,450,117),11.),Art.LAGOON)
		elif i!=3:
			rule(267,y+104.,331)
		AtlasArt.shield(self,Vector2(222,y+44),28.,AtlasArt.SILKS[CRESTS[i]],CRESTS[i])
		say(stage.title,273,y+20,24,ink,202,true)
		right("当前" if here else ("已达成" if i<b.rank else "第 %d 阶"%(i+1)),608,y+19,17,Art.HONEY if here else P.MUTED,136)
		say("上限 %d    出战 %d    营职 %d" % [stage.size,stage.front,stage.posts],273,y+54,19,ink,343)
		var goal: String="一人即可上路" if i==0 else "%d 声望 · %d 正式 · %d 银" % [stage.fame,stage.core,stage.silver]
		if stage.lodge:
			goal+=" · 商站"
		say(goal,273,y+85,17,Art.MINT if here else P.MUTED,342)
	rule(192,798,429)
	say("正式 %d 人    短约 %d 人    旅团上限 %d" % [R.regulars(p),CompanyBooks.headcount(p),rank.size],192,839,20,P.INK,424)
	say("团长也占一席。短约最多 2 人，仅随行。",192,880,19,P.MUTED,427)
	say("营地分工",701,239,29,P.INK,260,true)
	right("已任命 %d / %d     完成接应 %d 次" % [R.filled(b.posts),rank.posts,b.rescued],1700,235,21,P.TEAL,446)
	for i in C.POSTS.size():
		_office(i)
	rule(704,646,989)
	if b.rank==C.RANKS.size()-1:
		say("巡境行会",735,703,29,P.INK,414,true)
		paragraph("五人出战，六人值守，仍有一席可留给候补。收起营具后，你依然可以独自上路。",Rect2(735,728,926,63),21,P.TEAL)
	else:
		var goal: Dictionary=C.RANKS[b.rank+1]
		say("下一阶    /    "+goal.title,735,703,28,P.INK,407,true)
		right("可同行 %d 人     可出战 %d 人     可任命 %d 人"%[goal.size,goal.front,goal.posts],1660,700,20,P.MUTED,521)
		var goals: Array=[
			["正式成员",R.regulars(p),goal.core],["声望",p.fame,goal.fame],["银币",p.gold,goal.silver]]
		if goal.lodge:
			goals.append(["商站",int(p.company.lodge!=""),1])
		for i in goals.size():
			var g: Array=goals[i]
			var ok: bool=g[1]>=g[2]
			say("%s  %d / %d"%g,737.+i*239,762,21,P.GREEN if ok else P.ALERT,232)


func _office(slot: int) -> void:
	var button: Button=get_node("Post%d"%slot)
	var rect:=button.get_rect()
	var pos:=rect.position
	var key:=_suggestions[slot]
	var active: bool=b.posts[slot]>=0
	var body:=JourneyArt.bevel(rect,10.)
	draw_colored_polygon(body,Color("fff6dc99") if active else Color("dab27840"))
	JourneyArt.rule(self,body,Art.BRASS if button.is_hovered() else AtlasArt.RULE,2.5 if button.is_hovered() else 1.25)
	var center:=pos+Vector2(56,56)
	if active:
		Art.face(self,center,75.,key,trip,Art.BRASS)
	else:
		AtlasArt.shield(self,center,29.,AtlasArt.SILKS[MARKS[slot]],MARKS[slot])
	say(C.POSTS[slot],pos.x+111,pos.y+48,25,P.INK,192,true)
	var label: String=title(key)+" · "+C.GRADES[R.grade(p,key)] if active else (("可派 " if b.joined[key] else "拜访 ")+title(key))
	say(label,pos.x+111,pos.y+84,20,P.TEAL if active else P.MUTED,198)
	rule(pos.x+15,pos.y+106,291)
	centered(C.TALENTS[slot][R.grade(p,key) if active else 0],pos.x+160,pos.y+141,19,P.TEAL,301)
