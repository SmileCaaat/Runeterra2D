extends SceneTree

## Exercise the actual players and audio bus layout under the dummy driver.
## Never consult or overwrite personal sound settings in this fixture.
var errors: Array[String]=[]
var checks:=0
var heard: Array[StringName]=[]


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		errors.append(label)
		push_error(label)


func _run() -> void:
	var sound:=root.get_node("GameFlow/Sound")
	var prefs:=sound.get_node("Mixer")
	prefs._persist=false
	sound._active=true
	sound.cue_played.connect(func(key: StringName) -> void: heard.append(key))
	_expect(root.get_node("AwakeningCutIn/VoicePlayer").bus==&"Voice","independent voice")
	_expect(AudioServer.get_bus_effect(0,0) is AudioEffectHardLimiter,"output headroom")
	for key: StringName in prefs.BUS:
		_expect(AudioServer.get_bus_index(key)>=0,"bus "+key)
		var bar:=prefs.get_node(NodePath(key)) as HSlider
		var original:=bar.value
		bar.value=0
		_expect(AudioServer.is_bus_mute(AudioServer.get_bus_index(key)),"silence "+key)
		bar.value=original
		_expect(not AudioServer.is_bus_mute(AudioServer.get_bus_index(key)),"restore "+key)
	_expect(sound._tracks.size()==11 and sound.SOUNDS.size()==17,"complete sound bank")
	for key: StringName in sound.MIX:
		var source: AudioStreamPlayer=sound._tracks[key]
		var stream:=source.stream as AudioStreamOggVorbis
		_expect(stream.loop==(key not in sound.CODAS) and stream.get_length()>5.,key+" loop policy")
		_expect(source.bus==(&"Landscape" if key in sound.BEDS else &"Score"),key+" routing")
	for key: StringName in sound.SOUNDS:
		var stream: AudioStreamOggVorbis=sound.SOUNDS[key][0]
		_expect(not stream.loop and stream.get_length()>.07,"one shot "+key)
	change_scene_to_file(JourneyDirector.MAP)
	await scene_changed
	var clock: CampaignClock=root.get_node("Campaign")
	var p:=clock.party()
	var hall:=current_scene.get_node("Desk/Hall")
	for i in 7:
		await process_frame
	_expect(sound._score==&"marches" and sound._tracks.marches.playing,"first view")
	hall.open(0)
	sound.toggle_mixer()
	_expect(prefs.visible and not hall.is_processing_input(),"open mixer over roster")
	var esc:=InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	root.push_input(esc,true)
	await process_frame
	_expect(not prefs.visible and hall.visible and hall.is_processing_input(),"close only the mixer")
	hall.hide()
	sound.cue(&"click")
	sound.cue(&"click")
	_expect(heard.count(&"click")==1,"same-frame suppression")
	hall.open(0)
	sound._process(.22)
	_expect(sound._score==&"marches","quick read")
	sound._process(.82)
	sound._process(.94)
	_expect(sound._score==&"fireside" and sound._tracks.hearth.playing and not sound._tracks.marches.playing,"linger in camp")
	hall.hide()
	sound._process(.82)
	sound._process(.94)
	_expect(sound._score==&"marches" and not sound._tracks.fireside.playing,"resume")
	_expect(clock.order("move",Vector2.ZERO,"wheat"),"start trip")
	sound._process(.2)
	for i in 500:
		clock.world.advance()
		if p.mode=="idle":
			break
	sound._process(.2)
	_expect(heard.has(&"march") and heard.has(&"arrive"),"travel cues")
	var request:=OverlandWorld.Field.R.quote(clock.world,p,"recruit","wheat",1)
	_expect(not clock.order("recruit",Vector2.ZERO,"wheat",1,request.stamp+1),"refused hire")
	sound._process(.2)
	_expect(not heard.has(&"join"),"no phantom recruit")
	_expect(clock.order("recruit",Vector2.ZERO,"wheat",1,request.stamp),"confirmed hire")
	sound._process(.2)
	sound._process(.2)
	_expect(heard.count(&"join")==1,"exactly one signature")
	var old: Dictionary=sound._state
	sound._state={}
	sound._process(.2)
	_expect(old==sound._state and heard.count(&"join")==1,"snapshot silence")
	sound.finish_playback()
	await preload("res://tests/support/combat_teardown.gd").release(self,current_scene)
	print("JOURNEY_SOUND checks=",checks," errors=",errors)
	quit(int(not errors.is_empty()))
