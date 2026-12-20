extends CombatHUD

## Display only. The encounter owns the living roster and outcome. The normal
## battle coordinator controls manual play with the same action gate as a duel.
const Art:=preload("res://scripts/ui/adventure/company_art.gd")
const F:=preload("res://scripts/adventure/campaign/roadside.gd")
const SLOTS: Array[StringName]=[&"q",&"w",&"e",&"r",&"t"]
var _battle: Node
var _trip: Expedition
var _redraw_in:=0.0
var _icons: StringName


func _ready() -> void:
	_battle=get_parent()
	_trip=get_node("/root/GameFlow").trip
	if _battle.allies.is_empty() or _battle.foes.is_empty():
		push_error("Missing field participants")
		set_process(false)
		return
	$Overlay/Shade.draw.connect(_paint)
	_team_heroes.assign(_battle.allies)
	for i in 5:
		var button: Button=$Overlay.get_node("Party%d"%i)
		button.visible=i<_team_heroes.size()
		if button.visible:
			var id: int=_battle.ids[i]
			button.tooltip_text="F%d  %s  ·  %s" % [i+1,Art.Profiles.title(id,_trip),_team_heroes[i].get_combat_unit_definition().display_name]
			button.accessibility_name=button.tooltip_text
			button.pressed.connect(select_hero.bind(i))
	select_hero(0)


func select_hero(index: int, announce:=true) -> void:
	if index>=0 and index<_team_heroes.size() and not _team_heroes[index].get("is_dead"):
		super(index,announce)


func select_next_hero() -> void:
	for step in range(1,_team_heroes.size()+1):
		var index:=(_selected_index+step)%_team_heroes.size()
		if not _team_heroes[index].get("is_dead"):
			select_hero(index)
			return


func _refresh_selection() -> void:
	var unit:=get_selected_hero().get_combat_unit_definition()
	if not unit:
		push_error("Missing selected field actor definition")
		return
	$Overlay/Shade.queue_redraw()
	if unit.id==_icons:
		return
	_icons=unit.id
	var db:=CombatData.database()
	for slot in SLOTS:
		var cell: Control=$Overlay/Skills.get_node(NodePath(slot))
		cell.get_node("Icon").texture=null
		cell.tooltip_text=""
		for skill_id: StringName in unit.skill_ids:
			var skill:=db.get_skill(skill_id)
			if not skill or skill.source_slot!=slot:
				continue
			var icon:=db.get_asset_profile(skill.icon_profile_id)
			if icon==null or icon.asset_type!="skill_icon" or not ResourceLoader.exists(icon.resource_file):
				push_error("Missing field skill art %s" % skill_id)
				return
			cell.get_node("Icon").texture=load(icon.resource_file)
			cell.tooltip_text=skill.display_name
			break


func _process(delta: float) -> void:
	$Overlay/Shade.queue_redraw()
	_redraw_in-=delta
	if _redraw_in>0:
		return
	_redraw_in=.064
	var hero:=get_selected_hero()
	if not hero:
		return
	$Overlay/Authority.caption="手动  ·  切回自动" if hero.is_player_controlled() else "自动  ·  手动接管"
	for slot in SLOTS:
		var cell: Control=$Overlay/Skills.get_node(NodePath(slot))
		var status: Dictionary=hero.call("get_skill_cooldown_state",slot)
		var remaining:=float(status.remaining)
		cell.get_node("Mask").visible=remaining>.05
		cell.get_node("Time").text=str(ceili(remaining)) if remaining>.05 else ""
	for i in _team_heroes.size():
		$Overlay.get_node("Party%d"%i).disabled=bool(_team_heroes[i].get("is_dead"))
	$Overlay/Shade.queue_redraw()


func _paint() -> void:
	var c: Control=$Overlay/Shade
	_markers(c)
	var elapsed:=int(_battle.elapsed)
	AtlasArt.band(c,Rect2(844,17,232,92),Art.LAGOON,15.)
	Art.centered(c,_battle.pin.name,960,54,196,24,Art.WHITE,true)
	Art.centered(c,"%02d:%02d" % [floori(elapsed/60.),elapsed%60],960,88,170,24,Art.HONEY)
	for i in _team_heroes.size():
		_panel(c,_team_heroes[i],$Overlay.get_node("Party%d"%i).get_rect(),i,true)
	for i in _battle.foes.size():
		var actor: Variant=_battle.foes[i]
		_panel(c,actor if is_instance_valid(actor) else null,Rect2(1735-159*i,32,152,84),i,false)
	for cell: Control in $Overlay/Skills.get_children():
		var pos: Vector2=$Overlay/Skills.position+cell.position
		var path:=JourneyArt.bevel(Rect2(pos-Vector2(4,5),Vector2(94,126)),11.)
		c.draw_colored_polygon(path,Color("132e42e8"))
		JourneyArt.rule(c,path,AtlasArt.GOLD,1.5)
	var id: int=_battle.ids[_selected_index]
	var info: String=Art.Profiles.title(id,_trip)
	info+="    ·    "+(Art.C.PEOPLE[id].name if id<2 else "借用"+get_selected_hero().get_combat_unit_definition().display_name+"招式")
	AtlasArt.write(c,info,Vector2(83,956),21,Art.WHITE,430,HORIZONTAL_ALIGNMENT_LEFT,false,3)


## Attach small team markers in projected X/Z space. The fixed F-keys let
## identical temporary meshes be distinguished even after the lines cross.
func _markers(c: Control) -> void:
	var camera:=c.get_viewport().get_camera_3d()
	var taken: Array[Rect2]=[]
	if not camera:
		return
	for friendly in [true,false]:
		var team: Array=_team_heroes if friendly else _battle.foes
		for i in team.size():
			if not is_instance_valid(team[i]):
				continue
			var actor: Node3D=team[i]
			var hp:=float(actor.get("current_health"))
			if hp<=0.0 or camera.is_position_behind(actor.global_position):
				continue
			var height:=1.38 if actor.is_in_group(&"monster_actor") else 2.48
			var screen:=camera.unproject_position(actor.global_position+Vector3.UP*height)
			var box:=Rect2(screen.x-29,screen.y-10,58,17)
			for j in taken.size():
				var free:=true
				for other in taken:
					if other.intersects(box):
						box.position.y=other.position.y-22
						free=false
						break
				if free:
					break
			if box.position.y<135 or box.end.y>914:
				continue
			taken.append(box)
			var color:=Color("79ffe5") if friendly else Color("ff8061")
			var ratio:=clampf(hp/maxf(1.,actor.get("max_health")),0.,1.)
			var at:=box.position
			c.draw_rect(Rect2(at+Vector2(0,4),Vector2(58,10)),Color("0d1a2aeb"))
			c.draw_rect(Rect2(at+Vector2(2,6),Vector2(54*ratio,6)),color)
			if friendly:
				c.draw_circle(at+Vector2(-5,9),12,Art.NAVY,true,-1,true)
				c.draw_arc(at+Vector2(-5,9),12,0.,TAU,20,Art.HONEY if i==_selected_index else color,1.6,true)
				Art.centered(c,str(i+1),at.x-5,at.y+15,20,16,Art.WHITE)


func _panel(c: Control, actor: Node, rect: Rect2, i: int, friendly: bool) -> void:
	var selected:=friendly and _selected_index==i
	var hovered: bool=friendly and $Overlay.get_node("Party%d"%i).is_hovered()
	var edge:=Art.HONEY if selected or hovered else (Color("4d958d") if friendly else Color("cd714a"))
	var path:=JourneyArt.bevel(rect,10.)
	c.draw_colored_polygon(path,Color("164756f5") if selected else Color("112938df"))
	JourneyArt.rule(c,path,edge,3.0 if selected else 1.4)
	var hp:=float(actor.get("current_health")) if is_instance_valid(actor) else 0.0
	var ratio:=clampf(hp/maxf(1.0,float(actor.get("max_health"))),0.,1.) if hp>0.0 else 0.0
	var at:=rect.position
	var tint:=Color.WHITE if hp>0 else Color("737e81")
	var caption: String
	if friendly:
		var id: int=_battle.ids[i]
		Art.face(c,at+Vector2(34,35),48,id,_trip,edge,tint)
		caption=Art.Profiles.title(id,_trip)
	else:
		var kit: String=_battle.pin.foes[i]
		Art.opponent(c,at+Vector2(34,35),48,kit,tint)
		caption=F.A.NAMES[kit]
	AtlasArt.write(c,caption,at+Vector2(67,30),18,Art.WHITE,82)
	var detail: String=("F%d  "%(i+1) if friendly else "")+(str(ceili(hp)) if hp>0 else "离场")
	AtlasArt.write(c,detail,at+Vector2(67,55),16,Art.MINT if friendly else Art.HONEY,82)
	c.draw_rect(Rect2(at+Vector2(10,67),Vector2(132,7)),Color("051926"))
	if ratio>0:
		c.draw_rect(Rect2(at+Vector2(10,67),Vector2(132*ratio,7)),Art.MINT if friendly else Color("ff8461"))
