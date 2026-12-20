extends Node

## Installed only in the standalone guild preview. Read the bundled checkpoint
## once, then leave manual save and continue in the preview's own directory.
func _ready() -> void:
	call_deferred("_open")


func _open() -> void:
	var tree:=get_tree()
	if tree.current_scene==null:
		await tree.scene_changed
	var flow:=get_node("/root/GameFlow") as JourneyDirector
	var clock:=get_node("/root/Campaign") as CampaignClock
	if OS.get_user_data_dir().get_file()!="GemheartGuildTour" or clock.session!=null or not flow.at(JourneyDirector.MAP):
		push_error("巡境行会预览只能在独立的本地旅程中启动。")
		tree.quit(1)
		return
	var prior:=flow.store
	flow.store=CampaignStore.new("res://opening")
	var result:=flow.load_journey()
	flow.store=prior
	var p:=clock.party()
	if p.at!="halls" or p.company.band.rank!=3 or p.company.band.joined.count(1)!=12:
		push_error("巡境行会的开局未能读取。"+result)
		tree.quit(1)
		return
	print("GUILD_OPENING members=12 at=",p.at," gold=",p.gold," fame=",p.fame)
	queue_free()
