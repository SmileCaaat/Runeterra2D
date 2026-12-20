class_name CampaignClock
extends Node

## Client-side world owner. Single-player needs no network. A LAN host keeps
## its own simulation. A guest instead keeps its local journey in memory and
## can return to it without importing the host's state or another party.
signal world_changed
signal visiting(active: bool)
## Emitted once, after the host assigns a resident. This opaque local file
## key is never sent back to a peer or included in a community checkpoint.
signal guest_ready(album_id: String)

var world: OverlandWorld
var local_id := 1
var connected := false
var status := ""
var address := "127.0.0.1:32271"
var session: CampaignSession
var residents: Dictionary = {}
var _home: OverlandWorld
var _album_key := ""
var _accumulated := 0.0


func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_process(false)


## Lazy start keeps the F6 laboratory independent. A CLI client and the
## campaign menu both call the same host / guest code.
func launch() -> bool:
	if world!=null:
		return connected or session!=null
	world=OverlandWorld.new()
	if not world.start(true):
		world=null
		return false
	world.add_traveler(1,"晨星旅团")
	connected=true
	status="本地旅程"
	set_process(true)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--world-host=") or arg.begins_with("--world-join="):
			share(arg.get_slice("=",1),arg.begins_with("--world-host="))
			break
	return true


func is_guest() -> bool:
	return _home!=null


func resting_count() -> int:
	return session.resting if is_guest() else world.absent.size()


## Start listening only when explicitly requested. Guest connection never
## advances the local clock or loses unsaved local progress.
func share(endpoint: String, host: bool, identity := PackedByteArray()) -> bool:
	if session!=null or world==null or not connected or party().get("inside",false):
		return false
	var problem:=CampaignSession.endpoint_error(endpoint.strip_edges())
	if not problem.is_empty():
		status=problem
		return false
	address=endpoint.strip_edges()
	var new_session:=CampaignSession.new()
	var source:=world
	if not host:
		source=OverlandWorld.new()
		if not source.start(false):
			return false
		if identity.is_empty():
			identity=CampaignSession.device_key(address)
	else:
		new_session.residents=residents
	if not new_session.open(source,address,host,identity):
		status=new_session.error
		new_session.close()
		return false
	session=new_session
	connected=host
	status="旅团主机" if host else "正在寻找旅团…"
	if not host:
		_album_key=(address+"#"+identity.hex_encode()).sha256_text()
		_home=world
		world=source
		local_id=0
		visiting.emit(true)
		world_changed.emit()
	return true


## Restore the local expedition after leaving, a rejected join, or a timeout.
func disconnect_world() -> void:
	if session==null:
		return
	session.close()
	session=null
	status="本地旅程"
	connected=true
	local_id=1
	if is_guest():
		world=_home
		_home=null
		_album_key=""
		visiting.emit(false)
		world_changed.emit()


## Only replace a local world with a validated authoritative snapshot.
func restore(record: Dictionary) -> bool:
	if session!=null or not record.has_all(["world","residents"]) or not record.world.parties.has(1):
		return false
	world=record.world
	residents=record.residents
	_accumulated=0.0
	world_changed.emit()
	return true


## UI reads its own company. Other travelers do not share private route data.
func party() -> Dictionary:
	return world.parties.get(local_id,{}) if world!=null else {}


## A remote success only submits intent. Scene transitions must wait for the
## authoritative inside flag. No UI control can supply a player identity.
func order(action: String, point := Vector2.ZERO, site := "", option := 0, stamp := -1) -> bool:
	if not connected:
		return false
	if session!=null:
		return session.order(action,point,site,option,stamp)
	return world.command(local_id,action,point,site,option,stamp)


func _process(delta: float) -> void:
	if session!=null:
		session.poll()
		if is_guest():
			var arriving:=not connected and session.ready
			connected=session.ready
			local_id=session.local_id
			if arriving:
				guest_ready.emit((_album_key+"#"+str(local_id)).sha256_text().left(24))
			if not session.error.is_empty():
				status=session.error
			elif connected:
				status="联机旅程"
			return
	_accumulated+=delta
	while _accumulated>=OverlandWorld.STEP:
		_accumulated-=OverlandWorld.STEP
		world.advance()
	if session!=null:
		session.publish()


func _exit_tree() -> void:
	if session!=null:
		session.close()
