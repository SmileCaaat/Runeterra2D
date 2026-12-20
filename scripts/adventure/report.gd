extends Node3D

## This scene has no combat actors. The independent traveling rig displays the
## leader while the world keeps running and the result remains immutable.
@onready var _flow: JourneyDirector = get_node("/root/GameFlow")
@onready var _page: Control = $Ledger
var _shown := false


func _ready() -> void:
	var trip := _flow.trip
	if trip.encounter!=Expedition.GUARD or trip.report.is_empty():
		push_error("No resolved encounter to show")
		return
	var report := trip.report
	$Leader.present(trip.leader,Vector2(.12,1))
	var seconds := int(report.elapsed)
	$Ledger/Time.text = "城 门 试 炼      /      %02d:%02d" % [floori(seconds/60.),seconds%60]
	match report.outcome:
		Expedition.WIN:
			$Ledger/Title.text = "试炼胜利"
			$Ledger/Next.text = "回到交手处，向城门右侧的宝箱领取城徽。"
		Expedition.LOSS:
			$Ledger/Title.add_theme_color_override("font_color",AtlasArt.ALERT)
			$Ledger/Title.text = "试炼失利"
			$Ledger/Next.text = "回到广场安全点，可以重试或离城更换领队。"
		Expedition.DRAW:
			$Ledger/Title.text = "双方战平"
			$Ledger/Next.text = "双方同时倒下。回到安全点后可以重新挑战。"
	for who: String in ["friendly","enemy"]:
		var id: StringName = trip.leader if who=="friendly" else trip.rival
		var row := $Ledger.get_node(who)
		row.get_node("Name").text = CombatData.database().get_unit(id).display_name
		row.get_node("Portrait").texture = JourneyArt.portrait(id)
		row.get_node("Damage").text = str(roundi(report.damage[who]))
		row.get_node("Healing").text = str(roundi(report.healing[who]))
	$Ledger/Return.pressed.connect(_flow.return_to_city)
	$Ledger.draw.connect(_paint)
	_page.modulate.a=0.
	create_tween().tween_property(_page,"modulate:a",1.0,.38)
	_shown=true


func _paint() -> void:
	AtlasArt.field(_page,Rect2(Vector2.ZERO,_page.size))
	for y: float in [219,372,488]:
		_page.draw_line(Vector2(52,y),Vector2(720,y),AtlasArt.RULE,1.2,true)
	var success: bool = _flow.trip.report.outcome==Expedition.WIN
	if success:
		AtlasArt.icon(_page,3,Vector2(655,119),115)
	else:
		AtlasArt.icon(_page,7,Vector2(655,119),109)
	for who: String in ["friendly","enemy"]:
		var row: Control = _page.get_node(who)
		_page.draw_rect(Rect2(row.position+Vector2(54,1),Vector2(85,85)),AtlasArt.TEAL if who=="friendly" else AtlasArt.ALERT)
	AtlasArt.pennant(_page,Vector2(121,7),28.)


func _unhandled_key_input(event: InputEvent) -> void:
	if _shown and event.is_pressed() and not event.is_echo() and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		_flow.return_to_city()
