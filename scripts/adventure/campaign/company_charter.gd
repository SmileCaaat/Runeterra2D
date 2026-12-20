extends RefCounted

## Stable IDs on disk and on the wire. These tables describe travel and work
## only. A field actor still gets every combat attribute from CombatDatabase.
const CAPTAIN := 0
const COMPANION := 1
const FORGE := 0
const STORES := 1
const SCOUT := 2
const MEDIC := 3
const ENVOY := 4
const GUARD := 5
const VACANT := -1
const POSITIONS := ["前阵上翼","前阵中路","前阵下翼","后阵上翼","后阵下翼"]
const GRADES := ["初识","熟手","骨干"]
const SERVICE := [0,3,8]
const LIMIT := 9999
const POSTS := ["工匠","军需官","斥候","医师","使者","护卫长"]
const TALENTS := [
	["驮车、炊具省 4 银","驮车、炊具省 6 银","驮车、炊具省 8 银"],
	["携粮 28 · 扎营至 16","携粮 30 · 扎营至 18","携粮 32 · 扎营至 20"],
	["看清敌阵 · 接应 3 格","看清敌阵 · 接应 4 格","看清敌阵 · 接应 5 格"],
	["战后少休整 12 秒","战后少休整 18 秒","战后少休整 24 秒"],
	["驿信与救援多 1 信赖","驿信与救援多 2 信赖","驿信与救援多 3 信赖"],
	["救援多得 3 银","救援多得 5 银","救援多得 7 银"],
]

## Capacity includes the captain, the bench, officers and prepaid followers.
## Advancement is permanent. Minimum core includes the captain, excludes hires.
const RANKS := [
	{"title":"行脚小队","size":4,"front":2,"posts":1,"fame":0,"core":1,"silver":0,"lodge":false},
	{"title":"驿路旅团","size":7,"front":3,"posts":2,"fame":3,"core":2,"silver":20,"lodge":false},
	{"title":"远行商队","size":10,"front":4,"posts":4,"fame":10,"core":4,"silver":42,"lodge":false},
	{"title":"巡境行会","size":12,"front":5,"posts":6,"fame":20,"core":6,"silver":68,"lodge":true},
]

## Candidate 0/1 are the two supplied playable profiles, chosen locally.
## A recruit's post is a qualification, not an automatic appointment. Other
## faces are original placeholders bound explicitly to an existing unit kit.
const PEOPLE := [
	{"name":"团长","title":"执旗人","home":"","fee":0,"fame":0,"kit":"captain","post":VACANT,
		"story":"旗子在你手里。独自上路，或带伙伴穿过十一片大地。"},
	{"name":"同袍","title":"旧日战友","home":"wheat","fee":8,"fame":0,"kit":"companion","post":GUARD,
		"story":"溪谷的渡车还差一位护卫。付清旧账，这趟路就一起走。"},
	{"name":"瑟芮","title":"风沙点货人","home":"wheat","fee":10,"fame":0,"kit":"ryze","post":STORES,
		"story":"她从沙海带回一叠水契，正替村民重新量斗。再长的路也要算上回程的那份粮。"},
	{"name":"卜兰","title":"炉边学徒","home":"sunspire","fee":12,"fame":0,"kit":"garen","post":FORGE,
		"story":"他想把第一把锻锤留给自己，第二把送给带他走出城门的人。"},
	{"name":"艾梨","title":"云杉哨兵","home":"ferry","fee":9,"fame":0,"kit":"ryze","post":SCOUT,
		"story":"她认得云丛浅滩的每一处脚印，连涨潮前踩过去的也认得。"},
	{"name":"奥霖","title":"冻泉锻师","home":"silver","fee":17,"fame":3,"kit":"garen","post":FORGE,
		"story":"北方的炉火常年埋在灰里。他在找一条能把火种带过冻河的商路。"},
	{"name":"蒂芙","title":"旧营掌旗","home":"red","fee":16,"fame":4,"kit":"garen","post":GUARD,
		"story":"旧营解散后，她替渡口的民夫守了一个冬天。现在她想再带一次队。"},
	{"name":"夏铎","title":"船闸译员","home":"cape","fee":13,"fame":2,"kit":"ryze","post":ENVOY,
		"story":"一头跑码头，一头跑议事桌。他总能给吵翻的两边找出一张共同签过的货票。"},
	{"name":"蕾旎","title":"沙舟领队","home":"bridge","fee":18,"fame":4,"kit":"garen","post":STORES,
		"story":"她的盐车从未在旱季停下。新驼队若肯给她掌粮，出发时就先埋好回程的水。"},
	{"name":"提奥","title":"山径接骨师","home":"copper","fee":12,"fame":1,"kit":"garen","post":MEDIC,
		"story":"长阶上摔断腿的朝圣者大多认得他的红布条。包里还剩最后两卷。"},
	{"name":"莉乌","title":"雨林药师","home":"hawk","fee":15,"fame":3,"kit":"ryze","post":MEDIC,
		"story":"林下的细藤既能缚住伤口，也能拴住拖架。她只接愿意等伤员的队伍。"},
	{"name":"祈岚","title":"山寺行脚","home":"pearl","fee":14,"fame":3,"kit":"ryze","post":ENVOY,
		"story":"渡船上落下一封从西边寄来的信。她想亲手送回原主，顺便看看海那头。"},
	{"name":"桑格","title":"浮标领航","home":"corsair","fee":14,"fame":2,"kit":"garen","post":SCOUT,
		"story":"他给暗礁挨个起了名字。遇上浓雾，听潮比看帆更可靠。"},
	{"name":"莉绥","title":"雾岸提灯人","home":"veil","fee":21,"fame":6,"kit":"ryze","post":GUARD,
		"story":"每当最后一班驳船离岸，她就去搜寻没赶上船的人。雾里的灯要有人接替。"},
	{"name":"温娜","title":"牧集信使","home":"glen","fee":10,"fame":0,"kit":"garen","post":ENVOY,
		"story":"一枚旧邮戳，三条穿过羊场的小路。想要穿过北境，最好先认得守桥的人。"},
	{"name":"菲梨","title":"草药铺助手","home":"sunspire","fee":11,"fame":0,"kit":"ryze","post":MEDIC,
		"story":"药铺师傅让她跟着第一支肯收留她的队伍，记下十种治不了的伤。"},
]

## Campaign effects are looked up per grade so the quoted and applied values
## cannot diverge when an officer advances during the journey.
const SAVINGS := [0,4,6,8]
const PACK := [20,28,30,32]
const CAMP := [12,16,18,20]
const DISTANCE := [1.25,3.0,4.0,5.0]
const RECOVERY := [360,240,180,120]
const BOUNTY := [0,3,5,7]


## Standing occupations unlock with the second charter. An active specialty
## earns credit only on a real hand-off, and changing specialties does not
## transfer that record to another job.
const TRADE := 0
const PATROL := 1
const MAIL := 2
const JOBS := [
	{"name":"跨境行商","action":"交付跨区运单","goal":"运单","benefit":"每张运单多收 %d 银","extra":"异地卖货每箱多收 %d 银","cash":[6,10,14],"effect":[1,2,3],"place":"cape"},
	{"name":"巡路护卫","action":"出战并护送回镇","goal":"护送","benefit":"出战接应多得 %d 银","extra":"送抵后，治安额外提高 %d","cash":[5,8,12],"effect":[2,4,6],"place":"red"},
	{"name":"行会驿使","action":"按时送达驿信","goal":"驿信","benefit":"每封驿信多得 %d 银","extra":"送抵后，信赖额外提高 %d","cash":[3,5,7],"effect":[1,2,3],"place":"pearl"},
]
const EXPERIENCE := [0,2,5]
const DISTINCTION := ["初来乍到","小有名气","声名远扬"]
const LETTER_PAY := 18
const RATION_SPAN := [32,26,22,18]


static func fingerprint() -> int:
	return hash([RANKS,POSTS,POSITIONS,PEOPLE,SERVICE,SAVINGS,PACK,CAMP,DISTANCE,RECOVERY,BOUNTY,JOBS,EXPERIENCE,LETTER_PAY,RATION_SPAN])


## Verify authored references before loading an account on either host type.
static func valid(sites: Dictionary) -> bool:
	if PEOPLE.size()*POSITIONS.size()>256 or RANKS.back().size>PEOPLE.size():
		return false
	for trade: Dictionary in JOBS:
		if not sites.has(trade.place) or trade.effect.size()!=EXPERIENCE.size() or trade.cash.size()!=EXPERIENCE.size():
			return false
	var found:={}
	for i in range(1,PEOPLE.size()):
		var row: Dictionary=PEOPLE[i]
		if not sites.has(row.home) or row.post<0 or row.post>=POSTS.size() or row.fee<=0 or row.fame<0:
			return false
		if row.kit not in ["garen","ryze","companion"] or found.has(row.name):
			return false
		found[row.name]=true
	return true
