extends Node

## Presentation only. The director survives scene replacement, while the
## lightweight campaign host has no music scene, audio server or asset paths.
signal cue_played(cue: StringName)
const SOUNDS := {
	&"hover":[preload("res://assets/audio/journey/hover.ogg"),-15.0],
	&"click":[preload("res://assets/audio/journey/click.ogg"),-4.8],
	&"page":[preload("res://assets/audio/journey/page.ogg"),-4.0],
	&"shut":[preload("res://assets/audio/journey/shut.ogg"),-6.5],
	&"pin":[preload("res://assets/audio/journey/pin.ogg"),-5.0],
	&"step":[preload("res://assets/audio/journey/step.ogg"),-6.0],
	&"arrive":[preload("res://assets/audio/journey/arrive.ogg"),-5.5],
	&"join":[preload("res://assets/audio/journey/join.ogg"),-1.6],
	&"seat":[preload("res://assets/audio/journey/seat.ogg"),-3.6],
	&"promote":[preload("res://assets/audio/journey/promote.ogg"),-0.7],
	&"funds":[preload("res://assets/audio/journey/funds.ogg"),-7.4],
	&"stamp":[preload("res://assets/audio/journey/stamp.ogg"),-4.0],
	&"alert":[preload("res://assets/audio/journey/alert.ogg"),-3.0],
	&"deny":[preload("res://assets/audio/journey/deny.ogg"),-6.0],
	&"bell":[preload("res://assets/audio/journey/bell.ogg"),-5.5],
	&"march":[preload("res://assets/audio/journey/march.ogg"),-1.0],
	&"return":[preload("res://assets/audio/journey/return.ogg"),-1.5],
}
const MIX := {
	&"marches":-1.,&"plaza":-1.8,&"fireside":-2.7,&"crossing":-4.,
	&"challenge":-4.,&"courtyard":-5.,&"victory":-1.3,&"homeward":-2.4,
	&"breeze":-17.,&"hearth":-15.,&"smithy":-17.,
}
const RETURNING := [&"marches",&"plaza",&"fireside",&"courtyard",&"breeze",&"hearth",&"smithy"]
const BEDS := [&"breeze",&"smithy",&"hearth"]
const CODAS := [&"victory",&"homeward"]
var _active:=false
var _elapsed:=0.
var _stamp:={}
var _next:=0
var _tracks:={}
var _amp:={}
var _resume:={}
var _path:=""
var _score: StringName
var _air: StringName
var _duck:=0.
var _end_in:=0.
var _last_click:=-10.
var _book_time:=0.
var _read: Array[Control]=[]
var _blocked: Array[Control]=[]
var _chapter:=""
var _world: OverlandWorld
var _party_id:=-1
var _state:={}
@onready var _clock: CampaignClock=get_node("/root/Campaign")
@onready var _flow: JourneyDirector=get_parent()
@onready var _voice: AudioStreamPlayer=get_node("/root/AwakeningCutIn/VoicePlayer")


func _ready() -> void:
	for key: StringName in MIX:
		var player:=get_node_or_null(NodePath("Tracks/"+key)) as AudioStreamPlayer
		if player==null or player.stream==null:
			push_error("Journey sound requires track "+key)
			return
		_tracks[key]=player
		_amp[key]=0.
	for key: StringName in SOUNDS:
		if SOUNDS[key][0]==null:
			push_error("Journey sound requires cue "+key)
			return
	$Mixer.preview_requested.connect(cue.bind(&"bell"))
	$Mixer.visibility_changed.connect(_mix_visibility)
	get_tree().node_added.connect(_watch)
	get_tree().scene_changed.connect(_scene_changed)
	_active=DisplayServer.get_name()!="headless" or OS.get_cmdline_user_args().has("--preview-audio")


## Keep the old 3D emitters' ranges, attenuation and anchors. This includes
## short-lived hit players attached after their parent entered the tree.
func _watch(node: Node) -> void:
	if node is AudioStreamPlayer3D and node.bus==&"Master":
		node.bus=&"Combat"
	elif node is BaseButton and not node.button_down.is_connected(_on_down.bind(node)):
		node.button_down.connect(_on_down.bind(node))
		node.mouse_entered.connect(_hover.bind(node))


func _hover(button: BaseButton) -> void:
	if _active and not _flow.changing and not button.disabled and button.is_visible_in_tree() and _elapsed-_last_click>.24:
		cue(&"hover",.146)


func _on_down(button: BaseButton) -> void:
	if not _active or button.disabled or not button.is_visible_in_tree():
		return
	_last_click=_elapsed
	var key:=String(button.name)
	if key in ["Close","Ready","Return"]:
		cue(&"shut",.09)
	elif key.begins_with("Tab") or key in ["Muster","Next","Prev","Back","Audio"]:
		cue(&"page",.09)
	else:
		cue(&"click",.057)


## A button press is only a tactile response. Reward and hire cues come from
## confirmed account changes below. Cooldowns use the scene clock so an engine
## movie recording has the same spacing as a normal session.
func cue(key: StringName, interval:=.10) -> void:
	if not _active or _elapsed<float(_stamp.get(key,-1.)):
		return
	if not SOUNDS.has(key):
		push_error("Unknown journey sound: "+key)
		return
	_stamp[key]=_elapsed+interval
	var player: AudioStreamPlayer=$Details.get_child(_next)
	_next=(_next+1)%$Details.get_child_count()
	player.stream=SOUNDS[key][0]
	player.volume_db=SOUNDS[key][1]
	player.pitch_scale=[1.,1.043,.968,1.019,.992,1.06][_next] if key in [&"click",&"hover",&"page",&"step"] else 1.
	player.play()
	cue_played.emit(key)


## Terminate playback before releasing the audio driver in recordings and tests.
## The caller allows the mixer thread a final buffer before quitting.
func finish_playback() -> void:
	_active=false
	for branch: Node in [$Tracks,$Details]:
		for player: AudioStreamPlayer in branch.get_children():
			player.stop()
	_state.clear()
	_world=null
	_read.clear()


## The mixer is an overlay. It does not change playback or world time.
func toggle_mixer() -> void:
	if not _flow.changing:
		$Mixer.visible=not $Mixer.visible


func _mix_visibility() -> void:
	# Escape should dismiss only the mixer, even over a nested journal.
	if $Mixer.visible:
		for page: Control in _read:
			if is_instance_valid(page) and page.is_processing_input():
				_blocked.append(page)
				page.set_process_input(false)
	else:
		for page: Control in _blocked:
			if is_instance_valid(page):
				page.set_process_input(true)
		_blocked.clear()
	cue(&"page" if $Mixer.visible else &"shut")


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode==KEY_F10 or ($Mixer.visible and event.keycode==KEY_ESCAPE):
		toggle_mixer()
		get_viewport().set_input_as_handled()
	elif $Mixer.visible and event.keycode not in [KEY_TAB,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_SPACE,KEY_ENTER]:
		get_viewport().set_input_as_handled()


## Combat always opens on the first phrase. Map and interior cues pick up
## where they faded, and a report plays exactly one outcome before resting.
func _scene_changed() -> void:
	if not _active:
		return
	var stage:=get_tree().current_scene
	if stage==null:
		return
	$Mixer.hide()
	_path=stage.scene_file_path
	_read.clear()
	_chapter=""
	_book_time=0.
	_end_in=0.
	_state={}
	match _path:
		JourneyDirector.MAP:
			for key: String in ["Hall","Ledger","Logbook"]:
				_read.append(stage.get_node("Desk/"+key))
			_select(&"marches",&"breeze")
		JourneyDirector.CITY:
			_select(&"plaza",&"smithy")
		JourneyDirector.FIELD:
			_select(&"crossing",&"breeze")
		JourneyDirector.DUEL:
			_select(&"challenge",&"smithy")
		JourneyDirector.TRAINING:
			_select(&"courtyard",&"breeze")
		JourneyDirector.RELIEF,JourneyDirector.REPORT:
			var record:=_flow.relief if _path==JourneyDirector.RELIEF else _flow.trip.report
			var coda:=&"victory" if record.get("outcome")==Expedition.WIN else &"homeward"
			_select(coda,&"breeze")
			_end_in=_tracks[coda].stream.get_length()-.74
		_:
			_select(&"",&"")


func _select(music: StringName, air: StringName) -> void:
	if _score==music and _air==air:
		return
	_score=music
	_air=air
	for key: StringName in [music,air]:
		if key==&"":
			continue
		var player: AudioStreamPlayer=_tracks[key]
		if not player.playing:
			player.volume_db=-65.
			player.play(_resume.get(key,0.))
		elif key not in RETURNING:
			player.play()


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed+=delta
	if _path==JourneyDirector.MAP and not _flow.changing:
		_camp(delta)
	if _end_in>0.:
		_end_in-=delta
		if _end_in<=0.:
			_select(&"fireside",&"hearth")
	var speaking:=_voice.playing and not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Voice"))
	_duck=move_toward(_duck,1. if speaking else 0.,delta*(10. if speaking else 1.65))
	for key: StringName in _tracks:
		var desired:=key==_score or key==_air
		var gain: float=_amp[key]
		if not desired and gain<=0.:
			continue
		var player: AudioStreamPlayer=_tracks[key]
		var speed:=.98 if key in BEDS else 1.26
		if key in CODAS or _score in CODAS or key in [&"crossing",&"challenge"]:
			speed=5.9 if desired else 3.8
		gain=move_toward(gain,1. if desired else 0.,delta*speed)
		_amp[key]=gain
		if gain==0.:
			if key in RETURNING:
				_resume[key]=fposmod(player.get_playback_position(),player.stream.get_length())
			player.stop()
		else:
			player.volume_db=MIX[key]+linear_to_db(sin(gain*PI*.5))-_duck*6.5


## Opening a letter briefly should not replace the current music. Long reads,
## camping and the ledger use the same fireside cue without restarting it.
func _camp(delta: float) -> void:
	var chapter:=""
	for page: Control in _read:
		if is_instance_valid(page) and page.visible:
			chapter=String(page.name)
			if page.name==&"Hall":
				chapter+=str(page.tab)
			break
	if chapter!=_chapter:
		if _elapsed-_last_click>.115:
			cue(&"page" if chapter!="" else &"shut",.18)
		_chapter=chapter
	var p:=_clock.party() if _clock.connected else {}
	if not p.is_empty():
		_account(p)
	var resting: bool=chapter!="" or p.get("mode","")=="camp"
	_book_time=move_toward(_book_time,1. if resting else 0.,delta*(1.14 if resting else 2.5))
	if _book_time>=1.:
		_select(&"fireside",&"hearth")
	elif _book_time<=0.:
		_select(&"marches",&"breeze")


## Compare only the local account. Remote frames can replace whole dictionaries
## while a snapshot refresh or a reconnect must not replay historical rewards.
func _account(p: Dictionary) -> void:
	var co: Dictionary=p.company
	var b: Dictionary=co.band
	if _world!=_clock.world or _party_id!=p.id:
		_world=_clock.world
		_party_id=p.id
		_state={}
	if not _state.is_empty() and _state.mode==p.mode and _state.at==p.at and _state.goal==p.goal and _state.version==co.version and _state.gold==p.gold and _state.contract==p.contract:
		return
	var after:={"at":p.at,"mode":p.mode,"goal":p.goal,"gold":p.gold,"contract":p.contract,
		"version":co.version,"rank":b.rank,"count":b.joined.count(1),"saved":b.rescued,
		"seats":hash([b.line,b.posts]),"vocation":b.vocation,"phase":b.job.get("phase","")}
	var before:=_state
	_state=after
	if before.is_empty():
		return
	if before.rank<after.rank:
		cue(&"promote")
	elif after.count>before.count:
		cue(&"join")
	elif after.count<before.count or after.vocation!=before.vocation:
		cue(&"stamp")
	elif after.seats!=before.seats:
		cue(&"seat")
	elif after.saved>before.saved:
		cue(&"return")
	elif after.phase=="field" and before.phase!="field":
		cue(&"alert")
	elif before.gold!=after.gold:
		cue(&"funds",.24)
	elif before.contract!=after.contract:
		cue(&"stamp")
	elif after.mode=="march" and (before.mode!="march" or after.goal!=before.goal):
		cue(&"march",.32)
	elif before.mode=="march" and after.mode=="idle":
		cue(&"arrive" if after.at!="" else &"pin")
	elif before.version!=after.version:
		cue(&"stamp",.26)
