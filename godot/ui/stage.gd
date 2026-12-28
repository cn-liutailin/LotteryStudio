extends Control
## Both views receive the same public show state. Only published names, masked IDs and ticket numbers are shown.
const Timing = preload("res://ui/reveal_timing.gd")
const POP = Timing.POP
const SHOW_NAMES = Timing.SHOW_NAMES
const SETTLED = Timing.SETTLED
const Machine = preload("res://ui/capsule_machine.tscn")
const INK := Color("392560")
const GOLD := Color("ffe580")
const PINK := Color("f59bc5")
const MINT := Color("94ead0")
const SKY := Color("a4d1ff")
const THEMES := [[PINK,Color("ffeff6"),Color("f9d6ea")],[SKY,Color("eaf5ff"),Color("cee5fc")],[MINT,Color("e6faf4"),Color("c9eee5")]]
const DeviceType = preload("res://ui/device_type.gd")
# Resolve a supersampled 3D texture only. Labels and QR are on a separate native canvas.
const RESOLVE = """
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
varying float fade;
void vertex(){ fade=COLOR.a; }
void fragment() {
	vec2 d = fwidth(UV) * 0.405;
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
var canvas_transform:=Transform2D.IDENTITY
var view := {}
var font: SystemFont
var ticket_font: SystemFont
var now:=0.0
var w:=1600.0
var cx:=800.0
var layer:SubViewport
var machine
var effects:=preload("res://ui/five_star.gd").new()
var winners:=preload("res://ui/winner_reveal.gd").new()
var stars:=preload("res://ui/star_atlas.gd").new()
var cabinet_view:=SubViewport.new()
var captured_at:=-1.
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
	add_child(stars)
	stars.setup(machine)
	# A single exposure of the original machine stays behind the hero.
	# Reuse its 3D world. No readback, duplicated models or full-resolution blur passes.
	cabinet_view.name="CabinetFocus"
	cabinet_view.size=Vector2i(576,576)
	cabinet_view.msaa_3d=Viewport.MSAA_2X
	cabinet_view.transparent_bg=true
	cabinet_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	layer.add_child(cabinet_view)
	var lens:=Camera3D.new()
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	lens.size=machine.lens.size
	lens.transform=machine.lens.transform
	lens.cull_mask=machine.CABINET
	cabinet_view.add_child(lens)
	for plate in [backdrop,effects,toy]:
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
	effects.setup(cabinet_view.get_texture(),resolve)
	resized.connect(func():previous="")

func _process(_delta):
	sync_frame(Time.get_ticks_msec()*0.001)

func sync_frame(clock:float):
	var active:bool=is_visible_in_tree() and not view.is_empty() and not view.get("black",false) and size.x>0 and size.y>0
	if not active:
		backdrop.hide()
		effects.hide()
		effects.particle_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		stars.render_target_update_mode=SubViewport.UPDATE_DISABLED
		cabinet_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		captured_at=-1.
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
	var count:int=view.get("recipients",[]).size()
	var end_time:=Timing.SINGLE_SETTLED if count==1 else SETTLED
	var settled:=age>=end_time and now-float(view.get("item_t",-1.0))>=Timing.STEP_TIME
	var idle:bool=still or view.mode=="join" or settled
	var signature:=str([view.mode,skin,view.get("title"),view.get("item_name"),view.get("hint"),view.get("t"),view.get("offset"),view.get("qr"),view.get("footer"),view.get("recipients"),view.get("single"),view.get("total"),view.get("practice"),idle])
	if idle and signature==previous:
		return
	previous=signature
	sc=minf(size.x/1200.0,size.y/900.0)
	w=minf(2440,size.x/sc)
	cx=w/2.0
	origin=(size-Vector2(w,900)*sc)*0.5
	center=Vector2(cx,440)
	effects.sample_at(age,origin,w,sc)
	stars.sample_at(age,count,sc*get_screen_transform().get_scale().x)
	if effects.visible and captured_at!=view.t:
		cabinet_view.render_target_update_mode=SubViewport.UPDATE_ONCE
		captured_at=view.t
	elif not effects.visible:
		cabinet_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		captured_at=-1.
	backdrop.show()
	backdrop.queue_redraw()
	toy.visible=view.mode!="join" and age<SHOW_NAMES
	var shell_fade:=smoothstep(POP+.60*Timing.THROW,Timing.REWARD,age)
	toy.modulate.a=1.-shell_fade if age<Timing.REWARD else 1.-smoothstep(SHOW_NAMES-.19,SHOW_NAMES,age)
	# Grow the render area during the throw so neither shell hits the texture edge.
	# Once the shells are gone, restore the full sample density for the hero.
	var room:=1.+.85*smoothstep(Timing.CRACK,POP,age) if age<Timing.REWARD else 1.
	machine.lens.size=6.28*room
	toy.size=Vector2.ONE*659.*.84*room*sc
	toy.size*=1.-.024*sin(PI*Timing.phase(age,POP,.18))
	toy.position=origin+(center+Timing.recoil(age))*sc-toy.size*.5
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
	if effects.level>.01:
		draw_string_outline(face,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixel_size,maxi(1,roundi(3*sc)),Color(INK,.62*effects.level))
	draw_string(face,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixel_size,col)
	draw_set_transform_matrix(canvas_transform)

# Godot applies the canvas scale to its antialiasing fringe. Project paths first
# so the feather around a medal or star stays one output pixel at 4K.
func _disc(surface:Control,at:Vector2,radius:float,col:Color,stroke:=0.0):
	var tr:=canvas_transform if surface==self else Transform2D(0.0,Vector2.ONE*sc,0.0,origin)
	surface.draw_set_transform_matrix(Transform2D.IDENTITY)
	surface.draw_circle(tr*at,radius*sc,col,stroke==0,-1.0 if stroke==0 else maxf(1,stroke*sc),true)
	surface.draw_set_transform_matrix(tr)

func _intro():
	# The generator supplies one pixel per module, including four white modules.
	# Repaint just the quiet zone as a single rounded sheet at native resolution.
	var modules:float=view.qr.get_width()
	var unit:=maxf(1.,roundf(570.*sc/modules))
	var edge:=unit*modules
	var mid:=origin+Vector2(cx,484)*sc
	var square:=Rect2((mid-Vector2.ONE*edge*.5).round(),Vector2.ONE*edge)
	var sheet:=StyleBoxFlat.new()
	sheet.bg_color=Color.WHITE
	sheet.set_corner_radius_all(roundi(minf(26.*sc,unit*3.)))
	sheet.corner_detail=16
	sheet.border_color=Color("d5cbea")
	var stroke:=maxi(1,roundi(2.*sc))
	sheet.set_border_width_all(stroke)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_style_box(sheet,square.grow(stroke))
	var source:=Rect2(Vector2.ZERO,Vector2.ONE*modules).grow(-4.)
	draw_texture_rect_region(view.qr,square.grow(-4.*unit),source)
	_transform()

func _draw_backdrop():
	if view.is_empty() or view.get("black",false): return
	backdrop.draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
	backdrop.draw_set_transform(origin,0.0,Vector2.ONE*sc)
	backdrop.draw_rect(Rect2(0,0,w,900),Color("faf8ff"))
	if view.mode=="join" or age>=Timing.LAUNCH: return
	# Only the contact shadow remains on the idle stage.
	var foot:=center+Vector2(0.,254.)
	backdrop.draw_set_transform(origin+foot*sc,0,Vector2(174,18)*sc)
	for i in range(18,0,-1):
		backdrop.draw_circle(Vector2.ZERO,i/18.0,Color(INK,.014),true)

# Numeric values use a fixed-width face, even when a short ticket needs a suffix.
func _detail(label:String,value:String,at:Vector2,width:float,fs:int,alpha:=1.):
	_word(label,at-Vector2(width*0.337,0),roundi(fs*0.72),Color("766791",alpha),width*0.32)
	_word(value,at+Vector2(width*0.18,0),fs,Color("564174",alpha),width*0.64,ticket_font)

# Split long names at a natural break if possible, without truncating either half.
func _winner_name(text:String,at:Vector2,fs:int,room:float,line_height:float,alpha:=1.):
	var extent:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	if extent<=room*1.48:
		_word(text,at,fs,Color(INK,alpha),room)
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
	_word(a,at-offset,px,Color(INK,alpha),room)
	_word(b,at+offset,px,Color(INK,alpha),room)

static func activity_title(cfg:Dictionary) -> String:
	var text:String=cfg.get("ticket_title",cfg.get("name","LotteryStudio"))
	var lines:=text.split("\n",false)
	if lines.size()<=1:
		return text
	return lines[0]+"\n"+"".join(lines.slice(1))

func _draw():
	if size.x<1 or size.y<1 or view.is_empty() or view.get("black",false) or not layer or not backdrop.visible:
		draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
		return
	_transform()
	if view.mode=="join":
		_intro()
	elif view.mode=="result":
		if effects.visible:
			_transform(effects.focus)
			effects.foreground(self)
			_transform()
		if age>=Timing.REWARD and not view.recipients.is_empty():
			winners.layout(w,view.recipients.size(),479. if view.hint.is_empty() and view.footer.is_empty() else 461.)
			winners.draw(self)
	var white_mix:=float(effects.level>=.54)
	var title_color:=INK.lerp(Color.WHITE,white_mix)
	var detail_color:=Color("654d89").lerp(Color("f5f0ff"),white_mix)
	var lines:=str(view.title).split("\n",true,1)
	var detail:String=lines[1] if lines.size()>1 else view.get("item_name","")
	if detail.is_empty():
		_word(lines[0],Vector2(cx,95),56,title_color,w-410)
	else:
		_word(lines[0],Vector2(cx,64),52,title_color,w-410)
		_word(detail,Vector2(cx,121),35,detail_color,w-410)
	if view.practice:
		_word(view.get("practice_label","彩排模式"),Vector2(108,92),23,Color("856fa5").lerp(Color("e4d9ff"),white_mix),150)
	var hint:String=view.hint
	if age>=0:
		if age<SHOW_NAMES: hint="正在揭晓"
		elif not view.footer.is_empty(): hint=view.footer
	if not hint.is_empty():
		_word(hint,Vector2(cx,813),31 if age>=SHOW_NAMES else 38,detail_color,w-160)
