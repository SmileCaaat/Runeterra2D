class_name TrainingRosterPanel
extends VBoxContainer

## Training-only roster selector embedded in BattleHUD Training Tools.
## Reserves five active slots per faction; checkboxes expose authored heroes.

const MAX_TEAM_SLOTS := 5

signal roster_changed(team: StringName, heroes: Array[StringName])

signal training_units_changed(units: Dictionary)

var roster := {&"friendly": [], &"enemy": []}
var training_units := {&"friendly_dummy": true, &"enemy_dummy": true, &"scuttle": true}
var controls: Dictionary = {}
var _syncing_controls := false


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_build_content()
	set_roster(&"friendly", [&"garen"])
	set_roster(&"enemy", [])
	set_training_units(training_units)


## Emit a validated team order. The stage applies it before HUD selection refreshes.
func set_roster(team: StringName, heroes: Array[StringName]) -> void:
	var clean: Array[StringName] = []
	for hero: StringName in heroes:
		if hero in [&"garen", &"ryze"] and not clean.has(hero) and clean.size() < MAX_TEAM_SLOTS:
			clean.append(hero)
	roster[team] = clean
	_syncing_controls = true
	for hero: StringName in [&"garen", &"ryze"]:
		var box := controls.get("%s/%s" % [team, hero]) as CheckBox
		if box != null:
			box.button_pressed = clean.has(hero)
	_syncing_controls = false
	_update_summary(team)
	roster_changed.emit(team, clean)


func _build_content() -> void:
	var title := Label.new()
	title.text = "训练场编队"
	title.add_theme_font_size_override("font_size", 15)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	var subtitle := Label.new()
	subtitle.text = "每方最多 5 名 · 当前英雄：盖伦 / 瑞兹"
	subtitle.modulate = Color(0.72, 0.78, 0.9)
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(subtitle)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	add_child(columns)
	for team: StringName in [&"friendly", &"enemy"]:
		var side := VBoxContainer.new()
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(side)
		var heading := Label.new()
		heading.text = "蓝方" if team == &"friendly" else "红方"
		heading.modulate = Color(0.35, 0.78, 1.0) if team == &"friendly" else Color(1.0, 0.42, 0.42)
		heading.add_theme_font_size_override("font_size", 13)
		side.add_child(heading)
		var count := Label.new()
		count.name = "Count"
		count.modulate = Color(0.82, 0.82, 0.86)
		count.add_theme_font_size_override("font_size", 11)
		side.add_child(count)
		for hero: StringName in [&"garen", &"ryze"]:
			var box := CheckBox.new()
			box.text = "盖伦" if hero == &"garen" else "瑞兹"
			box.tooltip_text = "加入%s预留的 5 个英雄槽之一" % ("蓝方" if team == &"friendly" else "红方")
			box.toggled.connect(_on_hero_toggled.bind(team, hero))
			side.add_child(box)
			controls["%s/%s" % [team, hero]] = box
		controls["%s/count" % team] = count
	var slots := Label.new()
	slots.text = "槽位预留：① ② ③ ④ ⑤"
	slots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slots.modulate = Color(0.64, 0.69, 0.8)
	slots.add_theme_font_size_override("font_size", 11)
	add_child(slots)
	var divider := HSeparator.new()
	add_child(divider)
	var targets_title := Label.new()
	targets_title.text = "训练目标"
	targets_title.add_theme_font_size_override("font_size", 13)
	targets_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(targets_title)
	var targets := HBoxContainer.new()
	targets.alignment = BoxContainer.ALIGNMENT_CENTER
	targets.add_theme_constant_override("separation", 10)
	add_child(targets)
	for unit_id: StringName in [&"friendly_dummy", &"enemy_dummy", &"scuttle"]:
		var box := CheckBox.new()
		box.text = {
			&"friendly_dummy": "蓝方木桩",
			&"enemy_dummy": "红方木桩",
			&"scuttle": "迅捷蟹",
		}.get(unit_id, String(unit_id))
		box.tooltip_text = "切换训练场中的%s" % box.text
		box.toggled.connect(_on_training_unit_toggled.bind(unit_id))
		targets.add_child(box)
		controls["unit/%s" % unit_id] = box


func _on_hero_toggled(pressed: bool, team: StringName, hero: StringName) -> void:
	if _syncing_controls:
		return
	var next: Array[StringName] = roster.get(team, []).duplicate()
	if pressed and not next.has(hero):
		if next.size() >= MAX_TEAM_SLOTS:
			var box := controls.get("%s/%s" % [team, hero]) as CheckBox
			if box != null:
				box.button_pressed = false
			return
		next.append(hero)
	elif not pressed:
		next.erase(hero)
	set_roster(team, next)


## Update the whole training selection without emitting intermediate toggles.
func set_training_units(next_units: Dictionary) -> void:
	_syncing_controls = true
	for unit_id: StringName in training_units.keys():
		training_units[unit_id] = bool(next_units.get(unit_id, training_units[unit_id]))
		var box := controls.get("unit/%s" % unit_id) as CheckBox
		if box != null:
			box.button_pressed = training_units[unit_id]
	_syncing_controls = false
	training_units_changed.emit(training_units.duplicate())


func _on_training_unit_toggled(pressed: bool, unit_id: StringName) -> void:
	if _syncing_controls:
		return
	training_units[unit_id] = pressed
	training_units_changed.emit(training_units.duplicate())


func _update_summary(team: StringName) -> void:
	var count := controls.get("%s/count" % team) as Label
	if count != null:
		count.text = "%d / %d 个出战槽位" % [roster.get(team, []).size(), MAX_TEAM_SLOTS]
