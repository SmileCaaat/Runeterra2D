class_name JourneyArt
extends RefCounted

## Reusable ornament primitives. All coordinates are in the local design space
## of authored Controls. Interaction and sizing remain in their scene trees.
const GOLD := Color("e6bd73")
const LIGHT := Color("fff1bd")
const IVORY := Color("fff7da")
const AQUA := Color("68eadf")
const INK := Color("081b2b")
const RIM := Color("a17a3c")
const SHADOW := Color(0.015, 0.033, 0.07, 0.57)


## A clipped octagon for plaques, badges and cut-corner panels.
static func bevel(box: Rect2, tip: float) -> PackedVector2Array:
	var a := box.position
	var b := box.end
	return PackedVector2Array([
		a + Vector2(tip, 0), Vector2(b.x - tip, a.y), Vector2(b.x, a.y + tip), b - Vector2(0, tip),
		b - Vector2(tip, 0), Vector2(a.x + tip, b.y), Vector2(a.x, b.y - tip), a + Vector2(0, tip),
	])


## Preserve sub-pixel outline coverage on 720p and 1080p.
static func rule(canvas: CanvasItem, pts: PackedVector2Array, c: Color, weight := 1.5) -> void:
	var closed := pts.duplicate()
	closed.push_back(closed[0])
	canvas.draw_polyline(closed, c, weight, true)


static func lozenge(item: CanvasItem, p: Vector2, w: float, h: float, c: Color) -> void:
	item.draw_colored_polygon(PackedVector2Array([
		p - Vector2(0,h), p + Vector2(w,0), p + Vector2(0,h), p - Vector2(w,0)
	]), c)


## Four two-tone rays around a stone, used for the company crest and map compass.
static func compass(item: CanvasItem, p: Vector2, r: float) -> void:
	item.draw_circle(p, r*.762, Color(INK,.88), true, -1, true)
	for k: float in [.625, .77]:
		item.draw_arc(p,r*k,0,TAU,96,GOLD,1.65,true)
	for i in 32:
		var n := Vector2.UP.rotated(i*TAU/32)
		item.draw_line(p+n*r*.655,p+n*r*.75,GOLD,2.0 if i%2 == 0 else 1.0,true)
	for i in 8:
		var n := Vector2.UP.rotated(i*TAU/8)
		var t := n.orthogonal()
		var end := p+n*r*(1.0 if i%2==0 else .60)
		for signum: float in [-1.0,1.0]:
			item.draw_colored_polygon(PackedVector2Array([p, p+t*r*.155*signum+n*r*.19, end]), LIGHT if signum < 0 else GOLD.darkened(.21))
	item.draw_circle(p,r*.19,INK)
	lozenge(item,p,r*.125,r*.182,AQUA)


## Data-backed portrait. An invalid profile must not silently select another image.
static func portrait(id: StringName) -> Texture2D:
	var db := CombatData.database()
	if db == null:
		return null
	var unit := db.get_unit(id)
	if unit != null:
		var profile := db.get_asset_profile(unit.portrait_profile_id)
		if profile != null and profile.asset_type == "hero_portrait" and ResourceLoader.exists(profile.resource_file):
			return load(profile.resource_file) as Texture2D
	push_error("Missing expedition portrait profile for %s" % id)
	return null
