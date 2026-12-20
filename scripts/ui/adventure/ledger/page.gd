extends Control

## Shared typesetting and quote binding for a fixed 1920 × 1080 canvas.
## Pages are present in the scene. No economic rule is implemented here.
const C := preload("res://scripts/adventure/campaign/trade_charter.gd")
const B := preload("res://scripts/adventure/campaign/company_books.gd")
const A := preload("res://scripts/adventure/campaign/border_affairs.gd")
const P := preload("res://scripts/ui/adventure/ledger/paper.gd")
@onready var book: Control=get_parent()
var w: OverlandWorld
var p: Dictionary
var town: Dictionary


func refresh(world: OverlandWorld, party: Dictionary, place: Dictionary) -> void:
	w=world
	p=party
	town=place
	display()
	queue_redraw()


func display() -> void:
	pass


func headings(title: String, subtitle: String) -> void:
	var font:=get_theme_font("font","Title")
	var point:=35
	while point>21 and font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x>271:
		point-=1
	say(title,317,184,point,P.INK,275,true)
	say(subtitle,1034,184,34,P.INK,500,true)


func say(line: String, x: float, y: float, fs:=21, color:=P.INK, width:=570., serif:=false) -> void:
	AtlasArt.write(self,line,Vector2(x,y),fs,color,width,HORIZONTAL_ALIGNMENT_LEFT,serif)


func right(line: String, end: float, y: float, limit: float, fs:=20, color:=P.MUTED) -> void:
	AtlasArt.write(self,line,Vector2(end-limit,y),fs,color,limit,HORIZONTAL_ALIGNMENT_RIGHT)


func paragraph(line: String, box: Rect2, fs:=21, color:=P.INK) -> void:
	draw_multiline_string(get_theme_default_font(),box.position+Vector2(0,fs),line,HORIZONTAL_ALIGNMENT_LEFT,box.size.x,fs,-1,color)


func rule(x: float, y: float, span:=566.) -> void:
	draw_line(Vector2(x,y),Vector2(x+span,y),Color(P.RULE,.83),1.3,true)


func plate(place: Dictionary) -> void:
	var box:=Rect2(1034,227,566,187)
	AtlasArt.postcard(self,box,place)
	draw_rect(box,Color("996136"),false,2.)


func status_line() -> void:
	var here: bool=town.id==p.at
	var label: String="驻扎于 " if here else "远望 "
	say(label+town.name,317,850,23,P.TEAL if here else P.MUTED,338,true)
	right("载货  %d / %d" % [p.company.crates.size(),B.capacity(p)],884,850,194,21,P.TEAL)


## Buttons remain in the scene when a different house is selected. Their
## offer token always represents the final terms that have been rendered.
func order(button: Button, action: String, choice: int, where: String="", detail: String="") -> Dictionary:
	var q:=B.quote(w,p,action,town.id if where.is_empty() else where,choice)
	if q.is_empty():
		button.hide()
		button.remove_meta("offer")
		return q
	button.show()
	button.set_meta("offer",q)
	button.disabled=q.blocked!=""
	var label: String=q.label+P.money(q.silver)
	button.caption=label
	button.detail=detail
	button.tooltip_text=label+"　·　"+q.blocked if button.disabled else label
	if button.disabled:
		if detail=="" and q.blocked!="抵达后办理":
			button.caption=q.blocked
		elif detail!="":
			button.detail=q.blocked
	button.accessibility_name=button.caption+" "+button.detail
	button.queue_redraw()
	return q


func way(button: Button, site: String, arrive: String="查看当地") -> void:
	button.caption=arrive if p.at==site else ("行军中 · 查看" if p.target==site else "前往"+w.sites[site].name)
	button.tooltip_text=w.sites[site].name


func go(site: String) -> void:
	book.navigate(site,p.at!=site and p.target!=site)
