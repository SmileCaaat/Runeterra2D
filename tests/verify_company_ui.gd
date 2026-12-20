extends SceneTree

## Real keyboard and pointer events on the world map. No user save, special
## editor plugin or external host is involved.
var _errors: Array[String] = []
var _checks:=0
var _clock: CampaignClock
var _flow: JourneyDirector
var _desk: Control
var hall: Control
var w: OverlandWorld
var p: Dictionary
var _view: AtlasCamera
const F:=preload("res://scripts/adventure/campaign/roadside.gd")


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, reason: String) -> void:
	_checks+=1
	if not ok:
		_errors.append(reason)
		push_error(reason)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


## The view interpolates by delta. Give it simulated seconds, independent
## of rendering cadence on an uncapped headless runner.
func _settle() -> void:
	var limit:=create_timer(3.5)
	while _view.is_flying() and limit.time_left>0:
		await process_frame
	await create_timer(.21).timeout


func _key(code: Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)
		await process_frame


func _click(at: Vector2, button:=MOUSE_BUTTON_LEFT) -> void:
	var pointer:=InputEventMouseMotion.new()
	pointer.position=at
	pointer.global_position=at
	root.push_input(pointer,true)
	await process_frame
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=button
		e.position=at
		e.global_position=at
		e.pressed=down
		root.push_input(e,true)
		await process_frame


func _tap(path: String) -> void:
	var node: Button=_desk.get_node(path)
	_expect(node.is_visible_in_tree() and not node.disabled,"interactive "+path)
	await _click(node.get_global_rect().get_center())


func _walk() -> void:
	for i in 2700:
		if p.mode!="march":
			break
		w.advance()
	await _frames(5)


func _run() -> void:
	_clock=root.get_node("Campaign")
	_flow=root.get_node("GameFlow")
	change_scene_to_file(JourneyDirector.MAP)
	await scene_changed
	_desk=current_scene.get_node("Desk")
	_view=current_scene.get_node("Marches")
	hall=_desk.get_node("Hall")
	w=_clock.world
	p=_clock.party()
	var b: Dictionary=p.company.band
	var pins: AtlasSymbols=_desk.get_node("Symbols")
	await _frames(8)
	_expect(not hall.visible and F.nearby(p)<0,"map start")

	_expect(pins._pins.has(0),"visible shallow pin")
	if pins._pins.has(0):
		var center: Vector2=pins._pins[0].get_center()
		_expect(pins.pin_at(center)==0 and pins.site_at(center)=="","discrete map hit")
		await _click(center)
		_expect(hall.visible and hall.tab==3 and hall.picked==0 and p.mode=="idle","read roadside request")
		await _tap("Hall/Close")
	await _tap("Muster")
	_expect(hall.visible and hall.tab==0 and hall.picked==1,"nearest contact first")
	await _tap("Hall/Index/Row1")
	_expect(hall.picked==2,"pick supply contact")

	await _key(KEY_RIGHT)
	_expect(hall.first==6,"next sheet")
	await _key(KEY_LEFT)
	_expect(hall.first==0 and hall.picked==1,"return first sheet")
	await _tap("Hall/Recruit/Go")
	_expect(not hall.visible and p.mode=="march" and p.target=="wheat","travel to partner")
	await _walk()
	_expect(p.at=="wheat" and _desk.get_node("Inspect").visible,"settlement inspection")

	await _tap("Inspect/Find")
	_expect(hall.visible and hall.picked==1 and hall.tab==0,"recruit at village")
	await _tap("Hall/Recruit/Go")
	await _frames(4)
	_expect(p.gold==24 and b.joined[1] and hall.tab==1 and hall.picked==1,"hire debited once, focus new recruit")
	await _tap("Hall/Line/Slot3")
	await _frames(4)
	_expect(b.line[3]==1 and b.line[1]==0,"front and rear")

	await _key(KEY_1)
	_expect(hall.tab==0 and hall.picked==2 and _flow.trip.leader==&"garen","modal absorbs leader key")
	await _tap("Hall/Recruit/Go")
	await _frames(3)
	_expect(p.gold==14 and b.joined[2] and hall.picked==2,"second hire")
	await _tap("Hall/Line/Assign")
	await _frames(4)
	_expect(b.posts[1]==2 and not b.line.has(2),"assigned officer")
	await _tap("Hall/Line/Slot3")
	_expect(b.posts[1]==2 and b.line[3]==1 and hall._confirm>=0,"post and replacement require explicit consent")
	await _tap("Hall/Line/Slot3")
	await _frames(3)
	_expect(b.posts[1]==-1 and b.line[3]==2,"confirmed replacement vacates job")
	await _tap("Hall/Line/Reserve")
	await _frames(3)
	await _tap("Hall/Line/Assign")
	await _frames(3)
	await _tap("Hall/Line/Auto")
	await _frames(3)
	_expect(b.line[3]==1 and b.posts[1]==2,"rebuild line without taking staff")
	await _key(KEY_3)
	_expect(hall.tab==2 and hall.get_node("Camp/Advance").disabled,"show advancement")

	await _tap("Hall/Camp/Post1")
	_expect(hall.tab==1 and hall.picked==2,"look up serving officer")
	await _key(KEY_3)
	await _tap("Hall/Camp/Post0")
	_expect(hall.tab==0 and hall.picked==3,"find nearest available smith")
	await _key(KEY_N)
	_expect(hall.tab==3 and hall.picked==0,"nearest relief")
	await _tap("Hall/Field/Center")
	await _settle()
	_expect(not hall.visible and pins._pins.has(0),"locate first pin")
	if pins._pins.has(0):
		await _click(pins._pins[0].get_center(),MOUSE_BUTTON_RIGHT)
		_expect(p.mode=="march" and p.target=="" and p.goal==F.A.SITES[0].pos,"right click pin")
		await _walk()
		_expect(hall.visible and hall.tab==3 and hall.picked==0,"open only on deliberate arrival")

		_expect(not hall.get_node("Field/Combat").disabled,"can launch")
		var food: int=p.food
		await _tap("Hall/Field/Detour")
		await _frames(4)
		_expect(not hall.visible and b.job.get("phase","")=="return" and p.food==food-4,"detour")
		await _walk()
		_expect(b.job.is_empty() and b.rescued==1 and p.at=="wheat" and b.service[2]==1,"physically earned return")
	await _key(KEY_R)
	_expect(hall.visible and hall.tab==1,"reopen last party")
	await _key(KEY_N)
	_expect(hall.visible and hall.tab==3 and hall.rows.size()>1,"field shortcut from the roster")
	await _key(KEY_DOWN)
	var selected_pin: int=hall.picked
	await _key(KEY_N)
	_expect(hall.tab==3 and hall.picked==selected_pin and p.mode=="idle","opening the same page keeps the selection and does not move")
	await _key(KEY_3)
	await _tap("Hall/Camp/Books")
	_expect(not hall.visible and _desk.get_node("Ledger").visible,"access short contracts")
	await _key(KEY_ESCAPE)
	await _key(KEY_R)
	await _tap("Hall/Index/Row1")
	await _tap("Hall/Line/Fire")
	_expect(b.joined[1] and hall._confirm>=0,"confirm dismissal")
	await _key(KEY_ESCAPE)
	_expect(not hall.visible and not _desk.get_node("Logbook").visible and b.joined[1],"escape has no other side effects")

	await _key(KEY_R)
	await _key(KEY_5)
	_expect(hall.tab==4 and hall.get_node("Work/Select0").disabled,"career preview before a charter")
	await _key(KEY_ESCAPE)
	_expect(_clock.order("resolve",Vector2.ZERO,"wheat",0),"donate after escort")
	await _frames(3)
	await _key(KEY_R)
	await _key(KEY_3)
	await _tap("Hall/Camp/Advance")
	_expect(b.rank==0 and hall._confirm>=0,"confirm charter before spending")
	await _tap("Hall/Camp/Advance")
	await _frames(4)
	_expect(b.rank==1,"later rank")
	await _tap("Hall/Tab4")
	await _tap("Hall/Work/Select1")
	_expect(b.vocation<0 and hall._confirm>=0,"confirm specialization")
	await _tap("Hall/Work/Select1")
	await _frames(4)
	_expect(b.vocation==1 and hall.get_node("Work/Select0").disabled,"one-day lock")
	await _tap("Hall/Work/Guide1")
	_expect(hall.tab==3,"patrol target")
	await _key(KEY_5)
	await _tap("Hall/Work/Guide0")
	_expect(not hall.visible and _desk.get_node("Ledger").visible,"freight desk")
	await _key(KEY_ESCAPE)
	await _key(KEY_R)
	await _key(KEY_5)
	await _tap("Hall/Work/Guide2")
	_expect(not hall.visible and _desk.get_node("Inspect").visible,"postal clerk")
	print("COMPANY_UI checks=",_checks," errors=",_errors)
	await preload("res://tests/support/combat_teardown.gd").release(self,current_scene)
	quit(0 if _errors.is_empty() else 1)
