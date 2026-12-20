extends SceneTree

## Strategy-only checks. The real city/duel and dual-peer journeys live in
## verify_adventure_loop.gd and support/shared_campaign_probe.gd.
const GEO := OverlandRoutes.TERRAIN
var w: OverlandWorld
var errors: Array[String] = []
var checks := 0
var route_steps := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, why: String) -> void:
	checks += 1
	if not condition:
		errors.append(why)
		push_error(why)


func _fresh() -> void:
	w = OverlandWorld.new()
	_check(w.start(true),"valid terrain bake")
	w.add_traveler(1,"守望旅团")
	w.add_traveler(2,"山鹰旅团")


func _run() -> void:
	_fresh()
	_geography()
	_orders()
	_provisions()
	_courier()
	_two_parties()
	_secondary("guild",1)
	_secondary("haven",-1)
	_long_run()
	print("CAMPAIGN checks=",checks," route_steps=",route_steps," errors=",errors)
	quit(0 if errors.is_empty() else 1)


func _geography() -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/adventure/marches.json"))
	_check(source==GEO.geography,"bake follows the current geography source")
	_check(w.sites.size()==63 and GEO.geography.realms.size()==11,"settlement and region count")
	var labels:={}
	var referenced:=0
	var entries: Dictionary=source.gazetteer
	for place: Dictionary in w.sites.values():
		var entry: Array=entries.get(place.id,[])
		_check(entry.size()==2 and not entry[1].strip_edges().is_empty(),"journal vignette for "+place.name)
		labels[place.name]=true
		if entry.size()==2 and not entry[0].is_empty():
			referenced+=1
	_check(labels.size()==w.sites.size() and entries.size()==labels.size() and referenced==56,"unique labels and seven original route stops")
	for r in source.realms.size():
		var seat: Dictionary=w.sites[w.seat(r)]
		_check(seat.realm==r and seat.name==source.realms[r][2],"map and incident seat for "+source.realms[r][0])
	_check(GEO.passages.size()==7 and not GEO.passages.has(PackedVector2Array()),"seven active sea crossings")
	_check(w.parties.size()==30 and w.events.size()==6,"host creates ambient traffic once")
	var client := OverlandWorld.new()
	_check(client.start(false) and client.parties.is_empty() and client.events.is_empty(),"no ambient duplicates on clients")
	var origin: Vector2 = w.parties[1].pos
	var crossed_sea := false
	for town: Dictionary in w.sites.values():
		# At the lowest angle the lens is south of focus. Test a half-cell
		# ray for every site against the same height bake used for picking.
		var near_clear:=true
		var baseline:=GEO.height_at(town.pos)
		for half_step in range(1,34):
			var t:=half_step*.5
			if GEO.height_at(town.pos+Vector2(0,t))>baseline+t*tan(deg_to_rad(38.)):
				near_clear=false
				break
		_check(near_clear,"foreground ridge does not hide "+town.name)
		var route := w.nav.path(origin,town.pos)
		_check(not route.is_empty() and route[0]==origin and route[-1]==town.pos,"land or sea route to "+town.name)
		_check(town.realm==GEO.realms[GEO.index(town.pos)],"regional seat on matching terrain "+town.name)
		var valid := true
		var before := origin
		for at: Vector2 in route:
			var gap := at-before
			valid = valid and gap.length()<=1.415 and w.nav.passable(at)
			if gap.x!=0 and gap.y!=0:
				valid = valid and w.nav.passable(Vector2(at.x,before.y)) and w.nav.passable(Vector2(before.x,at.y))
			if GEO.lanes[GEO.index(at)]:
				crossed_sea = true
			before = at
		route_steps += route.size()
		_check(valid,"no water, cliff or diagonal shortcuts on route to "+town.name)
	_check(crossed_sea,"islands require marked sea routes")
	for track: PackedVector2Array in GEO.passages:
		var valid := true
		for at: Vector2 in track:
			valid = valid and w.nav.passable(at) and GEO.lanes[GEO.index(at)]>0
		_check(valid,"marked shipping cells are traversable")


func _travel(id: int, site: String, max_ticks := 3600) -> void:
	_check(w.command(id,"move",Vector2.ZERO,site),"order "+site)
	for i in max_ticks:
		if w.parties[id].at==site:
			break
		w.advance()
	_check(w.parties[id].at==site and w.parties[id].pos==w.sites[site].pos,"arrival "+site)


func _orders() -> void:
	var p: Dictionary = w.parties[1]
	var anchor: Vector2 = p.pos
	_check(not w.command(-1,"camp") and not w.command(0,"stop") and not w.command(3,"visit"),"player ownership")
	_check(not w.command(1,"move",Vector2(NAN,3)) and not w.command(1,"move",Vector2.INF),"finite points only")
	_check(not w.command(1,"move",Vector2(900,170)) and not w.command(1,"move",Vector2(-215,0)),"off-board and ocean")
	_check(not w.command(1,"move",anchor,"fake") and not w.command(1,"teleport"),"reject unknown orders and sites")
	_check(not w.command(1,"buy",anchor,"wheat") and not w.command(1,"resolve",anchor,"wheat",0) and not w.command(1,"visit"),"actual presence required")
	_check(w.command(1,"move",anchor,"sunspire") and p.goal==w.sites.sunspire.pos,"host resolves destination")
	w.advance()
	var moved: Vector2 = p.pos
	_check(moved!=anchor and not w.command(1,"visit"),"walking is not arrival")
	_check(not w.command(1,"move",Vector2(-213,-110)) and p.target=="sunspire","rejected click retains old route")
	_check(w.command(1,"stop") and p.path.is_empty() and p.mode=="idle","stop mid-road")
	w.advance()
	_check(p.pos==moved,"no drift after stop")
	var free := anchor+Vector2(1,0)
	_check(w.command(1,"move",free),"free travel on open terrain")
	for i in 28:
		w.advance()
	_check(p.at=="" and p.pos==free and p.mode=="idle","free movement does not snap to a marker")
	_travel(1,"sunspire")
	_check(w.command(1,"visit") and not w.command(1,"visit"),"unique entry")
	_check(not w.command(1,"move",anchor) and not w.command(1,"buy",anchor,"sunspire"),"no outside orders from inside town")
	_check(w.command(1,"leave") and not w.command(1,"leave") and p.at=="sunspire","leave to the same site")


func _provisions() -> void:
	_fresh()
	_travel(1,"wheat")
	var p: Dictionary = w.parties[1]
	var place: Dictionary = w.sites.wheat
	var price := w.grain_price(place)
	var stock: int = place.stock
	var gold: int = p.gold
	var food: int = p.food
	_check(w.command(1,"buy",Vector2.ZERO,"wheat"),"buy at local market")
	_check(p.gold==gold-price and p.food==food+2 and place.stock==stock-2 and w.grain_price(place)>price,"shared stock changes price")
	p.food=19
	_check(not w.command(1,"buy",Vector2.ZERO,"wheat") and p.food==19 and place.stock==stock-2,"capacity check before spending")
	p.food=0
	_check(w.command(1,"camp"),"camp on land")
	for i in 159:
		w.advance()
	_check(p.food==0,"foraging takes world time")
	w.advance()
	_check(p.food==1 and w.command(1,"camp") and p.mode=="idle","strike camp")
	_travel(1,"pearl",6200)
	_check(p.food==0 and p.hunger<32,"hunger slows travel without stranding party")


func _courier() -> void:
	_fresh()
	_travel(1,"wheat")
	var p: Dictionary = w.parties[1]
	_check(w.command(1,"contract",Vector2.ZERO,"wheat") and not w.command(1,"contract",Vector2.ZERO,"wheat"),"one active commission")
	var destination: String = p.contract
	var gold: int = p.gold
	_travel(1,destination)
	_check(p.contract=="" and p.gold==gold+18 and p.fame==3,"delivery reward once")
	_check(w.command(1,"contract",Vector2.ZERO,destination),"new commission")
	var late: String = p.contract
	while w.tick<p.contract_until:
		w.advance()
	_check(p.contract=="" and p.gold==gold+18,"expired commission")
	_travel(1,late)
	_check(p.fame==3 and p.gold==gold+18,"no payment for a late letter")


func _cargo(phase: String) -> Dictionary:
	for p: Dictionary in w.parties.values():
		if p.has("cargo") and p.cargo.phase==phase and p.cargo.origin==w.sites.wheat.name:
			return p
	return {}


func _two_parties() -> void:
	_fresh()
	_travel(1,"wheat")
	_travel(2,"wheat")
	var first: Dictionary = w.parties[1]
	var second: Dictionary = w.parties[2]
	var revision: int = w.events.wheat.id
	var food: int = second.food
	first.food=0
	_check(not w.command(1,"resolve",Vector2.ZERO,"wheat") and first.fame==0 and w.events.wheat.id==revision,"insufficient aid does not consume case")
	first.food=6
	_check(not w.command(1,"resolve",Vector2.ZERO,"wheat",2),"invalid choice")
	_check(w.command(1,"resolve",Vector2.ZERO,"wheat",0) and first.food==3 and first.fame==8,"first party settles the case")
	_check(not w.command(2,"resolve",Vector2.ZERO,"wheat",0) and second.food==food and second.fame==0,"second party cannot claim it again")
	var caravan := _cargo("grain")
	_check(not caravan.is_empty() and caravan.target=="sunspire" and caravan.pos==w.sites.wheat.pos,"physical relief convoy")
	if caravan.is_empty():
		return
	_travel(2,"sunspire")
	_check(not w.events.has("sunspire") and caravan.pos.distance_to(w.sites.wheat.pos)>1,"no instant delivery")
	var before := 0
	var start := w.tick
	while w.parties.has(caravan.id) and w.tick-start<480:
		before=w.sites.sunspire.stock
		w.advance()
	_check(w.events.has("sunspire") and w.events.sunspire.phase=="grain" and w.events.sunspire.origin==w.sites.wheat.name,"arrival creates different local choices")
	_check(w.sites.sunspire.stock==mini(before+3,20) and not w.parties.has(caravan.id),"delivery applies once")
	_check(w.command(2,"resolve",Vector2.ZERO,"sunspire",0) and second.fame==6 and first.fame==8,"different party can finish the chain")
	_check(not w.events.has("sunspire") and w.parties.size()==30,"secondary choice cannot issue another convoy")


func _secondary(phase: String, choice: int) -> void:
	_fresh()
	if choice<0:
		var until: int = w.events.wheat.until
		while w.tick<until-1:
			w.advance()
		_check(w.events.has("wheat"),"active to the last tick")
		w.advance()
		_check(not w.events.has("wheat"),"expires without intervention")
	else:
		_travel(1,"wheat")
		_check(w.command(1,"resolve",Vector2.ZERO,"wheat",choice) and w.parties[1].fame<0,"profiteering branch")
	var wagon := _cargo(phase)
	_check(not wagon.is_empty(),"branch produces "+phase)
	if wagon.is_empty():
		return
	if choice==1:
		w._issue("sunspire")
	var prior: int = w.events.get("sunspire",{}).get("id",-1)
	for i in 600:
		if not w.parties.has(wagon.id):
			break
		w.advance()
	_check(not w.parties.has(wagon.id),"temporary convoy retired")
	_check(w.events.has("sunspire") and (w.events.sunspire.id==prior if prior>0 else w.events.sunspire.phase==phase),"respect local decision ownership")


func _long_run() -> void:
	_fresh()
	var ambient := {}
	var active := {}
	var visited := {}
	var off_road := false
	var sea := false
	var max_count := 0
	for p: Dictionary in w.parties.values():
		if p.id<0:
			ambient[p.id]=p.pos
	for i in OverlandWorld.DAY*10:
		w.advance()
		max_count=maxi(max_count,w.parties.size())
		if w.tick%20==0:
			for event: Dictionary in w.events.values():
				visited[w.sites[event.site].realm]=true
			for p: Dictionary in w.parties.values():
				if p.id>0:
					continue
				if not w.nav.passable(p.pos) or p.mode=="blocked":
					off_road=true
				if GEO.lanes[GEO.index(p.pos)]:
					sea=true
				if ambient.has(p.id) and p.pos.distance_to(ambient[p.id])>1:
					active[p.id]=true
		if w.tick%OverlandWorld.DAY==0:
			var markets := 0
			var safe := true
			for town: Dictionary in w.sites.values():
				if town.stock>=2:
					markets+=1
				if town.stock<0 or town.stock>20 or town.safety<0 or town.safety>100:
					safe=false
			_check(markets>=32 and markets<w.sites.size() and safe,"markets remain diverse and viable on day %d" % (w.tick/OverlandWorld.DAY))
			print("Day %d operating markets %d" % [w.tick/OverlandWorld.DAY,markets])
	_check(w.minute()==8*60+14400,"ten world days")
	_check(active.size()==28 and not off_road and sea,"all permanent traffic travels, including ferries")
	_check(visited.size()==11,"incidents reach every region")
	_check(w.news.size()<=20 and max_count<=46 and w.events.size()<=w.sites.size(),"finite event and party lifetimes")
