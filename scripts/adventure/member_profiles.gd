extends RefCounted

## Only the two player-supplied leading roles change with the local banner.
## Everyone else's art, name and temporary battle kit are independent of it.
const C := preload("res://scripts/adventure/campaign/company_charter.gd")


static func kit(id: int, trip: Expedition) -> StringName:
	if id==C.CAPTAIN:
		return trip.leader
	if id==C.COMPANION:
		return trip.rival
	return StringName(C.PEOPLE[id].kit)


static func title(id: int, trip: Expedition) -> String:
	if id>C.COMPANION:
		return C.PEOPLE[id].name
	var key:=kit(id,trip)
	var unit:=CombatData.database().get_unit(key)
	if unit==null:
		push_error("Unknown party template %s" % key)
		return ""
	return unit.display_name


## Controller order is compact for a sparse formation. F1 always selects
## the commander. Other deployed members follow their physical seat order.
static func fighters(line: PackedInt32Array) -> PackedInt32Array:
	var result:=PackedInt32Array([C.CAPTAIN])
	for id: int in line:
		if id>C.CAPTAIN:
			result.append(id)
	return result
