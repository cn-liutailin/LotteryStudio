extends Control
## Both views receive the same public show state. Only published names, masked IDs and ticket numbers are shown.
const Machine = preload("res://ui/capsule_machine.tscn")
const INK := Color("392560")
const GOLD := Color("ffe580")
const PINK := Color("f59bc5")
const MINT := Color("94ead0")
const SKY := Color("a4d1ff")
const PAPER := Color("fffaef")
const LAV := Color("d7c3ff")
const THEMES := [[PINK,Color("ffeff6"),Color("f9d6ea")],[SKY,Color("eaf5ff"),Color("cee5fc")],[MINT,Color("e6faf4"),Color("c9eee5")]]
const DeviceType = preload("res://ui/device_type.gd")
# Resolve a supersampled 3D texture only. Labels and QR are on a separate native canvas.
const RESOLVE = """
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
varying float fade;
void vertex(){ fade=COLOR.a; }
void fragment() {
	vec2 d = fwidth(UV) * 0.36;
	vec4 v = texture(TEXTURE,UV) * 4.0;
	v += (texture(TEXTURE,UV+vec2(d.x,0.0))+texture(TEXTURE,UV-vec2(d.x,0.0))+
		  texture(TEXTURE,UV+vec2(0.0,d.y))+texture(TEXTURE,UV-vec2(0.0,d.y))) * 2.0;
	v += texture(TEXTURE,UV+d)+texture(TEXTURE,UV-d)+texture(TEXTURE,UV+vec2(d.x,-d.y))+texture(TEXTURE,UV+vec2(-d.x,d.y));
	COLOR = v * fade / 16.0;
}
"""
var backdrop:=Control.new()
var toy:=TextureRect.new()
var center:=Vector2.ZERO
var ratio:=1.0
var canvas_transform:=Transform2D.IDENTITY
var view := {}
var font: SystemFont
var ticket_font: SystemFont
var now:=0.0
var w:=1600.0
var cx:=800.0
var layer:SubViewport
var machine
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
	font=DeviceType.make(750)
	# Render the complete ticket as a single run with native monospace metrics.
	ticket_font=SystemFont.new()
	ticket_font.font_weight=700
	ticket_font.font_names=PackedStringArray(["Consolas","Cascadia Mono","Courier New","DejaVu Sans Mono","Liberation Mono","monospace"])
	ticket_font.antialiasing=font.antialiasing
	ticket_font.hinting=font.hinting
	# QR uses one source pixel per sample. No smoothing is applied to its modules.
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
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
	for plate in [backdrop,toy]:
		plate.mouse_filter=Control.MOUSE_FILTER_IGNORE
		plate.show_behind_parent=true
		plate.visible=false
		add_child(plate)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	backdrop.draw.connect(_draw_backdrop)
	toy.texture=layer.get_texture()
	toy.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	toy.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var resolve:=ShaderMaterial.new()
	resolve.shader=Shader.new()
	resolve.shader.code=RESOLVE
	toy.material=resolve
	resized.connect(func():previous="")

func _process(_delta):
	sync_frame(Time.get_ticks_msec()*0.001)

func sync_frame(clock:float):
	var active:bool=is_visible_in_tree() and not view.is_empty() and not view.get("black",false) and size.x>0 and size.y>0
	if not active:
		backdrop.hide()
		toy.hide()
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
	var settled:=age>=2.25 and now-float(view.get("item_t",-1.0))>=0.22
	var idle:bool=still or view.mode=="join" or settled
	var signature:=str([view.mode,skin,view.get("title"),view.get("item_name"),view.get("hint"),view.get("t"),view.get("offset"),view.get("qr"),view.get("footer"),view.get("recipients"),view.get("single"),view.get("total"),view.get("practice"),idle])
	if idle and signature==previous:
		return
	previous=signature
	sc=minf(size.x/1200.0,size.y/900.0)
	w=minf(2440,size.x/sc)
	cx=w/2.0
	origin=(size-Vector2(w,900)*sc)*0.5
	var move:=smoothstep(1.39,1.80,age)
	center=Vector2(cx,440)
	ratio=0.84*(1.0-0.25*move)
	backdrop.show()
	backdrop.queue_redraw()
	toy.visible=view.mode!="join" and move<1.0
	toy.modulate.a=1.0-move
	toy.size=Vector2.ONE*659.0*ratio*sc
	toy.position=origin+center*sc-toy.size*0.5
	if view.mode!="join":
		machine.update_show(now,view.mode=="charge",age,skin,still)
	if toy.visible:
		# The machine occupies a square in a 1200 x 900 safe area.
		# Snap only the internal allocation, never the public text or border layer.
		var span:=minf(size.y/900.0,size.x/1200.0)*659.0
		var px:=span*get_screen_transform().get_scale().x
		var res:=clampi(ceili(minf(px*1.9,px+1024.0)/64.0)*64,448,4096)
		if layer.size.x!=res:
			layer.size=Vector2i(res,res)
		layer.render_target_update_mode=SubViewport.UPDATE_ONCE
	else:
		layer.render_target_update_mode=SubViewport.UPDATE_DISABLED
	queue_redraw()

func _transform(at:=Vector2.ZERO):
	canvas_transform=Transform2D(0.0,Vector2.ONE*sc,0.0,origin+at*sc)
	draw_set_transform_matrix(canvas_transform)

func _word(text:String,p:Vector2,fs:int,col:Color,limit:float,face:Font=null):
	# Rasterize glyphs at their final height on the target, never stretch a small glyph atlas.
	if face==null: face=font
	var pixel_size:=maxi(1,roundi(fs*sc))
	var avail:=limit*sc
	var extent:=face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixel_size).x
	if extent>avail:
		pixel_size=maxi(1,floori(pixel_size*avail/extent))
		extent=face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixel_size).x
	var baseline:=(face.get_ascent(pixel_size)-face.get_descent(pixel_size))*0.5
	var at:=(canvas_transform*p+Vector2(-extent/2,baseline)).round()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_string(face,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixel_size,col)
	draw_set_transform_matrix(canvas_transform)

func _box(r:Rect2,bg:Color,radius:int,ink:=4,drop:=0):
	var sb:=StyleBoxFlat.new()
	sb.set_corner_radius_all(radius)
	sb.bg_color=bg
	sb.border_color=INK
	sb.set_border_width_all(ink)
	sb.corner_detail=26
	sb.anti_aliasing=true
	sb.anti_aliasing_size=clampf(1.0/sc,0.34,2.5)
	if drop>0:
		sb.bg_color=INK
		draw_style_box(sb,Rect2(r.position+Vector2(0,drop),r.size))
		sb.bg_color=bg
	draw_style_box(sb,r)

# Godot applies the canvas scale to its antialiasing fringe. Project paths first
# so the feather around a medal or star stays one output pixel at 4K.
func _disc(surface:Control,at:Vector2,radius:float,col:Color,stroke:=0.0):
	var tr:=canvas_transform if surface==self else Transform2D(0.0,Vector2.ONE*sc,0.0,origin)
	surface.draw_set_transform_matrix(Transform2D.IDENTITY)
	surface.draw_circle(tr*at,radius*sc,col,stroke==0,-1.0 if stroke==0 else maxf(1,stroke*sc),true)
	surface.draw_set_transform_matrix(tr)

func _spark(surface:Control,at:Vector2,r:float,color:Color,angle:=0.0,points:=4,stroke:=3.0):
	var vertices:=PackedVector2Array()
	for i in points*2:
		var rad:=r*(1.0 if i%2==0 else (0.34 if points==4 else 0.56))
		vertices.append(at+Vector2.from_angle(angle-PI/2+i*PI/points)*rad)
	var tr:=canvas_transform if surface==self else Transform2D(0.0,Vector2.ONE*sc,0.0,origin)
	vertices=tr*vertices
	surface.draw_set_transform_matrix(Transform2D.IDENTITY)
	surface.draw_colored_polygon(vertices,color)
	if stroke>0:
		vertices.append(vertices[0])
		surface.draw_polyline(vertices,INK,maxf(0.8,stroke*sc),true)
	surface.draw_set_transform_matrix(tr)

func _intro():
	var mid:=Vector2(cx,494)
	_box(Rect2(mid-Vector2.ONE*325,Vector2.ONE*650),Color.WHITE,38,4,9)
	for side in [-1,1]:
		var at:=mid+Vector2(side*392,-165)
		_spark(self,at,32,GOLD,side*0.13)
		_spark(self,at+Vector2(side*40,38),13,THEMES[skin][0],0,4,2.5)
		_spark(self,mid+Vector2(side*381,193),19,THEMES[skin][0],0.25)
	var pixels:=roundf(598*sc)
	var square:=Rect2((origin+mid*sc-Vector2.ONE*pixels/2).round(),Vector2.ONE*pixels)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_texture_rect(view.qr,square,false)
	_transform()

func _draw_backdrop():
	if view.is_empty() or view.get("black",false): return
	backdrop.draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
	backdrop.draw_set_transform(origin,0.0,Vector2.ONE*sc)
	var time:=0.0 if still else now
	var colors:Array=THEMES[skin]
	backdrop.draw_rect(Rect2(0,0,w,900),Color("faf8ff"))
	if view.mode=="join" or age>=1.8: return
	var fade:=1.0-smoothstep(1.39,1.80,age)
	if fade<1:
		_disc(backdrop,center,291*ratio,Color(colors[1],fade))
		return
	var radius:=291.0*ratio
	_disc(backdrop,center,radius+22*ratio,colors[1],5)
	_disc(backdrop,center,radius,colors[1])
	for side in [-1,1]:
		var f:float=sin(time*1.6+side)
		var a:=center+Vector2(side*radius*0.96,-radius*0.49+10*f)
		_spark(backdrop,a,33*ratio,GOLD,side*0.18+f*0.07,4,3.8*ratio)
		_spark(backdrop,a+Vector2(side*44,30)*ratio,11*ratio,colors[0],0.0,4,2.5*ratio)
		var b:=center+Vector2(side*radius*0.88,radius*0.42-6*f)
		for i in 3:
			var v:=Vector2.from_angle((i-1)*0.56+0.1)
			v.x*=side
			backdrop.draw_line(b+v*24*ratio,b+v*(56-absf(i-1)*12)*ratio,INK,6.5*ratio,true)
		_spark(backdrop,center+Vector2(side*radius*0.74,radius*0.83+4*f),14*ratio,MINT if side<0 else LAV,0.26,5,2.5*ratio)
		_disc(backdrop,center+Vector2(side*radius*1.26,-18+f*12),9*ratio,colors[0])
		_disc(backdrop,center+Vector2(side*radius*1.26,-18+f*12),9*ratio,INK,3*ratio)

	if view.mode!="join":
		var foot:=center+Vector2(0,303*ratio)
		# Soft elliptical shadow defined analytically in canvas space.
		backdrop.draw_set_transform(origin+foot*sc,0,Vector2(202,23)*ratio*sc)
		for i in range(18,0,-1):
			backdrop.draw_circle(Vector2.ZERO,i/18.0,Color(INK,0.014),true)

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
			_spark(self,p,16,tint,time*3.0+i,5,2)
		else:
			draw_line(p,p+Vector2.from_angle(time*4+i)*19,tint,8,true)

# Numeric values use a fixed-width face, even when a short ticket needs a suffix.
func _detail(label:String,value:String,at:Vector2,width:float,fs:int):
	_word(label,at-Vector2(width*0.337,0),roundi(fs*0.72),Color("766791"),width*0.32)
	_word(value,at+Vector2(width*0.18,0),fs,Color("564174"),width*0.64,ticket_font)

# Split long names at a natural break if possible, without truncating either half.
func _winner_name(text:String,at:Vector2,fs:int,room:float,line_height:float):
	var extent:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	if extent<=room*1.48:
		_word(text,at,fs,INK,room)
		return
	var middle:=ceili(text.length()*0.5)
	var split:=middle
	var best:=maxi(1,floori(text.length()*0.2))+1
	for i in range(1,text.length()-1):
		if text[i] in [" ","·","-"] and absi(i-middle)<best:
			best=absi(i-middle)
			split=i+1
	var a:=text.left(split).strip_edges()
	var b:=text.substr(split).strip_edges()
	var widest:=maxf(font.get_string_size(a,HORIZONTAL_ALIGNMENT_LEFT,-1,100).x,font.get_string_size(b,HORIZONTAL_ALIGNMENT_LEFT,-1,100).x)
	var px:=clampi(floori(100.0*room/maxf(1,widest)),1,roundi(line_height*0.82))
	var offset:=Vector2(0,px*0.61)
	_word(a,at-offset,px,INK,room)
	_word(b,at+offset,px,INK,room)

func _spotlight(person:Dictionary,rise:float):
	if view.get("single",false):
		_word("第 %d 位   /   共 %d 位"%[view.offset+1,view.total],Vector2(cx,249+rise),33,Color("715c95"),w-120)
	if person.is_empty():
		_word("已取消",Vector2(cx,450+rise),100,Color("896787"),w-160)
		return
	var span:=minf(1050,w*0.84)
	_winner_name(person.name,Vector2(cx,423+rise),162,w*0.84,118)
	var mid:=Vector2(cx,620+rise)
	_box(Rect2(mid-Vector2(span/2,54),Vector2(span,108)),Color.WHITE,32,0)
	draw_line(mid-Vector2(0,26),mid+Vector2(0,26),Color("e2daef"),3)
	_detail("学工号","******"+person.tail,mid-Vector2(span*0.25,0),span*0.43,47)
	_detail("幸运号码",person.ticket,mid+Vector2(span*0.25,0),span*0.43,47)

func _winner_cell(person:Dictionary,cell:Vector2,index:int,wide:bool):
	if person.is_empty():
		_word("已取消",Vector2.ZERO,roundi(cell.y*0.42),Color("896787"),cell.x*0.8)
		return
	if wide:
		var badge:=Vector2(-cell.x*0.421,0)
		var r:=minf(24,cell.y*0.22)
		_disc(self,badge,r,THEMES[skin][2])
		_word("%02d"%index,badge,roundi(r),INK,r*1.65)
		_winner_name(person.name,Vector2(-cell.x*0.19,0),roundi(cell.y*0.53),cell.x*0.35,cell.y*0.43)
		draw_line(Vector2(cell.x*0.018,-cell.y*0.26),Vector2(cell.x*0.018,cell.y*0.26),Color("e8e0f4"),2)
		var p:=Vector2(cell.x*0.254,0)
		var space:=cell.x*0.414
		var fs:=roundi(cell.y*0.25)
		_detail("学工号","******"+person.tail,p-Vector2(0,cell.y*0.174),space,fs)
		_detail("幸运号码",person.ticket,p+Vector2(0,cell.y*0.174),space,fs)
	else:
		_word(person.name,Vector2(0,-cell.y*0.164),roundi(cell.y*0.466),INK,cell.x*0.91)
		var line_y:=cell.y*0.26
		var fs:=roundi(cell.y*0.217)
		var line_w:=minf(cell.x*0.94,fs*13.5)
		_word("尾号 "+person.tail,Vector2(-line_w*0.308,line_y),fs,Color("78658f"),line_w*0.36)
		_word(person.ticket,Vector2(line_w*0.196,line_y),fs,Color("58457c"),line_w*0.56,ticket_font)

func _winners():
	var n:int=view.recipients.size()
	if n==0 or age<1.8: return
	var rise:=32.0*(1.0-smoothstep(1.8,2.16,age))
	if n==1:
		if not still and view.has("item_t"):
			rise+=18.0*(1.0-smoothstep(0,0.20,now-float(view.item_t)))
		_spotlight(view.recipients[0],rise)
		return
	var wide:=n<=10
	var columns:=1 if n<=4 else 2
	if not wide: columns=clampi(ceili(sqrt(n*w/900.0/2.85)),3,10)
	var rows:=ceili(n/float(columns))
	var cw:=minf(w*0.89/columns,845 if columns==1 else 696)
	var ch:=minf(604.0/rows,190)
	var cell:=Vector2(cw-minf(26,cw*0.048),ch*(0.864 if wide else 0.905))
	var face:=StyleBoxFlat.new()
	face.set_corner_radius_all(roundi(minf(23,cell.y*0.2)))
	face.corner_detail=18
	face.bg_color=Color.WHITE
	face.set_border_width_all(2 if wide else 1)
	face.border_color=Color("e6def6")
	face.anti_aliasing_size=clampf(1.0/sc,0.4,2.0)
	for i in n:
		var row:=floori(i/float(columns))
		var count:=mini(columns,n-row*columns)
		var x:=cx+(i%columns-(count-1)*0.5)*cw
		var y:=(479.0 if view.hint.is_empty() and view.footer.is_empty() else 461.0)+(row-(rows-1)*0.5)*ch+rise
		_transform(Vector2(x,y))
		draw_style_box(face,Rect2(-cell*0.5,cell))
		_winner_cell(view.recipients[i],cell,view.offset+i+1,wide)
	_transform()

func _draw():
	if size.x<1 or size.y<1 or view.is_empty() or view.get("black",false) or not layer or not backdrop.visible:
		draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
		return
	_transform()
	if view.mode=="join":
		_intro()
	elif view.mode=="result":
		if age>1.03 and age<1.8:
			_ribbons(age,(age-1.03)/0.77)
		_winners()
	var item:String=view.get("item_name","")
	if item.is_empty():
		_word(view.title,Vector2(cx,95),70 if view.mode=="join" else 56,INK,w-410)
	else:
		_word(view.title,Vector2(cx,64),52,INK,w-410)
		_word(item,Vector2(cx,121),35,Color("654d89"),w-410)
	if view.practice:
		_word(view.get("practice_label","彩排模式"),Vector2(108,92),23,Color("856fa5"),150)
	var hint:String=view.hint
	if age>=0:
		if age<1.8: hint="正在揭晓"
		elif not view.footer.is_empty(): hint=view.footer
	if not hint.is_empty():
		_word(hint,Vector2(cx,813),31 if age>=1.8 else 38,Color("654d89"),w-160)
