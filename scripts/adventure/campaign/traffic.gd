class_name CampaignTraffic
extends Node3D

## Miniatures only exist on the client. The server moves one point per party,
## regardless of whether a rider, baggage train, camp or ship is shown.
const TYPES := {
	"player": preload("res://assets/stages/marches/company.glb"),
	"merchant": preload("res://assets/stages/marches/caravan.glb"),
	"patrol": preload("res://assets/stages/marches/riders.glb"),
	"raider": preload("res://assets/stages/marches/riders.glb"),
	"ship": preload("res://assets/stages/marches/ship.glb"),
	"camp": preload("res://assets/stages/marches/camp.glb"),
	"supply": preload("res://assets/stages/marches/supply.glb"),
}
const TERRAIN := OverlandRoutes.TERRAIN
var _models := {}
var _carts := {}
var _combined := {}
var _hidden := {}
var _roofs := {}


## A merchant entering a miniature disappears behind its walls. Precompute
## these presentation cells once instead of testing every pair each frame.
func _ready() -> void:
	for site: Array in TERRAIN.geography.sites:
		var radius:=2.93 if site[2]=="city" else (1.97 if site[2] in ["port","fort"] else 1.41)
		var center:=Vector2(site[4],site[5])
		for dx in range(-3,4):
			for dz in range(-3,4):
				if dx*dx+dz*dz<=radius*radius:
					_roofs[TERRAIN.index(center+Vector2(dx,dz))]=true


## Drop interpolation history when switching to a different world.
func clear_views() -> void:
	for models: Dictionary in [_models,_carts]:
		for model: Node3D in models.values():
			model.queue_free()
		models.clear()


func _release(models: Dictionary, id: int) -> void:
	if models.has(id):
		models[id].queue_free()
		models.erase(id)


func _make(type: String, view: AtlasCamera, origin: Vector3, heading: float) -> Node3D:
	var model: Node3D = TYPES[type].instantiate()
	model.set_meta(&"view",type)
	model.get_node("Miniature").material_override = view.get_node("Sites/Settlements").material_override
	add_child(model)
	model.position = origin
	model.rotation.y = heading
	return model


## Interpolate authoritative steps for display. Disconnects and city visits
## remove the view without erasing the actual party or stopping the clock.
func sync(world: OverlandWorld, view: AtlasCamera, delta: float, local_id: int, watched: int) -> void:
	for id: int in _models.keys():
		if not world.parties.has(id) or world.parties[id].get("inside",false):
			_release(_models,id)
			_release(_carts,id)
	var mix := 1.-exp(-12.*delta)
	var unit := clampf(view.distance/56.,.78,1.66)
	_combine(world,local_id,watched,maxf(2.14*unit,view.distance*.045))
	for id: int in world.parties:
		var p: Dictionary = world.parties[id]
		if p.get("inside",false):
			continue
		var type: String = "ship" if TERRAIN.lanes[TERRAIN.index(p.pos)] else ("camp" if p.mode=="camp" else p.kind)
		var model: Node3D = _models.get(id)
		var target := TERRAIN.surface(p.pos,.055)
		var heading := atan2(p.dir.x,p.dir.y) if type!="camp" else -.32
		if model == null or model.get_meta(&"view") != type:
			_release(_models,id)
			model = _make(type,view,target,heading)
			_models[id] = model
		if id>0:
			_set_dye(model,p.flag)
		model.position = model.position.lerp(target,mix)
		model.rotation.y = lerp_angle(model.rotation.y,heading,mix)
		model.rotation.x = sin((world.tick+id)*.98)*.029 if p.mode=="march" else 0.0
		var primary := id==local_id or id==watched
		model.scale = Vector3.ONE * unit * (.79 if id>0 and not primary else 1.)
		model.visible = view.distance<149.0 and not _hidden.has(id) and p.at==""
		if primary and model.visible and type=="player" and p.at=="" and view.distance<102. and view.focus.distance_to(p.pos)<view.distance*1.7:
			_follow(id,model,view,unit,mix,p.flag)
		elif id>0:
			_release(_carts,id)


## The same representative drives both the physical piece and its nameplate.
## Keep the local, then the tracked party visible in a group. Do not mutate
## authoritative positions, and leave every member accessible in the register.
func _combine(world: OverlandWorld, local_id: int, watched: int, radius: float) -> void:
	_combined.clear()
	_hidden.clear()
	var priority: Array[int] = [local_id]
	if watched>0 and watched!=local_id and world.parties.has(watched):
		priority.append(watched)
	for id: int in world.parties:
		if id>0 and id!=local_id and id!=watched:
			priority.append(id)
	var leaders: Array[int] = []
	for id: int in priority:
		var p: Dictionary=world.parties[id]
		if p.inside:
			continue
		for leader: int in leaders:
			if p.pos.distance_squared_to(world.parties[leader].pos)<radius*radius:
				_combined[leader]=_combined.get(leader,0)+1
				_hidden[id]=true
				break
		if not _hidden.has(id):
			leaders.append(id)
	# The cart silhouette is hard to read when an NPC crosses directly
	# through the player's feet. Its actual route continues uninterrupted.
	for id: int in world.parties:
		if id>=0:
			continue
		var npc: Dictionary=world.parties[id]
		if npc.at!="" or _roofs.has(TERRAIN.index(npc.pos)) or npc.pos.distance_squared_to(world.parties[local_id].pos)<radius*radius*.31:
			_hidden[id]=true


func represented(id: int) -> bool:
	return not _hidden.has(id)


func companions(id: int) -> int:
	return _combined.get(id,0)


## Use an instance uniform so all moving pieces reuse the atlas material.
## Only a change of dye writes to the renderer. Heraldry stays on the map UI.
func _set_dye(model: Node3D, flag: int) -> void:
	var dye:=flag%AtlasArt.SILKS.size()
	if model.get_meta(&"dye",-1)==dye:
		return
	model.set_meta(&"dye",dye)
	model.get_node("Miniature").set_instance_shader_parameter(&"flag_color",AtlasArt.SILKS[dye])


## A short drawbar keeps the wagon behind the mount through bends. Do not
## render a second piece on a blocked tile or leave one on shore after sailing.
func _follow(id: int, rider: Node3D, view: AtlasCamera, unit: float, mix: float, flag: int) -> void:
	var lead := Vector2(rider.position.x,rider.position.z)
	var forward := Vector2(sin(rider.rotation.y),cos(rider.rotation.y))
	var cart: Node3D = _carts.get(id)
	var heading := forward
	if cart:
		var last := Vector2(cart.position.x,cart.position.z)
		if lead.distance_to(last) <= unit*4.5:
			if not lead.is_equal_approx(last):
				heading = (lead-last).normalized()
				heading = heading.slerp(forward,mix*.13).normalized()
	var point := lead-heading*(2.68*unit)
	var index := TERRAIN.index(point)
	if TERRAIN.costs[index]<=0 or TERRAIN.lanes[index] or absf(TERRAIN.height_at(point)-rider.position.y)>1.5:
		_release(_carts,id)
		return
	var target := TERRAIN.surface(point,.045)
	var yaw := atan2(heading.x,heading.y)
	if not cart:
		cart = _make("supply",view,target,yaw)
		_carts[id] = cart
	_set_dye(cart,flag)
	cart.position = target
	cart.scale = Vector3.ONE * unit
	cart.rotation.y = lerp_angle(cart.rotation.y,yaw,mix)


## Stick badges to the interpolated piece, including when the map zooms.
func position_for(id: int) -> Vector3:
	return _models[id].position if _models.has(id) else Vector3.ZERO
