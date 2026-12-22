extends Control
## Both views receive the same public show state. The stage never receives identity data.
const Machine = preload("res://ui/capsule_machine.tscn")
const INK := Color("392560")
const GOLD := Color("ffe580")
const PINK := Color("f59bc5")
const MINT := Color("94ead0")
const SKY := Color("a4d1ff")
const PAPER := Color("fffaef")
const LAV := Color("d7c3ff")
const THEMES := [[PINK,Color("ffeff6"),Color("f9d6ea")],[SKY,Color("eaf5ff"),Color("cee5fc")],[MINT,Color("e6faf4"),Color("c9eee5")]]
var view := {}
var font: SystemFont
var digits: SystemFont
var now:=0.0
var w:=1600.0
var cx:=800.0
var layer:SubViewport
var machine
var shadow:GradientTexture2D
var tiles:ImageTexture
var particles:=[]
var age:=-1.0
var skin:=0
var still:=false
var previous:=""
var origin:=Vector2.ZERO
var sc:=1.0

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	font=SystemFont.new()
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC"])
	font.font_weight=800
	digits=SystemFont.new()
	digits.font_names=PackedStringArray(["Consolas","Cascadia Mono","DejaVu Sans Mono"])
	digits.font_weight=800
	shadow=GradientTexture2D.new()
	shadow.width=192
	shadow.height=192
	shadow.gradient=Gradient.new()
	shadow.gradient.colors=PackedColorArray([Color(INK,0.24),Color(INK,0.08),Color(INK,0)])
	shadow.gradient.offsets=PackedFloat32Array([0,0.6,1])
	shadow.fill=GradientTexture2D.FILL_RADIAL
	shadow.fill_from=Vector2(0.5,0.5)
	shadow.fill_to=Vector2(1.0,0.5)
	var img:=Image.create(36,36,false,Image.FORMAT_RGBA8)
	for x in 8:
		for y in 8:
			img.set_pixel(x,y,Color(INK,0.08*clampf(2.6-Vector2(x-3.5,y-3.5).length(),0,1)))
	img.generate_mipmaps()
	tiles=ImageTexture.create_from_image(img)
	texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
	var rng:=RandomNumberGenerator.new()
	rng.seed=1703
	for i in 82:
		particles.append(Vector3(rng.randf(),rng.randf(),rng.randf()))
	layer=SubViewport.new()
	layer.name="ToyView"
	layer.transparent_bg=true
	layer.own_world_3d=true
	layer.size=Vector2i(576,576)
	layer.msaa_3d=Viewport.MSAA_4X
	layer.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(layer)
	machine=Machine.instantiate()
	layer.add_child(machine)
	resized.connect(func():previous="")

func _process(_delta):
	sync_frame(Time.get_ticks_msec()*0.001)

func sync_frame(clock:float):
	var active:bool=is_visible_in_tree() and not view.is_empty() and not view.get("black",false) and size.x>0 and size.y>0
	if not active:
		layer.render_target_update_mode=SubViewport.UPDATE_DISABLED
		if previous!="off":
			queue_redraw()
			previous="off"
		return
	skin=clampi(view.get("palette",0),0,2)
	still=view.get("still",false)
	now=clock
	age=-1.0
	if view.mode=="result":
		age=10.0 if still or view.get("skip",false) else maxf(0.0,now-view.t)
	var idle:bool=still or view.mode=="join"
	var signature:=str([view.mode,skin,view.get("title"),view.get("hint"),view.get("t"),view.get("offset"),view.get("qr"),idle])
	if idle and signature==previous:
		return
	previous=signature
	if view.mode!="join":
		var res:=clampi(ceili(size.y/64.0)*64,448,1536)
		if layer.size.x!=res:
			layer.size=Vector2i(res,res)
		machine.update_show(now,view.mode=="charge",age,skin,still)
		layer.render_target_update_mode=SubViewport.UPDATE_ONCE
	else:
		layer.render_target_update_mode=SubViewport.UPDATE_DISABLED
	queue_redraw()

func _transform(at:=Vector2.ZERO,angle:=0.0,zoom:=1.0):
	draw_set_transform(origin+at*sc,angle,Vector2.ONE*sc*zoom)

func _word(text:String,p:Vector2,fs:int,col:Color,limit:float,mono:=false):
	var face:=digits if mono else font
	var width:=face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	if width>limit:
		fs=maxi(9,floori(fs*limit/width))
	var width2:=face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	var baseline:=(face.get_ascent(fs)-face.get_descent(fs))*0.5
	draw_string(face,p+Vector2(-width2/2,baseline),text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)

func _box(r:Rect2,bg:Color,radius:int,ink:=4,drop:=0):
	var sb:=StyleBoxFlat.new()
	sb.set_corner_radius_all(radius)
	sb.bg_color=bg
	sb.border_color=INK
	sb.set_border_width_all(ink)
	sb.corner_detail=12
	if drop>0:
		sb.bg_color=INK
		draw_style_box(sb,Rect2(r.position+Vector2(0,drop),r.size))
		sb.bg_color=bg
	draw_style_box(sb,r)

func _spark(at:Vector2,r:float,color:Color,angle:=0.0,points:=4,stroke:=3.0):
	var vertices:=PackedVector2Array()
	for i in points*2:
		var rad:=r*(1.0 if i%2==0 else (0.34 if points==4 else 0.56))
		vertices.append(at+Vector2.from_angle(angle-PI/2+i*PI/points)*rad)
	draw_colored_polygon(vertices,color)
	if stroke>0:
		vertices.append(vertices[0])
		draw_polyline(vertices,INK,stroke,true)

func _pill(at:Vector2,width:float,height:float,col:Color,text:String,fs:int):
	_box(Rect2(at-Vector2(width,height)*0.5,Vector2(width,height)),col,roundi(height/2),3,4)
	_word(text,at,fs,INK,width-28)

func _backdrop(time:float,center:Vector2,ratio:float):
	var colors:Array=THEMES[skin]
	draw_rect(Rect2(0,0,w,900),Color("fdfbff"))
	draw_texture_rect(tiles,Rect2(0,0,w,900),true)
	var radius:=291.0*ratio
	draw_circle(center,radius+22*ratio,colors[1],false,5,true)
	draw_circle(center,radius,colors[1],true,-1,true)
	for side in [-1,1]:
		var f:float=sin(time*1.6+side)
		var a:=center+Vector2(side*radius*0.96,-radius*0.49+10*f)
		_spark(a,33*ratio,GOLD,side*0.18+f*0.07,4,3.8*ratio)
		_spark(a+Vector2(side*44,30)*ratio,11*ratio,colors[0],0.0,4,2.5*ratio)
		var b:=center+Vector2(side*radius*0.88,radius*0.42-6*f)
		for i in 3:
			var v:=Vector2.from_angle((i-1)*0.56+0.1)
			v.x*=side
			draw_line(b+v*24*ratio,b+v*(56-absf(i-1)*12)*ratio,INK,6.5*ratio,true)
		_spark(center+Vector2(side*radius*0.74,radius*0.83+4*f),14*ratio,MINT if side<0 else LAV,0.26,5,2.5*ratio)
		draw_circle(center+Vector2(side*radius*1.26,-18+f*12),9*ratio,colors[0],true,-1,true)
		draw_circle(center+Vector2(side*radius*1.26,-18+f*12),9*ratio,INK,false,3*ratio,true)

func _ribbons(time:float,progress:float):
	for i in particles.size():
		var s:Vector3=particles[i]
		var life:=progress*(0.7+s.z*0.49)-0.28*s.y
		if life<=0 or life>1:
			continue
		var side:=1 if i%2==0 else -1
		var p:=Vector2(cx+side*(80+s.x*cx)*(1.0-exp(-5.0*life)),440-(350+520*s.z)*sin(PI*life)+life*580)
		var tint:Color=[PINK,MINT,GOLD,SKY,LAV][i%5]
		if absf(p.x-cx)<150 and time<1.75:
			continue
		if i%7==0:
			_spark(p,16,tint,time*3.0+i,5,2)
		else:
			draw_line(p,p+Vector2.from_angle(time*4+i)*19,tint,8,true)

func _tickets(time:float):
	var n:int=view.codes.size()
	if n==0:
		return
	var x0:=w*0.367
	var right:=w-68.0
	var columns:=2 if n>4 else 1
	var rows:=ceili(n/float(columns))
	var cw:=minf((right-x0)/columns,815)
	var ch:=minf(550.0/rows,270 if n==1 else 186)
	var gap:=15.0
	for i in n:
		var row:=floori(i/float(columns))
		var count:=mini(columns,n-row*columns)
		var at:=Vector2((x0+right)/2+(i%columns-(count-1)*0.5)*cw,448+(row-(rows-1)*0.5)*ch)
		var f:=clampf((time-1.65-i*minf(0.12,0.75/n))/0.36,0,1)
		if f<=0.0:
			continue
		var pop:=1.0+2.35*pow(f-1,3)+1.35*pow(f-1,2)
		_transform(at+Vector2(0,(1-f)*25),0.035*(1-f),maxf(pop,0.01))
		var size2:=Vector2(cw-gap,ch-gap)
		var rect:=Rect2(-size2*0.5,size2)
		var tint:Color=[GOLD,PINK,MINT,SKY,LAV][i%5]
		_box(rect,PAPER,mini(28,roundi(ch*0.22)),4,5)
		var bw:=clampf(cw*0.17,54,110)
		var med:=Vector2(rect.position.x+bw/2,0)
		var r:=minf(bw*0.32,size2.y*0.30)
		draw_circle(med,r,tint,true,-1,true)
		draw_circle(med,r,INK,false,3,true)
		_word("%02d"%(i+1+int(view.get("offset",0))),med,roundi(1.12*r),INK,1.65*r,true)
		var x:=rect.position.x+bw
		draw_dashed_line(Vector2(x,rect.position.y+10),Vector2(x,-rect.position.y-10),Color(INK,0.33),2.5,7)
		var parts:PackedStringArray=view.codes[i].split(" · ")
		var room:=size2.x-bw-26
		var is_void:=parts[0]=="已取消"
		_word(parts[0],Vector2(bw/2,-13 if parts.size()>1 else 0),mini(118,roundi(ch*0.61)),Color("986887") if is_void else INK,room,not is_void)
		if parts.size()>1:
			_word("识别码  "+parts[1],Vector2(bw/2,ch*0.235),mini(29,roundi(ch*0.21)),Color("67428b"),room)
	_transform()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
	if size.x<1 or size.y<1 or view.is_empty() or view.get("black",false) or not layer:
		return
	sc=minf(size.x/1200.0,size.y/900.0)
	w=minf(2440,size.x/sc)
	cx=w/2.0
	origin=(size-Vector2(w,900)*sc)*0.5
	_transform()
	var time:=0.0 if still else now
	var move:=smoothstep(1.54,2.06,age)
	var join:bool=view.mode=="join"
	var at:=Vector2(lerpf(cx,w*0.191,move),431)
	var ratio:=lerpf(1.0,minf(0.79,w/2180.0),move)
	_backdrop(time,at,ratio)
	if join:
		_box(Rect2(cx-275,169,550,550),Color.WHITE,38,5,9)
		draw_texture_rect(view.qr,Rect2(cx-252,192,504,504),false)
	else:
		var d:=659.0*ratio
		var scale_shadow:=Vector2(202,23)*ratio
		draw_texture_rect(shadow,Rect2(at+Vector2(0,303*ratio)-scale_shadow,scale_shadow*2),false)
		draw_texture_rect(layer.get_texture(),Rect2(at-Vector2.ONE*d/2,Vector2.ONE*d),false)
		if age>1.03 and age<3.62:
			_ribbons(age,(age-1.03)/2.59)
		if view.mode=="result":
			_tickets(age)
	var title:String=view.title
	var width:=minf(w-540,font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,55).x+95)
	_box(Rect2(cx-width/2,29,width,87),PAPER,43,4,6)
	_word(title,Vector2(cx,72),55,INK,width-64)
	_pill(Vector2(126,71),170,53,GOLD if view.practice else MINT,"演练模式" if view.practice else "现场开奖",25)
	var tag:String={"ready":"幸 运 开 场","charge":"即 将 揭 晓","result":"中 奖 名 单","join":"扫 码 领 号"}[view.mode]
	_pill(Vector2(w-126,71),184,53,THEMES[skin][0],tag,24)
	_word("幸运扭蛋  ·  正在揭晓" if age>=0 and age<1.62 else view.hint,Vector2(cx,792),41,INK,w-135)
	_word(view.footer,Vector2(cx,854),25,Color("705b92"),w-120)
