extends Node3D

const F:=preload("res://scripts/adventure/campaign/roadside.gd")

## The strategic scene is a view onto Campaign. Replacing it with a local
## adventure never destroys the world or transfers party authority to the HUD.
@onready var _clock: CampaignClock = get_node("/root/Campaign")
@onready var _flow: JourneyDirector = get_node("/root/GameFlow")
@onready var _view: AtlasCamera = $Marches
@onready var _symbols: AtlasSymbols = $Desk/Symbols
@onready var _desk: Control = $Desk
var _dragging := false
var _drag_origin := Vector2.ZERO
var _moved := false
var _follow := false
var _watch := 0
var _initialized := false
var _waiting_for_town := false
var _destination := ""
var _return_focus := Vector2.ZERO
var _return_range := 0.0
var _drag_anchor := Vector2.ZERO
@onready var _book: Control = $Desk/Logbook
var _pin_goal:= -1
@onready var _hall: Control=$Desk/Hall
@onready var _ledger: Control = $Desk/Ledger


func _ready() -> void:
	if not _clock.launch():
		set_process(false)
		return
	_desk.requested.connect(_request)
	_desk.view_requested.connect(_focus)
	_view.politics = _flow.trip.political_view
	_clock.world_changed.connect(_reset_world)
	_book.intent.connect(_book_action)
	$Desk/Companions.located.connect(_watch_party)
	_ledger.point.connect(_direct)
	_ledger.submitted.connect(_transact)
	_hall.submitted.connect(_company_order)
	_hall.locate.connect(_direct)
	_hall.pin_requested.connect(_find_pin)
	_hall.work_requested.connect(_show_work)
	_hall.books_requested.connect(func() -> void: _request("ledger"))
	$Desk/Muster.pressed.connect(_muster)
	$Desk/Roads.pressed.connect(_open_field)
	$Desk/Inspect/Find.pressed.connect(_recruit_here)


func _show_work(kind: int) -> void:
	var p:=_clock.party()
	if kind==F.C.TRADE:
		_request("ledger",p.at,2)
	else:
		var station: String=p.contract if p.contract!="" else _ledger.nearby()
		_direct(station,false)


func _muster() -> void:
	var key:=_symbols.selected
	var b: Dictionary=_clock.party().company.band
	if key!="":
		for id in range(1,F.C.PEOPLE.size()):
			if not b.joined[id] and F.R.can_invite(_clock.world,_clock.party(),id,key):
				_open_company(0,-1,key)
				return
	_open_company(0 if b.joined.count(1)==1 else 1,-1,key)


func _recruit_here() -> void:
	_muster()


func _open_field() -> void:
	_open_company(3)


func _open_company(page: int, key:= -1, site:="") -> void:
	if _flow.changing or not _clock.connected:
		return
	_dragging=false
	_desk.reset_views()
	_hall.open(page,key,site)


func _find_pin(index: int) -> void:
	_symbols.focus_pin=index
	_watch=0
	_focus(F.A.SITES[index].pos)


func _company_order(q: Dictionary) -> void:
	if _clock.connected and not _flow.changing and _clock.order(q.action,Vector2.ZERO,q.site,q.choice,q.stamp):
		if q.action=="pursue":
			_head_for(q.choice)
		elif q.action=="provision":
			_destination=q.site
			_follow=true
			_watch=0


func _head_for(index: int) -> void:
	_watch=0
	_destination=""
	_pin_goal=index
	_symbols.focus_pin=index
	_desk.inspect("")
	_view.fly_to(_clock.party().pos,minf(_view.distance,73.))
	_follow=true


## Only an explicit trip to a pin opens the page on arrival. Trading routes
## passing the same point continue uninterrupted, including while offline.
func _pin_arrival(p: Dictionary) -> void:
	if _pin_goal<0 or p.mode=="march" or _book.visible or _ledger.visible or _hall.visible:
		return
	var i:=_pin_goal
	if p.pos.distance_to(F.A.SITES[i].pos)<.05:
		_pin_goal=-1
		_follow=false
		_open_company(3,i)


func _open_letter(home: int) -> void:
	var mission: Dictionary=_clock.world.council.jobs[home]
	_dragging=false
	_desk.reset_views()
	_ledger.open(BorderAffairs.station(mission),3,home)


func _direct(site: String, march: bool) -> void:
	if march:
		_request("move",site)
	else:
		_desk.inspect(site)
		_focus(_clock.world.sites[site].pos)


func _transact(q: Dictionary) -> void:
	if not _flow.changing and _clock.connected and _ledger.visible:
		_clock.order(q.action,Vector2.ZERO,q.site,q.choice,q.stamp)


func _reset_world() -> void:
	_pin_goal=-1
	_symbols.focus_pin=-1
	_watch=0
	_initialized=false
	_waiting_for_town=false
	_dragging=false
	_follow=false
	_destination=""
	_return_range=0.0
	_view.politics=_flow.trip.political_view
	_desk.refresh_style()
	$Traffic.clear_views()
	_desk.reset_views()


func _book_action(action: String, value: String) -> void:
	if _flow.changing:
		return
	match action:
		"save":
			_flow.trip.chart_range=_view.distance
			_book.message(_flow.save_journey())
		"load":
			_book.message(_flow.load_journey())
		"join","host":
			if _clock.share(value,action=="host"):
				if action=="host":
					_book.message("世界已开放　"+_clock.address)
			else:
				_book.message(_clock.status)
		"offline":
			_clock.disconnect_world()
			_book.message("已返回本地旅程。")
		"plan":
			_clock.order("plan",Vector2.ZERO,"",value.to_int())
		"training":
			_book.hide()
			_request("training")
		"style":
			_desk.refresh_style()


func _open_book() -> void:
	_dragging=false
	_desk.reset_views()
	_book.open(_clock.address)


func _process(delta: float) -> void:
	if _flow.changing:
		return
	if not _clock.connected:
		if not _book.visible and _clock.session!=null and not _clock.session.error.is_empty():
			_open_book()
		return
	var p := _clock.party()
	var w := _clock.world
	if not _initialized:
		_initialized = true
		if p.company.band.job.get("phase","")=="return":
			_follow=true
			_destination=p.target
		if _flow.trip.chart_range>0.:
			_view.center(p.pos,_flow.trip.chart_range)
		elif p.pos.distance_to(w.sites.sunspire.pos)<47:
			_view.center(p.pos.lerp(w.sites.sunspire.pos,.46),78.0)
		else:
			_view.center(p.pos,78.0)
	if p.company.band.job.get("phase","")=="field":
		_flow.trip.chart_range=_view.distance
		if not _flow.enter_field():
			push_error("Cannot open the confirmed field encounter")
			var index: int=p.company.band.job.index
			var pin: Dictionary=w.Field.A.SITES[index]
			var q:=w.Field.quote(w,p,"withdraw",pin.home,index)
			if not q.is_empty():
				_clock.order(q.action,Vector2.ZERO,q.site,q.choice,q.stamp)
		return
	_pin_arrival(p)
	if _waiting_for_town and p.inside:
		_waiting_for_town = false
		_flow.enter_city()
		return
	if not p.at.is_empty() and p.at==_destination:
		_destination = ""
		_follow = false
		_desk.inspect(p.at)
	var move := Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	if not _book.visible and not _ledger.visible and not _hall.visible and not move.is_zero_approx():
		_follow=false
		_view.pan(move.normalized()*delta*_view.distance*.66)
	if _follow and not _dragging and not _view.is_flying():
		var subject: Dictionary=w.parties.get(_watch if _watch>0 else p.id,{})
		if subject.is_empty():
			_follow=false
			_desk.notify_player("同行旅团已离线。")
		else:
			_view.pan((subject.pos-_view.focus)*(1.-exp(-delta*4.5)))
	_symbols.watched=_watch if _follow else 0
	_view.update_view(delta,(w.minute()%1440)/60.0)
	$Traffic.sync(w,_view,delta,p.id,_symbols.watched)


func _unhandled_input(event: InputEvent) -> void:
	if _flow.changing or _book.visible or _ledger.visible or _hall.visible or not _clock.connected:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_TAB:
				_request("politics")
			KEY_M:
				_request("atlas")
			KEY_T:
				_request("training")
			KEY_C:
				_desk.inspect("@company")
			KEY_R:
				_muster()
			KEY_N:
				_open_field()
			KEY_B:
				_desk.ledger()
			KEY_H:
				_request("ledger",_symbols.selected,3)
			KEY_J:
				_desk.journal()
			KEY_P:
				_desk.companions()
			KEY_F:
				_request("locate")
			KEY_SPACE:
				_request("camp")
			KEY_ESCAPE:
				if not _desk.dismiss():
					_open_book()
			KEY_1,KEY_2:
				_request("leader","",0 if event.keycode==KEY_1 else 1)
			KEY_ENTER,KEY_KP_ENTER:
				if _clock.party().at==OverlandWorld.OPEN_TOWN:
					_request("visit")
				elif not _symbols.selected.is_empty():
					_request("move",_symbols.selected)
			_:
				return
	elif event is InputEventMouseButton:
		if event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
					_follow=false
					_view.zoom(event.position,(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)*maxf(.1,event.factor))
				MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_LEFT:
					_dragging=true
					_drag_origin=event.position
					_drag_anchor=_view.point_at(event.position)
					_moved=false
				MOUSE_BUTTON_RIGHT:
					_click(event.position,true)
		elif event.button_index in [MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_LEFT]:
			if _dragging and not _moved and event.button_index==MOUSE_BUTTON_LEFT:
				_click(event.position,false)
			_dragging=false
	elif event is InputEventMouseMotion and _dragging:
		if not (event.button_mask & (MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_MIDDLE)):
			_dragging=false
			return
		if event.position.distance_to(_drag_origin)>4:
			_moved=true
			_follow=false
			_view.pan(_drag_anchor-_view.point_at(event.position))
	else:
		return
	get_viewport().set_input_as_handled()


func _click(screen: Vector2, march: bool) -> void:
	var pin:=_symbols.pin_at(screen)
	if pin>=0:
		var q:=F.quote(_clock.world,_clock.party(),"pursue",F.A.SITES[pin].home,pin)
		if march and q.blocked=="":
			_company_order(q)
		else:
			_open_company(3,pin)
		return
	var letter:=_symbols.letter_at(screen)
	if letter>=0 and _clock.world.council.jobs.has(letter):
		var station:=BorderAffairs.station(_clock.world.council.jobs[letter])
		if march:
			_request("move",station)
		else:
			_open_letter(letter)
		return
	var site := _symbols.site_at(screen)
	var who := _symbols.party_at(screen)
	if not site.is_empty():
		if march:
			_request("move",site)
		else:
			_desk.inspect(site)
			_flow.get_node("Sound").cue(&"pin")
			if _view.atlas>.84:
				_focus(_clock.world.sites[site].pos)
	elif not march and who:
		if who==_clock.local_id:
			_desk.inspect("@company")
		elif _clock.world.parties.has(who):
			for e: Dictionary in _clock.world.council.jobs.values():
				if e.carrier==who:
					_open_letter(_clock.world.sites[e.source].realm)
					return
			var p: Dictionary = _clock.world.parties[who]
			_desk.notify_player(p.name+"　"+("前往"+_clock.world.sites[p.target].name if not p.target.is_empty() else "正在停留"))
	elif march:
		var point := _view.point_at(screen)
		if _clock.order("move",point):
			_pin_goal=-1
			_symbols.focus_pin=-1
			_destination = ""
			_follow = false
			_desk.inspect("")
	else:
		_desk.inspect("")
		if _view.atlas>.84:
			_focus(_view.point_at(screen))


## The travelers register changes the camera subject only. Player orders
## always use the local connection, even while another company is in view.
func _watch_party(id: int) -> void:
	if _clock.connected and _clock.world.parties.has(id):
		var subject: Dictionary=_clock.world.parties[id]
		_focus(subject.pos)
		_watch=id
		_follow=true
		_desk.notify_player("镜头跟随　"+subject.name+"　·　F 返回")


func _focus(at: Vector2) -> void:
	_follow = false
	_view.fly_to(at,minf(_view.distance,78.0))


func _request(action: String, site := "", choice := 0) -> void:
	if _flow.changing or not _clock.connected:
		return
	var p := _clock.party()
	match action:
		"ledger":
			_dragging=false
			var source:=BorderAffairs.at(_clock.world,site if site!="" else p.at)
			_desk.reset_views()
			_ledger.open(site,choice,source)
		"menu":
			_open_book()
		"atlas":
			_follow=false
			_desk.reset_views()
			if _view.desired>310.:
				if _return_range>0.:
					_view.fly_to(_return_focus,_return_range)
				else:
					_view.fly_to(p.pos,78.)
			else:
				_return_focus=_view.focus
				_return_range=_view.distance
				_view.fly_to(Vector2.ZERO,425.)
		"politics":
			_view.politics = not _view.politics
			_flow.trip.political_view = _view.politics
		"training":
			_flow.trip.chart_range = _view.distance
			_flow.open_training()
		"locate":
			_watch=0
			_focus(p.pos)
			_follow = true
		"leader":
			_flow.trip.leader = Expedition.LEADERS[choice]
			_desk.notify_player("领队　"+CombatData.database().get_unit(_flow.trip.leader).display_name)
		"move":
			if _clock.order("move",Vector2.ZERO,site):
				_pin_goal=-1
				_symbols.focus_pin=-1
				_watch=0
				_destination = site
				_desk.inspect("")
				_follow = _view.distance<113.
		"visit":
			if p.at==OverlandWorld.OPEN_TOWN and not _waiting_for_town and _clock.order("visit"):
				_flow.trip.chart_range = _view.distance
				_waiting_for_town=true
		"camp","stop":
			if not p.company.band.job.is_empty():
				_open_field()
				return
			_pin_goal=-1
			_symbols.focus_pin=-1
			_destination=""
			_clock.order("stop" if p.mode=="march" else action)
		_:
			_clock.order(action,Vector2.ZERO,site,choice)
