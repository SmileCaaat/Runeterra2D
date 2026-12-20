class_name PlazaRoutes
extends RefCounted

## Click-to-walk is strictly for exploration. Bake the same unrotated box and
## cylinder footprints used by physics, expanded by the traveler's radius.
const CELL := 0.25
var _grid := AStarGrid2D.new()


## The authored walls define a bounding rectangle. Shapes are in plaza space.
func bake(solids: StaticBody3D, radius: float) -> bool:
	var low := Vector2(solids.get_node("West").position.x, solids.get_node("North").position.z)
	var high := Vector2(solids.get_node("East").position.x, solids.get_node("South").position.z)
	_grid.region = Rect2i(Vector2i((low/CELL).floor()), Vector2i(((high-low)/CELL).ceil()) + Vector2i.ONE)
	_grid.cell_size = Vector2.ONE * CELL
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for item: CollisionShape3D in solids.get_children():
		var box := item.shape as BoxShape3D
		var cylinder := item.shape as CylinderShape3D
		if (box == null and cylinder == null) or not item.transform.basis.is_equal_approx(Basis.IDENTITY):
			push_error("Unsupported plaza footprint %s" % item.name)
			return false
		var center := Vector2(item.position.x, item.position.z)
		var half := Vector2(box.size.x, box.size.z)*.5 if box != null else Vector2.ONE*cylinder.radius
		var padding := radius + .08
		var first := Vector2i(((center - half - Vector2.ONE*padding)/CELL).floor())
		var last := Vector2i(((center + half + Vector2.ONE*padding)/CELL).ceil())
		for x in range(first.x, last.x+1):
			for y in range(first.y, last.y+1):
				var point := Vector2i(x,y)
				if not _grid.is_in_boundsv(point):
					continue
				var d := (Vector2(point)*CELL - center).abs()
				var gap := (d-half).max(Vector2.ZERO).length() if box != null else d.length()-cylinder.radius
				if gap <= padding:
					_grid.set_point_solid(point)
	return true


## The closest walkable cell lets a click on the chest or an obstacle stop
## beside it. Skip collinear steps to avoid oscillation at high frame rates.
func route(from: Vector3, to: Vector3) -> PackedVector2Array:
	var a := _nearest(Vector2(from.x,from.z))
	var b := _nearest(Vector2(to.x,to.z))
	if not _grid.is_in_boundsv(a) or not _grid.is_in_boundsv(b):
		return PackedVector2Array()
	var path := _grid.get_point_path(a,b)
	var turns := PackedVector2Array()
	for i in range(1,path.size()-1):
		if path[i]-path[i-1] != path[i+1]-path[i]:
			turns.append(path[i])
	if not path.is_empty():
		turns.append(path[-1])
	return turns


func _nearest(point: Vector2) -> Vector2i:
	var cell := Vector2i((point/CELL).round()).clamp(_grid.region.position, _grid.region.end-Vector2i.ONE)
	var best := _grid.region.end
	var closest := INF
	for r in 14:
		for x in range(cell.x-r,cell.x+r+1):
			for y in range(cell.y-r,cell.y+r+1):
				if maxi(absi(x-cell.x),absi(y-cell.y)) < r:
					continue
				var id := Vector2i(x,y)
				if _grid.is_in_boundsv(id) and not _grid.is_point_solid(id):
					var gap := (Vector2(id)*CELL).distance_squared_to(point)
					if gap < closest:
						best = id
						closest = gap
		if best != _grid.region.end:
			break
	return best
