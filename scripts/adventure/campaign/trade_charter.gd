class_name TradeCharter
extends RefCounted

## Original local trading houses. A representative speaks for a guild, a road
## or a refuge, never for an entire canonical nation. Settlement IDs and the
## indices of goods, staff, houses and crossings are persisted. Append only.
const GOODS := ["细麻布","厚毛皮","精铁锭","铜机件","药草束","精炼灯油"]
const BASE := [8,10,11,13,9,10]
const STAFF := [
	["洛芙","向导","行军速度 +18%","路段",10,8],
	["陶恩","炊事官","赶路少耗 35% 口粮","路段",7,10],
	["米蕾","行商","异地卖货每箱多收 2 银","箱",9,8],
]
const CREW_LIMIT := 2
const LEG_LENGTH := 16.0
const CART := [20,36]
const TENT := 14
const LODGE := 38
const MOVE_LODGE := 16
const TREATY_AT := 6
const BOUND := 30
const CAP := 12
const LOG_SIZE := 12
const BRIEF_SIZE := 10
const LOTS := 2
const WRIT_TICKS := 2400
const INVOICE_DELAY := 300
const ASSEMBLY := 360
const ANSWER := 1250
const RELAY_LIMIT := 6

## House, contact, vocation, export, wanted cargo, and a local reason to trade.
const HOUSES := [
	["白檐织坊","伊妲","公仓管事",0,1,"河谷的细麻布够裁一百面帆，北方运来的毛皮却只够缝几件斗篷。"],
	["雪橇互助会","霍恩","雪道领队",1,0,"雪道上少不了绳索。猎户愿意拿一冬的好皮子换织坊的布。"],
	["赤炉行","萨缪","军需账房",2,3,"炉火没熄过，水车的齿轮却快要磨穿了。"],
	["两岸机匠会","佩珀","船闸机师",3,2,"上城送来图纸，下城送来手艺。只差一船经得住锻打的好铁。"],
	["日井驼行","阿斐","驼队领水人",5,4,"油灯在夜路上能卖出好价，退热的药草却总比灯油先用完。"],
	["石阶背夫会","柯兰","朝圣路向导",2,5,"背夫带铁下山，返程时要为山上的每盏灯带一壶油。"],
	["青藤药圃","萨露","护林人",4,2,"药圃的镰刀锈得快，林间采来的药束正好换一批新铁。"],
	["千帆药社","弥子","渡船医师",4,5,"摆渡人夜航用的灯油紧俏，回头船上却堆满了新晒的药。"],
	["潮骨船行","芬恩","码头分货人",5,4,"鲸油桶占满了舱底。水手最盼的却是治好旧伤的草药。"],
	["微光守灯团","奈拉","守灯人",5,3,"旧灯里还存着几桶油，转动透镜的铜轮已经断了三颗齿。"],
	["白绒驿盟","温柏","驿道执事",1,0,"牧集积着成捆毛皮，驿站门前总有人问哪天来一车好布。"],
]

## Undirected relations. Row order is the preferred outbound invitation order
## for each house. Both sides see the same agreement, even across a sea lane.
## Each hook belongs to its crossing and works in either direction.
const LINKS := [
	[0,10,2,"桥头的两杆秤","两岸用的砝码相差半两。几户织工担心从此要交两次过桥钱。"],
	[0,1,-3,"入冬前的最后一程","山口只剩一处能过车的缺口。猎户和织坊都说自己先订了路。"],
	[1,2,-7,"冰原上的铁橇","雪地里搁着一队断了橇刃的车。双方都不肯先把工匠派过去。"],
	[2,10,-5,"通行印失窃案","有人拿着仿造的印信过关。关吏把真商人也拦在界碑外。"],
	[2,3,3,"船闸里的欠条","一张浸湿的欠条只剩半枚铁印。码头苦力已经三天没领到工钱。"],
	[3,4,7,"运河边的水票","两张商票竟然兑的是同一池水。驼队只好在港外扎营。"],
	[4,5,1,"山路下的灯市","背夫把灯点到了山脚。驼队的账册却把整条阶道都算成了摊位。"],
	[4,6,-2,"一夜枯萎的药苗","从雨林运出的种苗在沙地里蔫了。药师和领水人都觉得错在对方。"],
	[6,8,3,"从雨林漂来的木箱","打捞人想按海上的旧例留下半箱。药农说箱里的东西早就有人付过钱。"],
	[7,8,-6,"潮汐借据","海湾里传出一张船工的借据。两边的船长都在等第一艘愿意靠岸的船。"],
	[8,9,-9,"雾港的第三盏灯","雾墙外第三盏灯忽明忽暗。油商要加钱，守夜的人已经卖掉了冬衣。"],
	[0,5,0,"山脚的旧驿牌","山洪改了驿路。原先守在岔口的两户人家都自称是新路的主人。"],
	[1,10,5,"失散的牧群","一场风雪把两个牧场的羊赶到了一处。烙印只剩一半还能辨认。"],
	[2,7,-8,"两岸的无名信","渡船里藏着一袋没有落款的家书。守军要开封，船夫想原样送达。"],
	[3,6,2,"图纸上消失的浅滩","新图纸把渔人世代下网的地方画成了深水。引水员拒绝再带船出发。"],
	[3,8,4,"沉入海底的钟","两艘船为了一只沉钟争起了打捞权。钟上的名字却属于第三间作坊。"],
	[4,10,-1,"黄沙埋住的界碑","风沙盖住了路碑。来往商旅问遍了两地，谁也不肯承认那段路归自己修。"],
	[6,9,-4,"瓶中的冷火","药师说冷火能照见暗礁，守灯人却在第一只瓶子上认出了故乡的封蜡。"],
]

## Two resolutions per crossing. The first reconciles its trading houses,
## the second benefits the source at its neighbour's expense. The reply can
## still be read after a different player closes the hearing.
const RULINGS := [
	["公秤分粮","包下桥税","义仓门口挂起同一杆秤。送粮人只交一次桥钱。","大户买下了桥税。织工们沿河绕了整整半天。"],
	["合用雪道","买断雪道","两地轮流铲雪。最后一支橇队也赶在天黑前过了山口。","出口挂了新锁。没买到路票的人只好回村。"],
	["合开修橇棚","卖断橇刃","两边的铁匠在雪地里搭起工棚，一夜修好了六辆车。","一袋橇刃换了三倍价，剩下的货车滞在雪地。"],
	["重铸通行印","独领关票","真假印信当众销毁。两家各保管半枚新印。","只有出发地的商人拿到了新关票，界桥又排起了长队。"],
	["补发工钱","折价买债","工头领到了欠薪，船闸的绞盘又转起来了。","债主拿走了仓单，码头只剩半班苦力。"],
	["均分井水","转售水票","船坞和驼队错峰取水，排在最后的人也灌满了水袋。","水票翻了一倍。港外的驼队拆营改道了。"],
	["划出公道","独揽摊租","石阶正中留给背夫。两侧灯摊一直亮到天明。","一条阶道收了两遍摊租，山脚的灯市暗了半边。"],
	["共建苗圃","追讨苗款","驼队腾出一间阴棚。药师带来了第一批耐旱的种苗。","药种被当作抵押留下。运水人再也没见过那位药师。"],
	["按契交货","扣下木箱","药农认出了印记，雇打捞人一路送到了买主手上。","收货人等来半个空箱。下月的订单改走陆路。"],
	["为船工担保","收购借据","两边船长拆开一条旧缆，把各自的船系在同一根桩上。","新债主扣下了船夫。渡口多了几条空船。"],
	["共点雾灯","独收灯钱","第三盏雾灯终于亮了。两地各派一人轮值守夜。","灯还亮着，买不起灯票的小船却不敢离港。"],
	["两户共守","独授驿牌","旧驿牌锯成两半，岔路两端都有了歇脚的地方。","领牌人堵住了旧路。另一家拆走了门前的饮马槽。"],
	["合牧到春天","拍卖迷羊","牧人合着看了一冬的羊。开春后，母羊自己找到了家。","羊群被赶去拍卖，几个孩子还在雪里找自己的小羊。"],
	["封缄转交","收费拆信","袋口盖上两枚火漆。渡岸时无人拆开一封家书。","旧信被拆开估价，码头的送信人连夜离开了。"],
	["重测浅滩","买断引水权","渔人领着测绘员走了一趟。新图上标出了两条水道。","只有一家公司肯给引水员发薪，渔船纷纷让路。"],
	["合力还钟","拍卖沉钟","作坊收回了钟。黄昏时两岸都听见了第一声。","沉钟装船卖往远方，作坊把港口列进拒收的名册。"],
	["合立路碑","包揽路费","碑顶刷上两地的颜色。下次起风时，旅人知道该向谁求救。","关卡建在了流沙边，商贩宁可再走一天。"],
	["归还封蜡","出售冷火","守灯人接过封蜡，替药师点起了第一盏浅滩信标。","商人带走整架药瓶，暗礁旁再也没有人领航。"],
]

## These motives carry the outcome of the previous town vote into the
## dispatch, the benefit of backing it, and the two possible settlements.
const LEGACIES := {
	"grain":["公仓分粮","公仓愿意替邻地垫付一批货款。","共开义仓","让大户包仓",4,2],
	"watch":["哨骑换防","巡队在等一份两地都承认的护送名册。","合守驿路","独收护路费",1,9],
	"guild":["独卖之争","大商人打算封住散户的进货渠道。","开放摊位","卖出独营权",3,4],
	"haven":["临时安置","赶路的家庭愿意用手艺换一处过冬的屋檐。","接纳工匠","转卖棚屋",2,6],
}

## Fixed-length indices avoid depending on translated site names. Contacts
## in the sourcing sheet use house index, never the personal display name.
static func valid(realms: Array) -> bool:
	if RULINGS.size()!=LINKS.size() or HOUSES.size()!=realms.size() or GOODS.size()!=BASE.size():
		return false
	for i in HOUSES.size():
		var home: Array=HOUSES[i]
		if home.size()!=6 or home[3]==home[4] or home[3] not in range(GOODS.size()) or home[4] not in range(GOODS.size()) or neighbors(i).size()<2:
			return false
	for i in LINKS.size():
		var edge: Array=LINKS[i]
		if RULINGS[i].size()!=4 or edge.size()!=5 or edge[0]<0 or edge[0]>=edge[1] or edge[1]>=HOUSES.size() or index(edge[0],edge[1])!=i or absi(edge[2])>BOUND:
			return false
	return true


## Stable list of link IDs shown to the house at either end of the route.
static func neighbors(realm: int) -> Array[int]:
	var result: Array[int]=[]
	for i in LINKS.size():
		if LINKS[i][0]==realm or LINKS[i][1]==realm:
			result.append(i)
	return result


static func other(edge: int, realm: int) -> int:
	return LINKS[edge][1] if LINKS[edge][0]==realm else LINKS[edge][0]


## -1 means no direct compact. Non-neighbours still trade at normal rates.
static func index(a: int, b: int) -> int:
	for i in LINKS.size():
		if LINKS[i][0]==mini(a,b) and LINKS[i][1]==maxi(a,b):
			return i
	return -1


static func tier(value: int) -> int:
	return 1 if value>=TREATY_AT else (-1 if value<=-TREATY_AT else 0)


static func tie_name(value: int) -> String:
	return ["戒备","往来","通商"][tier(value)+1]


static func trust_name(value: int) -> String:
	return ["疏远","相识","信赖"][tier(value)+1]


## A rules change invalidates the wire handshake before any orders arrive.
static func fingerprint() -> int:
	return hash([GOODS,BASE,STAFF,CART,TENT,LODGE,MOVE_LODGE,TREATY_AT,BOUND,CAP,LOTS,LEG_LENGTH,WRIT_TICKS,INVOICE_DELAY,ASSEMBLY,ANSWER,HOUSES,LINKS,RULINGS,LEGACIES])
