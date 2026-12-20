extends RefCounted


## Release the fixture after the last assertion. The cut-in voice lives on an
## autoload and can outlive the stage. Audio playback is retired on the mixer
## thread, so even a freed stage needs time for several mixes before tree.quit().
static func release(tree: SceneTree, stage: Node = null) -> void:
	if is_instance_valid(stage):
		stage.queue_free()
	var cutin := tree.root.get_node("AwakeningCutIn") as AwakeningCutInManager
	cutin.pending_requests.clear()
	cutin.voice_player.stop()
	for slot: AwakeningCutInSlot in cutin.slots:
		slot.stop_immediately()
	cutin.active_slots.clear()
	await tree.process_frame
	# A fixed FPS replay or a slow screenshot can advance game time by several
	# mixes in one frame. Audio keeps its own real-time clock in both cases.
	var release_at := Time.get_ticks_msec() + 200
	while Time.get_ticks_msec() < release_at:
		await tree.process_frame
