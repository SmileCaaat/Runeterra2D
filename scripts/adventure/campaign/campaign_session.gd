class_name CampaignSession
extends RefCounted

## No SceneTree multiplayer root, transport-dependent world IDs or global
## pause. A headless host and a player's PC exercise the exact same code.
const MAX_ONLINE := 32
const MAX_RESIDENTS := 256
const W := preload("res://scripts/adventure/campaign/campaign_messages.gd")
const NAMES := ["远帆","雾铃","石楠","雪雀","飞鱼","猎隼","落叶","橙花","金角","游鲸","槐树","皓月","霜刃","天青","眠熊","翠鸟","铜羽","绒鹿","风车","白鹭","流萤","星芒","赤狐","杜鹃","雨燕","雁阵","白帆","猎犬","岸松","初雪","山猫","长弓"]
var socket: ENetMultiplayerPeer
var world: OverlandWorld
var authority := false
var local_id := 0
var ready := false
var error := ""
var address := ""
var owners: Dictionary = {}
var residents: Dictionary = {}
var resting := 0
var bytes_sent := 0
var bytes_received := 0
var packet_count := 0
var _codec := CampaignMessages.new()
var _revisions := {}
var _gate := {}
var _pending := {}
var _credential := PackedByteArray()
var _started: int
var _last_tick := -1
var _dirty := true
var _last_roster := -1
var _last_news := -1
var _roster_bytes := PackedByteArray()
var _news_bytes := PackedByteArray()


## Validate before generating a device identity or looking up a saved world.
static func endpoint_error(endpoint: String) -> String:
	var ip:=endpoint.get_slice(":",0)
	var digits:=endpoint.get_slice(":",1)
	var port:=digits.to_int()
	if endpoint.count(":")!=1 or not ip.is_valid_ip_address() or not digits.is_valid_int() or port<1024 or port>65535:
		return "请输入正确的 IP 地址和端口，端口范围 1024 至 65535。"
	return ""


## Both host and client require explicit IPv4 endpoints. The default local
## session creates no socket at all. Never expose these sessions automatically.
func open(simulation: OverlandWorld, endpoint: String, server: bool, identity := PackedByteArray(), dedicated := false) -> bool:
	world=simulation
	authority=server
	address=endpoint
	error=endpoint_error(endpoint)
	if not error.is_empty():
		return false
	var ip:=endpoint.get_slice(":",0)
	var port:=endpoint.get_slice(":",1).to_int()
	socket=ENetMultiplayerPeer.new()
	var result: Error
	if server:
		socket.set_bind_ip(ip)
		result=socket.create_server(port, MAX_ONLINE if dedicated else MAX_ONLINE-1)
		local_id=0 if dedicated else 1
	else:
		if identity.size()!=32:
			error="缺少旅团身份，无法建立连接。"
			return false
		_credential=identity
		result=socket.create_client(ip,port)
	if result!=OK:
		error="无法打开联机端口，检查地址是否属于本机或端口是否被占用。"
		return false
	socket.peer_connected.connect(_on_connect)
	socket.peer_disconnected.connect(_on_disconnect)
	_started=Time.get_ticks_msec()
	ready=server
	return true


## Stable across process restarts on this device. This random resume token is
## suitable only for a trusted community test; ENet has no account service.
static func device_key(endpoint: String) -> PackedByteArray:
	var path:="user://expedition-"+endpoint.sha256_text().left(20)+".key"
	if FileAccess.file_exists(path):
		return FileAccess.get_file_as_bytes(path)
	var key:=Crypto.new().generate_random_bytes(32)
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null or not file.store_buffer(key):
		return PackedByteArray()
	file.close()
	return key


func _on_connect(peer: int) -> void:
	if authority:
		_pending[peer]=Time.get_ticks_msec()
	elif peer==1:
		var hello:=PackedByteArray()
		hello.resize(5)
		hello[0]=W.HELLO
		hello.encode_u32(1,_codec.signature)
		hello.append_array(_credential)
		_send(1,hello)


func _on_disconnect(peer: int) -> void:
	if authority:
		_pending.erase(peer)
		if owners.has(peer):
			world.sign_out(owners[peer])
			owners.erase(peer)
			_gate.erase(peer)
			_revisions.erase(peer)
			_dirty=true
	elif peer==1:
		ready=false
		if error.is_empty():
			error="已与主机断开。可重连原来的旅团或返回本地世界。"


func _join(peer: int, message: PackedByteArray) -> void:
	if not _pending.has(peer):
		return
	_pending.erase(peer)
	if message.size()!=37 or message.decode_u32(1)!=_codec.signature:
		_deny(peer,"地图或协议版本不同，请更新到同一个版本。")
		return
	var key:=message.slice(5).hex_encode().sha256_text()
	var id:=int(residents.get(key,0))
	if id==0:
		if residents.size()>=MAX_RESIDENTS:
			_deny(peer,"这个社区的旅团名册已满。")
			return
		id=2+residents.size()
		var ordinal:=(id-2)/NAMES.size()
		var name_tag: String=NAMES[(id-2)%NAMES.size()]+"旅团"
		if ordinal>0:
			name_tag+=" "+str(ordinal+1)
		world.add_traveler(id,name_tag)
		residents[key]=id
	elif owners.values().has(id) or not world.sign_in(id):
		_deny(peer,"这支旅团正在别处活动，请先离开原来的连接。")
		return
	owners[peer]=id
	_dirty=true
	_send(peer,W.pack(W.ACCEPT,id))


func _deny(peer: int, reason: String) -> void:
	_send(peer,W.pack(W.DENY,reason))
	_pending[peer]=Time.get_ticks_msec()-7500


## Pump a bounded number of inputs. Movement and economy still advance on the
## same world tick if a burst of packets arrives between frames.
func poll() -> void:
	if socket==null or not error.is_empty():
		return
	socket.poll()
	for i in mini(512,socket.get_available_packet_count()):
		var peer:=socket.get_packet_peer()
		var packet:=socket.get_packet()
		bytes_received+=packet.size()
		if packet.is_empty():
			continue
		if authority:
			if not owners.has(peer):
				if packet[0]==W.HELLO and _pending.has(peer) and Time.get_ticks_msec()-int(_pending[peer])<7000:
					_join(peer,packet)
				continue
			if packet[0]==W.QUIT:
				_on_disconnect(peer)
				socket.disconnect_peer(peer)
				continue
			if packet[0]!=W.ORDER or packet.size()!=16:
				continue
			var bucket:Vector2i=_gate.get(peer,Vector2i(-1,0))
			if bucket.x!=world.tick:
				bucket=Vector2i(world.tick,0)
			if bucket.y>=5:
				continue
			_gate[peer]=bucket+Vector2i(0,1)
			_codec.apply(world,owners[peer],packet)
		elif peer==1:
			_accept(packet)
	if authority:
		for id: int in _pending.keys():
			if Time.get_ticks_msec()-int(_pending[id])>8500:
				_pending.erase(id)
				socket.disconnect_peer(id)
	elif socket.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED or (not ready and Time.get_ticks_msec()-_started>10000):
		_on_disconnect(1)


## Authoritative updates are shared byte buffers. Only a player's changed
## private record and route require per-recipient serialization.
func publish() -> void:
	if not authority or owners.is_empty() or (not _dirty and world.tick-_last_tick<2):
		return
	_dirty=false
	_last_tick=world.tick
	var roster:=W.public_roster(world)
	var news:=W.public_news(world)
	var roster_hash:=hash(roster)
	var news_hash:=hash(news)
	if roster_hash!=_last_roster:
		_roster_bytes=W.pack(W.ROSTER,roster)
		_last_roster=roster_hash
	if news_hash!=_last_news:
		_news_bytes=W.pack(W.PLACES,news)
		_last_news=news_hash
	var frames:=_codec.frames(world)
	for peer: int in owners:
		var p: Dictionary=world.parties[owners[peer]]
		var versions: Array=_revisions.get(peer,[-1,-1,-1])
		var first: bool=versions[0]<0
		if versions[0]!=roster_hash:
			_send(peer,_roster_bytes)
		if versions[1]!=news_hash:
			_send(peer,_news_bytes)
		var attributes:=W.local_orders(p)
		var own_hash:=hash(attributes)
		if versions[2]!=own_hash:
			_send(peer,W.pack(W.PRIVATE,attributes))
		_revisions[peer]=[roster_hash,news_hash,own_hash]
		for frame: PackedByteArray in frames:
			_send(peer,frame,first)


func _send(peer: int, packet: PackedByteArray, reliable := true) -> void:
	socket.set_target_peer(peer)
	socket.transfer_mode=MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	if socket.put_packet(packet)==OK:
		bytes_sent+=packet.size()
		packet_count+=1


## The local clock only reads snapshots from the server. Motion may arrive
## ahead of a reliable baseline and must not prematurely unlock the map.
func _accept(packet: PackedByteArray) -> void:
	if packet[0]==W.MOTION:
		if local_id>0 and _codec.move_markers(world,packet,local_id) and world.parties[local_id].has("food"):
			ready=true
		return
	if packet[0] not in [W.ACCEPT,W.DENY,W.ROSTER,W.PLACES,W.PRIVATE] or packet.size()>65536:
		return
	var content: Variant=W.unpack(packet)
	match packet[0]:
		W.ACCEPT:
			if content is int:
				local_id=content
		W.DENY:
			ready=false
			error=str(content)
		W.ROSTER:
			if content is Dictionary:
				_codec.read_roster(world,content)
		W.PLACES:
			if content is Array and content.size()==5 and content[4] is Dictionary:
				_codec.read_news(world,content)
				resting=content[3]
		W.PRIVATE:
			if content is Dictionary and world.parties.has(local_id):
				world.parties[local_id].merge(content,true)


## A successful client submission is not an authoritative acknowledgement.
func order(action: String, point := Vector2.ZERO, site := "", choice := 0, stamp := -1) -> bool:
	if not ready or local_id<1:
		return false
	if authority:
		return world.command(local_id,action,point,site,choice,stamp)
	if action=="resolve":
		stamp=world.events.get(site,{}).get("id",-1)
	var packet:=_codec.intent(action,point,site,choice,stamp)
	if packet.is_empty():
		return false
	_send(1,packet)
	return true


## Preserve the host's records on shutdown. Client disconnects are handled by
## the same offline hand-off even if the final packet never reaches the host.
func close() -> void:
	if socket==null:
		return
	if authority:
		for peer: int in owners.keys():
			_on_disconnect(peer)
	elif ready and socket.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		_send(1,PackedByteArray([W.QUIT]))
		socket.host.flush()
	socket.close()
	socket=null
	ready=false
