extends Control

## The desk presents authoritative snapshots. It emits intents only; resolution
## and spending stay in OverlandWorld even for a locally hosted session.
signal requested(action: String, site: String, choice: int)
signal view_requested(where: Vector2)
const F:=preload("res://scripts/adventure/campaign/roadside.gd")
const R:=F.R
const GEO := OverlandRoutes.TERRAIN
const PLACE := {"city":"城池","village":"聚落","fort":"要塞","mine":"矿场","wood":"林地","port":"港口","abbey":"圣所"}
const STATE := {"idle":"驻足","march":"行军","camp":"扎营"}
const PICK := "@company"
@onready var _camera: AtlasCamera = $"../Marches"
@onready var _clock: CampaignClock = get_node("/root/Campaign")
@onready var _flow: JourneyDirector = get_node("/root/GameFlow")
@onready var _panel: Control = $Inspect
@onready var _map: AtlasSymbols = $Symbols
var _selection := ""
var _portrait: Texture2D
var _leader: StringName
var _fresh := -1
var _note := ""
var _duration := 0.0
var _hover: String = ""
var _revision := -1


func _ready() -> void:
	_leader = _flow.trip.leader
	_portrait = JourneyArt.portrait(_leader)
	$Company.pressed.connect(inspect.bind(PICK))
	$Accounts.pressed.connect(func() -> void: requested.emit("ledger","",0))
	$Inspect/Trade.pressed.connect(ledger)
	$Dispatch.pressed.connect(func() -> void: requested.emit("ledger",_map.selected,3))
	$Camp.pressed.connect(_order.bind("camp"))
	$Locate.pressed.connect(_order.bind("locate"))
	$Menu.pressed.connect(_order.bind("menu"))
	$Atlas.pressed.connect(_order.bind("atlas"))
	$Politics.pressed.connect(_order.bind("politics"))
	$Chronicle.pressed.connect(journal)
	$Online.pressed.connect(companions)
	$Journal/Close.pressed.connect(journal)
	$Notice.pressed.connect(_dispatch.bind(0))
	$Miniature.pointed.connect(view_requested.emit)
	$Inspect/Close.pressed.connect(inspect.bind(""))
	$Inspect/Action.pressed.connect(_primary)
	$Inspect/Market.pressed.connect(_order.bind("buy"))
	$Inspect/Contract.pressed.connect(_contract)
	$Inspect/Flag.pressed.connect(_open_flags)
	$Flagbook.chosen.connect(func(code: int) -> void: requested.emit("flag","",code))
	$Inspect/OptionA.pressed.connect(_decide.bind(0))
	$Inspect/OptionB.pressed.connect(_decide.bind(1))
	for i in 9:
		$Journal.get_node("Dispatch%d" % i).pressed.connect(_dispatch.bind(i))
	$Notice.hide()
	refresh_style()


## Select an actual place, the company record or nothing. Map time never pauses.
func inspect(key: String) -> void:
	$Flagbook.hide()
	_selection = key
	_map.selected = "" if key==PICK else key
	_panel.visible = not key.is_empty()
	_fresh = -1
	queue_redraw()


## Choose the closest useful leaf, respecting the town being previewed.
func ledger() -> void:
	var key: String=_map.selected
	var leaf:=0
	if _clock.world.sites.has(key):
		leaf=1 if BorderAffairs.at(_clock.world,key)<0 else 3
	requested.emit("ledger",key,leaf)


func companions() -> void:
	if _clock.session==null or not _clock.connected:
		notify_player("在手记中创建或加入联机世界后，可查看同行旅团。")
		return
	$Journal.hide()
	if $Companions.visible:
		$Companions.hide()
	else:
		$Companions.open()
	_fresh=-1


func journal() -> void:
	$Companions.hide()
	$Journal.visible = not $Journal.visible
	_fresh = -1
	queue_redraw()


## Hide windows on a fresh map and drop obsolete snapshots and notices.
func reset_views() -> void:
	$Hall.hide()
	$Ledger.hide()
	inspect("")
	$Journal.hide()
	$Companions.hide()
	$Notice.hide()
	_hover=""
	_duration=0
	_revision=-1
	_fresh=-1


func refresh_style() -> void:
	for key: String in ["Menu","Atlas","Chronicle","Politics","Locate","Camp"]:
		var button:=get_node(key)
		button.style=7 if AtlasArt.ocean else 0
		button.queue_redraw()
	$Miniature.queue_redraw()
	queue_redraw()


func dismiss() -> bool:
	if $Flagbook.visible:
		$Flagbook.hide()
	elif $Companions.visible:
		$Companions.hide()
	elif _panel.visible:
		inspect("")
	elif $Journal.visible:
		journal()
	else:
		return false
	return true


func notify_player(message: String) -> void:
	_note = message
	_duration = 3.6


func _order(action: String) -> void:
	requested.emit(action,_map.selected,0)


func _primary() -> void:
	if _selection==PICK:
		_order("locate")
		inspect("")
	elif _clock.party().at!=_selection:
		_order("move")
	elif _selection==OverlandWorld.OPEN_TOWN:
		_order("visit")
	else:
		_order("camp")


func _open_flags() -> void:
	if _clock.connected and _selection==PICK:
		$Flagbook.open(_clock.party().flag)


func _contract() -> void:
	var destination: String = _clock.party().contract
	if destination.is_empty():
		_order("contract")
	else:
		inspect(destination)
		view_requested.emit(_clock.world.sites[destination].pos)


func _decide(idx: int) -> void:
	if _selection!=PICK and _revision!=_clock.world.events.get(_selection,{}).get("id",-1):
		notify_player("当地局势已改变，请查看新的消息。")
		_fresh = -1
		return
	requested.emit("leader" if _selection==PICK else "resolve",_map.selected,idx)


func _dispatch(index: int) -> void:
	var logbook := _clock.world.news
	if index < logbook.size():
		var id: String = logbook[index].site
		inspect(id)
		view_requested.emit(_clock.world.sites[id].pos)
		$Journal.hide()


func _process(delta: float) -> void:
	_duration = maxf(_duration-delta,0)
	$Muster.visible=_clock.connected and not _panel.visible
	$Roads.visible=$Muster.visible
	$Dispatch.visible=_clock.connected and not $Companions.visible and not $Journal.visible
	$Online.visible=_clock.connected and _clock.session!=null and not $Companions.visible and not $Journal.visible
	if not _clock.connected:
		$Notice.hide()
		queue_redraw()
		return
	var w := _clock.world
	var p := _clock.party()
	$Atlas.caption="返回   M" if _camera.desired>310 else "全境   M"
	if _fresh!=w.tick or _leader!=_flow.trip.leader:
		_fresh=w.tick
		if _leader!=_flow.trip.leader:
			_leader=_flow.trip.leader
			_portrait=JourneyArt.portrait(_leader)
		$Politics.caption = "地貌   Tab" if _camera.politics else "势力   Tab"
		$Camp.caption = "拔营" if p.mode=="camp" else ("停步" if p.mode=="march" else "扎营")
		var band: Dictionary=p.company.band
		var pin:=F.nearby(p)
		$Muster.caption="名册   %d / %d 人    R" % [R.headcount(p),R.tier(p).size]
		if not band.job.is_empty():
			$Camp.caption="护送中"
			$Roads.caption="查看护送    N"
		elif pin>=0 and p.mode!="march":
			$Roads.caption="现场接应    N" if band.cooldowns[pin]<=w.tick else "本处已访    N"
		else:
			$Roads.caption="野外求援    N"
		if _panel.visible:
			_show_panel(w,p)
		if $Dispatch.visible:
			var live: int=w.council.jobs.size()
			var call:=BorderAffairs.at(w,p.at)
			$Dispatch.caption="本地使团    ·    查看  H" if call>=0 else "使团来信    ·    %d 封   H" % live
		if $Online.visible:
			var count:=w.parties.keys().filter(func(id: int) -> bool: return id>0).size()
			$Online.caption="同行   ·   %d 支在线    P" % count
		$Notice.visible = not $Journal.visible and not $Companions.visible and not w.news.is_empty() and w.minute()-int(w.news[0].minute)<65
		for i in range(9 if $Journal.visible else 1):
			var entry := $Journal.get_node("Dispatch%d" % i) if $Journal.visible else $Notice
			if i>=w.news.size():
				entry.hide()
				continue
			if $Journal.visible:
				entry.show()
			var item: Dictionary = w.news[i]
			var notice: String = "%s　%s" % [w.sites[item.site].name,item.text]
			entry.caption = notice if notice.length()<=20 else notice.substr(0,19)+"…"
			entry.tooltip_text = notice
			entry.detail = "%s   ·   %s" % [GEO.geography.realms[w.sites[item.site].realm][0],_date(item.minute)]
	var mouse := get_viewport().get_mouse_position() if get_viewport().gui_get_hovered_control()==null else Vector2(-999,-999)
	_map.hovered = _map.site_at(mouse)
	_map.party_id = _map.party_at(mouse)
	_hover = ""
	var letter:=_map.letter_at(mouse)
	var spot:=_map.pin_at(mouse)
	if spot>=0:
		var pin: Dictionary=F.A.SITES[spot]
		_hover="%s　·　%s　　左键查看求援　右键赶往现场"%[pin.name,F.A.THREAT[pin.tier]]
	elif w.council.jobs.has(letter):
		var e: Dictionary=w.council.jobs[letter]
		_hover="%s　·　%s → %s　　左键读信　右键前往"%[TradeCharter.LINKS[e.link][3],w.sites[e.source].name,w.sites[e.dest].name]
	elif _map.party_id and w.parties.has(_map.party_id) and _map.hovered.is_empty():
		var target: Dictionary = w.parties[_map.party_id]
		_hover = target.name
		if not target.target.is_empty():
			_hover += "　前往 "+w.sites[target.target].name
	elif not _map.hovered.is_empty():
		var town: Dictionary = w.sites[_map.hovered]
		_hover = "%s  ·  %s" % [GEO.geography.realms[town.realm][0],town.name]
		if w.events.has(town.id):
			_hover += "　"+IncidentBook.story(w.events[town.id],town.realm)[0]
		if BorderAffairs.at(w,town.id)>=0:
			_hover+="　使团来信 H"
		_hover += "　　左键查看　右键行军"
	_map.queue_redraw()
	$Miniature.queue_redraw()
	queue_redraw()


func _show_panel(w: OverlandWorld, p: Dictionary) -> void:
	var me := _selection==PICK
	var local: bool = p.at==_selection
	var active := w.events.has(_selection)
	$Inspect/Find.caption="旅团名册   R"
	if not me:
		for i in range(1,R.C.PEOPLE.size()):
			if not p.company.band.joined[i] and R.can_invite(w,p,i,_selection):
				$Inspect/Find.caption="拜访伙伴   R"
				break
	$Inspect/Contract.visible = local
	$Inspect/Market.visible = local
	$Inspect/Flag.visible = me
	$Inspect/OptionA.visible = me or active
	$Inspect/OptionB.visible = me or active
	$Inspect/OptionA.disabled = not me and not local
	$Inspect/OptionB.disabled = not me and not local
	$Inspect/Action.disabled = false
	$Inspect/Trade.caption="旅团营务  B" if me else ("使团来信  B" if BorderAffairs.at(w,_selection)>=0 else "查看货栈  B")
	if me:
		var career: int=p.company.band.vocation
		var working: String=R.C.JOBS[career].name if career>=0 else "自由旅团"
		$Inspect/Faction.text = working+"  /  "+R.tier(p).title
		$Inspect/Place.text = p.name
		$Inspect/Position.text = "%s　　声望 %d　　城徽 %d" % [STATE[p.mode],p.fame,_flow.trip.seals]
		$Inspect/Title.text = "领队与行装"
		$Inspect/Story.text = "团长出战并带队。按 R 招募、编队与选择主业。每份粮走 %d 格。"%R.ration_span(p)+"\n离线安排　"+OverlandWorld.OFFLINE_PLANS[p.plan_id]
		for i in 2:
			var slot := $Inspect/OptionA if i==0 else $Inspect/OptionB
			var id := Expedition.LEADERS[i]
			slot.caption = CombatData.database().get_unit(id).display_name
			slot.detail = "当前领队" if id==_leader else "设为领队"
		$Inspect/Action.caption="返回旅团视角"
		return
	var s: Dictionary = w.sites[_selection]
	$Inspect/Faction.text = "%s   /   %s" % [GEO.geography.realms[s.realm][0],PLACE[s.kind]]
	$Inspect/Place.text = s.name
	$Inspect/Position.text = "治安 %d　余粮 %d　粮价 %d 银币" % [s.safety,s.stock,w.grain_price(s)]
	$Inspect/Market.caption = "购入两份口粮"
	$Inspect/Contract.caption = "送信   %d 银" % (R.C.LETTER_PAY+R.bonus(p,R.C.MAIL)) if p.contract.is_empty() else "查看送信目的地"
	if active:
		var event: Dictionary = w.events[s.id]
		_revision = event.id
		var story: Array = IncidentBook.story(event,s.realm)
		$Inspect/Title.text = "%s    ·    余 %d 秒" % [story[0],ceili((event.until-w.tick)*OverlandWorld.STEP)]
		$Inspect/Story.text = story[1]+("" if local else "  需抵达当地处理。")
		for i in 2:
			var button := $Inspect/OptionA if i==0 else $Inspect/OptionB
			var offer: Array = IncidentBook.offer(s.realm,event.phase)[i]
			button.caption = offer[0]
			button.detail = AtlasArt.effect_text(offer)
	elif s.id==OverlandWorld.OPEN_TOWN:
		$Inspect/Title.text = "城门试炼"
		$Inspect/Story.text = "雄都的守卫正在喷泉广场等候挑战。\n决斗获胜后，可在旁边的宝箱领取城徽。"
	else:
		$Inspect/Title.text = "沿途见闻"
		$Inspect/Story.text = GEO.geography.gazetteer[s.id][1]
	if local:
		$Inspect/Action.caption = "进入雄都" if s.id==OverlandWorld.OPEN_TOWN else ("拔营" if p.mode=="camp" else "在此扎营")
	elif p.target==s.id:
		$Inspect/Action.caption = "正在前往"
		$Inspect/Action.disabled = true
	else:
		$Inspect/Action.caption = "前往"+s.name


func _date(minutes: int) -> String:
	return "第 %d 日　%02d:%02d" % [1+floori(minutes/1440.),floori((minutes%1440)/60.),minutes%60]


func _draw() -> void:
	var cloth := AtlasArt.ocean
	var color := AtlasArt.LIGHT if cloth else AtlasArt.INK
	# Leave the terrain edge-to-edge. Only the travel hints need a shadow.
	var shade:=Color(.039,.134,.163,.54)
	var transparent:=Color(shade,0)
	draw_polygon(PackedVector2Array([Vector2(0,size.y),size,Vector2(size.x,size.y-142),Vector2(0,size.y-142)]),PackedColorArray([shade,shade,transparent,transparent]))
	if not _clock.connected:
		if not $Logbook.visible:
			AtlasArt.write(self,_clock.status,Vector2(0,525),28,AtlasArt.LIGHT,size.x,HORIZONTAL_ALIGNMENT_CENTER,true,4)
		return
	var world := _clock.world
	var p := _clock.party()
	var region := GEO.realms[GEO.index(p.pos)]
	var ink := Color("0b5e69")
	var left := Rect2(20,9,671,87)
	var right := Rect2(1250,9,655,87)
	var company:=Rect2(28,926,498,141)
	if cloth:
		for box: Rect2 in [left,right,company]:
			AtlasArt.band(self,box,ink,8.)
	else:
		for box: Rect2 in [left,right,company]:
			AtlasArt.field(self,box)
	AtlasArt.company_flag(self,Vector2(72,54),29.,p.flag)
	AtlasArt.write(self,"账册  B",Vector2(110,63),28,color,126,HORIZONTAL_ALIGNMENT_LEFT,true)
	var values := [p.gold,p.food,p.fame,_flow.trip.seals]
	var captions := ["银币","口粮","声望","城徽"]
	for i in 4:
		var x := 258.+i*98.
		AtlasArt.icon(self,i,Vector2(x+2,54),41.)
		AtlasArt.write(self,captions[i],Vector2(x+29,46),15,AtlasArt.PAPER if cloth else AtlasArt.MUTED)
		AtlasArt.write(self,str(values[i]),Vector2(x+28,71),22,color)
	var title: String=GEO.geography.realms[region][0]
	if region==3:
		title="双城海峡"
	AtlasArt.band(self,Rect2(711,23,500,60),Color("125864") if not cloth else Color("b84e2f"))
	AtlasArt.shield(self,Vector2(759,52),17.,Color(GEO.geography.realms[region][1]),region)
	AtlasArt.write(self,title,Vector2(789,61),24,AtlasArt.LIGHT,181,HORIZONTAL_ALIGNMENT_LEFT,true)
	AtlasArt.write(self,_date(world.minute()),Vector2(938,61),22,AtlasArt.LIGHT,226,HORIZONTAL_ALIGNMENT_RIGHT)
	for x: int in [1432,1572,1732]:
		draw_line(Vector2(x,34),Vector2(x,73),Color(AtlasArt.RULE,.75),1.3,true)
	_portrait_disc(Vector2(99,986),61.)
	AtlasArt.company_flag(self,Vector2(132,1030),14.,p.flag)
	AtlasArt.write(self,p.name,Vector2(179,986),26,color,172,HORIZONTAL_ALIGNMENT_LEFT,true)
	var leader := CombatData.database().get_unit(_leader)
	AtlasArt.write(self,"%s   ·   %s" % [leader.display_name,STATE[p.mode]],Vector2(180,1021),20,AtlasArt.PAPER if cloth else AtlasArt.TEAL)
	draw_line(Vector2(339,949),Vector2(339,1042),AtlasArt.RULE,1.5,true)
	draw_line(Vector2(352,994),Vector2(493,994),AtlasArt.RULE,1.,true)
	var tip := "右键行军  ·  左键查看  ·  滚轮缩放  ·  拖动平移  ·  Alt 详情"
	var destination := ""
	var band: Dictionary=p.company.band
	var pin:=F.nearby(p)
	if not band.job.is_empty():
		var target: String=F.A.SITES[band.job.index].home
		destination="护送旅人前往%s   ·   抵达后领取酬金"%world.sites[target].name
	elif pin>=0 and p.mode=="idle" and band.cooldowns[pin]<=world.tick:
		destination="附近求援   ·   %s    按 N 查看"%F.A.SITES[pin].name
	elif not p.contract.is_empty():
		destination = "信使委托　送往%s  ·  余 %d 秒" % [world.sites[p.contract].name,ceili((p.contract_until-world.tick)*OverlandWorld.STEP)]
	elif not p.company.writ.is_empty():
		var freight: Dictionary=p.company.writ
		destination="运单　%s → %s   ·   余 %d 秒   ·   账册 B" % [TradeCharter.GOODS[freight.goods],world.sites[freight.dest].name,ceili((freight.until-world.tick)*OverlandWorld.STEP)]
	elif not p.target.is_empty():
		destination = "正在前往"+world.sites[p.target].name
	elif p.at==OverlandWorld.OPEN_TOWN:
		destination = "德玛西亚雄都　·　按 Enter 进城"
	elif p.at!="":
		destination = "已抵达"+world.sites[p.at].name
	elif p.mode=="camp":
		destination = "扎营休整　·　储粮已足" if p.food>=CompanyBooks.R.camp_limit(p) else "扎营休整　·　就地采集口粮"
	elif world.tick<210 and _camera.distance<130:
		destination = "按 R 去溪谷村招募伙伴，或按 N 查看沿途求援"
	if _duration>0:
		destination = _note
	elif not p.last.is_empty() and world.tick-p.updated<31:
		destination=p.last
	if _camera.atlas>.84:
		tip="点地区查看  ·  叹号看当地事务  ·  信封看使团  ·  M 返回"
		if _camera.politics:
			tip="指向地区看商路   ·   青色通商   黄色往来   红色戒备   ·   Alt 全部关系"
	if not _hover.is_empty():
		tip = _hover
	if $Ledger.visible or $Hall.visible:
		return
	if not destination.is_empty():
		AtlasArt.write(self,destination,Vector2(511,998),24,AtlasArt.LIGHT,1080,HORIZONTAL_ALIGNMENT_CENTER,true,5)
	AtlasArt.write(self,tip,Vector2(505,1043),19,AtlasArt.LIGHT,1095,HORIZONTAL_ALIGNMENT_CENTER,false,4)
	if _panel.visible:
		AtlasArt.field(self,_panel.get_rect())
		var origin:=_panel.position
		draw_line(origin+Vector2(29,172),origin+Vector2(465,172),AtlasArt.RULE,1.8,true)
		if _selection==PICK:
			AtlasArt.company_flag(self,origin+Vector2(423,99),29.,p.flag)
			AtlasArt.write(self,"离线安排   ·   Esc",origin+Vector2(265,611),20,AtlasArt.MUTED)
		elif world.sites.has(_selection):
			var town: Dictionary=world.sites[_selection]
			AtlasArt.shield(self,origin+Vector2(426,100),24.,Color(GEO.geography.realms[town.realm][1]),town.realm)
			if not world.events.has(_selection):
				AtlasArt.postcard(self,Rect2(origin+Vector2(27,384),Vector2(442,146)),town)
				draw_rect(Rect2(origin+Vector2(27,384),Vector2(442,146)),AtlasArt.RULE,false,1.5)
			if p.at!=_selection:
				AtlasArt.write(self,"%s   ·   信任 %+d   ·   可预览行情" % [TradeCharter.HOUSES[town.realm][0],p.company.trust[town.realm]],origin+Vector2(31,614),19,AtlasArt.MUTED)
	if $Journal.visible:
		AtlasArt.field(self,$Journal.get_rect())
		AtlasArt.icon(self,7,$Journal.position+Vector2(61,49),59.)
	if $Notice.visible:
		AtlasArt.field(self,$Notice.get_rect().grow(17))
		AtlasArt.pennant(self,$Notice.position+Vector2(-6,8),12.)



func _portrait_disc(center: Vector2,radius: float) -> void:
	if _portrait==null:
		return
	var rim := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 72:
		var n := Vector2.RIGHT.rotated(TAU*i/72)
		rim.append(center+n*radius)
		uv.append(Vector2(.5,.5)+n*.495)
	draw_circle(center,radius+5.,AtlasArt.INK)
	draw_arc(center,radius+3.,0,TAU,72,AtlasArt.GOLD,2.5,true)
	draw_colored_polygon(rim, Color.WHITE, uv, _portrait)
	draw_arc(center,radius-1.,0,TAU,72,AtlasArt.GOLD,1.5,true)
