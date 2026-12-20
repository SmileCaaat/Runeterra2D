extends Control

## Read-only view bound to the selected resident. The company journal owns
## input and sends offers through the single authoritative campaign gate.
const R:=preload("res://scripts/adventure/campaign/company_roster.gd")
const F:=preload("res://scripts/adventure/campaign/roadside.gd")
const C:=R.C
const Art:=preload("res://scripts/ui/adventure/company_art.gd")
const P:=preload("res://scripts/ui/adventure/ledger/paper.gd")
@onready var book: Control=get_parent()
var w: OverlandWorld
var p: Dictionary
var b: Dictionary
var id:= -1
var trip: Expedition


func refresh() -> void:
	w=book.w
	p=book.p
	b=p.company.band
	id=book.picked
	trip=book.trip
	queue_redraw()


func say(msg: String,x: float,y: float,fs: int,ink: Color,width:= -1.,serif:=false) -> void:
	AtlasArt.write(self,msg,Vector2(x,y),fs,ink,width,HORIZONTAL_ALIGNMENT_LEFT,serif)


func right(msg: String,x: float,y: float,fs: int,ink: Color,width:=260.) -> void:
	AtlasArt.write(self,msg,Vector2(x-width,y),fs,ink,width,HORIZONTAL_ALIGNMENT_RIGHT)


func centered(msg: String,x: float,y: float,fs: int,ink: Color,width:=260.,serif:=false) -> void:
	Art.centered(self,msg,x,y,width,fs,ink,serif)


func paragraph(msg: String,box: Rect2,fs: int,ink: Color) -> void:
	var font:=get_theme_default_font()
	var words:=font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
	if words.x<box.size.x:
		say(msg,box.position.x,box.position.y+fs,fs,ink,box.size.x)
	else:
		draw_multiline_string(font,box.position+Vector2(0,fs),msg,HORIZONTAL_ALIGNMENT_LEFT,box.size.x,fs,ceili(box.size.y/(fs+5.)),ink)


func rule(x: float, y: float, width: float) -> void:
	draw_line(Vector2(x,y),Vector2(x+width,y),AtlasArt.RULE,1.4,true)


func title(key: int) -> String:
	return Art.Profiles.title(key,trip)


func job(key: int) -> String:
	var pos: int=b.line.find(key)
	if pos>=0:
		return C.POSITIONS[pos]
	var post: int=b.posts.find(key)
	return C.POSTS[post] if post>=0 else "候补"


func rest(key: int) -> String:
	if b.rest[key]>w.tick:
		return "休整 "+P.remaining(w,b.rest[key])
	return ""


func kit_name(key: int) -> String:
	return CombatData.database().get_unit(Art.Profiles.kit(key,trip)).display_name


func people(key: int) -> String:
	if key==0:
		return "团长"
	var row: Dictionary=C.PEOPLE[key]
	return row.title+"  ·  "+C.POSTS[row.post]


func category(key: int) -> String:
	return "前排近战" if Art.Profiles.kit(key,trip)==&"garen" else "后排施法"


func intro(key: int) -> String:
	return category(key)+("    ·    借用"+kit_name(key)+"招式" if key>1 else "")


func offer(action: String, choice: int) -> Dictionary:
	return R.quote(w,p,action,p.at,choice)


func go_to(site: String) -> Dictionary:
	return {"action":"visit_home","site":site,"stamp":-1,"blocked":""}


func tags(row: Dictionary, x: float, y: float) -> void:
	var port: Dictionary=w.sites[row.home]
	P.seal(self,port.realm,x,y-7,16.)
	say("%s    /    %s" % [P.land(port.realm),port.name],x+28,y,20,P.MUTED,503)
