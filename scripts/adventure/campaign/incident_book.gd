class_name IncidentBook
extends RefCounted

## Original local story seeds. The regional request sets the cost and the
## response. Its resolution changes the shared settlement and future journeys.
const STORIES := [
	["河谷断粮","春汛冲坏了沿河的粮仓。领主的车队还在桥北，磨坊外已挤满了等面包的人。","磨坊重开","救济"],
	["雪线以北","寒潮封住了山口。猎手请旅团分出干粮，护送畜群和孩子转移到背风坡。","牧群越冬","救济"],
	["铁税哨卡","逃兵披着军服拦在大路上，声称每一辆过路车都欠帝国一份铁税。","关道重开","巡防"],
	["海闸停摆","上城封锁了升降闸门。下层的维修班只缺一笔钱，就能让堵在港里的船重新启航。","闸门复航","工程"],
	["日下的驼铃","沙暴吞没了路标。井边只剩最后一缸清水，驼队愿意用货物换取给养。","驼队获救","救济"],
	["碎星之夜","昨夜陨石落进山道。朝圣者愿意重修石阶，只求有人支付石匠的工钱。","山路通行","工程"],
	["林中的火线","雨林边燃起了火光。守林人要赶在风向改变前，清出一道防火带。","林火平息","工程"],
	["无主的渡船","渡口停满空船。渔民说有人趁夜劫走船夫，河对岸的商队不敢靠岸。","船夫归乡","巡防"],
	["悬赏黑旗","一艘挂黑旗的快船夺走了港口的航道图。码头向每位旅人募集追缉赏金。","黑旗退散","巡防"],
	["雾中晚钟","钟声从无人居住的村子里传来。守灯人想在海湾里重新点燃引航的火。","雾灯长明","工程"],
	["路边的营火","一支逃难队伍在驿道旁过夜。商人催你带货先走，难民只想要几袋口粮。","流民安置","救济"],
]

## The type survives the trip. A later player, possibly a different one, sees
## who sent the convoy and decides what the destination will do with it.
## Columns: name, traveler kind, stock on arrival, safety on arrival, headline,
## story with origin, impact of expiry, and two local responses.
const CONSEQUENCES := {
	"grain": ["赈粮车队","merchant",3,1,"粮仓的第二把钥匙",
		"%s送来了几车面粉。粮官想留到冬天，行会却已经贴了收购的告示。保管钥匙的磨坊主等你表态。",
		"粮袋受潮，粮商只收下了一小半。", [
			["雇人修好公仓", -7,0,6,4,4], ["交给粮商拍卖", 12,0,-2,-2,-3],
		]],
	"watch": ["护路骑队","patrol",0,6,"借调的哨骑",
		"从%s调来的骑手带回一封求援信。巡长希望留下他们守夜，驿卒却想趁路上还太平，派他们护送补给。",
		"哨骑离开了城门，盗贼又开始出没。", [
			["给守夜人发饷", -8,0,6,0,10], ["领路接回补给", 6,-1,2,4,-1],
		]],
	"guild": ["行会货队","merchant",1,-3,"一纸独卖令",
		"来自%s的货队带着一张独卖令。行会答应分你一份利钱，街边的小贩则凑钱请你向执事申诉。",
		"行会关了集市，摊贩悄悄离城。", [
			["替摊贩赎回摊位", -6,0,5,3,5], ["签下分成契约", 14,0,-4,-3,-4],
		]],
	"haven": ["避难车队","merchant",-2,-5,"城外的炊烟",
		"%s的求援一直没有回音。几户人家带着孩子在城墙外扎下帐篷，木匠说只要有口饭吃，他们愿意帮忙修补城门。",
		"帐篷空了，城外只剩几堆冷灰。", [
			["让木匠和家人留下", 0,-2,7,2,7], ["出钱搭起临时棚屋", -9,0,4,1,3],
		]],
}


## Use the displayed origin even if the first event has already been removed.
static func story(event: Dictionary, region: int) -> Array:
	if event.phase.is_empty():
		return STORIES[region]
	var response: Array = CONSEQUENCES[event.phase]
	return [response[4],response[5] % event.origin,response[6]]


## Effects and choice copy are produced together. The host rechecks resources
## at the time of selection and resolves a shared request only once.
static func offer(region: int, phase := "") -> Array:
	if not phase.is_empty():
		return CONSEQUENCES[phase][7]
	match STORIES[region][3]:
		"救济":
			return [
				["分给沿途居民", 0,-3,8,5,4],
				["卖给出价最高的商人", 16,-2,-3,1,-3],
			]
		"巡防":
			return [
				["出钱雇一支巡队", -12,0,9,1,12],
				["替商队绕道带货", 9,-1,1,1,0],
			]
		_:
			return [
				["负担修缮费用", -10,0,7,3,5],
				["提供工人所需的口粮", 0,-2,3,2,1],
			]


## Primary incidents send a local convoy. Secondary decisions pass their
## motive to BorderAffairs, which owns a separate cross-region timetable.
static func aftermath(region: int, choice: int) -> String:
	if choice<0:
		return "haven"
	if choice==1 and STORIES[region][3]!="工程":
		return "guild"
	if STORIES[region][3]=="巡防":
		return "watch"
	return "grain"
