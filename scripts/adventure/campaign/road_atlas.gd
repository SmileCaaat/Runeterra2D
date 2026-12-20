extends RefCounted

## A pin denotes a recurring local request. Each company has its own cooldown
## and readiness. One company's rescue improves the town for everyone without
## locking a beginner's road for the other twenty-nine residents.
const C := preload("res://scripts/adventure/campaign/company_charter.gd")
const HOLD := 50
const TIMEOUT := 2400
const COOLDOWN := 1200
const RETRY := 150
const NAMES := {"crab":"迅捷蟹","garen":"重剑卫","ryze":"符文术士"}
## Index, coordinates, destination and opponent templates are part of the wire
## contract. Enemies are transient instances of supplied scenes, never prefabs
## or combat numbers embedded in the lightweight community host.
const SITES := [
	{"name":"溪谷浅滩","pos":Vector2(-120,-26),"home":"wheat","tier":0,"foes":["crab"],
		"story":"一群渡工陷在搁浅的货车旁。把堵着浅滩的河蟹引开，带人回村。"},
	{"name":"林间断辕","pos":Vector2(-102,-21),"home":"ferry","tier":1,"foes":["garen"],
		"story":"拦路人扣住了运木匠。车可以留在这里，天黑前人要过河。"},
	{"name":"北坡烽火","pos":Vector2(-112,-45),"home":"sentinel","tier":2,"foes":["garen","ryze"],
		"story":"浓烟里传来两声哨响。山坡上还有一队没下来的守林人。"},
	{"name":"融雪汊口","pos":Vector2(-86,-55),"home":"deer","tier":0,"foes":["crab"],
		"story":"融雪冲垮了栈桥，渔人被逼到冰面。先替他们打开通往岸边的缺口。"},
	{"name":"白风雪线","pos":Vector2(-81,-95),"home":"wells","tier":3,"foes":["garen","garen","ryze"],
		"story":"猎手的雪橇停了。劫掠者沿着血迹围上来，伤员等不起第二场雪。"},
	{"name":"赤炉押道","pos":Vector2(31,-24),"home":"steel","tier":2,"foes":["garen","garen"],
		"story":"一批运煤人被赶下矿道。重甲守着唯一的出口，得有人先闯进去。"},
	{"name":"旧堡旌旗","pos":Vector2(-13,-90),"home":"halls","tier":4,"foes":["garen","garen","ryze","ryze"],
		"story":"要塞的信号旗一连升了三回。医护队困在堡外，北坡和西坡都有人盯梢。"},
	{"name":"铜桥夜班","pos":Vector2(20,-5),"home":"heath","tier":1,"foes":["ryze"],
		"story":"换班的机匠误闯封锁线，隔着桥洞向过路人打灯求助。"},
	{"name":"干井余烟","pos":Vector2(-55,69),"home":"wind","tier":2,"foes":["ryze","garen"],
		"story":"水井边还留着烧焦的驼铃。商旅分散在沙丘后，先帮他们夺回水袋。"},
	{"name":"盐风车辙","pos":Vector2(-34,97),"home":"reeds","tier":3,"foes":["ryze","ryze","garen"],
		"story":"路标被调了方向。错过宿营地的盐车正往伏兵怀里走。"},
	{"name":"朝圣者的石阶","pos":Vector2(-115,83),"home":"kiln","tier":1,"foes":["garen"],
		"story":"驮夫在半山腰遇袭，还能走的人轮流抬着一个扭伤脚的孩子。"},
	{"name":"青藤吊桥","pos":Vector2(39,57),"home":"long","tier":3,"foes":["garen","ryze","garen"],
		"story":"桥索还在摇晃，采药人挤在断桥边。另一条小路绕过整座山谷。"},
	{"name":"竹林驿灯","pos":Vector2(129,-50),"home":"reed","tier":2,"foes":["ryze","ryze"],
		"story":"一队抄经人抱着药箱躲在破庙里。两道法术封住了上山的窄路。"},
	{"name":"逆潮浮标","pos":Vector2(126,33),"home":"rook","tier":0,"foes":["crab","crab"],
		"story":"绞盘突然不转了，两个水手卡在礁盘。退潮前得把两只河蟹赶开。"},
	{"name":"雾中残灯","pos":Vector2(161,94),"home":"mist","tier":4,"foes":["garen","ryze","ryze","garen"],
		"story":"雾里有一排摇晃的灯。那是错过渡船的人，护住他们就能回到锚地。"},
	{"name":"牧道岔口","pos":Vector2(-57,-22),"home":"sheep","tier":1,"foes":["garen"],
		"story":"羊群四散，两名牧童躲在石墙后。先把人带走，牧羊犬会找回羊群。"},
]
const THREAT := ["浅滩野兽","孤身拦路","结伴伏击","三面合围","重兵封锁"]
const PAY := [14,19,25,34,44]
const RENOWN := [2,3,4,5,6]
const ESCORT_SIZE := [1,1,2,3,4]


static func fingerprint() -> int:
	return hash([SITES,PAY,RENOWN,ESCORT_SIZE,HOLD,TIMEOUT,COOLDOWN,RETRY])


static func valid_sites(w: OverlandWorld) -> bool:
	var seen:={}
	for row: Dictionary in SITES:
		if not w.sites.has(row.home) or not w.nav.passable(row.pos) or OverlandRoutes.TERRAIN.lanes[OverlandRoutes.TERRAIN.index(row.pos)] or seen.has(row.pos):
			return false
		if row.tier<0 or row.tier>=THREAT.size() or row.foes.is_empty() or row.foes.size()>C.POSITIONS.size():
			return false
		for kit: String in row.foes:
			if not NAMES.has(kit):
				return false
		seen[row.pos]=true
	return true


## Cooldowns are absolute ticks. Absent parties require no polling at all.
static func cooldowns() -> PackedInt32Array:
	var times:=PackedInt32Array()
	times.resize(SITES.size())
	return times
