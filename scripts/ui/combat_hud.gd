class_name CombatHUD
extends CanvasLayer

## Shared focus contract. The arena and intent coordinator use this narrow API
## for both a single traveler and a complete training roster.
## Training-only presentation preference. The stage owns its ground material.
signal grid_visibility_changed(enabled: bool)
## Angles are in degrees, zoom is relative to the authored vertical FOV.
signal framing_changed(pitch: float, yaw: float, zoom: float)
## Reset restores the scene camera, including any sub-degree adjustments.
signal framing_reset_requested
signal selected_hero_changed(hero: HeroInstance, index: int)

var _selected_index := 0
var _selected_hero: Node3D
var _team_heroes: Array[Node3D] = []


## A missing focus is valid in an empty training room.
func get_selected_hero() -> HeroInstance:
	return _selected_hero as HeroInstance if is_instance_valid(_selected_hero) else null


## Return a copy so input consumers cannot mutate the presentation roster.
func get_friendly_heroes() -> Array[Node3D]:
	return _team_heroes.duplicate()


## Wrap only within the current party.
func select_next_hero() -> void:
	if not _team_heroes.is_empty():
		select_hero((_selected_index + 1) % _team_heroes.size())


## Selection updates the outline. Control authority stays with the coordinator.
func select_hero(index: int, _announce := true) -> void:
	if index < 0 or index >= _team_heroes.size():
		return
	var previous := _selected_hero
	var previous_index := _selected_index
	if is_instance_valid(previous):
		previous.call("set_outline_selected", false)
	_selected_index = index
	_selected_hero = _team_heroes[_selected_index]
	if is_instance_valid(_selected_hero):
		_selected_hero.call("set_outline_selected", true)
	_refresh_selection()
	if previous != _selected_hero or previous_index != _selected_index:
		selected_hero_changed.emit(get_selected_hero(), _selected_index)


## The training viewport mirrors the physical camera. Full-screen duels draw
## directly through the scene camera and require no copy.
func sync_combat_camera() -> void:
	pass


func _refresh_selection() -> void:
	pass
