class_name BattleHUD
extends CombatHUD

## Split-layout battle HUD.
## Window stays 16:9. Bottom band is exclusive HUD; combat renders only above it
## via a shared-world SubViewport so the front row is never covered.

const BASE_HUD_HEIGHT_RATIO := 0.22
const HUD_HEIGHT_RATIO := BASE_HUD_HEIGHT_RATIO * 0.6 ## 0.132 of window height
## Derived combat band aspect inside a 16:9 window: (16/9) / (1 - HUD_HEIGHT_RATIO) ≈ 2.048
const COMBAT_ASPECT := (16.0 / 9.0) / (1.0 - HUD_HEIGHT_RATIO)
const TEAM_SLOT_COUNT := 5
const SKILL_KEYS: Array[String] = ["Q", "W", "E", "R", "T"]
const EQUIP_SLOT_COUNT := 6
const HERO_SLOT_SCENE := preload("res://scenes/ui/hero_slot.tscn")
const SKILL_SLOT_SCENE := preload("res://scenes/ui/skill_slot.tscn")
const EQUIPMENT_SLOT_SCENE := preload("res://scenes/ui/equipment_slot.tscn")
const SPECIAL_EQUIPMENT_SLOT_SCENE := preload("res://scenes/ui/special_equipment_slot.tscn")
const CURRENT_HERO_CONTENT_SCENE := preload("res://scenes/ui/current_hero_content.tscn")
const EQUIPMENT_CONTENT_SCENE := preload("res://scenes/ui/equipment_content.tscn")
var _team_slots: Array[Control] = []
var _team_slot_row: HBoxContainer
var _team_hint: Label
var _portrait_texture: TextureRect
var _portrait_fallback_label: Label
var _name_label: Label
var _level_label: Label
var _role_label: Label
var _control_mode_label: Label
var _hp_fill: ColorRect
var _mp_fill: ColorRect
var _hp_text: Label
var _mp_text: Label
var _skill_slots: Array[Control] = []
var _skill_icons: Array[TextureRect] = []
var _skill_glyphs: Array[Label] = []
var _skill_cooldown_masks: Array[ColorRect] = []
var _skill_cooldown_labels: Array[Label] = []
var _portrait_texture_cache: Dictionary = {}
var _roster_panel: TrainingRosterPanel
var _source_camera: Camera3D
var _proxy_camera: Camera3D
var _combat_viewport: SubViewport
var _audio_listener: AudioListener3D
var _metrics_mode: StringName = &"damage"
var _metrics_rows: VBoxContainer
var _metrics_summary: Label
var _metrics_refresh_timer := 0.0
var _hero_refresh_timer := 0.0


func _ready() -> void:
	layer = 20
	_bind_authored_scene()
	if _roster_panel != null and _roster_panel.roster_changed.is_connected(_on_roster_changed) == false:
		_roster_panel.roster_changed.connect(_on_roster_changed)
	_refresh_team_roster()
	var combat_stats := get_node_or_null("/root/CombatStats")
	if combat_stats != null and combat_stats.has_signal("updated"):
		combat_stats.connect("updated", _refresh_combat_metrics)
	_refresh_combat_metrics()
	call_deferred(&"_bind_combat_camera")


func _process(_delta: float) -> void:
	sync_combat_camera()
	_metrics_refresh_timer -= _delta
	if _metrics_refresh_timer <= 0.0:
		_metrics_refresh_timer = 0.25
		_refresh_combat_metrics()
	_hero_refresh_timer -= _delta
	if _hero_refresh_timer <= 0.0:
		_hero_refresh_timer = 0.1
		if _team_heroes.any(func(hero: Variant) -> bool: return not is_instance_valid(hero) or hero.is_queued_for_deletion()):
			_refresh_team_roster()
		_update_team_health_bars()
		_update_current_hero_data()


func get_roster_panel() -> TrainingRosterPanel:
	return _roster_panel


func get_bottom_hud() -> Control:
	return get_node("HUDRoot/BottomHUD") as Control


func get_debug_drawer() -> Control:
	return get_node("HUDRoot/DebugDrawer") as Control


func get_combat_viewport_container() -> SubViewportContainer:
	return get_node("HUDRoot/CombatViewportContainer") as SubViewportContainer


func get_combat_aspect() -> float:
	return COMBAT_ASPECT


func get_hud_height_ratio() -> float:
	return HUD_HEIGHT_RATIO


func _bind_authored_scene() -> void:
	var root := get_node_or_null("HUDRoot") as Control
	var combat_host := get_node_or_null("HUDRoot/CombatViewportContainer") as SubViewportContainer
	var bottom := get_node_or_null("HUDRoot/BottomHUD") as Control
	var debug := get_node_or_null("HUDRoot/DebugDrawer") as VBoxContainer
	if root == null or combat_host == null or bottom == null or debug == null:
		push_error("BattleHUD requires authored HUDRoot, CombatViewportContainer, BottomHUD and DebugDrawer")
		set_process(false)
		return
	_combat_viewport = combat_host.get_node_or_null("CombatViewport") as SubViewport
	_proxy_camera = combat_host.get_node_or_null("CombatViewport/CombatCamera") as Camera3D
	var team_panel := bottom.get_node_or_null("BottomBody/ABCColumns/TeamPanel") as PanelContainer
	var hero_panel := bottom.get_node_or_null("BottomBody/ABCColumns/CurrentHeroPanel") as PanelContainer
	var equip_panel := bottom.get_node_or_null("BottomBody/ABCColumns/EquipmentPanel") as PanelContainer
	if _combat_viewport == null or _proxy_camera == null or team_panel == null or hero_panel == null or equip_panel == null:
		push_error("BattleHUD requires authored viewport, camera and three section panels")
		set_process(false)
		return
	_team_hint = team_panel.get_node("Margin/VBox/Header/Subtitle") as Label
	_build_team_slots(team_panel.get_node("Margin/VBox") as VBoxContainer)
	_build_current_hero(hero_panel.get_node("Margin/VBox") as VBoxContainer)
	_build_equipment(equip_panel.get_node("Margin/VBox") as VBoxContainer)
	_add_debug_panel(debug, "CombatMetricsPanel", "战斗统计", true, _build_metrics_body)
	_add_debug_panel(debug, "TrainingToolsPanel", "训练编队", true, _build_training_body)
	_bind_view_options(debug)




func _bind_combat_camera() -> void:
	var stage := get_tree().current_scene
	if stage == null:
		stage = get_parent()
	if stage == null:
		return
	_source_camera = stage.get_node_or_null("CameraRig/DNFCamera") as Camera3D
	if _source_camera == null:
		push_error("BattleHUD requires CameraRig/DNFCamera")
		return
	_audio_listener = _source_camera.get_node_or_null("CombatAudioListener") as AudioListener3D
	if _audio_listener == null:
		push_error("DNFCamera requires CombatAudioListener")
		return
	# Combat draws in the SubViewport, but AudioStreamPlayer3D nodes live in the
	# main scene tree. Godot only hears them through the root viewport listener,
	# so keep DNFCamera current for audio, disable root 3D draw, and prevent the
	# SubViewport camera from stealing the 3D listener.
	var root_viewport := get_viewport()
	root_viewport.disable_3d = true
	root_viewport.audio_listener_enable_3d = true
	_combat_viewport.audio_listener_enable_3d = false
	_combat_viewport.audio_listener_enable_2d = false
	_source_camera.current = true
	_audio_listener.make_current()
	_combat_viewport.world_3d = root_viewport.world_3d
	_copy_camera_settings()
	_bind_framing_inputs()
	sync_combat_camera()


func _exit_tree() -> void:
	# change_scene detaches us before it deletes the old stage. An encounter
	# reset in that gap must not try to update controls outside the tree.
	var stats := get_node_or_null("/root/CombatStats")
	if stats != null and stats.is_connected("updated",_refresh_combat_metrics):
		stats.disconnect("updated",_refresh_combat_metrics)
	var root_viewport := get_viewport()
	if root_viewport != null:
		root_viewport.disable_3d = false


func _copy_camera_settings() -> void:
	if _source_camera == null or _proxy_camera == null:
		return
	_proxy_camera.cull_mask = _source_camera.cull_mask
	_proxy_camera.projection = _source_camera.projection
	_proxy_camera.size = _source_camera.size
	_proxy_camera.keep_aspect = _source_camera.keep_aspect
	_proxy_camera.near = _source_camera.near
	_proxy_camera.far = _source_camera.far
	_proxy_camera.fov = _source_camera.fov
	_proxy_camera.current = true


## Keep the shared world viewport aligned with the stage. A warp that
## completes after normal processing can request one final sync before draw.
func sync_combat_camera() -> void:
	if _source_camera == null or _proxy_camera == null:
		return
	# Proxy camera lives under SubViewport (not in the 3D tree); local transform
	# is interpreted as the world view transform for the shared World3D.
	_proxy_camera.transform = _source_camera.global_transform
	_proxy_camera.force_update_transform()
	# Skill shake is applied to Camera3D offsets, outside its Node3D transform.
	_proxy_camera.h_offset = _source_camera.h_offset
	_proxy_camera.v_offset = _source_camera.v_offset
	if not is_equal_approx(_proxy_camera.fov, _source_camera.fov):
		_proxy_camera.fov = _source_camera.fov
	if not is_equal_approx(_proxy_camera.size, _source_camera.size):
		_proxy_camera.size = _source_camera.size




func _build_team_slots(parent: VBoxContainer) -> void:
	_team_slot_row = parent.get_node("HeroSlots") as HBoxContainer


func _make_team_slot(hero: Node3D, index: int, seat: Control) -> PanelContainer:
	var frame := HERO_SLOT_SCENE.instantiate() as AspectRatioContainer
	frame.name = "HeroSlotFrame%d" % (index + 1)
	seat.add_child(frame)
	var slot := frame.get_node("HeroSlot") as PanelContainer
	slot.name = "HeroSlot%d" % (index + 1)
	slot.gui_input.connect(_on_team_slot_gui_input.bind(index))
	var inner := slot.get_node("Inner") as VBoxContainer
	(inner.get_node("Top/Index") as Label).text = "%02d" % (index + 1)
	(inner.get_node("Top/Hotkey") as Label).text = "F%d" % (index + 1)
	(inner.get_node("HeroAvatar") as TextureRect).texture = _hero_portrait(hero)
	(inner.get_node("HeroName") as Label).text = _hero_display_name(hero)
	(inner.get_node("HeroHpTrack/MiniHpFill") as ColorRect).anchor_right = _health_ratio(hero)
	return slot


func _build_current_hero(parent: VBoxContainer) -> void:
	var content := CURRENT_HERO_CONTENT_SCENE.instantiate() as HBoxContainer
	parent.add_child(content)
	_portrait_texture = content.get_node("HeroPortraitFrame/HeroPortrait/PortraitTexture") as TextureRect
	_portrait_fallback_label = content.get_node("HeroPortraitFrame/HeroPortrait/PortraitFallback") as Label
	var info := content.get_node("NameLevel") as VBoxContainer
	_name_label = info.get_node("NameRow/HeroName") as Label
	_level_label = info.get_node("NameRow/HeroLevel") as Label
	_control_mode_label = info.get_node("NameRow/ControlMode") as Label
	_role_label = info.get_node("HeroRole") as Label
	_hp_fill = info.get_node("HPBar/Fill") as ColorRect
	_hp_text = info.get_node("HPBar/Label") as Label
	_mp_fill = info.get_node("MPBar/Fill") as ColorRect
	_mp_text = info.get_node("MPBar/Label") as Label
	var skills := content.get_node("SkillContainer") as HBoxContainer
	_skill_slots.clear()
	_skill_icons.clear()
	_skill_glyphs.clear()
	_skill_cooldown_masks.clear()
	_skill_cooldown_labels.clear()
	for index in SKILL_KEYS.size():
		var key: String = SKILL_KEYS[index]
		var frame := SKILL_SLOT_SCENE.instantiate() as AspectRatioContainer
		frame.name = "SkillFrame%s" % key
		skills.add_child(frame)
		var slot := frame.get_node("SkillSlot") as PanelContainer
		slot.name = "SkillSlot%s" % key
		var stack := slot.get_node("Stack") as Control
		var icon := stack.get_node("SkillIcon") as TextureRect
		var glyph := stack.get_node("SkillGlyph") as Label
		glyph.text = key
		(stack.get_node("KeyBadge") as Label).text = key
		_skill_icons.append(icon)
		_skill_glyphs.append(glyph)
		_skill_cooldown_masks.append(stack.get_node("CooldownMask") as ColorRect)
		_skill_cooldown_labels.append(stack.get_node("CooldownLabel") as Label)
		_skill_slots.append(slot)


func _build_equipment(parent: VBoxContainer) -> void:
	var content := EQUIPMENT_CONTENT_SCENE.instantiate() as HBoxContainer
	parent.add_child(content)
	var row1 := content.get_node("EquipCluster/EquipRow1") as HBoxContainer
	var row2 := content.get_node("EquipCluster/EquipRow2") as HBoxContainer
	for index in 3:
		row1.add_child(_make_equipment_slot(index + 1, "装", str(index + 1), false))
	row1.add_child(_make_equipment_slot(0, "特", "G", true))
	for index in range(3, 6):
		row2.add_child(_make_equipment_slot(index + 1, "装", str(index + 1), false))


func _make_equipment_slot(index: int, glyph: String, key_text: String, is_special: bool) -> AspectRatioContainer:
	var frame := (SPECIAL_EQUIPMENT_SLOT_SCENE if is_special else EQUIPMENT_SLOT_SCENE).instantiate() as AspectRatioContainer
	frame.name = "SpecialFrame" if is_special else ("EquipFrame%d" % index)
	var slot := frame.get_node("EquipmentSlot") as PanelContainer
	slot.name = "SpecialEquipmentSlot" if is_special else ("EquipmentSlot%d" % index)
	(slot.get_node("Glyph") as Label).text = glyph
	(slot.get_node("Hotkey") as Label).text = key_text
	return frame


func _add_debug_panel(parent: VBoxContainer, panel_name: String, title: String, collapsed: bool, body_builder: Callable) -> void:
	var panel := PanelContainer.new()
	panel.name = panel_name
	panel.add_theme_stylebox_override("panel", _debug_style())
	parent.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 0)
	panel.add_child(vbox)
	var head := Button.new()
	head.name = "Header"
	head.text = "%s    %s" % [title, "⌄" if collapsed else "⌃"]
	head.flat = true
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_theme_font_size_override("font_size", 12)
	vbox.add_child(head)
	var body := VBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", 3)
	body.visible = not collapsed
	vbox.add_child(body)
	body_builder.call(body)
	head.pressed.connect(func() -> void:
		body.visible = not body.visible
		head.text = "%s    %s" % [title, "⌄" if not body.visible else "⌃"]
	)


func _build_metrics_body(body: VBoxContainer) -> void:
	var tabs := HBoxContainer.new()
	tabs.name = "MetricTabs"
	tabs.add_theme_constant_override("separation", 4)
	body.add_child(tabs)
	for tab: Array in [["伤害", &"damage"], ["治疗", &"healing"], ["Buff", &"buff"]]:
		var button := Button.new()
		button.text = String(tab[0])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 22
		button.add_theme_font_size_override("font_size", 10)
		button.pressed.connect(_set_metrics_mode.bind(StringName(tab[1])))
		tabs.add_child(button)
	_metrics_summary = Label.new()
	_metrics_summary.name = "EncounterSummary"
	_metrics_summary.add_theme_font_size_override("font_size", 10)
	_metrics_summary.modulate = Color(0.78, 0.88, 0.91)
	body.add_child(_metrics_summary)
	var scroll := ScrollContainer.new()
	scroll.name = "MetricRowsScroll"
	scroll.custom_minimum_size = Vector2(0, 118)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_metrics_rows = VBoxContainer.new()
	_metrics_rows.name = "MetricRows"
	_metrics_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_metrics_rows.add_theme_constant_override("separation", 5)
	scroll.add_child(_metrics_rows)
	var reset := Button.new()
	reset.name = "ResetEncounterStats"
	reset.text = "重置本场统计"
	reset.custom_minimum_size.y = 21
	reset.add_theme_font_size_override("font_size", 9)
	reset.pressed.connect(_reset_combat_metrics)
	body.add_child(reset)


func _set_metrics_mode(mode: StringName) -> void:
	_metrics_mode = mode
	_refresh_combat_metrics()


func _reset_combat_metrics() -> void:
	var combat_stats := get_node_or_null("/root/CombatStats")
	if combat_stats != null:
		combat_stats.call("reset_encounter")


func _refresh_combat_metrics() -> void:
	if _metrics_rows == null or _metrics_summary == null:
		return
	for child: Node in _metrics_rows.get_children():
		_metrics_rows.remove_child(child)
		child.queue_free()
	var combat_stats := get_node_or_null("/root/CombatStats")
	if combat_stats == null:
		_metrics_summary.text = "战斗事件统计不可用"
		return
	if _metrics_mode == &"buff":
		var buff_data: Dictionary = combat_stats.call("buff_uptime_snapshot")
		var buffs: Array = buff_data.rows
		var encounter_seconds := maxf(float(buff_data.elapsed), 0.1)
		_metrics_summary.text = "Buff 覆盖时间 · 本场 %.0f 秒" % encounter_seconds
		if buffs.is_empty():
			_add_empty_metric_row("等待 Buff 事件…")
			return
		for buff: Dictionary in buffs:
			var uptime := minf(1.0, float(buff.seconds) / encounter_seconds)
			var buff_parts := String(buff.name).split(":", false, 1)
			var owner_name := String(buff_parts[1]) if buff_parts.size() > 1 else ""
			var buff_name := String(buff_parts[0])
			buff_name = buff_name.replace("breaker_speed", "破舰强化")
			buff_name = buff_name.replace("black_sail", "黑帆守护")
			buff_name = buff_name.replace("seven_seas_rum", "七海酒桶")
			_add_metric_entry("%s · %s" % [owner_name, buff_name], "覆盖 %.1f 秒" % float(buff.seconds), Color(0.76, 0.63, 1.0), "%.0f%%" % (uptime * 100.0), uptime, Color(0.70, 0.49, 0.96))
		return
	var snapshot: Dictionary = combat_stats.call("snapshot", _metrics_mode)
	var rows: Array = snapshot.rows
	var total := 0.0
	var window_total := 0.0
	for row: Dictionary in rows:
		total += float(row.total)
		window_total += float(row.window)
	var rate_label := "DPS" if _metrics_mode == &"damage" else "HPS"
	var unit_label := "总伤害" if _metrics_mode == &"damage" else "有效治疗"
	_metrics_summary.text = "%s %.0f · 10 秒 %.0f · 战斗 %.0f 秒" % [unit_label, total, window_total, float(snapshot.elapsed)]
	if rows.is_empty():
		_add_empty_metric_row("等待战斗事件…")
		return
	for row: Dictionary in rows:
		var actions: Dictionary = row.actions
		var top_action := ""
		var top_value := -1.0
		for action: String in actions:
			if float(actions[action]) > top_value:
				top_value = float(actions[action])
				top_action = action
		var share := float(row.total) / maxf(total, 1.0)
		if top_action.begins_with("attack"):
			top_action = "普攻"
		var detail := "%s · %d 次 · 占比 %.0f%%" % [top_action, int(row.events), share * 100.0]
		var value_text := "%.0f · %s %.0f" % [float(row.total), rate_label, float(row.rate)]
		var title_color := _team_color(String(row.team))
		var metric_color := Color(0.24, 0.76, 0.96) if _metrics_mode == &"damage" else Color(0.27, 0.86, 0.58)
		_add_metric_entry(String(row.name), detail, title_color, value_text, share, metric_color, _team_display_name(String(row.team)))


func _add_empty_metric_row(message: String) -> void:
	var label := Label.new()
	label.text = message
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.modulate = Color(0.63, 0.69, 0.73)
	_metrics_rows.add_child(label)


func _team_color(team: String) -> Color:
	if team == "friendly":
		return Color(0.50, 0.83, 1.0)
	if team == "enemy":
		return Color(1.0, 0.53, 0.46)
	return Color(0.88, 0.80, 0.53)


func _team_display_name(team: String) -> String:
	match team:
		"friendly": return "蓝方"
		"enemy": return "红方"
		"neutral": return "中立"
	return "阵营未知"


func _add_metric_entry(title: String, detail: String, accent: Color, value_text := "", progress := -1.0, progress_color := Color.WHITE, tooltip := "") -> void:
	var entry := VBoxContainer.new()
	entry.add_theme_constant_override("separation", 1)
	_metrics_rows.add_child(entry)
	var header := HBoxContainer.new()
	entry.add_child(header)
	var title_label := Label.new()
	title_label.text = title
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_font_size_override("font_size", 10)
	title_label.modulate = accent
	title_label.tooltip_text = tooltip
	header.add_child(title_label)
	if not value_text.is_empty():
		var value := Label.new()
		value.text = value_text
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.custom_minimum_size.x = 138
		value.add_theme_font_size_override("font_size", 10)
		header.add_child(value)
	if progress >= 0.0:
		var bar := ProgressBar.new()
		bar.name = "ContributionBar"
		bar.custom_minimum_size = Vector2(0, 6)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = clampf(progress * 100.0, 0.0, 100.0)
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0.01, 0.025, 0.04, 0.9)
		track.content_margin_left = 0.0
		track.content_margin_right = 0.0
		track.content_margin_top = 0.0
		track.content_margin_bottom = 0.0
		track.set_corner_radius_all(3)
		var fill := StyleBoxFlat.new()
		fill.bg_color = progress_color
		fill.content_margin_left = 0.0
		fill.content_margin_right = 0.0
		fill.content_margin_top = 0.0
		fill.content_margin_bottom = 0.0
		fill.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("background", track)
		bar.add_theme_stylebox_override("fill", fill)
		entry.add_child(bar)
	var detail_label := Label.new()
	detail_label.text = detail
	detail_label.add_theme_font_size_override("font_size", 8)
	detail_label.modulate = Color(0.69, 0.75, 0.78)
	entry.add_child(detail_label)


func _build_training_body(body: VBoxContainer) -> void:
	var runtime := get_parent().get_node_or_null("TrainingRosterRuntime")
	if runtime == null:
		push_error("Training tools require a TrainingRosterRuntime sibling")
		return
	_roster_panel = TrainingRosterPanel.new()
	_roster_panel.roster_changed.connect(runtime.apply_roster)
	_roster_panel.training_units_changed.connect(runtime.apply_training_units)
	_roster_panel.name = "TrainingRosterPanel"
	body.add_child(_roster_panel)


## Swap the focus pointer (19) for diagnostic labels (20). Camera culling
## preserves the visibility lifecycle of units that die, respawn or join.
func _bind_view_options(debug: VBoxContainer) -> void:
	var panel := debug.get_node("AIDebugPanel") as PanelContainer
	debug.move_child(panel, -1)
	panel.add_theme_stylebox_override("panel", _debug_style())
	var header := panel.get_node("VBox/Header") as Button
	var body := panel.get_node("VBox/Body") as VBoxContainer
	header.toggled.connect(func(open: bool) -> void:
		body.visible = open
		header.text = "视图辅助    %s" % ("⌃" if open else "⌄")
	)
	var labels := body.get_node("UnitLabels") as CheckBox
	labels.toggled.connect(func(enabled: bool) -> void:
		_proxy_camera.set_cull_mask_value(19, not enabled)
		_proxy_camera.set_cull_mask_value(20, enabled)
	)
	var grid := body.get_node("MeterGrid") as CheckBox
	grid.toggled.connect(grid_visibility_changed.emit)
	_bind_awakening_options(body.get_node("Awakening"))


func _bind_awakening_options(row: HBoxContainer) -> void:
	var presentation := get_node("/root/AwakeningCutIn") as AwakeningCutInManager
	var frequency := row.get_node("Frequency") as OptionButton
	var voice := row.get_node("Voice") as CheckBox
	frequency.select(presentation.frequency)
	voice.set_pressed_no_signal(presentation.voice_enabled)
	voice.disabled = presentation.frequency == AwakeningCutInManager.Frequency.OFF
	frequency.item_selected.connect(func(index: int) -> void:
		presentation.frequency = frequency.get_item_id(index) as AwakeningCutInManager.Frequency
		voice.disabled = presentation.frequency == AwakeningCutInManager.Frequency.OFF
	)
	voice.toggled.connect(func(enabled: bool) -> void:
		presentation.voice_enabled = enabled
	)


func _bind_framing_inputs() -> void:
	var body := get_debug_drawer().get_node("AIDebugPanel/VBox/Body")
	var angles := body.get_node("Angles")
	var pitch := angles.get_node("Pitch") as HSlider
	var yaw := angles.get_node("Yaw") as HSlider
	var zoom := angles.get_node("Zoom") as HSlider
	var initial := _source_camera.rotation_degrees
	var refresh := func() -> void:
		angles.get_node("PitchValue").text = "%s°" % String.num(pitch.value, 1)
		angles.get_node("YawValue").text = "%s°" % String.num(yaw.value, 1)
		angles.get_node("ZoomValue").text = "%d%%" % zoom.value
	var update := func() -> void:
		refresh.call()
		framing_changed.emit(pitch.value, yaw.value, zoom.value / 100.0)
	var reset := func() -> void:
		pitch.set_value_no_signal(-initial.x)
		yaw.set_value_no_signal(initial.y)
		zoom.set_value_no_signal(100.0)
		refresh.call()
	for slider: HSlider in [pitch, yaw, zoom]:
		slider.value_changed.connect(update.unbind(1))
	body.get_node("Reset").pressed.connect(reset)
	body.get_node("Reset").pressed.connect(framing_reset_requested.emit)
	reset.call()


func _on_team_slot_gui_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		select_hero(index, true)


func _on_roster_changed(team: StringName, _heroes: Array[StringName]) -> void:
	if team == &"friendly":
		_refresh_team_roster()


func _refresh_team_roster() -> void:
	var previously_selected := _selected_hero
	_team_heroes = _get_friendly_roster_heroes()
	for child: Node in _team_slot_row.get_children():
		_team_slot_row.remove_child(child)
		child.queue_free()
	_team_slots.clear()
	for index in TEAM_SLOT_COUNT:
		var seat := Control.new()
		seat.name = "HeroSeat%d" % (index + 1)
		seat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seat.size_flags_vertical = Control.SIZE_EXPAND_FILL
		seat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_team_slot_row.add_child(seat)
		if index < _team_heroes.size():
			_team_slots.append(_make_team_slot(_team_heroes[index], index, seat))
	for hero: Node3D in _team_heroes:
		if hero is HeroInstance and not hero.control_authority_changed.is_connected(_on_control_authority_changed):
			hero.control_authority_changed.connect(_on_control_authority_changed)
	if _team_heroes.is_empty():
		if is_instance_valid(_selected_hero):
			_selected_hero.call("set_outline_selected", false)
		_selected_hero = null
		_selected_index = 0
		if previously_selected != null:
			selected_hero_changed.emit(null, -1)
		_update_control_mode()
		_update_current_hero_data()
		return
	select_hero(_team_heroes.find(previously_selected) if is_instance_valid(previously_selected) and _team_heroes.has(previously_selected) else 0, false)
	_update_team_health_bars()


func _get_friendly_roster_heroes() -> Array[Node3D]:
	var result: Array[Node3D] = []
	if _roster_panel == null or get_tree().current_scene == null:
		return result
	var characters := get_tree().current_scene.get_node_or_null("Characters")
	if characters == null:
		return result
	var roster_ids: Array = _roster_panel.roster.get(&"friendly", [])
	for hero_id: StringName in roster_ids:
		for candidate: Node in characters.get_children():
			if not candidate.is_in_group(&"friendly_actor"):
				continue
			if not candidate is Node3D or not candidate.has_method("get_combat_unit_definition"):
				continue
			var definition := candidate.call("get_combat_unit_definition") as UnitDefinition
			if definition != null and definition.id == hero_id and candidate.is_inside_tree() and not candidate.is_queued_for_deletion():
				result.append(candidate as Node3D)
				break
	return result


func _refresh_selection() -> void:
	for slot_index in _team_slots.size():
		var slot := _team_slots[slot_index]
		slot.add_theme_stylebox_override("panel", _slot_style(slot_index == _selected_index))
	_update_current_hero_data()
	_update_control_mode()


func _select_hero(index: int, announce: bool) -> void:
	select_hero(index, announce)


func _on_control_authority_changed(_authority: HeroInstance.ControlAuthority) -> void:
	_update_control_mode()


func _update_control_mode() -> void:
	var hero := get_selected_hero()
	var manual := hero != null and hero.is_player_controlled()
	_control_mode_label.text = "MANUAL" if manual else ("AUTO" if hero != null else "—")
	_control_mode_label.modulate = Color(0.65, 1.0, 1.0) if manual else Color(0.8, 0.8, 0.85, 0.7)
	for index in _team_slots.size():
		var badge := _team_slots[index].find_child("AuthorityBadge", true, false) as Label
		var slot_hero := _team_heroes[index] as HeroInstance if is_instance_valid(_team_heroes[index]) else null
		badge.text = "M" if is_instance_valid(slot_hero) and slot_hero.is_player_controlled() else "A"


func _update_current_hero_data() -> void:
	if not is_instance_valid(_selected_hero):
		_portrait_texture.texture = null
		_portrait_fallback_label.text = "—"
		_name_label.text = "无出战英雄"
		_level_label.text = ""
		_role_label.text = "请在训练编队中启用英雄"
		_hp_fill.get_parent().visible = false
		_mp_fill.get_parent().visible = false
		_update_skill_bar()
		return
	var portrait := _hero_portrait(_selected_hero)
	_portrait_texture.texture = portrait
	_portrait_fallback_label.text = "" if portrait != null else _hero_short_name(_selected_hero)
	_name_label.text = _hero_display_name(_selected_hero)
	_role_label.text = _hero_role_text(_selected_hero)
	var level := 1
	if _has_property(_selected_hero, &"level"):
		level = int(_selected_hero.get("level"))
	elif _has_property(_selected_hero, &"current_level"):
		level = int(_selected_hero.get("current_level"))
	_level_label.text = "Lv. %d" % maxi(level, 1)
	var max_health := float(_selected_hero.get("max_health")) if _has_property(_selected_hero, &"max_health") else 0.0
	var current_health := float(_selected_hero.get("current_health")) if _has_property(_selected_hero, &"current_health") else max_health
	_hp_fill.get_parent().visible = max_health > 0.0
	if max_health > 0.0:
		_hp_fill.anchor_right = clampf(current_health / max_health, 0.0, 1.0)
		_hp_text.text = "HP %d / %d" % [roundi(maxf(current_health, 0.0)), roundi(max_health)]
	var current_mana_property := &"current_mana" if _has_property(_selected_hero, &"current_mana") else &"current_mp"
	var max_mana_property := &"max_mana" if _has_property(_selected_hero, &"max_mana") else &"max_mp"
	var has_mana := _has_property(_selected_hero, current_mana_property) and _has_property(_selected_hero, max_mana_property)
	var max_mana := float(_selected_hero.get(max_mana_property)) if has_mana else 0.0
	_mp_fill.get_parent().visible = has_mana and max_mana > 0.0
	if has_mana and max_mana > 0.0:
		var current_mana := float(_selected_hero.get(current_mana_property))
		_mp_fill.anchor_right = clampf(current_mana / max_mana, 0.0, 1.0)
		_mp_text.text = "MP %d / %d" % [roundi(maxf(current_mana, 0.0)), roundi(max_mana)]
	_update_skill_bar()


func _update_skill_bar() -> void:
	var database := CombatData.database()
	var unit_definition := _hero_unit_definition(_selected_hero)
	for index in _skill_icons.size():
		var skill_slot := StringName(SKILL_KEYS[index].to_lower())
		var skill: SkillDefinition
		if database != null and unit_definition != null:
			for skill_id: StringName in unit_definition.skill_ids:
				var candidate := database.get_skill(skill_id)
				if candidate != null and candidate.source_slot == skill_slot:
					skill = candidate
					break
		var icon: Texture2D
		if database != null and skill != null and not skill.icon_profile_id.is_empty():
			var icon_profile := database.get_asset_profile(skill.icon_profile_id)
			if icon_profile != null and icon_profile.asset_type == "skill_icon" and ResourceLoader.exists(icon_profile.resource_file):
				icon = load(icon_profile.resource_file) as Texture2D
		_skill_icons[index].texture = icon
		_skill_icons[index].visible = icon != null
		_skill_glyphs[index].visible = icon == null
		var skill_name := skill.display_name if skill != null else SKILL_KEYS[index]
		var cooldown: Dictionary = _selected_hero.call("get_skill_cooldown_state", skill_slot) if is_instance_valid(_selected_hero) and _selected_hero.has_method("get_skill_cooldown_state") else {}
		var remaining := maxf(float(cooldown.get("remaining", 0.0)), 0.0)
		var total := maxf(float(cooldown.get("total", 0.0)), 0.0)
		var cooling := remaining > 0.05
		_skill_cooldown_masks[index].visible = cooling
		_skill_cooldown_labels[index].visible = cooling
		_skill_cooldown_labels[index].text = _format_cooldown(remaining)
		_skill_slots[index].tooltip_text = "%s  %s\n冷却：%.1f 秒%s" % [SKILL_KEYS[index], skill_name, total, "（冷却中）" if cooling else "（就绪）"]


func _format_cooldown(seconds: float) -> String:
	var remaining := ceili(seconds)
	if remaining >= 60:
		return "%d:%02d" % [floori(float(remaining) / 60.0), remaining % 60]
	return str(remaining)


func _update_team_health_bars() -> void:
	for index in mini(_team_heroes.size(), _team_slots.size()):
		var fill := _team_slots[index].find_child("MiniHpFill", true, false) as ColorRect
		if fill != null:
			fill.anchor_right = _health_ratio(_team_heroes[index])


func _health_ratio(hero: Node) -> float:
	if not is_instance_valid(hero) or not _has_property(hero, &"max_health") or not _has_property(hero, &"current_health"):
		return 0.0
	var maximum := float(hero.get("max_health"))
	return clampf(float(hero.get("current_health")) / maxf(maximum, 1.0), 0.0, 1.0)


func _hero_unit_definition(hero: Node) -> UnitDefinition:
	if not is_instance_valid(hero) or not hero.has_method("get_combat_unit_definition"):
		return null
	return hero.call("get_combat_unit_definition") as UnitDefinition


func _hero_portrait(hero: Node) -> Texture2D:
	var unit_definition := _hero_unit_definition(hero)
	if unit_definition == null or unit_definition.portrait_profile_id.is_empty():
		return null
	if _portrait_texture_cache.has(unit_definition.portrait_profile_id):
		return _portrait_texture_cache[unit_definition.portrait_profile_id] as Texture2D
	var database := CombatData.database()
	if database == null:
		return null
	var profile := database.get_asset_profile(unit_definition.portrait_profile_id)
	if profile == null or profile.asset_type != "hero_portrait" or not ResourceLoader.exists(profile.resource_file):
		return null
	var texture := load(profile.resource_file) as Texture2D
	if texture != null:
		_portrait_texture_cache[unit_definition.portrait_profile_id] = texture
	return texture


func _hero_role_text(hero: Node) -> String:
	var definition := _hero_unit_definition(hero)
	if definition == null:
		return "英雄"
	var database := CombatData.database()
	if database == null:
		return String(definition.role)
	var hero_class := database.get_hero_class(definition.class_id)
	if hero_class != null:
		return String(hero_class.get("display_name"))
	return String(definition.role)


func _hero_display_name(hero: Node) -> String:
	if hero != null and hero.has_method("get_display_name"):
		return String(hero.call("get_display_name"))
	return String(hero.name) if hero != null else "未知英雄"


func _hero_short_name(hero: Node) -> String:
	var display_name := _hero_display_name(hero)
	return display_name.substr(0, 1) if not display_name.is_empty() else "?"


func _has_property(object: Object, property_name: StringName) -> bool:
	for property: Dictionary in object.get_property_list():
		if StringName(property.name) == property_name:
			return true
	return false




func _slot_style(selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.07, 0.35)
	style.border_color = Color(1, 1, 1, 0.76) if selected else Color(1, 1, 1, 0.24)
	style.set_border_width_all(2 if selected else 1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 3
	style.content_margin_right = 3
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style








func _debug_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.09, 0.125, 0.89)
	style.border_color = Color(0.87, 0.73, 0.44, 0.48)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 3
	style.content_margin_bottom = 6
	return style
