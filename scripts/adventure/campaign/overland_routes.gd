class_name OverlandRoutes
extends RefCounted

## A private grid per simulation. Rendering, arrival checks and navigation use
## the same integer world coordinates and the same baked terrain resource.
const TERRAIN: MarchesTerrain = preload("res://assets/stages/marches/routes.res")
var _grid: AStarGrid2D
var _cache := {}


## Guests can use the immutable surface without allocating a second A* grid.
func validate() -> bool:
	var size:=TERRAIN.extent+Vector2i.ONE
	var cells:=size.x*size.y
	if TERRAIN.costs.size()!=cells or TERRAIN.realms.size()!=cells or TERRAIN.lanes.size()!=cells or TERRAIN.geography.is_empty():
		push_error("Campaign requires a complete navigation bake")
		return false
	return true


## Explicitly block the ocean outside shipping lanes. A scale factor > 1
## keeps the octile heuristic admissible even on the fastest paved tracks.
func bake() -> bool:
	if not validate():
		return false
	if _grid!=null:
		return true
	var size := TERRAIN.extent + Vector2i.ONE
	_grid=AStarGrid2D.new()
	_grid.region = Rect2i(-Vector2i(TERRAIN.extent.x >> 1,TERRAIN.extent.y >> 1),size)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for z in size.y:
		for x in size.x:
			var id := Vector2i(x,z)+_grid.region.position
			var weight := TERRAIN.costs[z*size.x+x]
			if weight <= 0:
				_grid.set_point_solid(id)
			else:
				_grid.set_point_weight_scale(id,weight*2.0)
	return true


## Do not magnetize a free click to a settlement or silently cross a ridge.
func passable(point: Vector2) -> bool:
	if not point.is_finite() or point.abs().x > TERRAIN.extent.x or point.abs().y > TERRAIN.extent.y:
		return false
	var id := Vector2i(point.round())
	return id.abs().x<=(TERRAIN.extent.x >> 1) and id.abs().y<=(TERRAIN.extent.y >> 1) and TERRAIN.costs[TERRAIN.index(point)]>0


## Cache only fixed inter-settlement paths. Free march orders can be changed
## mid-edge and start at the nearest reachable grid cell.
func path(origin: Vector2, target: Vector2, cache := false) -> PackedVector2Array:
	if not passable(target) or not passable(origin):
		return PackedVector2Array()
	if _grid==null and not bake():
		return PackedVector2Array()
	var a := Vector2i(origin.round())
	var b := Vector2i(target.round())
	var key := Vector4i(a.x,a.y,b.x,b.y)
	if cache and _cache.has(key):
		return _cache[key]
	var route := _grid.get_point_path(a,b)
	if cache:
		_cache[key] = route
	return route
