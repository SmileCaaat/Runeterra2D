class_name MarchesTerrain
extends Resource

## An immutable navigation bake. Grid coordinates are integer world X/Z.
## Height samples are twice as dense and include the top of bridge decks.
@export var geography: Dictionary
@export var extent: Vector2i
@export var heights: PackedFloat32Array
@export var costs: PackedFloat32Array
@export var realms: PackedByteArray
@export var lanes: PackedByteArray
@export var passages: Array[PackedVector2Array] = []


## Scene rendering and all party types read this same surface.
func height_at(point: Vector2) -> float:
	var p := (point*2.0 + Vector2(extent)).clamp(Vector2.ZERO,Vector2(extent)*2.0-Vector2.ONE*.001)
	var base := Vector2i(p)
	var stride := extent.x*2+1
	var i := base.y*stride+base.x
	return lerpf(lerpf(heights[i],heights[i+1],p.x-base.x),lerpf(heights[i+stride],heights[i+stride+1],p.x-base.x),p.y-base.y)


## Flatten a rounded world coordinate, clamping only at the outer ocean.
func index(point: Vector2) -> int:
	var id := (Vector2i(point.round()) + Vector2i(extent.x >> 1, extent.y >> 1)).clamp(Vector2i.ZERO,extent)
	return id.y*(extent.x+1)+id.x


## Use the x/z plane for strategy decisions, never perspective distances.
func surface(point: Vector2, offset := 0.0) -> Vector3:
	return Vector3(point.x,height_at(point)+offset,point.y)
