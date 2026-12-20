class_name CampaignStore
extends RefCounted

## Two alternating generations. A partial write cannot clobber the last good
## checkpoint. No node references, login tokens, object decoding or timers.
const LOCAL := "user://journey"
const SERVER := "user://community"
const FORMAT := 5
const PRE_ROSTER := 3124670349
const LIMIT := 8*1024*1024
const PREFIX := "TRIP"
## The early preview hashed translated labels into the save signature.
## Only that exact build and its matching topology may use this migration.
const PRE_GAZETTEER := 889719662
const ORIGINAL_LAYOUT := 625792621
const PREVIOUS_LABELS := {
	"ferry":"禁魔林渡口", "orchard":"龙禽崖营地", "harbor":"西境石港", "wells":"冰裔哨所",
	"deep":"铁脊驿站", "spring":"灰谷屯庄", "hollow":"黑斧伐木场", "border":"东征军垒",
	"long":"库莽古前哨", "stone":"元素之门", "fall":"瀑布工坊", "cove":"维赫里",
	"ruin":"福光岛旧库",
}
var prefix: String
var reason := ""
var _signature: int
var _legacy_layout: int
var _book_layout: int


func _init(base := LOCAL) -> void:
	prefix=base
	var terrain:=OverlandWorld.GEO
	var shape: Array=[]
	for s: Array in terrain.geography.sites:
		shape.append([s[0],s[2],s[3],s[4],s[5]])
	_legacy_layout=hash([3,shape,terrain.extent,terrain.costs,terrain.lanes])
	_book_layout=hash([4,shape,terrain.extent,terrain.costs,terrain.lanes])
	_signature=hash([FORMAT,shape,terrain.extent,terrain.costs,terrain.lanes])


func _path(slot: int) -> String:
	return "%s-%d.bin" % [prefix,slot]


## Missing saves are different from incompatible or corrupted saves. A running
## server never silently creates a new world over an unreadable old one.
func exists() -> bool:
	return FileAccess.file_exists(_path(0)) or FileAccess.file_exists(_path(1))


func _decode(slot: int) -> Dictionary:
	var path:=_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()<16 or f.get_length()>LIMIT or f.get_buffer(4).get_string_from_ascii()!=PREFIX:
		return {}
	var revision:=f.get_32()
	var digest:=f.get_32()
	var body:=f.get_buffer(f.get_length()-12)
	if (hash(body)&0xffffffff)!=digest:
		return {}
	var stored: Variant=bytes_to_var(body)
	if not stored is Dictionary or not stored.has_all(["schema","world","residents","visit"]):
		return {}
	if not stored.world is Dictionary or not stored.residents is Dictionary or not stored.visit is Dictionary:
		return {}
	# Only known pre-ledger layouts can start empty accounts. A broken v4
	# company must never silently lose inventory, contracts or standing.
	stored.pre_roster=stored.schema==PRE_ROSTER and _book_layout==PRE_ROSTER
	stored.legacy=stored.schema!=_signature and not stored.pre_roster
	if stored.legacy:
		if stored.schema not in [PRE_GAZETTEER,ORIGINAL_LAYOUT] or _legacy_layout!=ORIGINAL_LAYOUT:
			return {}
		if stored.schema==PRE_GAZETTEER:
			stored.world.labels=PREVIOUS_LABELS
	stored.revision=revision
	return stored


func _latest() -> Dictionary:
	var a:=_decode(0)
	var b:=_decode(1)
	return a if a.get("revision",0)>b.get("revision",0) else b


## Never persist a live guest snapshot as the authoritative world. Dedicated
## worlds omit the local avatar and do not depend on client-only resources.
func write(world: OverlandWorld, residents: Dictionary, visit := {}) -> bool:
	reason=""
	var previous:=_latest()
	if previous.is_empty() and exists():
		reason="旧旅程无法读取，已保留原文件。"
		return false
	var n:=int(previous.get("revision",0))+1
	var body:=var_to_bytes({"schema":_signature,"world":world.record(),"residents":residents,"visit":visit})
	if body.size()+12>LIMIT:
		reason="旅程记录超出上限。"
		return false
	var file:=FileAccess.open(_path(n%2),FileAccess.WRITE)
	if not file:
		reason="无法写入旅程文件。"
		return false
	file.store_buffer(PREFIX.to_ascii_buffer())
	file.store_32(n)
	file.store_32(hash(body)&0xffffffff)
	file.store_buffer(body)
	file.close()
	if _decode(n%2).get("revision",0)!=n:
		reason="旅程未能完整写入。"
		return false
	return true


## Rebuild the host grid once, validate against current map and resident
## ownership, then give the caller a fully isolated replacement.
func read(dedicated := false) -> Dictionary:
	reason=""
	var record:=_latest()
	if record.is_empty():
		reason="记录版本不符或文件损坏。" if exists() else "尚无旅程记录。"
		return {}
	var simulation:=OverlandWorld.new()
	if not simulation.start(false) or not simulation.restore(record.world,record.legacy,record.pre_roster) or simulation.parties.has(1)==dedicated:
		reason="世界数据或模式不匹配。"
		return {}
	if simulation.absent.size()!=record.residents.size():
		reason="旅团名册不完整。"
		return {}
	var taken:={}
	for key: Variant in record.residents:
		var id: int=record.residents[key]
		if not key is String or key.length()!=64 or not simulation.absent.has(id) or taken.has(id):
			reason="旅团身份记录有误。"
			return {}
		taken[id]=true
	return {"world":simulation,"residents":record.residents,"visit":record.visit,"revision":record.revision}
