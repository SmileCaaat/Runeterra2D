extends Control

## Modal on top of the running map. All action buttons submit the quote
## displayed on mouse-down. Changing a row never issues a travel order.
signal submitted(offer: Dictionary)
signal locate(site: String, travel: bool)
signal pin_requested(index: int)
signal books_requested
signal work_requested(job: int)

const R:=preload("res://scripts/adventure/campaign/company_roster.gd")
const C:=R.C
const F:=preload("res://scripts/adventure/campaign/roadside.gd")
const Art:=preload("res://scripts/ui/adventure/company_art.gd")
const RECRUIT:=0
const LINE:=1
const CAMP:=2
const FIELD:=3
const WORK:=4
const WINDOW:=6
@onready var clock: CampaignClock=get_node("/root/Campaign")
@onready var flow: JourneyDirector=get_node("/root/GameFlow")
@onready var _leaves: Array[Control]=[$Recruit,$Line,$Camp,$Field,$Work]
var tab:=0
var picked:= -1
var first:=0
var rows: Array[int]=[]
var w: OverlandWorld
var p: Dictionary
var trip: Expedition
var _stamp:= -1
var _orders:={}
var _held:={}
var _pending:={}
var _version:= -1
var _confirm:= -1
var _message:=""
var _message_time:=0.0
var _wait:=0.0


func _ready() -> void:
	for i in 5:
		get_node("Tab%d"%i).pressed.connect(turn.bind(i))
	$Close.pressed.connect(hide)
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	if not visible:
		_held={}
		_pending={}
		_orders={}
		_confirm=-1
		_message=""


## A fresh open reads only the connected player's private party, including
## when the guest has just returned from a different world.
func open(page: int, key:= -1, place:="") -> void:
	if not clock.connected or clock.party().is_empty() or flow.changing:
		return
	w=clock.world
	p=clock.party()
	trip=flow.trip
	show()
	turn(page,key,place)


## Re-sort only on explicit navigation. Moving toward a candidate while
## reading the register must not reorder the row under a held pointer.
func turn(page: int, key:= -1, place:="") -> void:
	tab=page
	for i in 5:
		get_node("Tab%d"%i).style=5 if tab==i else 7
		get_node("Tab%d"%i).queue_redraw()
		_leaves[i].visible=i==tab
	$Index.visible=tab not in [CAMP,WORK]
	rows.clear()
	var b: Dictionary=p.company.band
	match tab:
		RECRUIT:
			for id in range(1,C.PEOPLE.size()):
				if not b.joined[id]:
					rows.append(id)
			rows.sort_custom(func(a: int,d: int) -> bool:
				var aa: String=C.PEOPLE[a].home
				var dd: String=C.PEOPLE[d].home
				if (aa==place)!=(dd==place):
					return aa==place
				var av:=R.can_invite(w,p,a,p.at)
				if av!=R.can_invite(w,p,d,p.at):
					return av
				var da: float=p.pos.distance_squared_to(w.sites[aa].pos)
				var db: float=p.pos.distance_squared_to(w.sites[dd].pos)
				return a<d if da==db else da<db)
		LINE:
			for id in C.PEOPLE.size():
				if b.joined[id]:
					rows.append(id)
		FIELD:
			for id in F.A.SITES.size():
				rows.append(id)
			rows.sort_custom(func(a: int,d: int) -> bool:
				return p.pos.distance_squared_to(F.A.SITES[a].pos)<p.pos.distance_squared_to(F.A.SITES[d].pos))
			if not b.job.is_empty():
				key=b.job.index
			elif key<0 and F.nearby(p)>=0:
				key=F.nearby(p)
	first=0
	if rows.has(key):
		first=floori(rows.find(key)/float(WINDOW))*WINDOW
	pick(key if rows.has(key) else (-1 if rows.is_empty() else rows.front()))


func pick(key: int) -> void:
	picked=key
	_orders={}
	_held={}
	_confirm=-1
	_message=""
	_stamp=-1
	_update()


func browse(direction: int) -> void:
	var offset:=first+WINDOW*direction
	if offset>=0 and offset<rows.size():
		first=offset
		pick(rows[first])


## One native button can display several successive offers. Freeze both the
## quote and the action title while pressed; reject it if recomputation fails.
func bind_offer(button: Button, q: Dictionary, label:="", confirm:="") -> void:
	if not _orders.has(button):
		if not button.pressed.is_connected(_act.bind(button)):
			button.button_down.connect(_down.bind(button))
			button.button_up.connect(_up.bind(button))
			button.pressed.connect(_act.bind(button))
	if _held.get("button")==button:
		return
	_orders[button]={"q":q,"confirm":confirm}
	if q.is_empty():
		button.disabled=true
		button.set("caption",label)
		return
	button.disabled=q.blocked!="" or not _pending.is_empty()
	button.tooltip_text=q.blocked if q.blocked!="" else label
	var title: String=label if label!="" else q.label
	if _confirm>=0 and _confirm==q.stamp:
		title="再次点击确认"
	button.set("caption",q.blocked if q.blocked!="" else title)
	button.queue_redraw()


func _down(button: Button) -> void:
	if _orders.has(button):
		_held={"button":button,"offer":_orders[button]}


func _up(button: Button) -> void:
	_release.call_deferred(button)


func _release(button: Button) -> void:
	if _held.get("button")==button:
		_held={}
		_stamp=-1


func _act(button: Button) -> void:
	if not visible or flow.changing or not _pending.is_empty() or not button.is_visible_in_tree():
		return
	var offer: Dictionary=_held.offer if _held.get("button")==button else _orders.get(button,{})
	_held={}
	if offer.is_empty() or offer.q.is_empty():
		return
	var q: Dictionary=offer.q
	if q.blocked!="":
		show_note(q.blocked)
		return
	if offer.confirm!="" and _confirm!=q.stamp:
		_confirm=q.stamp
		show_note(offer.confirm)
		_stamp=-1
		return
	_confirm=-1
	if q.action=="visit_home":
		hide()
		locate.emit(q.site,true)
		return
	if q.action=="pursue":
		submitted.emit(q)
		hide()
		return
	_pending=q.duplicate()
	_pending.issued=p.updated
	_version=p.company.version
	_wait=3.
	_stamp=-1
	submitted.emit(q)


func show_note(message: String) -> void:
	_message=message
	_message_time=4.
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_R:
				hide()
			KEY_N:
				if tab!=FIELD:
					turn(FIELD)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
				turn(event.keycode-KEY_1)
			KEY_N:
				if tab==FIELD:
					hide()
				else:
					turn(FIELD)
			KEY_Q,KEY_LEFT:
				browse(-1)
			KEY_E,KEY_RIGHT:
				browse(1)
			KEY_UP,KEY_DOWN:
				var next:=rows.find(picked)+(1 if event.keycode==KEY_DOWN else -1)
				if next>=0 and next<rows.size():
					first=floori(next/float(WINDOW))*WINDOW
					pick(rows[next])
			KEY_B:
				hide()
				books_requested.emit()
			_:
				return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		browse(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	if not clock.connected or clock.world!=w or clock.party().is_empty():
		hide()
		return
	p=clock.party()
	if _message_time>0:
		_message_time-=delta
		if _message_time<=0:
			_message=""
			_confirm=-1
			_stamp=-1
	if not _pending.is_empty():
		_wait-=delta
		var order: Dictionary=_pending
		if p.company.version!=_version:
			_pending={}
			_stamp=-1
			if order.action=="recruit" and p.company.band.joined[order.choice]:
				turn(LINE,order.choice)
				show_note("签约成功。点击战阵中的位置上场，或在右侧安排营职。")
			elif order.action=="dismiss" and not p.company.band.joined[order.choice]:
				turn(LINE,0)
				show_note("已经辞别。日后再次相遇，伙伴的资历仍会保留。")
			elif order.action in ["provision","intervene"] and not p.company.band.job.is_empty():
				hide()
				return
			else:
				show_note(p.last)
		elif _wait<=0 or p.updated>_pending.issued:
			flow.get_node("Sound").cue(&"deny")
			_pending={}
			_stamp=-1
			show_note(p.last if p.updated>order.issued else "尚未收到确认，请核对名册。")
	if _stamp!=w.tick:
		_update()


func _update() -> void:
	_stamp=w.tick
	if $Index.visible:
		$Index.refresh()
	_leaves[tab].refresh()
	queue_redraw()


func _draw() -> void:
	if w==null or p.is_empty():
		return
	var title:=R.tier(p)
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c1f2caa"))
	AtlasArt.field(self,Rect2(132,94,1656,898))
	AtlasArt.band(self,Rect2(120,75,1680,111),Color("174e5a"),17.)
	AtlasArt.company_flag(self,Vector2(199,128),37.,p.flag)
	AtlasArt.write(self,p.name,Vector2(261,133),36,Art.WHITE,295,HORIZONTAL_ALIGNMENT_LEFT,true)
	AtlasArt.write(self,"%s    ·    %d / %d 人" % [title.title,R.headcount(p),title.size],Vector2(262,164),19,Art.HONEY,300)
	for i in 3:
		var x:=1364.+119*i
		AtlasArt.icon(self,i,Vector2(x,128),41.)
		AtlasArt.write(self,str([p.gold,p.food,p.fame][i]),Vector2(x+27,137),24,Art.WHITE,77)
	if tab!=WORK:
		draw_line(Vector2(659,215),Vector2(659,899),Color("b7884a8f"),2.,true)
	draw_line(Vector2(181,918),Vector2(1738,918),AtlasArt.RULE,1.5)
	var guide: String=[
		"前往当地签约。取得当地信赖后，也可在商站邀请。正式伙伴长期同行。",
		"先在左侧选人，再点击阵位。两位在阵成员可以直接换位。",
		"营职与出战互斥。点击营职可查看在任伙伴，或寻找合适人选。",
		"抵达现场后选择接应方式。各旅团可分别行动，治安改善由大家共享。",
		"第二阶可在聚落登记主业。每个游戏日可更换一次，历次资历保留。其他委托仍可参加。"
	][tab]
	var notice:=_message if _message!="" else guide
	if not _pending.is_empty():
		notice="等待主机确认…"
	AtlasArt.write(self,notice,Vector2(195,956),20,AtlasArt.ALERT if _confirm>=0 else AtlasArt.TEAL,1145)
	AtlasArt.write(self,"Q  E   翻页      1 – 5   切换      Esc   关闭",Vector2(1294,956),18,AtlasArt.MUTED,432,HORIZONTAL_ALIGNMENT_RIGHT)
