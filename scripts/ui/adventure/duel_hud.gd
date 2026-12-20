extends CombatHUD

## A full-screen encounter reads only the registered pair. There is no training
## selector, equipment placeholder, proxy viewport or debug drawer here.
const SLOTS: Array[StringName] = [&"q",&"w",&"e",&"r",&"t"]
var _opponent: HeroInstance
var _elapsed := 0.0


func _ready() -> void:
	var actor := get_parent().get("leader") as HeroInstance
	_opponent = get_parent().get("guard") as HeroInstance
	if actor==null or _opponent==null:
		push_error("Duel HUD requires the encounter participants")
		set_process(false)
		return
	$Overlay/Shade.draw.connect(_paint_banners)
	_team_heroes.append(actor)
	select_hero(0)
	_show_hero($Overlay/Friendly,actor)
	_show_hero($Overlay/Enemy,_opponent)
	var unit := actor.get_combat_unit_definition()
	if unit==null:
		push_error("Duel HUD requires the leader's combat data")
		set_process(false)
		return
	var db := CombatData.database()
	for slot: StringName in SLOTS:
		var cell := $Overlay/Skills.get_node(NodePath(slot))
		for skill_id: StringName in unit.skill_ids:
			var skill := db.get_skill(skill_id)
			if skill==null or skill.source_slot!=slot:
				continue
			var profile := db.get_asset_profile(skill.icon_profile_id)
			if profile==null or profile.asset_type!="skill_icon" or not ResourceLoader.exists(profile.resource_file):
				push_error("Missing duel icon %s" % skill_id)
				return
			cell.get_node("Icon").texture=load(profile.resource_file)
			cell.tooltip_text=skill.display_name
			break


func _paint_banners() -> void:
	var canvas: Control = $Overlay/Shade
	for bar: Control in [$Overlay/Friendly,$Overlay/Enemy]:
		AtlasArt.field(canvas,bar.get_rect().grow(20.))
	AtlasArt.band(canvas,Rect2(886,23,148,103),AtlasArt.TEAL,12.)
	for cell: Control in $Overlay/Skills.get_children():
		var at: Vector2 = $Overlay/Skills.position+cell.position
		var strap:=JourneyArt.bevel(Rect2(at-Vector2(4,5),Vector2(94,126)),11.)
		canvas.draw_colored_polygon(strap,Color("153844e6"))
		JourneyArt.rule(canvas,strap,AtlasArt.GOLD,1.6)


func _show_hero(pane: Control, hero: HeroInstance) -> void:
	var data := hero.get_combat_unit_definition()
	if data==null:
		return
	pane.get_node("Portrait").texture=JourneyArt.portrait(data.id)
	pane.get_node("Name").text=data.display_name


func _process(delta: float) -> void:
	_elapsed -= delta
	if _elapsed>0:
		return
	_elapsed = .061
	var hero := get_selected_hero()
	if hero==null or not is_instance_valid(_opponent):
		return
	_hp($Overlay/Friendly,hero)
	_hp($Overlay/Enemy,_opponent)
	var seconds := int(get_parent().get("elapsed"))
	$Overlay/Timer.text="%02d:%02d" % [floori(seconds/60.),seconds%60]
	$Overlay/Authority.caption = "手动  ·  切回自动" if hero.is_player_controlled() else "自动  ·  手动接管"
	for slot: StringName in SLOTS:
		var cell := $Overlay/Skills.get_node(NodePath(slot))
		var status: Dictionary = hero.call("get_skill_cooldown_state",slot)
		var remaining := float(status.remaining)
		cell.get_node("Mask").visible = remaining>.05
		cell.get_node("Time").text = str(ceili(remaining)) if remaining>.05 else ""


func _hp(node: Control, actor: HeroInstance) -> void:
	var value := maxi(0,ceili(float(actor.get("current_health"))))
	var cap := ceili(float(actor.get("max_health")))
	node.get_node("Health").text = "%d / %d" % [value,cap]
	node.get_node("Track/Fill").anchor_right = clampf(float(actor.call("get_health_ratio")),0.,1.)
