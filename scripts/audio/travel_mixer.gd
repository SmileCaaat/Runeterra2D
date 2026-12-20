extends Control

## Local presentation settings. The world never stalls for someone else's
## mixer. The same sliders and mute states survive every scene transition.
signal preview_requested
const BUS := [&"Master",&"Score",&"Landscape",&"Interface",&"Combat",&"Voice"]
const LABEL := ["总音量","配乐","环境","操作提示","战斗音效","觉醒语音"]
const DEFAULTS := [100,76,68,80,90,96]
const FILE := "user://journey_audio.cfg"
const RECT := Rect2(655,224,610,632)
const MASTER_TRIM := -5.045384
var _save_time := 0.
var _persist := false
var _ok := false


func _ready() -> void:
	hide()
	_persist=DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--preview-audio")
	var cfg:=ConfigFile.new()
	if _persist and FileAccess.file_exists(FILE):
		if cfg.load(FILE)!=OK:
			push_warning("Could not read the local sound preferences")
	for i in BUS.size():
		if AudioServer.get_bus_index(BUS[i])<0:
			push_error("Sound preferences require the %s audio bus"%BUS[i])
			return
		var bar: HSlider=get_node(NodePath(BUS[i]))
		var saved: Variant=cfg.get_value("levels",BUS[i],DEFAULTS[i])
		bar.value=clampi(saved,0,100) if saved is int else DEFAULTS[i]
		bar.value_changed.connect(_level.bind(i))
		bar.drag_ended.connect(_audition.bind(i))
		_apply(i,bar.value)
	$Close.pressed.connect(hide)
	$Ready.pressed.connect(hide)
	$Restore.pressed.connect(_reset)
	_ok=true


func _reset() -> void:
	for i in BUS.size():
		get_node(NodePath(BUS[i])).value=DEFAULTS[i]
	preview_requested.emit()


## A true mute bypasses the logarithmic floor. Keep the project's master
## trim even at 100 percent so the sliders never add gain to legacy sounds.
func _apply(i: int, amount: float) -> void:
	var idx:=AudioServer.get_bus_index(BUS[i])
	var trim:=MASTER_TRIM if i==0 else 0.
	AudioServer.set_bus_volume_db(idx,trim+linear_to_db(pow(maxf(.01,amount*.01),1.4)))
	AudioServer.set_bus_mute(idx,amount==0.)


func _level(amount: float, i: int) -> void:
	_apply(i,amount)
	_save_time=.35
	queue_redraw()


func _audition(changed: bool, i: int) -> void:
	if changed and i in [0,3]:
		preview_requested.emit()


func _save() -> void:
	if not _ok or not _persist:
		return
	var cfg:=ConfigFile.new()
	for bus: StringName in BUS:
		cfg.set_value("levels",bus,int(get_node(NodePath(bus)).value))
	if cfg.save(FILE)!=OK:
		push_warning("Could not save sound preferences")


func _process(delta: float) -> void:
	if _save_time>0.:
		_save_time-=delta
		if _save_time<=0.:
			_save()


func _exit_tree() -> void:
	if _save_time>0.:
		_save()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if not RECT.has_point(event.position):
			hide()
		accept_event()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0e24389c"))
	draw_colored_polygon(JourneyArt.bevel(RECT.grow(6.),24.),AtlasArt.SHADOW)
	AtlasArt.field(self,RECT)
	var left:=RECT.position.x
	var top:=RECT.position.y
	AtlasArt.band(self,Rect2(left-12,top+13,634,80),Color("164958"),16.)
	JourneyArt.rule(self,JourneyArt.bevel(RECT,16.),JourneyArt.GOLD,2.)
	for i in 7:
		var h:=float([11,24,36,14,31,21,10][i])
		draw_line(Vector2(left+39+i*6,top+53-h*.5),Vector2(left+39+i*6,top+53+h*.5),JourneyArt.GOLD,3.,true)
	AtlasArt.write(self,"旅途之声",Vector2(left+100,top+65),33,AtlasArt.LIGHT,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
	AtlasArt.write(self,"F10",Vector2(left+474,top+62),22,JourneyArt.GOLD)
	for i in BUS.size():
		var at:=top+147+i*60
		var value:=int(get_node(NodePath(BUS[i])).value)
		AtlasArt.write(self,LABEL[i],Vector2(left+49,at),22,AtlasArt.INK)
		AtlasArt.write(self,"静音" if value==0 else str(value),Vector2(left+475,at),22,AtlasArt.TEAL,78,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(left+47,top+475),Vector2(left+557,top+475),AtlasArt.RULE,1.)
	AtlasArt.write(self,"设置保存在本机。调整时，旅程与战斗仍在继续。",Vector2(left+46,top+511),18,AtlasArt.MUTED)
