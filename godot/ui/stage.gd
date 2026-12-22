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
const Codec = preload("res://core/codec.gd")
const TICKET_MIDDLE := 4 # XXXX-XXXX
const TICKET_SLOTS := TICKET_MIDDLE*2+1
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
var widest_glyph:=0.0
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
	# Measure the alphabet once, independent of the visible winners and page.
	for glyph in Codec.ABC+"-":
		widest_glyph=maxf(widest_glyph,font.get_char_size(glyph.unicode_at(0),100).x/100.0)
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
	var signature:=str([view.mode,skin,view.get("title"),view.get("hint"),view.get("t"),view.get("offset"),view.get("qr"),view.get("footer"),view.get("codes"),view.get("single"),view.get("total"),view.get("practice"),idle])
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

func _word(text:String,p:Vector2,fs:int,col:Color,limit:float):
	# Rasterize glyphs at their final height on the target, never stretch a small glyph atlas.
	var face:=font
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

func _clock(at:Vector2,r:float):
	# A small illustrated alarm clock keeps the third step distinct from both codes.
	for side in [-1,1]:
		var bell:=at+Vector2(side*0.75,-0.78)*r
		_disc(self,bell,0.32*r,GOLD)
		_disc(self,bell,0.32*r,INK,4)
		var foot:=at+Vector2(side*0.64,0.97)*r
		draw_line(at,foot,INK,0.12*r,true)
		_disc(self,foot,r*0.06,INK)
	_disc(self,at,r,THEMES[skin][0])
	_disc(self,at,r,INK,4)
	_disc(self,at,r*0.83,Color.WHITE)
	_disc(self,at,r*0.83,INK,3)
	for i in 12:
		var axis:=Vector2.from_angle(TAU*i/12)
		draw_line(at+axis*r*0.66,at+axis*r*0.75,INK,3.4,true)
	draw_polyline(PackedVector2Array([at+Vector2(0,-0.5)*r,at,at+Vector2(0.36,0.19)*r]),INK,8,true)
	_disc(self,at,0.08*r,GOLD)
	_disc(self,at,0.08*r,INK,3)

func _intro():
	var pitch:=minf(465.0,w*0.294)
	var width:=pitch-28
	var qr_side:=minf(width-56,364)
	var names:=["扫码领号","登记号码","等待开奖"]
	var captions:=["截图保存，复制凭证","扫码粘贴凭证并提交","留意大屏中奖号码"]
	var colors:=[GOLD,MINT,THEMES[skin][0]]
	for i in 3:
		var x:=cx+(i-1)*pitch
		var center_y:=470.0
		var box_h:=qr_side+188
		var top:=center_y-box_h*0.5
		_box(Rect2(x-width/2,top,width,box_h),Color.WHITE,32,3)
		var badge:=Vector2(x-94,top+61)
		_disc(self,badge,25,colors[i])
		_disc(self,badge,25,INK,3)
		_word(str(i+1),badge,29,INK,36)
		_word(names[i],Vector2(x+31,top+61),40,INK,width-104)
		var mid:=Vector2(x,center_y+10)
		if i<2:
			var qr:Texture2D=view.qr[i]
			var pixels:=roundf(qr_side*sc)
			var square:=Rect2((origin+mid*sc-Vector2.ONE*pixels/2).round(),Vector2.ONE*pixels)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_texture_rect(qr,square,false)
			_transform()
		else:
			_clock(mid,qr_side*0.284)
		_word(captions[i],Vector2(x,top+box_h-46),26,Color("665384"),width-25)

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

# Return the slot pitch and type size in output pixels. All codes share this grid.
func _ticket_grid(max_height:float,room:float) -> Vector2:
	var pitch:=minf(room/TICKET_SLOTS,max_height*(widest_glyph+0.08))*sc
	var pixels:=maxi(1,floori(pitch/(widest_glyph+0.08)))
	return Vector2(pitch,pixels)

func _ticket_text(code:String,at:Vector2,grid:Vector2):
	var parts:=code.split(" · ",true,1)
	var number:=parts[0]
	var pixels:=int(grid.y)
	var fs:=pixels/sc
	if number.length()!=TICKET_SLOTS or number[TICKET_MIDDLE]!="-":
		# Status text such as 已取消 is not a ticket number.
		_word(number,at,roundi(fs),Color("896787"),grid.x*TICKET_SLOTS/sc)
		return
	var mid:=canvas_transform*at
	if parts.size()>1:
		mid.y-=0.24*pixels
		_word("识别码  "+parts[1],at+Vector2(0,0.50*fs),maxi(1,roundi(fs*0.39)),Color("705691"),grid.x*TICKET_SLOTS/sc)
	var baseline:=roundf(mid.y+(font.get_ascent(pixels)-font.get_descent(pixels))*0.5)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for i in TICKET_SLOTS:
		var advance:=font.get_char_size(number.unicode_at(i),pixels).x
		var x:=mid.x+(i-TICKET_MIDDLE)*grid.x
		draw_char(font,Vector2(roundf(x-advance*0.5),baseline),number[i],pixels,INK)
	draw_set_transform_matrix(canvas_transform)

func _tickets():
	var n:int=view.codes.size()
	if n==0 or age<1.8: return
	var f:=smoothstep(1.8,2.16,age)
	var rise:=32.0*(1.0-f)
	var offset:=int(view.get("offset",0))
	if n==1:
		# In individual mode there is only one public number in view.codes.
		if not still and view.has("item_t"):
			rise+=18.0*(1.0-smoothstep(0,0.20,now-float(view.item_t)))
		var at:=Vector2(cx,472+rise)
		if view.get("single",false):
			_word("第 %d 位   /   共 %d 位"%[offset+1,view.total],Vector2(cx,309+rise),32,Color("715c95"),w-120)
		_ticket_text(view.codes[0],at,_ticket_grid(174,minf(1220,w*0.82)))
		return
	# Choose enough columns to fit the full published batch (up to 100).
	var columns:=1 if n<=4 else 2
	if n>10: columns=clampi(ceili(sqrt(n*w/900.0/3.8)),3,10)
	var rows:=ceili(n/float(columns))
	var cw:=minf(w*0.84/columns,685 if columns==1 else 534)
	var ch:=minf(610.0/rows,194)
	var cell:=Vector2(cw-minf(32,cw*0.071),ch*0.79)
	var index_space:=cell.x*0.109 if cell.x>295 else 0.0
	# Reserve the row index on the left and center the code in the remaining area.
	var grid:=_ticket_grid(ch*0.52,cell.x-index_space*1.5-cell.x*0.08)
	var face:=StyleBoxFlat.new()
	face.set_corner_radius_all(roundi(minf(23,cell.y*0.22)))
	face.corner_detail=24
	face.bg_color=Color.WHITE
	face.set_border_width_all(2 if rows<=5 else 1)
	face.border_color=Color("e6def6")
	face.anti_aliasing_size=clampf(1.0/sc,0.4,2.0)
	for i in n:
		var row:=floori(i/float(columns))
		var count:=mini(columns,n-row*columns)
		var x:=cx+(i%columns-(count-1)*0.5)*cw
		var y:=(488.0 if view.hint.is_empty() and view.footer.is_empty() else 457.0)+(row-(rows-1)*0.5)*ch+rise
		_transform(Vector2(x,y))
		draw_style_box(face,Rect2(-cell*0.5,cell))
		if index_space>0:
			_word("%02d"%(offset+i+1),Vector2(-cell.x*0.5+index_space*0.82,0),mini(25,roundi(ch*0.21)),Color("8672a7"),index_space*0.78)
		_ticket_text(view.codes[i],Vector2(index_space*0.75,0),grid)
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
		_tickets()
	_word(view.title,Vector2(cx,95),56,INK,w-410)
	if view.practice:
		_word(view.get("practice_label","彩排模式"),Vector2(108,92),23,Color("856fa5"),150)
	var hint:String=view.hint
	if age>=0:
		if age<1.8: hint="正在揭晓"
		elif not view.footer.is_empty(): hint=view.footer
	if not hint.is_empty():
		_word(hint,Vector2(cx,813),31 if age>=1.8 else 38,Color("654d89"),w-160)
