extends Control

## Complete modal for the local journey and shared world. The book blocks map
## input, never pauses other travelers. Commands are routed via WorldMap.
signal intent(action: String, value: String)
const COVER: Texture2D = preload("res://assets/ui/expedition/expedition_log.png")
@onready var clock: CampaignClock = get_node("/root/Campaign")
@onready var flow: JourneyDirector = get_node("/root/GameFlow")
var _confirm := ""
var _time := 0.0
var _last_plan := -1
var _has_record := false


func _ready() -> void:
	for key: String in ["Host","Join","Offline","Save","Load","Style","Training"]:
		get_node(key).pressed.connect(_select.bind(key.to_lower()))
	for i in 3:
		get_node("Plan%d" % i).pressed.connect(_plan.bind(i))
	$Close.pressed.connect(_close)
	$Audio.pressed.connect(flow.get_node("Sound").toggle_mixer)
	$Return.pressed.connect(_close)
	$Address.text_submitted.connect(func(_address: String) -> void: _select("join"))


## Leave a partially typed address alone while a connection attempt is active.
func open(endpoint: String) -> void:
	$Address.text=endpoint
	$Feedback.text=""
	_confirm=""
	_time=0.
	_has_record=flow.store.exists()
	_last_plan=-2
	show()
	_refresh()
	queue_redraw()


func message(value: String) -> void:
	$Feedback.text=value
	_has_record=flow.store.exists()
	_time=5.
	_refresh()


func _close() -> void:
	if not clock.connected:
		intent.emit("offline","")
	get_viewport().gui_release_focus()
	hide()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or event.echo or not event.pressed:
		return
	if event.keycode==KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()


func _select(action: String) -> void:
	if action=="style":
		AtlasArt.ocean=not AtlasArt.ocean
		queue_redraw()
		for child: Control in get_children():
			child.queue_redraw()
	if action=="load" and _confirm!="load":
		_confirm="load"
		message("再次按「继续旅程」将替换当前未保存的进度。")
		return
	if action=="offline" and clock.connected and _confirm!="offline":
		_confirm="offline"
		message("再按一次确认离开。" if clock.is_guest() else "再按一次关闭主机，其他旅团将转入离线状态。")
		return
	_confirm=""
	$Feedback.text=""
	intent.emit(action,$Address.text.strip_edges())
	_refresh()


func _plan(index: int) -> void:
	intent.emit("plan",str(index))
	_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	if _time>0.:
		_time-=delta
		if _time<=0.:
			_confirm=""
			$Feedback.text=""
	_refresh()


func _refresh() -> void:
	var shared:=clock.session!=null
	var active:=clock.connected
	var host:=shared and not clock.is_guest()
	$Host.visible=not shared
	$Join.visible=not shared
	$Offline.visible=shared
	$Offline.caption="返回本地旅程" if clock.is_guest() else "结束共享"
	$Address.editable=not shared
	$Save.disabled=clock.is_guest() or not active
	$Load.disabled=shared or not _has_record
	$Training.disabled=not active
	$Return.caption="收起手记" if active else "取消连接"
	$Style.caption="换成晴日手账" if AtlasArt.ocean else "换成青帆旅团"
	var title: String="本地旅程" if not shared else clock.status
	if not active:
		$Company.text="联机旅程"
		$Where.text=clock.status
		$Info.text="可取消连接，返回自己的本地旅程。"
	else:
		var party:=clock.party()
		var place: String=clock.world.sites[party.at].name if party.at!="" else "旅途中"
		$Company.text=party.name
		$Where.text="%s    /    %s" % [title,place]
		if shared:
			var players:=clock.world.parties.keys().filter(func(id: int) -> bool: return id>0).size()
			var log_text: String=party.get("return_log","")
			$Info.text="在线 %d 支　离线 %d 支\n%s" % [players,clock.resting_count(),"在大地图按 P 查看同行旅团。" if host else "主机保管旅团进度，领队和城徽记在本机。"]
			if not host and not log_text.is_empty():
				$Info.text=log_text
		else:
			$Info.text="大地图与旅团随手记保存。加入别人的世界时，本地旅程会留在这里。"
	var plan:=int(clock.party().get("plan_id",-1)) if active else -1
	if plan!=_last_plan:
		_last_plan=plan
		for i in 3:
			var button:=get_node("Plan%d" % i)
			button.style=5 if plan==i else 1
			button.disabled=not active
			button.queue_redraw()
	$PlanNote.text=[
		"下线后就地扎营，采集口粮。未送达的信件仍会到期。",
		"沿已确认的路线走到目的地，然后扎营。未出发时就地休整。",
		"有委托时直送收信地点，到达后领取报酬并扎营。没有信件就原地休整。",
	][plan] if plan>=0 else "连接成功后可选择离线安排。"


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("132c43a1"))
	draw_colored_polygon(JourneyArt.bevel(Rect2(301,163,1339,775),26.),AtlasArt.SHADOW)
	draw_texture_rect(COVER,Rect2(281,109,1386,924),false)
	AtlasArt.icon(self,7,Vector2(418,228),72.)
	AtlasArt.write(self,"旅团手记",Vector2(470,245),44,AtlasArt.INK,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
	AtlasArt.illustration(self,Rect2(380,275,519,173))
	draw_rect(Rect2(380,275,519,173),Color("996136"),false,2.)
	AtlasArt.write(self,"同行者",Vector2(1026,236),35,AtlasArt.INK,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
	AtlasArt.write(self,"主机地址与端口   ·   仅在可信网络中使用",Vector2(1026,291),20,AtlasArt.MUTED)
	AtlasArt.write(self,"离线安排",Vector2(1026,511),33,AtlasArt.INK,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
	AtlasArt.write(self,"主机运行期间生效。陆上可采集至 12 份口粮。",Vector2(1026,550),20,AtlasArt.MUTED)
	AtlasArt.write(self,"离线时不会花钱、开战或替你处理事件。",Vector2(1026,752),21,AtlasArt.TEAL)
	for line: Array in [[380,664,899],[1026,455,1543],[1026,774,1543]]:
		draw_line(Vector2(line[0],line[1]),Vector2(line[2],line[1]),AtlasArt.RULE,1.7,true)
