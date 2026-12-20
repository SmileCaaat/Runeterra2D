extends Control

## The battle scene has already been unloaded. The only value submitted to
## the host is the chosen next travel order. Wait for its state before leaving.
const F:=preload("res://scripts/adventure/campaign/roadside.gd")
const Art:=preload("res://scripts/ui/adventure/company_art.gd")
const HEADLINE:={Expedition.WIN:"道路已清",Expedition.LOSS:"阵线失守",Expedition.DRAW:"两败俱伤",&"retreat":"撤出战场"}
@onready var _clock: CampaignClock=get_node("/root/Campaign")
@onready var _flow: JourneyDirector=get_node("/root/GameFlow")
var _data: Dictionary
var _offer: Dictionary
var _terms: Dictionary
var _pending:=false
var _retry:=0.0
var _tick:= -1


func _ready() -> void:
	_data=_flow.relief
	if _data.is_empty() or not HEADLINE.has(_data.get("outcome")):
		push_error("Relief report requires an ended field encounter")
		set_process(false)
		$Next.disabled=true
		return
	$Next.pressed.connect(_proceed)
	_refresh()


func _refresh() -> void:
	_offer={}
	var p:=_clock.party()
	if not _clock.connected or p.is_empty():
		return
	var job: Dictionary=p.company.band.job
	if job.get("phase","")!="field" or job.start!=_data.start or job.index!=_data.index:
		return
	var action:="escort" if _data.outcome==Expedition.WIN else "withdraw"
	_terms=F.terms(p,job.index,false,job.danger)
	_offer=F.quote(_clock.world,p,action,F.A.SITES[job.index].home,job.index)
	$Next.disabled=_pending or _offer.blocked!=""
	$Next.caption="等待主机…" if _pending else (_offer.blocked if _offer.blocked!="" else ("护送至"+_clock.world.sites[_offer.site].name if action=="escort" else "返回求援点"))
	queue_redraw()


func _process(delta: float) -> void:
	if _flow.changing:
		return
	_retry-=delta
	if _pending and _retry<=0:
		_pending=false
		_tick=-1
	if _tick!=_clock.world.tick or not _clock.connected:
		_tick=_clock.world.tick
		_refresh()
	if _offer.is_empty():
		_flow.leave_field()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and not $Next.disabled:
		_proceed()
		get_viewport().set_input_as_handled()


func _proceed() -> void:
	if _pending or _flow.changing or _offer.is_empty() or _offer.blocked!="":
		return
	var q:=_offer
	if _clock.order(q.action,Vector2.ZERO,q.site,q.choice,q.stamp):
		_pending=true
		_retry=3.
		$Next.disabled=true
		_tick=-1


func _draw() -> void:
	var viewport:=Rect2(Vector2.ZERO,size)
	var source:=Vector2(AtlasArt.PANORAMA.get_size())
	var span:=size/maxf(size.x/source.x,size.y/source.y)
	draw_texture_rect_region(AtlasArt.PANORAMA,viewport,Rect2((source-span)*.5,span))
	draw_rect(viewport,Color("09233685"))
	if _data.is_empty() or _offer.is_empty():
		return
	var won: bool=_data.outcome==Expedition.WIN
	var ink:=Art.LAGOON if won else AtlasArt.ALERT
	AtlasArt.field(self,Rect2(450,140,1020,785))
	var town: Dictionary=_clock.world.sites[_offer.site]
	var scene:=Rect2(505,191,910,174)
	draw_rect(scene,Art.BRASS)
	# Use a central strip of the authored local landscape for the destination.
	var i: int=11 if town.realm==0 and town.kind in ["village","wood"] else town.realm
	draw_texture_rect_region(AtlasArt.POSTCARDS[i/6],scene.grow(-3),Rect2(4,AtlasArt.STRIPS[i%6]+57,879,164))
	draw_rect(scene.grow(-3),Color("16304655"))
	AtlasArt.band(self,Rect2(736,314,448,82),ink,18.)
	Art.centered(self,HEADLINE[_data.outcome],960,369,395,38,Art.WHITE,true)
	AtlasArt.write(self,F.A.SITES[_data.index].name+"   /   野外接应",Vector2(536,241),23,Art.WHITE,620,HORIZONTAL_ALIGNMENT_LEFT,true,4)
	AtlasArt.company_flag(self,Vector2(1372,230),30.,_clock.party().flag)
	var ids:=Art.Profiles.fighters(_data.line)
	var live:=0
	for j in ids.size():
		var id: int=ids[j]
		var hp:=clampf(float(_data.health[id]),0.,1.)
		live+=int(hp>0)
		var x:=960.+(j-(ids.size()-1)*.5)*160.
		Art.face(self,Vector2(x,507),98.,id,_flow.trip,Art.BRASS,Color.WHITE if hp>0. else Color("898382"))
		Art.centered(self,Art.Profiles.title(id,_flow.trip),x,590,148,23,AtlasArt.INK,true)
		draw_rect(Rect2(x-46.,604,92,7),Color("b69875"))
		draw_rect(Rect2(x-46.,604,92*hp,7),Art.LAGOON)
	Art.centered(self,"历时 %.1f 秒       同行 %d / %d       旅团伤害 %d" % [_data.elapsed,live,ids.size(),_data.damage],960,432,880,21,AtlasArt.MUTED)
	draw_line(Vector2(542,647),Vector2(1378,647),AtlasArt.RULE,1.5)
	var msg:="送抵%s后领取    %d 银    声望 +%d    当地信赖 +%d" % [town.name,_terms.pay,_terms.fame,_terms.trust] if won else "这次没有领到酬金，已用的口粮不返还。"
	Art.centered(self,msg,960,705,888,26,ink,true)
	var detail:="回程由旅团自动带路，抵达后再整队。" if won else "可让休整中的伙伴留在营地，再派候补出战。"
	Art.centered(self,detail,960,750,884,21,AtlasArt.MUTED)
