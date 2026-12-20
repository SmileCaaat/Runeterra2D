extends SceneTree

## Strip render-only fields from a **copy** of the map. The simulation needs
## the exact road costs, site order and shipping mask used in the client.
const MAP := "res://assets/stages/marches/routes.res"


func _initialize() -> void:
	if not FileAccess.file_exists("res://.server-build") or FileAccess.get_file_as_string("res://.server-build").strip_edges()!="gemheart.community" or FileAccess.file_exists("res://scenes/adventure/world_map.tscn"):
		push_error("Only the standalone community package may be reduced.")
		quit(2)
		return
	var terrain:=load(MAP) as MarchesTerrain
	if terrain==null or not terrain.geography.has_all(["sites","realms","start"]):
		push_error("The server needs a complete copy of the mainland routes.")
		quit(2)
		return
	var original:=[terrain.extent,terrain.costs,terrain.realms,terrain.lanes,terrain.geography.sites,terrain.geography.realms,terrain.geography.start]
	terrain.heights=PackedFloat32Array()
	terrain.passages.clear()
	for key: String in terrain.geography.keys():
		if key not in ["sites","realms","start"]:
			terrain.geography.erase(key)
	if ResourceSaver.save(terrain,MAP,ResourceSaver.FLAG_COMPRESS)!=OK:
		push_error("Failed to write the community route grid.")
		quit(2)
		return
	var back:=ResourceLoader.load(MAP,"",ResourceLoader.CACHE_MODE_IGNORE) as MarchesTerrain
	if not back or not back.heights.is_empty() or [back.extent,back.costs,back.realms,back.lanes,back.geography.sites,back.geography.realms,back.geography.start]!=original:
		push_error("The server grid differs from the client.")
		quit(2)
		return
	print("NAVIGATION_OK sites=",back.geography.sites.size()," cells=",back.costs.size()," bytes=",FileAccess.get_file_as_bytes(MAP).size())
	quit()
