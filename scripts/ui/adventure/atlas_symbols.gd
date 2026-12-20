class_name AtlasSymbols
extends Control

const F:=preload("res://scripts/adventure/campaign/roadside.gd")
const Art:=preload("res://scripts/ui/adventure/company_art.gd")
const GEO := OverlandRoutes.TERRAIN
const REGION_POS := [
	Vector2(-123,-34), Vector2(-94,-95), Vector2(22,-55), Vector2(31,4),
	Vector2(-47,78), Vector2(-138,76), Vector2(52,77), Vector2(142,-70),
	Vector2(132,27), Vector2(171,93), Vector2(-49,-38)
]
const TOWN_COLOR := Color("fff1cb")
const VILLAGE_COLOR := Color("ece8d4")
const ROAD := Color("ecd790")

@onready var view: AtlasCamera = $"../../Marches"
@onready var traffic: CampaignTraffic = $"../../Traffic"
@onready var clock: CampaignClock = get_node("/root/Campaign")
var selected := ""
var hovered := ""
var party_id := 0
var watched := 0
var _boxes := {}
var _titles := {}
var focus_pin:= -1
var _pins:={}
var _letters: Dictionary={}
var _stops: Dictionary={}
var _troops := {}
var _taken: Array[Rect2] = []
var _covered: Array[Rect2] = []
@onready var _windows: Array[Control] = [
	$"../Inspect", $"../Journal", $"../Companions", $"../Notice", $"../Online", $"../Miniature", $"../Flagbook", $"../Dispatch", $"../Muster", $"../Roads"
]
var _details := false
var _local: Dictionary


## Site and party labels use the same hit geometry as the visible frame.
func site_at(screen: Vector2) -> String:
	for key: String in _boxes:
		if _boxes[key].has_point(screen):
			return key
	for key: String in _titles:
		if _titles[key].has_point(screen):
			return key
	return ""


## A sealed letter belongs to an origin, even if a local incident or a
## second caravan has reached the same destination.
func letter_at(screen: Vector2) -> int:
	for home: int in _letters:
		if _letters[home].has_point(screen):
			return home
	return -1


## The diamond and its native hit area move together when map lettering
## would cover the underlying world point. The host always uses the pin ID.
func pin_at(screen: Vector2) -> int:
	for i: int in _pins:
		if _pins[i].has_point(screen):
			return i
	return -1


func _relief() -> void:
	if view.distance>142. and not _details:
		return
	for i in F.A.SITES.size():
		var pin: Dictionary=F.A.SITES[i]
		var anchor:=GEO.surface(pin.pos,.11)
		if view.lens.is_position_behind(anchor):
			continue
		var base:=view.lens.unproject_position(anchor)
		if not _inside(base):
			continue
		var priority: bool=i==focus_pin or _local.company.band.job.get("index",-1)==i
		var local: bool=pin.pos.distance_to(_local.pos)<3.
		var options: Array[Vector2]=[Vector2(0,-34),Vector2(38,-31),Vector2(-38,-32),Vector2(0,30)]
		if local:
			options=[Vector2(59,-35),Vector2(-59,-35),Vector2(60,14)]
		if priority:
			options.append_array([Vector2(0,-85),Vector2(79,-10),Vector2(-79,-10)])
		for offset in options:
			var mark:=base+offset
			var rect:=Rect2(mark-Vector2.ONE*23,Vector2.ONE*46)
			if _obscured(rect) or _blocked(rect):
				continue
			_pins[i]=rect
			_taken.append(rect)
			var active: bool=_local.company.band.cooldowns[i]<=clock.world.tick
			var shade:=Color("ab4228") if active else Color("51666a")
			var hover:=rect.has_point(get_viewport().get_mouse_position())
			var edge:=Art.HONEY if priority or hover else Art.WHITE
			draw_line(base,mark,Color("122634e0"),4.,true)
			draw_line(base,mark,edge,1.5,true)
			draw_circle(base,4.,edge,true,-1,true)
			if priority or hover:
				draw_arc(mark,26.,0.,TAU,24,Art.HONEY,2.3,true)
			JourneyArt.lozenge(self,mark,23,25,Art.NAVY)
			JourneyArt.lozenge(self,mark,20,22,edge)
			JourneyArt.lozenge(self,mark,17,19,shade)
			if pin.foes[0]=="crab":
				for side in [-1.,1.]:
					draw_arc(mark+Vector2(side*7,-4),3.,-.57,4.,10,edge,2.,true)
					for row in 2:
						draw_line(mark+Vector2(side*2,row*4),mark+Vector2(side*8,row*4+2),edge,1.7,true)
				draw_circle(mark,5.,edge,true,-1,true)
			else:
				for side in [-1.,1.]:
					var tilt:=Vector2(side,-1)
					draw_line(mark-tilt*8.,mark+tilt*8.,edge,2.7,true)
					draw_line(mark-tilt*4.-Vector2(side,1)*2.9,mark-tilt*4.+Vector2(side,1)*2.9,edge,2.,true)
			break


func _blocked(rect: Rect2) -> bool:
	for box in _taken:
		if box.intersects(rect):
			return true
	for box: Rect2 in _boxes.values():
		if box.intersects(rect):
			return true
	return false


func party_at(screen: Vector2) -> int:
	for id: int in _troops:
		if _troops[id].has_point(screen):
			return id
	return 0


func _draw() -> void:
	_pins.clear()
	_letters.clear()
	_stops.clear()
	_boxes.clear()
	_titles.clear()
	_troops.clear()
	_taken.clear()
	if not clock.connected:
		return
	var world := clock.world
	for home: int in world.council.jobs:
		var stop:=BorderAffairs.station(world.council.jobs[home])
		if not _stops.has(stop):
			_stops[stop]=[]
		_stops[stop].append(home)
	_local = clock.party()
	if _local.is_empty():
		return
	# Map labels must not peek out as isolated glyphs around the book and HUD.
	_covered.assign([Rect2(0,0,size.x,101),Rect2(18,920,516,160)])
	for window: Control in _windows:
		if window.visible:
			_covered.append(window.get_rect().grow(20. if window.name==&"Notice" else 4.))
	_details = Input.is_key_pressed(KEY_ALT)
	if view.distance>116 or _details:
		_shipping()
	if _local.mode=="march":
		_route(_local)
	if view.atlas>.34:
		if view.atlas>.84:
			if view.politics:
				_agreements()
			_wind_rose()
			_travelers()
		_regions()
		if view.atlas>.84:
			_player(_local)
			return
	if not selected.is_empty() and world.sites.has(selected):
		_settlement(world.sites[selected],true)
	for site: Dictionary in world.sites.values():
		if site.id==selected:
			continue
		if site.kind in ["city","port"] or world.events.has(site.id) or _stops.has(site.id) or site.id in [_local.target,_local.contract,_local.at,_local.company.writ.get("dest","")]:
			_settlement(site,true)
	for site: Dictionary in world.sites.values():
		if not _boxes.has(site.id) and (view.distance<110 or _details):
			_settlement(site,false)
	_relief()
	if view.atlas<.45:
		for p: Dictionary in world.parties.values():
			if p.id!=clock.local_id and not p.get("inside",false) and traffic.represented(p.id):
				_party(p)
	_player(_local)


## Distant company marks use the same public positions as the moving pieces.
## The lettered register is still available for parties sharing a single tile.
func _travelers() -> void:
	for p: Dictionary in clock.world.parties.values():
		if p.id<=0 or p.id==clock.local_id or p.inside:
			continue
		var anchor:=traffic.position_for(p.id)
		if view.lens.is_position_behind(anchor):
			continue
		var point:=view.lens.unproject_position(anchor)
		var water: Color=AtlasArt.SILKS[p.flag%AtlasArt.SILKS.size()].lightened(.38)
		draw_circle(point,4.8,AtlasArt.INK,true,-1,true)
		draw_circle(point,3.2,water,true,-1,true)


func _shipping() -> void:
	for lane: PackedVector2Array in GEO.passages:
		for i in range(0,lane.size(),3):
			var pt := lane[i]
			var point := Vector3(pt.x,.18,pt.y)
			if view.lens.is_position_behind(point):
				continue
			var screen := view.lens.unproject_position(point)
			draw_circle(screen,1.62,Color("bbe0d5b4"),true,-1,true)


func _regions() -> void:
	var factor := smoothstep(.33,.73,view.atlas)
	for index in REGION_POS.size():
		var point: Vector2 = REGION_POS[index]
		var origin := view.lens.unproject_position(GEO.surface(point,.5))
		var title := String(GEO.geography.realms[index][0])
		if index == 3:
			title="皮城与祖安"
		var fs := 32 if index in [0,1,2,4,7] else 23
		var step := fs*(1.6 if index in [0,1,2,4,7] else 1.13)
		var start := origin.x-(title.length()-1)*step*.5
		var seat:=clock.world.seat(index)
		var paper:=AtlasArt.GOLD if seat==hovered or seat==selected else AtlasArt.LIGHT
		for i in title.length():
			var a := i/float(maxi(1,title.length()-1))
			var spot := Vector2(start+step*i-fs*.75,origin.y+(a-.5)*(a-.5)*fs*.63)
			AtlasArt.write(self,title.substr(i,1),spot,fs,Color(paper,factor),fs*1.5,HORIZONTAL_ALIGNMENT_CENTER,true,5)
		var shade := Color(GEO.geography.realms[index][1])
		var crest := origin-Vector2(0,fs+19)
		AtlasArt.shield(self,crest,13.8,shade,index)
		if view.atlas>.84:
			_titles[seat]=Rect2(Vector2(start-fs*.6,crest.y-18),Vector2((title.length()-1)*step+fs*1.2,fs+50))
			_region_alerts(index,crest)


## Flags belong to the region's crest on the full chart. Each one targets a
## specific settlement and keeps the same inspect/march semantics as a name.
func _region_alerts(region: int, crest: Vector2) -> void:
	var count := 0
	for key: String in clock.world.events:
		if clock.world.sites[key].realm!=region:
			continue
		var spot := crest+Vector2(32+count*31,0)
		_alert(spot,hovered==key or selected==key)
		var rect := Rect2(spot-Vector2(15,16),Vector2(30,32))
		_boxes[key]=rect
		count+=1
	for id: String in _stops:
		if clock.world.sites[id].realm!=region:
			continue
		for home: int in _stops[id]:
			var stamp:=crest-Vector2(34+_region_count(region)*31,0)
			_letter(stamp,home)


func _region_count(region: int) -> int:
	var count:=0
	for origin: int in _letters:
		var e: Dictionary=clock.world.council.jobs[origin]
		if clock.world.sites[BorderAffairs.station(e)].realm==region:
			count+=1
	return count


func _letter(spot: Vector2, home: int) -> void:
	var mark:=Rect2(spot-Vector2(15,14),Vector2(30,28))
	if _obscured(mark):
		return
	_letters[home]=mark
	var row: Dictionary=clock.world.council.jobs[home]
	var paper: Color=AtlasArt.LIGHT if row.stage!=BorderAffairs.MOVING else Color("d1ebe2")
	var line: Color=AtlasArt.ALERT if row.stage==BorderAffairs.HEARING else AtlasArt.TEAL
	var box:=mark.grow_individual(-3,-5,-3,-5)
	draw_rect(box.grow(2.),AtlasArt.INK)
	draw_rect(box,paper)
	draw_line(box.position,spot+Vector2(0,2),line,2.,true)
	draw_line(box.position+Vector2(box.size.x,0),spot+Vector2(0,2),line,2.,true)
	draw_circle(spot+Vector2(0,2),4.,line,true,-1,true)
	if mark.has_point(get_local_mouse_position()):
		draw_rect(box.grow(2.),AtlasArt.GOLD,false,2.)


## Compact lines on the political overview show relationships only. The
## pathfinder still uses terrain and ports. Hover a house to inspect its links.
func _agreements() -> void:
	var focus: int=GEO.realms[GEO.index(_local.pos)]
	for site: String in [selected,hovered]:
		if clock.world.sites.has(site):
			focus=clock.world.sites[site].realm
	for i in TradeCharter.LINKS.size():
		var edge: Array=TradeCharter.LINKS[i]
		if not _details and edge[0]!=focus and edge[1]!=focus:
			continue
		var a:=view.lens.unproject_position(GEO.surface(REGION_POS[edge[0]],.5))
		var z:=view.lens.unproject_position(GEO.surface(REGION_POS[edge[1]],.5))
		var dir:=a.direction_to(z)
		# Pull near-horizontal chords above regional lettering.
		var lift:=Vector2.UP*(44.*smoothstep(.68,.98,absf(dir.x)))
		var tips:=minf(66.,a.distance_to(z)*.24)
		a+=dir*tips+lift
		z+=lift-dir*tips
		var score: int=clock.world.council.ties[i]
		var ink: Color=[Color("ff8862"),Color("ffdf92"),Color("83ffdb")][TradeCharter.tier(score)+1]
		draw_dashed_line(a,z,Color("102b3b91"),5.,10.,true,true)
		draw_dashed_line(a,z,ink,2.,10.,true,true)
		var center:=a.lerp(z,.5)
		if not _details:
			draw_circle(center,15.,Color("16353fe0"),true,-1,true)
			AtlasArt.write(self,"%+d"%score,center+Vector2(-20,5),14,ink,40,HORIZONTAL_ALIGNMENT_CENTER)


func _alert(spot: Vector2, hot: bool) -> void:
	draw_circle(spot,12.,Color("983821") if hot else Color("572117"),true,-1,true)
	draw_arc(spot,12.,0,TAU,36,AtlasArt.LIGHT if hot else AtlasArt.GOLD,1.65,true)
	AtlasArt.write(self,"!",spot+Vector2(-12,7),18,AtlasArt.LIGHT,24,HORIZONTAL_ALIGNMENT_CENTER)


func _wind_rose() -> void:
	var rose := view.lens.unproject_position(Vector3(-244,0,-57))
	var ink := Color("e1cc99bf")
	var shadow := Color("182c30ad")
	for r: float in [39.,50.,54.]:
		draw_arc(rose,r,0,TAU,88,ink,1.08,true)
	for k in 48:
		var d := Vector2.UP.rotated(k*TAU/48.)
		draw_line(rose+d*50.,rose+d*(41. if k%3==0 else 45.),ink,1.,true)
	for i in 8:
		var d := Vector2.UP.rotated(i*TAU/8.)
		var tip := rose+d*(69. if i%2==0 else 37.)
		var side := d.orthogonal()*7.55
		draw_colored_polygon(PackedVector2Array([rose,tip,rose+side]),ink)
		draw_colored_polygon(PackedVector2Array([rose,tip,rose-side]),shadow)
		draw_line(tip,rose-side,ink,1.2,true)
	draw_circle(rose,6.,ink,true,-1,true)
	draw_circle(rose,3.,shadow,true,-1,true)
	AtlasArt.write(self,"北",rose+Vector2(-19,-76),20,ink,38,HORIZONTAL_ALIGNMENT_CENTER,true)


func _inside(point: Vector2) -> bool:
	return Rect2(Vector2(-39,4),size+Vector2(78,-4)).has_point(point)


func _obscured(bounds: Rect2) -> bool:
	if not Rect2(Vector2.ZERO,size).encloses(bounds):
		return true
	for blocked in _covered:
		if bounds.intersects(blocked):
			return true
	return false


func _settlement(site: Dictionary, important: bool) -> void:
	var point := GEO.surface(site.pos,.23)
	if view.lens.is_position_behind(point):
		return
	var center := view.lens.unproject_position(point)
	if not _inside(center):
		return
	var id: String = site.id
	var capital: bool = site.kind=="city"
	var urgent := clock.world.events.has(id)
	var focus: bool = id==selected or id==hovered
	var target: bool = id in [_local.target,_local.contract,_local.at,_local.company.writ.get("dest","")]
	var fs := 27 if capital else (21 if important else 19)
	var ink := TOWN_COLOR if important else VILLAGE_COLOR
	var span := clampf(66./view.distance,.45,2.)
	var lift := (53.0 if capital else 29.0)*span+fs*.61
	var width := maxf(fs*site.name.length()+15.,70.)
	var pos := center+Vector2(-width*.5,lift)
	var bounds := Rect2(pos-Vector2(0,fs),Vector2(width,fs+9))
	var hit := (47. if capital else 28.) * span
	var silhouette:=Rect2(center-Vector2(hit,hit*1.7),Vector2(hit*2,hit*2.4))
	var letters: Array=_stops.get(id,[])
	if _obscured(bounds.grow_individual(21.,3.,(20. if urgent else 3.)+letters.size()*29.,3.)):
		_boxes[id]=silhouette
		return
	if not focus and not target:
		for other: Rect2 in _taken:
			if bounds.intersects(other):
				if important:
					_boxes[id] = Rect2(center-Vector2(12,12),Vector2(24,24))
					draw_circle(center,5.0,AtlasArt.GOLD)
				return
	if capital or site.kind in ["fort","port"]:
		var region: int = site.realm
		var tint := Color(GEO.geography.realms[region][1])
		AtlasArt.shield(self,pos-Vector2(10,fs*.46),fs*.409,tint,region)
	if urgent:
		var seal := Vector2(bounds.end.x+6,bounds.get_center().y-3)
		_alert(seal,focus)
		bounds = bounds.expand(seal+Vector2(12,0))
	for home: int in letters:
		var stamp:=Vector2(bounds.end.x+17.,bounds.get_center().y-2.)
		_letter(stamp,home)
		bounds=bounds.expand(stamp+Vector2(12,0))
	if focus or target:
		ink = Color("ffda75")
		draw_line(pos+Vector2(4,7),pos+Vector2(width-4,7),ink,1.5,true)
	AtlasArt.write(self,site.name,pos,fs,ink,width,HORIZONTAL_ALIGNMENT_CENTER,capital,5)
	_boxes[id] = bounds.grow(7).merge(silhouette)
	_taken.append(bounds.grow(9))


func _route(p: Dictionary) -> void:
	var prev := traffic.position_for(p.id)
	var valid := not view.lens.is_position_behind(prev)
	var previous := view.lens.unproject_position(prev) if valid else Vector2.ZERO
	for i in range(p.step,p.path.size()):
		var point := GEO.surface(p.path[i],.16)
		if view.lens.is_position_behind(point):
			valid=false
			continue
		var spot := view.lens.unproject_position(point)
		if not valid:
			previous=spot
			valid=true
			continue
		draw_line(previous,spot,Color("362512b5"),4.7,true)
		draw_line(previous,spot,ROAD,2.1,true)
		if i%3==0 and view.distance<115:
			draw_circle(spot,3.1,AtlasArt.LIGHT,true,-1,true)
		previous = spot
	if not valid:
		return
	draw_arc(previous,12,0,TAU,32,ROAD,2.0,true)
	JourneyArt.lozenge(self,previous,5,6,AtlasArt.GOLD)


func _player(p: Dictionary) -> void:
	if p.inside:
		return
	var pivot := traffic.position_for(p.id)
	if view.lens.is_position_behind(pivot):
		return
	var center := view.lens.unproject_position(pivot)
	if not _inside(center):
		return
	var lift := clampf(79.*maxf(1.,43./view.distance),72.,142.)
	var marker := center-Vector2(0,lift if view.distance<115 else 28.)
	if view.atlas>.34:
		marker = center
	else:
		if p.at=="":
			var r := (36. if p.mode=="camp" else 24.)*clampf(80./view.distance,.84,1.5)
			draw_set_transform(center,0.,Vector2(1,.61))
			draw_arc(Vector2.ZERO,r,.06*PI,.94*PI,40,Color("221a12"),5.5,true)
			draw_arc(Vector2.ZERO,r,.06*PI,.94*PI,40,AtlasArt.LIGHT,2.75,true)
			draw_set_transform(Vector2.ZERO)
		else:
			var town: Dictionary=clock.world.sites[p.at]
			var high:=5.4 if town.kind=="city" else (3.3 if town.kind in ["fort","port"] else 1.78)
			var peak:=GEO.surface(town.pos,high)
			if not view.lens.is_position_behind(peak):
				marker.y=minf(marker.y,view.lens.unproject_position(peak).y-39.)
		var label := p.name as String
		if traffic.companions(p.id)>0:
			label+="  +%d 团" % traffic.companions(p.id)
		if p.mode=="camp":
			label+=" · 扎营"
		if marker.y<140 and center.y>=144:
			marker.y=140
		var label_width:=get_theme_default_font().get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		if _obscured(Rect2(marker-Vector2(label_width*.5+5.,36.),Vector2(label_width+10.,51.))):
			return
		AtlasArt.write(self,label,marker-Vector2(130,13),20,AtlasArt.LIGHT,260,HORIZONTAL_ALIGNMENT_CENTER,false,5)
	AtlasArt.company_flag(self,marker+Vector2(0,6),15.,p.flag)
	_troops[p.id] = Rect2(center-Vector2(26,51),Vector2(52,76))


func _party(p: Dictionary) -> void:
	var pivot := traffic.position_for(p.id)
	if view.lens.is_position_behind(pivot):
		return
	var center := view.lens.unproject_position(pivot)
	if not _inside(center):
		return
	var mark := center-Vector2(0,59 if p.id>0 else 37)
	var color := Color("c69d57")
	if p.kind=="raider":
		color=Color("ef7553")
	elif p.kind=="patrol":
		color=Color("9fc1e3")
	elif p.id>0:
		color=AtlasArt.SILKS[p.flag%AtlasArt.SILKS.size()].lightened(.39)
	_troops[p.id] = Rect2(center-Vector2(16,44),Vector2(32,58))
	var owner := traffic.position_for(_local.id)
	if not view.lens.is_position_behind(owner) and center.distance_to(view.lens.unproject_position(owner))<61:
		return
	if p.has("cargo"):
		color = Color("ffe397")
	if watched==p.id:
		AtlasArt.company_flag(self,mark+Vector2(0,9),13.,p.flag)
		mark.y-=12.
	if _details or party_id==p.id or p.id>0 or p.has("cargo"):
		var title: String = p.name
		if traffic.companions(p.id)>0:
			title+="  +%d 团" % traffic.companions(p.id)
		var width := get_theme_default_font().get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+8.
		var flag_pad:=24. if p.id>0 and watched!=p.id and view.distance<118 else 0.
		var rect := Rect2(mark-Vector2(width*.5+flag_pad,29),Vector2(width+flag_pad,25))
		var free := true
		if party_id!=p.id and p.id!=watched:
			for used: Rect2 in _taken:
				if used.intersects(rect):
					free=false
					break
		if free and not _obscured(rect):
			if flag_pad>0.:
				AtlasArt.company_flag(self,rect.position+Vector2(11.,11.),10.,p.flag)
			AtlasArt.write(self,title,mark-Vector2(width*.5,9),17,color.lightened(.36),width,HORIZONTAL_ALIGNMENT_CENTER,false,4)
			_taken.append(rect)
	if view.distance>118 or p.id>0:
		mark = center
	JourneyArt.lozenge(self,mark,5.4,6.6,AtlasArt.INK)
	JourneyArt.lozenge(self,mark,3.6,4.8,color)
