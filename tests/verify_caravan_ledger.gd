extends SceneTree

const Books := preload("res://scripts/adventure/campaign/company_books.gd")

## Use real viewport key and pointer dispatch. Scratch records are isolated
## from the user's journey. No public endpoint or stored identity is needed.
var _errors: Array[String] = []
var _checks:=0
var _clock: CampaignClock
var _flow: JourneyDirector
var _desk: Control
var _book: Control
var _view: AtlasCamera
var _w: OverlandWorld
var _p: Dictionary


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


func _run() -> void:
	_clock=root.get_node("Campaign")
	_flow=root.get_node("GameFlow")
	change_scene_to_file(JourneyDirector.MAP)
	await scene_changed
	_desk=current_scene.get_node("Desk")
	_book=_desk.get_node("Ledger")
	_view=current_scene.get_node("Marches")
	await _frames(6)
	_clock.set_process(false)
	_w=_clock.world
	_p=_clock.party()
	var symbols: AtlasSymbols=_desk.get_node("Symbols")
	await _tap("Accounts")
	_expect(_book.visible and _book.page==0 and _book.site=="wheat","on foot nearest settlement with no teleport")
	_expect(_book.get_node("Trade").visible==false and _book.get_node("Outfit/Hire0").disabled,"preview only while away")
	var focus:=_view.focus
	await _click(Vector2(1141,302),MOUSE_BUTTON_RIGHT)
	await _key(KEY_T)
	await _key(KEY_SPACE)
	_expect(_p.mode=="idle" and current_scene.name=="WorldMap" and _view.focus==focus,"ledger shields map follow, right-click and laboratory")
	await _key(KEY_2)
	_expect(_book.page==1 and _book.get_node("Trade/Buy").disabled,"regional market preview")
	var origin:=_p.pos as Vector2
	await _tap("Ledger/Trade/Travel")
	_expect(not _book.visible and _p.target=="wheat" and _p.pos==origin,"button emits a real route")
	await _finish_walk()
	_expect(_desk.get_node("Inspect").visible,"arrival opens correct location")
	await _tap("Inspect/OptionA")
	_expect(_p.fame==8 and _p.company.trust[0]==3,"local request")
	await _tap("Inspect/Trade")
	_expect(_book.visible and _book.page==1 and _book.goods==0,"inspect offers local export")
	await _tap("Ledger/Trade/Item4")
	_expect(_book.goods==4 and _book.get_node("Trade/Item4").chosen,"select native commodity row")
	await _tap("Ledger/Trade/Item0")
	await _stale_press()
	await _tap("Ledger/Trade/Buy")
	await _tap("Ledger/Trade/Buy")
	_expect(_p.company.crates.size()==2 and _p.gold>=10,"two local lots")
	await _tap("Ledger/Trade/Contracts")
	_expect(_book.page==2 and _book.edge==0 and _book.get_node("Houses/House0").chosen,"default road")
	await _tap("Ledger/Houses/Next")
	_expect(_book.edge!=0,"next link")
	await _tap("Ledger/Houses/Previous")
	await _tap("Ledger/Houses/Accept")
	_expect(_p.company.writ.dest=="glen","accept the displayed contract")
	await _key(KEY_B)
	_expect(not _book.visible,"shortcut closes, no key pass-through")
	_expect(_clock.order("move",Vector2.ZERO,"sunspire"),"send to city")
	await _finish_walk()
	for i in 500:
		if _w.events.has("sunspire"):
			break
		_w.advance()
	_desk.inspect("sunspire")
	await _frames(3)
	await _tap("Inspect/OptionA")
	await _frames(4)
	_expect(_w.council.jobs.has(0),"secondary started a real dispatch")
	if not _w.events.has("sunspire"):
		_w._issue("sunspire")
	await _frames(3)
	_expect(symbols._letters.has(0) and symbols._boxes.has("sunspire"),"letter and local case coexist at the capital")
	if symbols._letters.has(0):
		await _click(symbols._letters[0].get_center())
	else:
		await _key(KEY_H)
	_expect(_book.visible and _book.page==3 and _book.origin==0,"focus the letter at the indicated origin")
	await _tap("Ledger/Dispatches/A")
	_expect(_w.council.jobs[0].helpers==1 and _book.get_node("Dispatches/A").disabled,"one signature per company")
	# World time continues in the ledger. Let the funded road dispatch.
	for i in 375:
		_w.advance()
	await _frames(3)
	_expect(not _book.get_node("Dispatches/A").visible and _w.council.jobs[0].carrier<0,"moving stage hides choices")
	await _tap("Ledger/Dispatches/Travel")
	_expect(not _book.visible and _p.target=="glen","send to hearing")
	await _finish_walk()
	for i in 1000:
		if _w.council.jobs[0].stage==BorderAffairs.HEARING:
			break
		_w.advance()
	await _frames(4)
	await _key(KEY_H)
	_expect(_book.origin==0 and _book.get_node("Dispatches/A").caption.contains("公秤"),"specific choices")
	await _tap("Ledger/Dispatches/A")
	_expect(not _w.council.jobs.has(0) and not _book.get_node("Dispatches/A").visible,"resolved meeting cannot click through to another")
	_expect(_book.get_node("Dispatches")._reply[7]==0 and _book.get_node("Dispatches/Letters").visible,"reply preserved")
	await _tap("Ledger/Tabs/Page2")
	var pay: int=_p.company.writ.reward
	var prior: int=_p.gold
	await _tap("Ledger/Houses/Accept")
	_expect(_p.gold==prior+pay and _p.company.crates.size()==0 and _p.company.delivered==1,"turn in consignment")
	await _key(KEY_1)
	await _tap("Ledger/Outfit/Hire2")
	_expect(_p.company.staff[2]==8,"hire a factor")
	await _tap("Ledger/Outfit/Build0")
	_expect(Books.capacity(_p)==7,"wagon upgrade")
	await _key(KEY_5)
	_expect(_book.page==4 and _p.company.ledger.size()>=8 and _w.council.briefs.size()>=2,"different private and public accounts")
	await _key(KEY_ESCAPE)
	_expect(not _book.visible and not _desk.get_node("Logbook").visible,"Escape closes the active book only")
	await _key(KEY_M)
	await _key(KEY_TAB)
	await _settle()
	_expect(_view.politics and symbols._titles.size()==11 and not symbols._letters.is_empty(),"political map markers")
	for id: String in symbols._titles:
		_expect(symbols.site_at(symbols._titles[id].get_center())==id,"city names remain clickable "+id)
	await _tap("Dispatch")
	await _tap("Ledger/Dispatches/Letters")
	_expect(_book.get_node("Dispatches")._reply[7]==0,"reopen a previous conclusion")
	await _tap("Ledger/Close")
	_expect(not _book.visible,"close button")
	print("CARAVAN_LEDGER checks=",_checks," delivered=",_p.company.delivered," errors=",_errors)
	quit(0 if _errors.is_empty() else 1)


func _finish_walk() -> void:
	for i in 2800:
		if _p.mode!="march":
			break
		_w.advance()
	await _frames(5)


## Even in local play, releasing an order after someone purchased a crate
## must not silently accept the newer price.
func _stale_press() -> void:
	var buy: Button=_book.get_node("Trade/Buy")
	var pos:=buy.get_global_rect().get_center()
	var event:=InputEventMouseButton.new()
	event.position=pos
	event.global_position=pos
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	root.push_input(event,true)
	await _frames(2)
	Books.adjust_stock(_w,_w.sites.wheat,0,-1)
	_w.advance()
	await _frames(2)
	var up:=event.duplicate() as InputEventMouseButton
	up.pressed=false
	root.push_input(up,true)
	await _frames(2)
	_expect(_p.company.crates.is_empty() and _p.gold==32 and _p.last.contains("行情"),"old quote rejected after button down")
	Books.adjust_stock(_w,_w.sites.wheat,0,1)
	_w.advance()
	await _frames(2)
