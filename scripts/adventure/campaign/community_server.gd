extends Node

## Dedicated server entry point. This scene runs in the simulation-only package
## built by tools/community/build_server.py. No game autoloads or 3D dependencies.
const SAVE_TICKS := 300
const REPORT_TICKS := 100
var _host: CampaignSession
var _store: CampaignStore
var _world: OverlandWorld
var _accumulated := 0.0
var _last_bytes := 0
var _last_in := 0
var _last_steps := 0
var _peers := 0
var _run := false
var _control := ""
var _instance := ""
var _next_check := 0


func _ready() -> void:
	Engine.max_fps=20
	Engine.physics_ticks_per_second=10
	var endpoint:=""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--world-stop=") and DisplayServer.get_name()=="headless":
			_request_stop(arg.get_slice("=",1))
			return
		if arg.begins_with("--world-server="):
			endpoint=arg.get_slice("=",1)
	if endpoint.is_empty() or DisplayServer.get_name()!="headless":
		_stop("Start with --headless -- --world-server=IP:PORT")
		return
	var problem:=CampaignSession.endpoint_error(endpoint)
	if not problem.is_empty():
		_stop(problem)
		return
	var port:=endpoint.get_slice(":",1).to_int()
	_store=CampaignStore.new(CampaignStore.SERVER+"-"+str(port))
	_host=CampaignSession.new()
	if _store.exists():
		var archive:=_store.read(true)
		if archive.is_empty():
			_stop("Refusing to overwrite world. "+_store.reason)
			return
		_world=archive.world
		_host.residents=archive.residents
	else:
		_world=OverlandWorld.new()
		if not _world.start(true):
			_stop("Missing required campaign geography.")
			return
	if not _host.open(_world,endpoint,true,PackedByteArray(),true):
		_stop(_host.error)
		return
	_control=_store.prefix+".control"
	_instance="%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if not _write_control("run "+_instance):
		_stop("Cannot open the local shutdown control file.")
		return
	_run=true
	print("COMMUNITY_READY endpoint=",endpoint," tick=",_world.tick," capacity=",CampaignSession.MAX_ONLINE," resting=",_world.absent.size()," directory=",OS.get_user_data_dir())


func _process(delta: float) -> void:
	if not _run:
		return
	# A local operator can flush and stop the server. This is not a network order.
	if Time.get_ticks_msec()>=_next_check:
		_next_check=Time.get_ticks_msec()+1000
		if _read_control()=="stop "+_instance:
			get_tree().quit()
			return
	_host.poll()
	_accumulated+=delta
	var save:=false
	while _accumulated>=OverlandWorld.STEP:
		_accumulated-=OverlandWorld.STEP
		_world.advance()
		save=save or _world.tick%SAVE_TICKS==0
		if _world.tick%REPORT_TICKS==0:
			_metrics()
	_host.publish()
	# Coalesce disconnects into one checkpoint, at most once per frame.
	if _host.owners.size()<_peers:
		save=true
	_peers=_host.owners.size()
	if save and not _store.write(_world,_host.residents):
		_stop("Checkpoint failed. "+_store.reason)


func _metrics() -> void:
	var memory:=OS.get_static_memory_usage()
	print("WORLD tick=",_world.tick," online=",_host.owners.size()," offline=",_world.absent.size()," active=",_world.parties.size()," tx_bytes=",_host.bytes_sent-_last_bytes," rx_bytes=",_host.bytes_received-_last_in," offline_jobs=",_world.offline_steps-_last_steps," engine_bytes=",str(memory) if memory>0 else "unavailable")
	_last_bytes=_host.bytes_sent
	_last_in=_host.bytes_received
	_last_steps=_world.offline_steps


## Local administration is scoped to the current machine, user directory
## and port. A stale stop request cannot apply to the next server instance.
func _request_stop(port: String) -> void:
	if not CampaignSession.endpoint_error("127.0.0.1:"+port).is_empty():
		_stop("Use --world-stop=PORT with the running server's port")
		return
	_control=CampaignStore.SERVER+"-"+str(port.to_int())+".control"
	var request:=_read_control()
	if not request.begins_with("run ") or not _write_control("stop "+request.trim_prefix("run ")):
		_stop("No local community server ready to stop on that port.")
		return
	var until:=Time.get_ticks_msec()+6000
	while FileAccess.file_exists(_control) and Time.get_ticks_msec()<until:
		await get_tree().create_timer(.1).timeout
	if FileAccess.file_exists(_control):
		_stop("Did not receive a shutdown confirmation. Check the server log.")
		return
	print("COMMUNITY_SAVED port=",port)
	get_tree().quit()


func _write_control(command: String) -> bool:
	var file:=FileAccess.open(_control,FileAccess.WRITE)
	if not file:
		return false
	var ok:=file.store_string(command)
	file.close()
	return ok


func _read_control() -> String:
	return FileAccess.get_file_as_string(_control) if FileAccess.file_exists(_control) else ""


func _stop(reason: String) -> void:
	push_error(reason)
	_run=false
	get_tree().quit(2)


func _exit_tree() -> void:
	if _host!=null:
		_host.close()
	if _run:
		if not _store.write(_world,_host.residents):
			push_error(_store.reason)
			return
		var state:=_read_control()
		if state=="run "+_instance or state=="stop "+_instance:
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(_control))!=OK:
				push_error("Unable to confirm the saved community shutdown.")
		print("COMMUNITY_STOP tick=",_world.tick," offline=",_world.absent.size())
