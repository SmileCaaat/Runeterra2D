extends "res://scripts/ui/adventure/ledger/page.gd"

var _prices: Dictionary
var _lot: Array
var _estimate: Dictionary
var _source: Dictionary
var _writ: Dictionary


func _ready() -> void:
	for i in C.GOODS.size():
		get_node("Item%d"%i).pressed.connect(_choose.bind(i))
	$Travel.pressed.connect(func() -> void: go(town.id))
	$Local.pressed.connect(_return_market)
	$Destination.pressed.connect(func() -> void: go(_estimate.site))
	$Contracts.pressed.connect(_contracts)


func _choose(i: int) -> void:
	book.goods=i
	book.refresh()


func _return_market() -> void:
	book.site=book.nearby()
	book.edge=-1
	book.refresh()


func _contracts() -> void:
	if not _writ.is_empty():
		book.edge=_writ.edge
		book.site=_writ.dest if p.at==_writ.dest else _writ.from
	book.turn(2)


func display() -> void:
	var index: int=book.goods
	for i in C.GOODS.size():
		var row:=get_node("Item%d"%i)
		var lot:=B.first(p,i)
		var offer:=B.prices(w,p,town,i,w.sites[lot[1]].realm if not lot.is_empty() else -1)
		row.prices=[offer.units,offer.buy,offer.sell,B.count(p,i,-1,w)]
		row.present(index==i,i,C.GOODS[i],"","",P.INK)
		row.accessibility_name="%s，库存 %d，买 %d，卖 %d，持有 %d" % ([C.GOODS[i]]+row.prices)
		if i==index:
			_prices=offer
			_lot=lot
	_source=town if _lot.is_empty() else w.sites[_lot[1]]
	_estimate=B.destination(w,p,index,_source.id)
	_writ=p.company.writ
	order($Buy,"load",index)
	order($Sell,"unload",index)
	$Destination.visible=_estimate.site!=""
	if $Destination.visible:
		way($Destination,_estimate.site,"查看买家")
	$Local.visible=town.id!=book.nearby()
	$Local.caption="返回驻地" if p.at!="" else "附近货栈"
	$Contracts.caption="查运单" if not _writ.is_empty() else "签约与行会"
	way($Travel,town.id)


func _draw() -> void:
	if w==null or _prices.is_empty():
		return
	headings(town.name+" · 货栈" if town.name.length()<=6 else town.name,"行商笔记")
	var i: int=book.goods
	var house: Array=C.HOUSES[town.realm]
	say("货品",345,251,19,P.MUTED)
	for n in 4:
		AtlasArt.write(self,["存货","买价","卖价","随车"][n],Vector2(524+n*95,251),18,P.MUTED,65,HORIZONTAL_ALIGNMENT_CENTER)
	rule(317,267)
	say("本地产  "+C.GOODS[house[3]]+"    ·    求购  "+C.GOODS[house[4]],318,771,20,P.TEAL,406)
	if not $Local.visible:
		right("单位 / 银",881,771,126,17)
	status_line()
	P.badge(self,i,Vector2(1110,305),136)
	say(C.GOODS[i],1209,277,35,P.INK,345,true)
	var description: String="本地出产" if house[3]==i else ("紧缺品" if house[4]==i else "普通货物")
	say(description+"  ·  "+P.land(town.realm),1209,318,20,P.TEAL,384)
	var lot: String="尚未购入，按本地进价估算。"
	if not _lot.is_empty():
		lot="先卖%s购入的一箱，成本 %d 银。" % [_source.name,_lot[2]]
	say(lot,1209,357,18,P.MUTED,396)
	var cost: int=_prices.buy if _lot.is_empty() else _lot[2]
	var tint:=P.MUTED if _lot.is_empty() else P.tint(_prices.sell-cost)
	var margin: String="先买后卖，按购入顺序结算。" if _lot.is_empty() else "此地卖一箱，毛利 %+d 银" % (_prices.sell-cost)
	say(margin,1035,418,21,tint)
	right("货栈 %d / %d" % [_prices.units,C.CAP],1598,418,168,19)
	rule(1034,517)
	var factors: Array[String]=[]
	if _prices.discount!=0:
		factors.append("进价 %+d" % (-_prices.discount))
	if _prices.compact!=0:
		factors.append("商路 %+d" % _prices.compact)
	if _prices.broker!=0:
		factors.append("随员 +2")
	if _prices.merchant!=0:
		factors.append("主业 +%d"%_prices.merchant)
	if _prices.risk!=0:
		factors.append("风险 +%d" % _prices.risk)
	say("行情随货量、余粮和治安浮动。" if factors.is_empty() else "已计入   "+" · ".join(factors),1035,555,17,P.MUTED,567)
	if _estimate.site!="":
		var buyer: Dictionary=w.sites[_estimate.site]
		P.seal(self,buyer.realm,1060,615,20.)
		say(buyer.name,1105,611,23,P.INK,263,true)
		say("预估收购 %d 银   /   毛利 %+d" % [_estimate.price,_estimate.price-cost],1105,642,18,P.TEAL,277)
	else:
		say("各地中心货栈暂满，稍后再看。",1035,631,20,P.MUTED)
	rule(1034,674)
	if _writ.is_empty():
		say("还没有签运单",1035,716,23,P.INK,520,true)
		say("挑一条商路，交付两箱原产特货，改善两地关系。",1035,758,19,P.MUTED)
	else:
		var from: int=w.sites[_writ.from].realm
		var held:=B.count(p,_writ.goods,from,w)
		say("运往"+w.sites[_writ.dest].name+"  ·  "+C.GOODS[_writ.goods],1035,716,22,P.INK,525,true)
		say("%s原产 %d / %d   ·   余 %s" % [P.land(from),held,C.LOTS,P.remaining(w,_writ.until)],1035,758,19,P.TEAL)
