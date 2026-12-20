class_name AtlasArt
extends RefCounted

## The party's paper field journal and stitched travel pennants. Controls own
## layout, focus and hit boxes. Painting uses the original 1920 x 1080 canvas.
const INK := Color("213746")
const GOLD := Color("efa944")
const PAPER := Color("ffeed1")
const LIGHT := Color("fff9df")
const MUTED := Color("735847")
const ALERT := Color("aa412a")
const TEAL := Color("146574")
const RULE := Color("cda36a")
const SHADOW := Color("121e2d70")
const BANNER := Color("db4e30")
const SILKS := [
	BANNER, Color("197b82"), Color("2464a7"), Color("754c9b"),
	Color("3d864d"), Color("a24164"), Color("364e69"), Color("ae7123"),
	Color("943731"), Color("5664b8"), Color("28624f"), Color("764831")
]
const SILK_NAMES := ["朱砂","孔雀青","海蓝","堇紫","松绿","蔷薇","靛墨","琥珀","绛红","鸢尾","碧玉","栗棕"]
const MOTIFS := ["晨星","飞翼","雪晶","双羽","瞳石","旭日","山巅","六芒","春樱","船锚","弦月","麦穗"]
const VELLUM: Texture2D = preload("res://assets/ui/expedition/vellum.png")
const SUPPLIES: Texture2D = preload("res://assets/ui/expedition/supplies.png")
const PANORAMA: Texture2D = preload("res://assets/ui/expedition/daybreak.png")
const POSTCARDS: Array[Texture2D] = [
	preload("res://assets/ui/expedition/western_routes.png"),
	preload("res://assets/ui/expedition/eastern_routes.png")
]
## Each original sheet is 887 x 1774. Inset each painted strip by six to
## eight pixels to avoid sampling the adjacent landscape through mipmaps.
const STRIPS := [6.,301.,597.,893.,1188.,1484.]
## Original atlas is 1774 x 887. Keep native pixels, zero virtual margins and
## square samples. These regions follow the actual painted bounds, not a grid guess.
const REGIONS := [
	Rect2(3,12,440,440), Rect2(445,10,440,440), Rect2(887,7,440,440), Rect2(1331,0,440,440),
	Rect2(3,447,440,440), Rect2(445,447,440,440), Rect2(887,447,440,440), Rect2(1331,447,440,440),
]
static var ocean := false


static func icon(c: CanvasItem, index: int, center: Vector2, diameter: float) -> void:
	c.draw_texture_rect_region(SUPPLIES,Rect2(center-Vector2.ONE*diameter*.5,Vector2.ONE*diameter),REGIONS[index])


## A narrow view of the full landscape with no stretching.
static func illustration(c: CanvasItem, box: Rect2) -> void:
	var original := PANORAMA.get_size()
	var scale := maxf(box.size.x/original.x,box.size.y/original.y)
	var crop := box.size/scale
	c.draw_texture_rect_region(PANORAMA,box,Rect2((original-crop)*.5,crop))


## The regional plates follow geography.realms order. The final plate
## distinguishes western farmsteads from walled towns within the same region.
static func postcard(c: CanvasItem, box: Rect2, site: Dictionary) -> void:
	var index: int=11 if site.realm==0 and site.kind in ["village","wood"] else site.realm
	var height:=282.
	var width:=height*(box.size.x/box.size.y)
	var src:=Rect2((887.-width)*.5,STRIPS[index%6],width,height)
	c.draw_texture_rect_region(POSTCARDS[index/6],box,src)


## An outline follows the actual glyphs. Map text never needs a button behind it.
static func write(item: Control, text: String, baseline: Vector2, fs: int, color: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, serif := false, outline := 0) -> void:
	var font := item.get_theme_font("font","Title") if serif else item.get_theme_default_font()
	if outline>0:
		item.draw_string_outline(font,baseline+Vector2(0,1),text,align,width,fs,outline,Color(.035,.102,.13,.99))
	item.draw_string(font,baseline,text,align,width,fs,color)


## The face and colour identify a region on the map or a party in the register.
static func shield(c: Control, center: Vector2, r: float, paint: Color, mark := 0) -> void:
	var l := center+Vector2(-r,-r)
	var w := center+Vector2(r,-r)
	var a := center+Vector2(-r*.83,r*.51)
	var b := center+Vector2(r*.83,r*.51)
	var t := center+Vector2(0,r*1.31)
	var i := center-Vector2(0,r*.83)
	var border := PackedVector2Array([l,i,w,b,t,a])
	c.draw_colored_polygon(border,paint.darkened(.13))
	c.draw_colored_polygon(PackedVector2Array([l,i,t,a]),paint.lightened(.09))
	JourneyArt.rule(c,border,Color("201811"),3.)
	JourneyArt.rule(c,border,GOLD,1.35)
	_motif(c,center,r,mark)


static func _motif(c: CanvasItem, center: Vector2, r: float, mark: int) -> void:
	match mark:
		0:
			JourneyArt.lozenge(c,center,r*.256,r*.667,LIGHT)
			for d: int in [-1,1]:
				c.draw_line(center+Vector2(0,.23*r),center+Vector2(.59*r*d,-.371*r),LIGHT,r*.17,true)
		1:
			for j in 3:
				var n := Vector2.UP.rotated(j*PI/3)*r*.64
				c.draw_line(center-n,center+n,LIGHT,r*.143,true)
		2:
			for j in 2:
				c.draw_polyline(PackedVector2Array([center+Vector2(-.57,0)*r,center-Vector2(0,.424*r),center+Vector2(.57,0)*r]),LIGHT,r*.169,true)
				center.y += r*.47
		3:
			c.draw_arc(center,r*.48,0,TAU,22,LIGHT,r*.15,true)
			JourneyArt.lozenge(c,center,r*.205,r*.316,LIGHT)
		4:
			c.draw_circle(center,.29*r,LIGHT,true,-1,true)
			for j in 8:
				var v:=Vector2.UP.rotated(j*PI/4.)
				c.draw_line(center+v*r*.4,center+v*r*.67,LIGHT,r*.13,true)
		5:
			c.draw_polyline(PackedVector2Array([center+r*Vector2(-.58,.34),center+r*Vector2(0,-.41),center+r*Vector2(.58,.34)]),LIGHT,r*.177,true)
			JourneyArt.lozenge(c,center-Vector2(0,.6*r),r*.142,r*.27,LIGHT)
		6:
			var pts:=PackedVector2Array()
			for j in 6:
				pts.append(center+Vector2.UP.rotated(j*PI/3.)*.66*r)
			JourneyArt.rule(c,pts,LIGHT,r*.121)
			JourneyArt.lozenge(c,center,.206*r,.374*r,LIGHT)
		7:
			for j in 5:
				c.draw_circle(center+Vector2.UP.rotated(j*TAU/5.)*.39*r,r*.25,LIGHT,true,-1,true)
		8:
			c.draw_line(center-Vector2(0,.48*r),center+Vector2(0,.55*r),LIGHT,r*.163,true)
			c.draw_arc(center,r*.59,PI*.084,PI*.916,15,LIGHT,r*.177,true)
			c.draw_arc(center-Vector2(0,.55*r),r*.185,0,TAU,16,LIGHT,r*.112,true)
		9:
			c.draw_arc(center-Vector2(0,.07*r),r*.55,-PI*.74,PI*.75,16,LIGHT,r*.207,true)
			JourneyArt.lozenge(c,center,.2*r,.365*r,LIGHT)
		10:
			for j in 3:
				var n:=Vector2.UP.rotated(j*TAU/3.)*.38*r
				JourneyArt.lozenge(c,center+n,.214*r,.34*r,LIGHT)


## Nine sliced leather and parchment. The original 2172 x 724 texture has
## clear vertical padding around the painted part from y=150 to y=566.
static func field(c: CanvasItem, box: Rect2, _fade := 1.) -> void:
	var shade:=Rect2(box.position+Vector2(1,5),box.size)
	c.draw_colored_polygon(JourneyArt.bevel(shade,13.),SHADOW)
	var k:=clampf(box.size.y/470.,.14,.28)
	var cols:=[0.,136.,2036.,2172.]
	var rows:=[150.,250.,448.,566.]
	var xs:=[box.position.x, box.position.x+136.*k, box.end.x-136.*k, box.end.x]
	var ys:=[box.position.y, box.position.y+100.*k, box.end.y-118.*k, box.end.y]
	for j in 3:
		for i in 3:
			var a:=Vector2(xs[i],ys[j])
			var end:=Vector2(xs[i+1],ys[j+1])
			var source:=Vector2(cols[i],rows[j])
			c.draw_texture_rect_region(VELLUM,Rect2(a,end-a),Rect2(source,Vector2(cols[i+1],rows[j+1])-source),Color.WHITE,false,false)


## Compact ribbon cut at both tails. The stitches meet at a pair of brass studs.
static func band(c: CanvasItem, box: Rect2, color: Color, notch := 12.) -> void:
	var a:=box.position
	var b:=box.end
	var y:=(a.y+b.y)*.5
	var outline:=PackedVector2Array([a,Vector2(b.x,a.y),Vector2(b.x-notch,y),b,Vector2(a.x,b.y),Vector2(a.x+notch,y)])
	var shadow:=outline.duplicate()
	for i in shadow.size():
		shadow[i]+=Vector2(1,4)
	c.draw_colored_polygon(shadow,SHADOW)
	c.draw_colored_polygon(outline,color)
	JourneyArt.rule(c,outline,INK.darkened(.22),2.2)
	for dy in [a.y+4.,b.y-4.]:
		c.draw_dashed_line(Vector2(a.x+6,dy),Vector2(b.x-6,dy),Color(LIGHT,.54),1.4,5.)
	for x in [a.x+notch+5.,b.x-notch-5.]:
		JourneyArt.lozenge(c,Vector2(x,y),3.8,5.3,GOLD)


## The same colours and embroidered mark follow a party across the register,
## moving banner, portrait and equipment page. The red star belongs to flag 0.
static func company_flag(c: CanvasItem, at: Vector2, r: float, code: int) -> void:
	pennant(c,at,r,SILKS[code%SILKS.size()],code/SILKS.size())


static func pennant(c: CanvasItem, at: Vector2, r: float, fabric:=BANNER, motif:=0) -> void:
	var outline:=PackedVector2Array()
	for p: Vector2 in [Vector2(-.82,-1),Vector2(.82,-1),Vector2(.81,1.35),Vector2(0,.9),Vector2(-.81,1.35)]:
		outline.append(at+p*r)
	c.draw_colored_polygon(outline,fabric)
	JourneyArt.rule(c,outline,INK,2.45)
	c.draw_line(at+Vector2(-r,-r),at+Vector2(r,-r),GOLD,.16*r,true)
	if motif>0:
		_motif(c,at-Vector2(0,r*.05),r*.97,motif-1)
		return
	for i in 4:
		var v:=Vector2.UP.rotated(PI*.5*i)
		var n:=v.orthogonal()
		var reach:=.59*r if i%2 else .77*r
		c.draw_colored_polygon(PackedVector2Array([at+v*reach,at+n*r*.23,at-v*r*.21,at-n*r*.23]),Color("fff2a9") if i%2 else Color("ffce43"))


## Read only the public effect columns, with a cost and consequence beside each decision.
static func effect_text(row: Array) -> String:
	var parts := PackedStringArray()
	var symbols := ["","银币","口粮","声望","库存","治安"]
	for i in range(1,6):
		if row[i]:
			parts.append("%s%+d" % [symbols[i],row[i]])
	return "   ".join(parts)
