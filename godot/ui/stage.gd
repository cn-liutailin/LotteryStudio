extends Control
# Both previews render the same sanitized view. This component never receives identities.
const LIGHT = Color("fff3d4")
const GOLD = Color("edc588")
const ICE = Color("87d9d6")
const INK = Color("101d38")
var view := {}
var font: Font
var glow: Texture2D
var stars := []
var now := 0.0
var w := 1600.0
var cx := 800.0

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","PingFang SC","Noto Sans CJK SC"])
	var tex := GradientTexture2D.new()
	tex.width = 192
	tex.height = 192
	tex.gradient = Gradient.new()
	tex.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.22), Color(1,1,1,0)])
	tex.gradient.offsets = PackedFloat32Array([0,0.45,1])
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5,0.5)
	tex.fill_to = Vector2(1.0,0.5)
	glow = tex
	var rng := RandomNumberGenerator.new()
	rng.seed = 128
	for i in 170:
		stars.append(Vector3(rng.randf(),rng.randf(),rng.randf()))
	queue_redraw()

func _process(_delta):
	now = 0.0 if view.get("still",false) else Time.get_ticks_msec() * 0.001
	if is_visible_in_tree():
		queue_redraw()

func word(text: String, x: float, y: float, fs: int, color: Color, width: float = 1500.0):
	var desired := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	if desired > width:
		fs = maxi(9,floori(fs*width/desired))
	var extent := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	draw_string(font,Vector2(x-extent*0.5,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,color)

func box(rect: Rect2, bg: Color, stroke: Color, radius: int, weight := 2):
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(weight)
	sb.bg_color = bg
	sb.border_color = stroke
	sb.anti_aliasing = true
	draw_style_box(sb,rect)

func star(at: Vector2, r: float, c: Color):
	if r<0.8:
		return
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(at + Vector2.from_angle(i*PI/4.0)*r*(1.0 if i%2==0 else 0.27))
	draw_colored_polygon(pts,c)

func aura(at: Vector2, radius: Vector2, c: Color):
	draw_texture_rect(glow,Rect2(at-radius,radius*2),false,c)

func sky():
	var colors:Array = [
		["0a1127","2e548e","186067","533c74"],
		["270e1e","8a3043","883824","4a1740"],
		["081c24","136361","1f493a","173973"]
	][int(view.get("palette",0))]
	draw_rect(Rect2(0,0,w,900),Color(colors[0]))
	aura(Vector2(cx,470),Vector2(1060,780),Color(colors[1]))
	aura(Vector2(w,850),Vector2(970,600),Color(colors[2]))
	aura(Vector2(0,920),Vector2(1030,700),Color(colors[3]))
	for n in 3:
		var poly := PackedVector2Array([Vector2(0,904)])
		for i in 101:
			var t := i/100.0
			var height := 695+56*n+sin(t*9+n*1.8+now*0.11)*50+sin(t*12-1.6*n)*30
			poly.append(Vector2(w*t,height))
		poly.append(Vector2(w,904))
		draw_colored_polygon(poly,Color(0.04,0.07,0.17,0.31))
		draw_polyline(poly,Color(GOLD,0.16),1.6,true)
	var i := 0
	for s in stars:
		var pos := Vector2(s.x*w, fposmod(s.y*900-now*(3+s.z*7),900))
		var alpha := 0.5+0.27*sin(s.x*82+now*1.9)
		if i%15==1:
			star(pos,s.z*7+4,Color(GOLD,alpha))
		else:
			draw_circle(pos,0.6+s.z*1.7,Color(LIGHT,alpha))
		i+=1
	for side in [-1,1]:
		var x:float = cx+side*minf(515,cx-143)
		draw_line(Vector2(cx+side*236,75),Vector2(x,75),Color(GOLD,0.42),1.5)
		star(Vector2(x,75),7,GOLD)
	word("L O T T E R Y    /    S T U D I O",cx,84,23,GOLD)
	if view.get("practice",true):
		word("演 练",63,84,23,ICE,100)

func chest(charging: bool, opening := 0.0):
	var a := Vector2(cx,478+sin(now*1.6)*8)
	var k := 1.0 if charging else 0.38
	aura(a,Vector2(575,410),Color(0.95,0.56,0.20,0.5*k))
	for i in 3:
		draw_arc(a,227+i*26,0,TAU,128,Color(GOLD,0.12+0.05*i),1.6,true)
	for i in 36:
		var angle := TAU*i/36+now*0.08
		var d := Vector2.from_angle(angle)
		if i%6==0:
			star(a+d*253,14,GOLD)
		else:
			draw_line(a+d*249,a+d*(259 if i%3 else 269),Color(GOLD,0.6),2.2)
	for i in 17:
		var v := Vector2.from_angle(i*TAU/17+now*0.16)
		var r := 330.0 + 65*sin(i+now*3)
		draw_colored_polygon(PackedVector2Array([a,a+v*r,a+v.rotated(0.073)*r]),Color(GOLD,0.09*k))
	aura(a+Vector2(0,155),Vector2(285,42),Color(0,0,0,0.68))
	# Lacquered coffer, brass fittings and a raised lid.
	var lid := 12 + (23+sin(now*5)*12 if charging else 3*sin(now*2))
	lid += opening*112
	box(Rect2(a+Vector2(-161,-104-lid),Vector2(322,98)),Color("bc6438"),GOLD,40,9)
	box(Rect2(a+Vector2(-170,-67-lid),Vector2(340,73)),Color("e68b4f"),Color("ffd689"),16,7)
	box(Rect2(a+Vector2(-160,6),Vector2(320,137)),Color("8e422e"),GOLD,22,9)
	box(Rect2(a+Vector2(-151,10),Vector2(302,105)),Color("bd5933"),Color("da7642"),12,5)
	for i in [-1,1]:
		var x:float = a.x+112*i
		box(Rect2(x-13,a.y-104-lid,26,106),GOLD,LIGHT,6,3)
		box(Rect2(x-13,a.y+10,26,125),Color("ffc468"),GOLD,5,4)
		for y in [36,105]:
			draw_circle(Vector2(x,a.y+y),5,Color("9b5135"))
		star(a+Vector2(i*215,-118+20*sin(now*2+i)),18,LIGHT)
	draw_rect(Rect2(a+Vector2(-157,4-lid),Vector2(314,lid+3)),LIGHT)
	aura(a,Vector2(320,75+lid),Color(1,0.79,0.14,0.84))
	box(Rect2(a+Vector2(-42,-19),Vector2(84,84)),Color("f7b352"),LIGHT,20,5)
	star(a+Vector2(0,23),31,Color("8c4437"))
	star(a+Vector2(0,23),18,LIGHT)
	if charging:
		for i in 44:
			var t := fposmod(now*0.55+i*0.231,1)
			star(a+Vector2(sin(i*112.4)*t*230,-290*t),9*(1-t),Color(LIGHT,1-t))

func cards():
	var n:int = view.codes.size()
	var cols:int = maxi(1,mini(5,ceili(n/2.0))) if n>3 else n
	if n==5 and w>=1450:
		cols=5
	if n==9:
		cols=3
	var rows := ceili(float(n)/cols)
	var cw := minf((w-166)/cols,500.0 if n<=3 else 335.0)
	var ch := minf(490.0/rows,370)
	var age:float = now - view.get("t",0.0) - 0.52
	var reduced:bool = view.get("skip",false)
	for i in n:
		@warning_ignore("integer_division")
		var row := i / cols
		var row_len := mini(cols,n-row*cols)
		var at := Vector2(cx + (i%cols-(row_len-1)*0.5)*cw,473+(row-(rows-1)*0.5)*ch)
		var t := 1.0 if reduced else clampf((age-i*minf(0.26,2.15/n))/0.72,0,1)
		var flip := maxf(0.015,absf(cos(PI*t)))
		var rect := Rect2(Vector2.ZERO,Vector2((cw-19)*flip,ch-22))
		rect.position = at - rect.size/2 + Vector2(0,18*sin(PI*t))
		if t<0.5:
			box(rect,Color("213960"),GOLD,16,3)
			if t<0.36:
				star(rect.get_center(),45*flip,GOLD)
			continue
		box(rect,Color("fff3d8"),GOLD,17,4)
		if t < 0.64:
			continue
		var m := rect.get_center()
		var punct := Color("946038")
		for side in [-1,1]:
			draw_circle(m+Vector2(side*rect.size.x/2,0),10,Color("142444"))
		star(m+Vector2(0,-ch*0.27),12,punct)
		var parts:PackedStringArray = view.codes[i].split(" · ")
		word(parts[0],m.x,m.y+14,62 if n<=3 else 46,INK,rect.size.x-42)
		word("识别码  "+parts[1] if parts.size()>1 else "Nº  %02d"%(i+1+int(view.get("offset",0))),m.x,m.y+ch*0.31,23,punct,rect.size.x-23)
		if t<1:
			aura(m,Vector2(cw,ch),Color(1,0.84,0.43,(1-t)*1.7))
	if not reduced and age<4.7:
		for i in 105:
			var s:Vector3 = stars[i]
			var u := fposmod(s.y+age*(0.19+s.z*0.18),1)
			var pos := Vector2(s.x*w+sin(age*3+i)*50,u*900)
			if pos.y<200 or pos.y>735 or abs(pos.x-cx)>cw*cols/2:
				draw_line(pos,pos+Vector2.from_angle(age*4+i)*12,[GOLD,ICE,LIGHT][i%3],5)

func _draw():
	if size.x<1 or size.y<1 or not font:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
	if view.is_empty() or view.get("black",false):
		return
	var sc := minf(size.x/1200.0,size.y/900.0)
	w = minf(2440,size.x/sc)
	cx = w*0.5
	draw_set_transform((size-Vector2(w,900)*sc)*0.5,0,Vector2(sc,sc))
	sky()
	var mode:String = view.mode
	word(view.title,cx,177,61,LIGHT,w-240)
	match mode:
		"join":
			var tex:Texture2D = view.qr
			box(Rect2(cx-248,217,496,496),Color.WHITE,GOLD,19,4)
			draw_texture_rect(tex,Rect2(cx-227,238,454,454),false)
		"result":
			var age:float = now-view.t
			if not view.skip and age < 0.52:
				var amount := clampf(age/0.52,0,1)
				chest(true,amount*amount)
				aura(Vector2(cx,460),Vector2(w,850)*amount,Color(1.0,0.84,0.5,amount))
			else:
				cards()
		_:
			chest(mode=="charge")
	word(view.hint,cx,783,33,LIGHT,w-100)
	word(view.footer,cx,848,24,Color("a7cacc"),w-160)
