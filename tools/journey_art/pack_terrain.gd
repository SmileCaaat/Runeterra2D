extends SceneTree

## Convert deterministic mesh data into import-free Godot resources.
## Run after geography.py with -- <same scratch directory>.
const OUT := "res://assets/stages/marches/"
const GEO := preload("res://scripts/adventure/marches_terrain.gd")
const SOURCE := "res://data/adventure/marches.json"
var folder: String
var _tree_verts := PackedVector3Array()
var _tree_normals := PackedVector3Array()
var _tree_colors := PackedColorArray()
var _rng := RandomNumberGenerator.new()


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return value if value is Dictionary else {}


## Verify every mesh and navigation stream before writing the first resource.
## The index is written last by geography.py. All paths are local fixed names.
func _check(config: Dictionary, index: Dictionary) -> String:
	if not index.has_all(["source","towns","files","lanes"]) or index.source != FileAccess.get_sha256(SOURCE):
		return "Missing or stale sites.json. Bake the current marches.json with geography.py."
	if not index.towns is Dictionary or not index.files is Dictionary or not index.lanes is Array:
		return "Invalid terrain index"
	if index.towns.size()!=config.sites.size() or index.lanes.size()!=config.sea_routes.size():
		return "Incomplete settlement or route list"
	for place: Array in config.sites:
		var entry: Variant = index.towns.get(place[0])
		if not entry is Array or entry.size()!=5 or entry[0]!=place[4] or entry[2]!=place[5] or entry[3]!=place[2] or entry[4]!=place[3]:
			return "Stale settlement coordinates for "+str(place[0])
	for lane: Variant in index.lanes:
		if not lane is Array or lane.is_empty():
			return "Missing sea passage"
		for point: Variant in lane:
			if not point is Array or point.size()!=2:
				return "Incomplete sea passage"
	var x:=int(config.extent[0])
	var z:=int(config.extent[1])
	var samples:=(2*x+1)*(2*z+1)
	var cells:=(x+1)*(z+1)
	var sizes:={"heights":samples*4, "realms":cells, "cost":cells*4, "sea":cells,
		"vertices":samples*12, "normals":samples*12, "uv":samples*8, "uv2":samples*8,
		"colors":samples*16, "triangles":2*x*2*z*6*4, "pine":0, "oak":0, "rock":0}
	for key: String in sizes:
		var path:=folder.path_join(key+".bin")
		var stream:=FileAccess.open(path, FileAccess.READ)
		if not stream:
			return "Missing terrain stream: "+key
		var length:=stream.get_length()
		stream.close()
		if (sizes[key]>0 and length!=sizes[key]) or (sizes[key]==0 and (length==0 or length%64!=0)):
			return "Incorrect terrain stream size: "+key
		if index.files.get(key,"")!=FileAccess.get_sha256(path):
			return "Terrain stream changed since baking: "+key
	return ""


func _raw(name: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(folder.path_join(name + ".bin"))


func _save(item: Resource, path: String) -> bool:
	var err := ResourceSaver.save(item,OUT+path+".res", ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("Cannot save %s" % path)
		return false
	print("BAKED ",path)
	return true


## Refresh the gazetteer without regenerating geometry. Reject any change
## to a gameplay coordinate, local role, realm, route or seed in this mode.
func _rename(config: Dictionary) -> void:
	var terrain:=load(OUT+"routes.res") as MarchesTerrain
	if terrain==null:
		push_error("A complete terrain bake is required before a label update")
		quit(1)
		return
	var previous: Dictionary=terrain.geography.duplicate(true)
	if previous.sites.size()==config.sites.size():
		for i in previous.sites.size():
			previous.sites[i][1]=config.sites[i][1]
		for i in mini(previous.realms.size(),config.realms.size()):
			previous.realms[i][2]=config.realms[i][2]
		previous.gazetteer=config.gazetteer
	if previous!=config:
		push_error("Geography changed. Run geography.py and a complete terrain bake.")
		quit(1)
		return
	if terrain.geography==config:
		print("Gazetteer already up to date")
		quit()
		return
	terrain.geography=config
	quit(0 if _save(terrain,"routes") else 1)


func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		push_error("Use -- <baked directory> or -- --names")
		quit(1)
		return
	folder=args[0]
	var config:=_read(SOURCE)
	if not config.has_all(["extent","realms","sites","gazetteer","sea_routes"]) or config.sites.is_empty():
		push_error("Missing or incomplete marches.json")
		quit(1)
		return
	for site: Array in config.sites:
		if site.size()!=6 or not config.gazetteer.has(site[0]) or config.gazetteer[site[0]].size()!=2:
			push_error("Incomplete settlement or gazetteer record")
			quit(1)
			return
	if folder=="--names":
		_rename(config)
		return
	var arrivals:=_read(folder.path_join("sites.json"))
	var problem:=_check(config,arrivals)
	if not problem.is_empty():
		push_error(problem)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var geo := GEO.new()
	geo.geography = config
	geo.extent = Vector2i(config.extent[0],config.extent[1])
	geo.heights = _raw("heights").to_float32_array()
	geo.realms = _raw("realms")
	geo.costs = _raw("cost").to_float32_array()
	geo.lanes = _raw("sea")
	for channel: Array in arrivals.lanes:
		var points := PackedVector2Array()
		for p: Array in channel:
			points.append(Vector2(p[0],p[1]))
		geo.passages.append(points)
	if not _save(geo,"routes"):
		quit(1)
		return
	var model := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _raw("vertices").to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = _raw("normals").to_vector3_array()
	arrays[Mesh.ARRAY_COLOR] = _raw("colors").to_color_array()
	arrays[Mesh.ARRAY_TEX_UV] = _raw("uv").to_vector2_array()
	arrays[Mesh.ARRAY_TEX_UV2] = _raw("uv2").to_vector2_array()
	arrays[Mesh.ARRAY_INDEX] = _raw("triangles").to_int32_array()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if not _save(model,"continent"):
		quit(1)
		return
	_rng.seed = 772918
	for name: String in ["oak","pine","rock"]:
		var mesh := MultiMesh.new()
		mesh.mesh = _sculpt(name)
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		var buffer := _raw(name).to_float32_array()
		mesh.instance_count = buffer.size() >> 4
		mesh.buffer = buffer
		if not _save(mesh,name):
			quit(1)
			return
	quit()


func _tri(a: Vector3, b: Vector3, c: Vector3, gain: float) -> void:
	var normal := (b-a).cross(c-a).normalized()
	if normal.y < 0.0:
		normal *= -1.0
	for pt: Vector3 in [a,b,c]:
		_tree_verts.append(pt)
		_tree_normals.append(normal)
		_tree_colors.append(Color(gain,gain,gain,1))


func _cone(center: Vector3, radius: float, height: float, crown: float, strength: float, edges := 7) -> void:
	var base := PackedVector3Array()
	var cap := PackedVector3Array()
	var twist := _rng.randf()*PI
	for i in edges:
		var angle := TAU*i/edges+twist
		var n := Vector3(cos(angle),0,sin(angle))
		base.append(center+n*radius*_rng.randf_range(.85,1.15))
		cap.append(center+Vector3.UP*height+n*crown*_rng.randf_range(.8,1.13))
	for i in edges:
		var gain := strength*_rng.randf_range(.81,1.)
		_tri(base[i-1],base[i],cap[i],gain)
		if crown>0:
			_tri(base[i-1],cap[i],cap[i-1],gain*.93)


func _sculpt(key: String) -> ArrayMesh:
	_tree_verts.clear()
	_tree_normals.clear()
	_tree_colors.clear()
	if key == "pine":
		for i in 4:
			_cone(Vector3(0,.09+.283*i,0),.445-.087*i,.837,0,.71+i*.096)
	elif key == "oak":
		_cone(Vector3.ZERO,.135,.65,.085,.48,5)
		_cone(Vector3(0,.32,0),.34,.42,.59,.61)
		_cone(Vector3(0,.73,0),.58,.436,.396,.855)
		_cone(Vector3(0,1.145,0),.411,.257,0,.984)
	else:
		_cone(Vector3(0,-.4,0),.81,.895,.44,.81,6)
		_cone(Vector3(0,.492,0),.47,.24,0,.96,6)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _tree_verts
	arrays[Mesh.ARRAY_NORMAL] = _tree_normals
	arrays[Mesh.ARRAY_COLOR] = _tree_colors
	var model := ArrayMesh.new()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return model
