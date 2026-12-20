class_name Expedition
extends RefCounted

## Session data only. Never keep actors, colliders, targets or callables across a scene change.
const CITY := &"sunspire"
const GUARD := &"gate_trial"
const WIN := &"victory"
const LOSS := &"defeat"
const DRAW := &"draw"
const LEADERS: Array[StringName] = [&"garen", &"ryze"]

## Only the active guest album listens to changes to these personal mementos.
## A chosen leader and a keepsake seal never affect the host's world economy.
signal keepsakes_changed

var leader: StringName = LEADERS[0]:
	set(value):
		if leader!=value:
			leader=value
			keepsakes_changed.emit()
var rival: StringName:
	get:
		return LEADERS[1] if leader == LEADERS[0] else LEADERS[0]

## Strategic position belongs to the campaign. This is only the current local visit.
var location: StringName = &""
var encounter: StringName = &""
var contact := Vector3.ZERO
var facing := Vector2.RIGHT
var defeated := false
var chest_open := false
var seals := 0
var chart_range := 0.0
var political_view := false
var report: Dictionary = {}


## Begin a fresh visit while preserving the party, world position and collected seals.
func enter_city() -> void:
	location = CITY
	encounter = &""
	defeated = false
	chest_open = false
	report.clear()


## Capture a return address before changing scenes. The city owns its own safe marker.
func meet_guard(at: Vector3, direction: Vector2) -> void:
	encounter = GUARD
	contact = at
	facing = direction
	report.clear()


## Rows in CombatStats are sorted by a sliding rate. The report only needs their totals.
func finish(outcome: StringName, seconds: float, damage: Dictionary, healing: Dictionary) -> void:
	report = {
		"outcome": outcome,
		"elapsed": seconds,
		"damage": _totals(damage),
		"healing": _totals(healing),
	}
	defeated = outcome == WIN


## One chest per successful visit. No inventory or permanent stat mutation.
func claim_seal() -> bool:
	if location != CITY or not defeated or chest_open or not encounter.is_empty():
		return false
	chest_open = true
	seals += 1
	keepsakes_changed.emit()
	return true


func _totals(snapshot: Dictionary) -> Dictionary:
	var totals := {"friendly": 0.0, "enemy": 0.0}
	for row: Dictionary in snapshot.rows:
		if totals.has(row.team):
			totals[row.team] += float(row.total)
	return totals
