extends "res://scripts/ui/adventure/company/leaf.gd"

var _pin: Dictionary
var _battle: Dictionary
var _supply: Dictionary


func _ready() -> void:
	$Center.pressed.connect(_locate)
	$Lineup.pressed.connect(func() -> void: book.turn(book.LINE))


func _locate() -> void:
	book.hide()
	book.pin_requested.emit(id)


func refresh() -> void:
	super()
	_pin=F.A.SITES[id]
	_battle=F.quote(w,p,"intervene",_pin.home,id)
	_supply=F.quote(w,p,"provision",_pin.home,id)
	book.bind_offer($Combat,_battle,"出战清路   ·   用粮 %d"%_battle.food)
	book.bind_offer($Detour,_supply,"分粮绕行   ·   用粮 %d"%_supply.food)
	if b.job.get("index",-1)==id:
		book.bind_offer($Travel,F.quote(w,p,"withdraw",_pin.home,id),"放弃本次护送","放弃后没有酬金，已用的口粮不会返还。")
	else:
		var march:=F.quote(w,p,"pursue",_pin.home,id)
		if p.mode=="march" and p.goal==_pin.pos:
			march.blocked="正在赶往现场"
		book.bind_offer($Travel,march,"前往"+_pin.name)


func _draw() -> void:
	if w==null or id<0:
		return
	var town: Dictionary=w.sites[_pin.home]
	tags(_pin,715,237)
	var busy: bool=b.job.get("index",-1)==id
	var dangerous: bool=_battle.danger
	var warning: String="目的地治安 %d%s"%[town.safety,"   ·   增支 5 银" if dangerous else ""]
	if busy:
		warning="护送中   ·   剩余 "+P.remaining(w,b.job.start+F.A.TIMEOUT)
	right(warning,1701,237,20,P.ALERT if dangerous else P.TEAL,460)
	var box:=Rect2(698,263,1000,178)
	var i: int=11 if town.realm==0 and town.kind in ["village","wood"] else town.realm
	draw_texture_rect_region(AtlasArt.POSTCARDS[i/6],box,Rect2(0,AtlasArt.STRIPS[i%6]+47.,886,158))
	draw_rect(box,Color("0b253736"))
	draw_rect(box,Art.BRASS,false,2.)
	AtlasArt.band(self,Rect2(684,371,393,62),Art.LAGOON,10.)
	centered(_pin.name,879,414,31,Art.WHITE,355,true)
	paragraph(_pin.story,Rect2(703,460,989,64),22,P.INK)
	_rule_line()
	rule(702,594,990)
	draw_line(Vector2(1195,612),Vector2(1195,784),AtlasArt.RULE,1.6)
	_choice(_battle,941)
	_choice(_supply,1448)
	rule(704,801,985)


func _rule_line() -> void:
	var scout:=R.skill(p,C.SCOUT)>0
	var field: bool=F.nearby(p)==id
	var ready:=R.filled(R.ready(p,w.tick))
	var needed: int=F.A.ESCORT_SIZE[_pin.tier]
	var heading: String=F.A.THREAT[_pin.tier]
	say(heading,702,557,24,P.INK,158,true)
	if scout or field:
		for i in _pin.foes.size():
			Art.opponent(self,Vector2(866+i*50,549),42.,_pin.foes[i])
	else:
		say("派斥候或到场可看清敌阵",847,556,19,P.MUTED,327)
	right("至少 %d 人     可出战 %d 人     接应范围 %.2f 格" % [needed,ready,F.radius(p)],1686,556,20,P.TEAL if ready>=needed else P.ALERT,515)


func _choice(q: Dictionary, center: float) -> void:
	var style: String="分粮走小路" if q.aid else "迎战拦路者"
	centered("%s    ·    用粮 %d" % [style,q.food],center,628,22,P.INK,452,true)
	centered("送抵后  %d 银    声望 +%d    信赖 +%d" % [q.pay,q.fame,q.trust],center,665,19,P.TEAL,466)
	centered("不进入战斗，伙伴无需休整" if q.aid else "出战伙伴需要休整，团长除外",center,785,17,P.MUTED,467)
