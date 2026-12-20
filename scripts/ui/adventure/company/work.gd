extends "res://scripts/ui/adventure/company/leaf.gd"

const GUIDE:=["查阅行会运单","选择护送目标","查看驿站"]
const MARKS:=[8,6,7]


func _ready() -> void:
	for i in C.JOBS.size():
		get_node("Guide%d"%i).pressed.connect(_route.bind(i))


func _route(job_id: int) -> void:
	if job_id==C.PATROL:
		book.turn(book.FIELD)
	else:
		book.hide()
		book.work_requested.emit(job_id)


func refresh() -> void:
	super()
	for i in C.JOBS.size():
		var q:=offer("vocation",i)
		book.bind_offer(get_node("Select%d"%i),q,"选择"+C.JOBS[i].name,"以%s为主业，接下来一个游戏日内不能改行。"%C.JOBS[i].name)
		get_node("Guide%d"%i).caption="查看送达地" if i==C.MAIL and p.contract!="" else GUIDE[i]


func _draw() -> void:
	if w==null:
		return
	say("旅团的经营方向",198,245,31,P.INK,419,true)
	var current: String=C.JOBS[b.vocation].name if b.vocation>=0 else "自由经营"
	right("当前   /   "+current,1714,242,22,P.TEAL,377)
	for i in C.JOBS.size():
		_poster(i)
	var left: int=R.ration_span(p)
	var travel: String="现有 %d 人    ·    每份口粮可走 %d 格" % [R.headcount(p),left]
	if p.company.staff[1]>0:
		travel+="，另有炊事官节粮"
	say(travel,204,892,21,P.TEAL,694)
	right("1–4 人走 32 格    /    5–7 人走 26 格    /    8–10 人走 22 格    /    11–12 人走 18 格",1713,892,18,P.MUTED,835)


func _poster(i: int) -> void:
	var role: Dictionary=C.JOBS[i]
	var hired: bool=b.vocation==i
	var earned: int=b.history[i]
	var level:=R.standing(p,i)
	var x:=196.+i*517.
	var center:=x+241.
	var frame:=Rect2(x,272,482,568)
	var path:=JourneyArt.bevel(frame,14.)
	draw_colored_polygon(path,Color("ffefcb") if hired else Color("f6dba577"))
	JourneyArt.rule(self,path,Art.LAGOON if hired else AtlasArt.RULE,3.5 if hired else 1.5)
	AtlasArt.postcard(self,Rect2(x+10,283,462,151),w.sites[role.place])
	draw_rect(Rect2(x+10,283,462,151),Color("17354626"))
	AtlasArt.band(self,Rect2(x+46,397,390,67),Art.LAGOON if hired else Color("78432c"),12.)
	AtlasArt.shield(self,Vector2(x+93.,426.),21.,AtlasArt.SILKS[MARKS[i]],MARKS[i])
	centered(role.name,center+12.,441,28,Art.WHITE,270,true)
	centered(role.action,center,510,24,P.INK,412,true)
	centered(role.benefit%role.cash[level],center,553,21,P.TEAL,447)
	centered(role.extra%role.effect[level],center,588,21,P.TEAL,447)
	var rank: String=C.DISTINCTION[level]
	var note: String="%s   ·   累计 %d 次"%[rank,earned]
	if level+1<C.DISTINCTION.size():
		note+="   ·   再做 %d 次晋升"%(C.EXPERIENCE[level+1]-earned)
	centered(note,center,637,18,P.MUTED,446)
	for n in C.EXPERIENCE.back():
		var at:=Vector2(center+(n-2)*56,668.)
		JourneyArt.lozenge(self,at,10,10,Art.BRASS)
		JourneyArt.lozenge(self,at,7,7,Art.LAGOON if n<earned else Art.WHITE)
