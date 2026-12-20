class_name JourneyDirector
extends CanvasLayer

## Only this autoload changes adventure scenes. Scene paths also allow F6 to open
## the training room directly without synthesizing a city visit or a fight.
const MAP := "res://scenes/adventure/world_map.tscn"
const CITY := "res://scenes/adventure/city.tscn"
const FIELD := "res://scenes/adventure/field_battle.tscn"
const RELIEF := "res://scenes/adventure/relief_report.tscn"
const DUEL := "res://scenes/adventure/duel.tscn"
const REPORT := "res://scenes/adventure/report.tscn"
const TRAINING := "res://DNF_Style_Prototype.tscn"

## Sent after the new scene entered the tree and the curtain opened. Before this
## signal a duel must not advance its clock, run AI or accept directional input.
signal arrived

var trip := Expedition.new()
var changing := false
var store := CampaignStore.new()
## Value-only field receipt. Never store actor/node references across scenes.
var relief := {}
var _local_trip: Expedition
var _guest_album := ""
@onready var _clock: CampaignClock = get_node("/root/Campaign")
@onready var _curtain: ColorRect = $Curtain
@onready var _caption: Label = $Curtain/Caption


func _ready() -> void:
	_clock.visiting.connect(_visit_world)
	_clock.guest_ready.connect(_open_album)


func _visit_world(active: bool) -> void:
	if active:
		_local_trip=trip
		trip=Expedition.new()
	else:
		if trip.keepsakes_changed.is_connected(_write_album):
			trip.keepsakes_changed.disconnect(_write_album)
		_guest_album=""
		trip=_local_trip
		_local_trip=null


## Keep guest cosmetics local to this resident on this device. Never copy
## positions, resources, route instructions or live encounters into this file.
func _open_album(album_id: String) -> void:
	var path:="user://visitor-"+album_id+".bin"
	if FileAccess.file_exists(path):
		var file:=FileAccess.open(path,FileAccess.READ)
		if file==null or file.get_length()>256:
			push_error("无法打开访客手记，已保留原文件。")
			return
		var data: Variant=file.get_var(false)
		file.close()
		if not data is Array or data.size()!=3 or data[0]!=1 or not data[1] is String or not Expedition.LEADERS.has(StringName(data[1])) or not data[2] is int or data[2]<0:
			push_error("无法读取访客手记，已保留原文件。")
			return
		trip.leader=StringName(data[1])
		trip.seals=data[2]
	_guest_album=path
	trip.keepsakes_changed.connect(_write_album)


func _write_album() -> void:
	if _guest_album.is_empty():
		return
	var target:=ProjectSettings.globalize_path(_guest_album)
	var file:=FileAccess.open(target+".new",FileAccess.WRITE)
	if not file or not file.store_var([1,String(trip.leader),trip.seals],false):
		push_error("无法保存访客手记。")
		return
	file.close()
	if DirAccess.rename_absolute(target+".new",target)!=OK:
		push_error("访客手记更新失败。")


## Persist at a stable map boundary. An explicit LAN host can save its
## members, but reading a save is restricted to disconnected local play.
func save_journey() -> String:
	if not at(MAP) or _clock.is_guest() or _clock.party().get("inside",false):
		return "回到本地大地图后再保存。"
	var visit:={"leader":String(trip.leader),"seals":trip.seals,"range":trip.chart_range,"politics":trip.political_view,"ocean":AtlasArt.ocean}
	if not store.write(_clock.world,_clock.residents,visit):
		return store.reason
	return "旅程已保存。行军路线、旅团和各地事务都会保留。"


## Validate before changing either local state. A failed read leaves the
## currently running world and expedition untouched.
func load_journey() -> String:
	if not at(MAP) or _clock.session!=null or _clock.party().get("inside",false):
		return "请先离开联机世界，再读取本地旅程。"
	var record:=store.read()
	if record.is_empty():
		return store.reason
	var data: Dictionary=record.visit
	if not data.has_all(["leader","seals","range","politics"]) or not Expedition.LEADERS.has(StringName(data.leader)):
		return "旅团领队的记录无法读取。"
	var restored:=Expedition.new()
	restored.leader=StringName(data.leader)
	restored.seals=data.seals
	restored.chart_range=data.range
	restored.political_view=data.politics
	var prior:=trip
	var style:=AtlasArt.ocean
	trip=restored
	AtlasArt.ocean=bool(data.get("ocean",false))
	if not _clock.restore(record):
		trip=prior
		AtlasArt.ocean=style
		return "读取旅程失败。"
	return "已继续上次旅程。"


## Guard synchronous input and repeated physics contacts during a scene handoff.
func at(path: String) -> bool:
	var scene := get_tree().current_scene
	return not changing and scene != null and scene.scene_file_path == path


## The world host confirms arrival before the local exploration scene can open.
func enter_city() -> bool:
	var campaign := get_node("/root/Campaign") as CampaignClock
	if not at(MAP) or not campaign.party().get("inside",false) or not _reserve(CITY):
		return false
	trip.enter_city()
	_change(CITY, "德 玛 西 亚 雄 都")
	return true


## Resume the same party on the same map tile, including after a loss.
func leave_city() -> bool:
	if not at(CITY) or not trip.encounter.is_empty() or not _reserve(MAP):
		return false
	get_node("/root/Campaign").order("leave")
	trip.location = &""
	_change(MAP, "符 文 大 陆")
	return true


## Reserve the encounter and return marker synchronously, before the first await.
func meet_guard(position: Vector3, direction: Vector2) -> bool:
	if not at(CITY) or trip.location != Expedition.CITY or trip.defeated or not trip.encounter.is_empty():
		return false
	if not _reserve(DUEL):
		return false
	trip.meet_guard(position, direction)
	_change(DUEL, "城 门 试 炼")
	return true


## Called once at the end of the damage batch. Snapshot while both actors are
## valid, then remove the entire arena *before* another physics tick or timer.
func report_duel(outcome: StringName, elapsed: float) -> bool:
	if not at(DUEL) or trip.encounter != Expedition.GUARD or not trip.report.is_empty():
		return false
	if outcome not in [Expedition.WIN, Expedition.LOSS, Expedition.DRAW] or not _reserve(REPORT):
		return false
	var stats := get_node("/root/CombatStats")
	trip.finish(outcome, elapsed, stats.snapshot(&"damage"), stats.snapshot(&"healing"))
	_change(REPORT, "", true)
	return true


## Return policy belongs to the journey. Only a victory consumes the guard.
func return_to_city() -> bool:
	if not at(REPORT) or trip.location != Expedition.CITY or trip.report.is_empty() or not _reserve(CITY):
		return false
	trip.encounter = &""
	_change(CITY, "德 玛 西 亚 雄 都")
	return true


## Only an authoritative job can open a battlefield. A client sending a
## request to a remote host must wait until its private state arrives.
func enter_field() -> bool:
	if not at(MAP) or not _clock.connected:
		return false
	var job: Dictionary=_clock.party().company.band.job
	if job.get("phase","")!="field" or not _reserve(FIELD):
		return false
	relief={"index":job.index,"start":job.start,"line":job.line.duplicate()}
	_change(FIELD,OverlandWorld.Field.A.SITES[job.index].name)
	return true


## A local win unlocks the return journey, never a direct payment. Combat
## statistics are copied before the outgoing battle is released.
func field_result(outcome: StringName, elapsed: float, health: Dictionary) -> bool:
	if not at(FIELD) or relief.is_empty() or not _reserve(RELIEF):
		return false
	relief.outcome=outcome
	relief.elapsed=elapsed
	relief.health=health.duplicate()
	relief.damage=0
	for row: Dictionary in get_node("/root/CombatStats").snapshot(&"damage").rows:
		if row.team=="friendly":
			relief.damage+=roundi(row.total)
	_change(RELIEF,"",true)
	return true


## During a disconnect the map owns recovery and the world connection UI.
## The old guest's result can never apply to the local journey.
func leave_field() -> bool:
	if not (at(RELIEF) or at(FIELD)) or not _reserve(MAP):
		return false
	relief={}
	_change(MAP,"符 文 大 陆",true)
	return true


## Training never alters a party or submits results.
func open_training() -> bool:
	if not at(MAP) or not _reserve(TRAINING):
		return false
	_change(TRAINING, "训 练 场")
	return true


## Also callable after running the training scene directly from the editor.
func leave_training() -> bool:
	if not at(TRAINING) or not _reserve(MAP):
		return false
	_change(MAP, "符 文 大 陆", true)
	return true


func _reserve(path: String) -> bool:
	if changing:
		return false
	if not ResourceLoader.exists(path, "PackedScene"):
		push_error("Adventure requires scene %s" % path)
		return false
	changing = true
	return true


## The curtain intercepts mouse events. Keyboard and movement handlers check
## changing as well. Terminal combat transitions bypass the outgoing tween.
func _change(path: String, caption: String, immediate := false) -> void:
	_caption.text = caption
	_curtain.visible = true
	if not immediate:
		var close := create_tween()
		close.tween_property(_curtain, "modulate:a", 1.0, 0.18)
		await close.finished
	else:
		_curtain.modulate.a = 1.0
	var previous:=get_tree().current_scene
	var finish_voice:=path in [REPORT,RELIEF] or (previous!=null and previous.scene_file_path in [REPORT,RELIEF])
	var next := load(path) as PackedScene
	if next == null or get_tree().change_scene_to_packed(next) != OK:
		push_error("Could not enter adventure scene %s" % path)
		_curtain.hide()
		_curtain.modulate.a = 0.0
		changing = false
		return
	get_node("/root/AwakeningCutIn").reset_encounter(finish_voice)
	get_node("/root/CombatStats").reset_encounter()
	await get_tree().scene_changed
	var open := create_tween()
	open.tween_property(_curtain, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await open.finished
	_curtain.hide()
	changing = false
	arrived.emit()
