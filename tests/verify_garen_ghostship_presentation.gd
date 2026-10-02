extends SceneTree
## Checks normalized presentation timing and transient cleanup independently of combat damage.
func _initialize() -> void:
	var packed := load("res://assets/vfx/garen_ghostship/garen_ghostship_vfx.tscn") as PackedScene
	if packed == null:
		push_error("Required ghostship scene did not load")
		quit(1)
		return
	var ship := packed.instantiate() as Node3D
	root.add_child(ship)
	await process_frame
	var splash_texture := load("res://assets/vfx/garen_ghostship/textures/water_fan_generated.png") as Texture2D
	var small_texture := maxi(splash_texture.get_width(), splash_texture.get_height()) <= 512
	var animator := ship.get_node("AnimationPlayer") as AnimationPlayer
	var editable := animator.has_animation("flight") and is_equal_approx(animator.get_animation("flight").length, 1.0)
	var charge_distance: float = ship.charge_distance
	var target := Vector3(5, 0, 0)
	ship.call("play_flight", target, 1.35, 1.0)
	var full_runup := is_equal_approx(target.x - ship.global_position.x, charge_distance)
	var underground: bool = ship.get_node("Motion").position.y < -4.0
	await create_timer(0.3).timeout
	var emerging: bool = ship.get_node("Motion").position.y > -1.0 and ship.global_position.x < target.x
	var wake := ship.get_node("Wake/FoamWake") as CPUParticles3D
	var soft_particles := not wake.local_coords and wake.color_ramp != null and wake.scale_amount_curve != null
	ship.call("trigger_impact")
	var locked_impact := ship.global_position.distance_to(target + Vector3.UP * 0.42) < 0.001
	var broken: bool = not ship.get_node("Motion/ShipMesh").visible and ship.get_node("Motion/CrashFragments").visible and ship.get_node("Motion/CrashFragments").get_child_count() == 12
	await create_timer(3.4).timeout
	var cleaned := not is_instance_valid(ship)
	var reverse := packed.instantiate() as Node3D
	root.add_child(reverse)
	reverse.call("play_flight", Vector3(-1, 0, 2), 1.35, -1.0)
	var reverse_runup := reverse.global_position.distance_to(Vector3(-1 + charge_distance, 0.42, 2)) < 0.001
	reverse.queue_free()
	var passed: bool = full_runup and reverse_runup and small_texture and editable and underground and emerging and soft_particles and locked_impact and broken and cleaned
	print("RUNUP forward=%s reverse=%s distance=%.1f" % [full_runup, reverse_runup, charge_distance])
	print("GHOSTSHIP_PRESENTATION texture512=%s editable=%s underground=%s emergence=%s soft_particles=%s locked_impact=%s fragments=%s cleanup=%s" % [small_texture, editable, underground, emerging, soft_particles, locked_impact, broken, cleaned])
	quit(0 if passed else 1)
