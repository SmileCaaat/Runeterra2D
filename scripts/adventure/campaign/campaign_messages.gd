class_name CampaignMessages
extends RefCounted

const Books := preload("res://scripts/adventure/campaign/company_books.gd")

## Compact public frames for moving markers, infrequent public world data
## and a separate private itinerary. Inbound orders are fixed-width bytes:
## clients cannot send a serialized object, a party ID, a route or an award.
const HELLO := 1
const ORDER := 2
const ACCEPT := 3
const DENY := 4
const ROSTER := 5
const PLACES := 6
const PRIVATE := 7
const MOTION := 8
const QUIT := 9
const Band := preload("res://scripts/adventure/campaign/company_roster.gd")
const Field := preload("res://scripts/adventure/campaign/roadside.gd")
const PROTOCOL := 7
const COMMANDS := ["move","stop","camp","visit","leave","buy","resolve","contract","plan","flag"] + Books.ORDERS + Band.ORDERS + Field.ORDERS
const STATES := ["idle","march","camp"]
const ROW := 18
const PACKET_ROWS := 60
const PRIVATE_FIELDS := ["gold","food","contract","contract_until","last","updated","return_log","path","plan_id","goal","company"]
var sites: Array = []
var signature: int
var _indices := {"":0}


func _init() -> void:
	sites.append("")
	for item: Array in OverlandWorld.GEO.geography.sites:
		_indices[item[0]]=sites.size()
		sites.append(item[0])
	signature = hash([PROTOCOL,OverlandWorld.GEO.geography.sites,OverlandWorld.GEO.costs,TradeCharter.fingerprint(),Band.C.fingerprint(),Field.A.fingerprint(),COMMANDS]) & 0xffffffff


## Commands sent over the network have the same indices as the local actions.
func intent(action: String, point: Vector2, site: String, choice: int, revision: int) -> PackedByteArray:
	var payload := PackedByteArray()
	if not action in COMMANDS or not _indices.has(site) or choice<0 or choice>255 or not point.is_finite():
		return payload
	payload.resize(16)
	payload[0]=ORDER
	payload[1]=COMMANDS.find(action)
	payload[2]=_indices[site]
	payload[3]=choice
	payload.encode_float(4,point.x)
	payload.encode_float(8,point.y)
	payload.encode_s32(12,revision)
	return payload


## The request is evaluated against the most recent host state, including a
## double-claim or an old event that has since been replaced at the same site.
func apply(world: OverlandWorld, owner: int, packet: PackedByteArray) -> bool:
	if packet.size()!=16 or packet[0]!=ORDER or packet[1]>=COMMANDS.size() or packet[2]>=sites.size():
		return false
	var action: String = COMMANDS[packet[1]]
	var site: String = sites[packet[2]]
	if action=="resolve" and packet.decode_s32(12)!=world.events.get(site,{}).get("id",-1):
		if owner>0 and world.parties.has(owner):
			world._notice(world.parties[owner],"当地事务已经变化，请查看世界纪事。")
		return false
	var point := Vector2(packet.decode_float(4),packet.decode_float(8))
	return world.command(owner,action,point,site,packet[3],packet.decode_s32(12))


## A single server encoding is reused for all online peers. Axis precision is
## 1/64 of a cell. Simulation coordinates never round-trip through this format.
func frames(world: OverlandWorld) -> Array[PackedByteArray]:
	var result: Array[PackedByteArray] = []
	var rows := world.parties.size()
	var packet := PackedByteArray()
	var row := 0
	for p: Dictionary in world.parties.values():
		if row==0:
			packet=PackedByteArray()
			packet.resize(5+mini(rows,PACKET_ROWS)*ROW)
			packet[0]=MOTION
			packet.encode_u32(1,world.tick)
		var k := 5+ROW*row
		packet.encode_s32(k,p.id)
		packet.encode_s16(k+4,roundi(p.pos.x*64.))
		packet.encode_s16(k+6,roundi(p.pos.y*64.))
		packet[k+8]=roundi(p.dir.angle()*256./TAU)&255
		packet[k+9]=STATES.find(p.mode) | (4 if p.get("inside",false) else 0)
		packet[k+10]=_indices[p.at]
		packet[k+11]=_indices[p.target]
		packet.encode_u16(k+12,p.step)
		packet.encode_s32(k+14,p.get("fame",0))
		row+=1
		rows-=1
		if row==PACKET_ROWS or rows==0:
			result.append(packet)
			row=0
	return result


## Frames are replaceable. Reliable roster changes can arrive one frame later,
## so unknown IDs are ignored until the next update instead of being spawned.
func move_markers(world: OverlandWorld, packet: PackedByteArray, recipient: int) -> bool:
	if packet.size()<5 or (packet.size()-5)%ROW!=0 or packet.decode_u32(1)<world.tick:
		return false
	world.tick=packet.decode_u32(1)
	var seen := false
	for i in range(5,packet.size(),ROW):
		var id := packet.decode_s32(i)
		var state := packet[i+9]&3
		if not world.parties.has(id) or state>=STATES.size() or packet[i+10]>=sites.size() or packet[i+11]>=sites.size():
			continue
		var p: Dictionary=world.parties[id]
		p.pos = Vector2(packet.decode_s16(i+4),packet.decode_s16(i+6))/64.
		p.dir = Vector2.RIGHT.rotated(packet[i+8]*TAU/256.)
		p.mode = STATES[state]
		p.inside = (packet[i+9]&4)!=0
		p.at = sites[packet[i+10]]
		p.target = sites[packet[i+11]]
		p.step = packet.decode_u16(i+12)
		p.fame = packet.decode_s32(i+14)
		seen = seen or id==recipient
	return seen


## Only the trusted host may encode structured snapshots. No object decoding.
static func pack(kind: int, body: Variant) -> PackedByteArray:
	var payload:=PackedByteArray([kind])
	payload.append_array(var_to_bytes(body).compress(FileAccess.COMPRESSION_DEFLATE))
	return payload


static func unpack(packet: PackedByteArray) -> Variant:
	var data:=packet.slice(1).decompress_dynamic(256*1024,FileAccess.COMPRESSION_DEFLATE)
	return bytes_to_var(data) if not data.is_empty() else null


static func local_orders(party: Dictionary) -> Dictionary:
	var record: Dictionary = {}
	for k: String in PRIVATE_FIELDS:
		record[k]=party[k]
	return record


static func public_roster(world: OverlandWorld) -> Dictionary:
	var roster: Dictionary = {}
	for p: Dictionary in world.parties.values():
		roster[p.id]=[p.kind,p.name,p.has("cargo"),p.get("flag",0)]
	return roster


static func public_news(world: OverlandWorld) -> Array:
	var stocks := PackedByteArray()
	for town: Dictionary in world.sites.values():
		stocks.append(town.stock)
		stocks.append(town.safety)
	return [stocks,world.events,world.news,world.absent.size(),world.council]


func read_roster(world: OverlandWorld, roster: Dictionary) -> void:
	for id: int in world.parties.keys():
		if not roster.has(id):
			world.parties.erase(id)
	for id: int in roster:
		if not world.parties.has(id):
			var row: Array = roster[id]
			var p:=world._party(id,row[0],row[1],Vector2.ZERO)
			p.erase("plan")
			p.erase("path")
			p.inside=true
			if row[2]:
				p.cargo=true
			world.parties[id]=p
		if id>0:
			world.parties[id].flag=roster[id][3]


func read_news(world: OverlandWorld, items: Array) -> void:
	var values: PackedByteArray = items[0]
	if values.size()!=world.sites.size()*2:
		return
	var i := 0
	for s: Dictionary in world.sites.values():
		s.stock=values[i]
		s.safety=values[i+1]
		i+=2
	world.events=items[1]
	world.news=items[2]
	world.council=items[4]
