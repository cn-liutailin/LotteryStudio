extends Control
## The entire effect is sampled by publication time, not advanced by callbacks.
## No lottery state, IDs, images or sounds are read by this canvas.
const Cue = preload("res://ui/reveal_timing.gd")
const INK := Color("392560")
const WHITE := Color("ffffff")
const FX := [Color("eef4ff"),Color("a6e4ff"),Color("ffb8ee"),Color("b5ffd8"),Color("fff0a6"),Color("cfb5ff"),WHITE]
const MIST := [Color("e8efff"),Color("c2ecff"),Color("ffd4f4"),Color("fff5c4"),WHITE]
# Teeth, delay, lifespan, nominal reach. Stagger the sheets so the whites don't stack.
const BLAST := [[20,0.,.66,557.],[16,.036,.56,450.],[14,.075,.48,377.],[12,.115,.41,314.],[10,.155,.35,245.]]
const DARTS := 120
const GLINTS := 64
const STARS := 46
const PAPER := 230
const SMOKE := 60

# Compatibility GL lacks canvas MSAA. Resolve only the short-lived
# particle geometry, keeping the full-screen shader at native resolution.
var particle_view:=SubViewport.new()
var ink:=Control.new()
var output:=TextureRect.new()
var screen:=ColorRect.new()
var shader_mat:=ShaderMaterial.new()
var soft:=GradientTexture2D.new()
var seeds:=PackedVector4Array()
var t:=0.
var level:=0.
var canvas_scale:=1.
var focus:=Vector2.ZERO
var design_width:=0.

func setup(texture:Texture2D,resolve:ShaderMaterial):
	particle_view.disable_3d=true
	particle_view.transparent_bg=true
	particle_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(particle_view)
	particle_view.add_child(ink)
	ink.draw.connect(_paint_particles)
	output.texture=particle_view.get_texture()
	output.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	output.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	output.material=resolve
	output.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(output)
	output.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true
	screen.mouse_filter=MOUSE_FILTER_IGNORE
	screen.show_behind_parent=true
	add_child(screen)
	screen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shader_mat.shader=preload("res://ui/prism_field.gdshader")
	shader_mat.set_shader_parameter("cabinet",texture)
	screen.material=shader_mat
	soft.width=128
	soft.height=128
	soft.fill=GradientTexture2D.FILL_RADIAL
	soft.fill_from=Vector2(.5,.5)
	soft.fill_to=Vector2(1.,.5)
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.,.35,.68,1.])
	ramp.colors=PackedColorArray([WHITE,Color(WHITE,.66),Color(WHITE,.17),Color(WHITE,0.)])
	soft.gradient=ramp
	var rng:=RandomNumberGenerator.new()
	rng.seed=1703
	for i in DARTS+GLINTS+STARS+PAPER+SMOKE:
		seeds.append(Vector4(rng.randf(),rng.randf(),rng.randf(),rng.randf()))

func sample_at(age:float,origin:Vector2,width:float,sc:float):
	t=Cue.pose(age)
	level=Cue.dim(t)
	visible=t>=Cue.LAUNCH and t<Cue.SHOW_NAMES
	output.visible=visible and t>=Cue.CHARGE
	particle_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if not visible: return
	if output.visible:
		canvas_scale=minf(sc*1.85,minf(1600./900.,4096./width))
		var res:=Vector2i(ceili(width*canvas_scale),ceili(900.*canvas_scale))
		if particle_view.size!=res: particle_view.size=res
		particle_view.render_target_update_mode=SubViewport.UPDATE_ONCE
		ink.queue_redraw()
	design_width=width
	position=origin
	size=Vector2(width,900.)*sc
	var lift:=Cue.lift(t)*(1.-smoothstep(Cue.POP,Cue.REWARD,t))
	focus=Vector2(width*.5,440.-lift)+Cue.recoil(t)
	var power:=smoothstep(Cue.CHARGE,Cue.CRACK,t)
	var beat:=Cue.beat(t)
	if beat>=0:
		power+=.46*Cue.impulse(t,beat)
	shader_mat.set_shader_parameter("width",width)
	shader_mat.set_shader_parameter("clock",t)
	shader_mat.set_shader_parameter("level",level)
	shader_mat.set_shader_parameter("charge",power)
	shader_mat.set_shader_parameter("convergence",smoothstep(Cue.CRACK,Cue.CRACK+.22,t))
	shader_mat.set_shader_parameter("impact",smoothstep(Cue.IMPACT,Cue.FREEZE,t) if t<Cue.POP else 0.)
	shader_mat.set_shader_parameter("lift",lift)
	shader_mat.set_shader_parameter("after",t-Cue.POP)

func _paint_particles():
	if not visible: return
	ink.draw_set_transform(focus*canvas_scale,0.,Vector2.ONE*canvas_scale)
	var time:=t-Cue.CHARGE
	if time<0.: return
	# Hanging dust establishes the brighter platinum tier before the first crack.
	for i in 24:
		var p:=seeds[105+i]
		var growth:=Cue.ease(time*.95)
		var pos:=Vector2.from_angle(p.x*TAU+time*.16)*(88.+(94.+p.y*196.)*growth)
		pos.y*=.67
		pos*=1.-.89*smoothstep(Cue.CRACK-.15,Cue.FREEZE,t)
		var light:=(.58+.42*sin(7.*time+p.w*TAU))*growth*level*(1.-smoothstep(Cue.IMPACT,Cue.FREEZE,t))
		spark(ink,pos,5.+9.*p.z,Color(FX[i%7],light),.08)
	for i in Cue.BEATS.size():
		var v:float=time-Cue.BEATS[i]
		if v<0. or v>.38: continue
		_inrush(i,v)
	var after:=t-Cue.POP
	if after>=0.:
		_explosion(after)
		_spray(after)

static func spark(s:Control,at:Vector2,r:float,color:Color,rot:float,n:=4,line:=0.):
	if r<.45 or color.a<.025: return
	var poly:=PackedVector2Array()
	for j in n*2:
		var f:=1. if j%2==0 else (.24 if n==4 else .54)
		poly.append(at+Vector2.from_angle(rot-PI*.5+PI*j/n)*r*f)
	s.draw_colored_polygon(poly,color)
	if line==0. and r>2.:
		poly.append(poly[0])
		s.draw_polyline(poly,Color(color,color.a*.6),.8,true)
	if line>0.:
		poly.append(poly[0])
		s.draw_polyline(poly,Color(INK,color.a),line,true)

func _inrush(i:int,elapsed:float):
	for j in 20+6*i:
		var p:=seeds[j+40*i]
		var u:=Cue.phase(elapsed,.073*p.z,.28)
		if u<=0. or u>=1.: continue
		var dir:=Vector2.from_angle(p.x*TAU+.34*u+i)
		dir.y*=.76
		var at:=dir*lerpf(320.+166.*p.w,68.,u*u)
		var lit:=sin(u*PI)*(1.-smoothstep(185.,257.,absf(at.y)))
		if lit<.025: continue
		ink.draw_line(at,at+dir*(16.+77.*u)*lit,Color(FX[j%7],lit),2.5+4.*p.z,true)
		spark(ink,at,lit*(8.+p.y*16.),WHITE,u)
	# Two opposing, tapered slashes; always leave gaps between them.
	var f:=clampf(elapsed/.36,0.,1.)
	for j in 2:
		var angle:=i*1.6+j*PI+f*(2.26 if i%2 else -2.26)
		_slash(ink,angle,139.+85.*f+13.*j,1.94-.24*j,15.*sin(PI*f),FX[(i+j+1)%7])

static func _slash(s:Control,angle:float,r:float,sweep:float,thickness:float,c:Color):
	if thickness<.55: return
	var strip:=PackedVector2Array()
	var edges:=PackedVector2Array()
	for j in 33:
		var u:=j/32.
		var a:=Vector2.from_angle(angle+u*sweep)
		a.y*=1.-.43*smoothstep(237.,408.,r)
		var width:=sin(PI*u)*thickness
		var d:=r*(.84+.19*u)
		strip.append(a*(d+width))
		edges.append(a*(d-width*.36))
	edges.reverse()
	strip.append_array(edges.slice(1,32))
	s.draw_colored_polygon(strip,c)
	s.draw_polyline(edges,c,.85,true)
	s.draw_polyline(strip.slice(2,31),WHITE,maxf(1.,.26*thickness),true)

func _explosion(after:float):
	if after>=.95: return
	# Cel smoke is behind the light, so the initial silhouette stays clear.
	for i in SMOKE:
		var p:=seeds[seeds.size()-1-i]
		var f:=Cue.phase(after,p.z*.13,.64+.18*p.w)
		if f<=0. or f>=1.: continue
		var at:=Vector2.from_angle(p.x*TAU)*(120.+(152.+p.y*205.)*Cue.ease(f))
		at.y*=.75
		var r:=(31.+p.z*90.)*(.31+f)
		ink.draw_texture_rect(soft,Rect2(at-Vector2.ONE*r,Vector2.ONE*2.*r),false,Color(MIST[i%5],sin(PI*f)*.31))
	for layer in BLAST.size():
		var params:Array=BLAST[layer]
		var f:=Cue.phase(after,params[1],params[2])
		if f<=0. or f>=1.: continue
		var hue:Color=FX[[1,0,5,2,3][layer]]
		var radius:float=params[3]*(.15+.85*Cue.ease(f))
		var envelope:=1.-smoothstep(.11,.95,f)
		var poly:=PackedVector2Array()
		var count:int=params[0]
		for j in 2*count:
			var k:=seeds[layer*60+j]
			var a:=PI*(j+.58*k.z)/count+layer*.47+f*.22
			var dist:=radius*(.66+.34*k.x if j%2==0 else .16+.19*k.y)
			poly.append(Vector2.from_angle(a)*Vector2(1.21,.60)*dist)
		ink.draw_colored_polygon(poly,Color(hue,envelope*.91))
		poly.append(poly[0])
		ink.draw_polyline(poly,Color(WHITE,envelope*.94),3.,true)
		var bright:=radius*(.48-.24*f)
		ink.draw_texture_rect(soft,Rect2(-Vector2.ONE*bright,Vector2.ONE*bright*2.),false,Color(WHITE,envelope))
	for i in 4:
		var f:=Cue.phase(after,i*.03,.54-i*.03)
		if f>0. and f<1.:
			_slash(ink,.2+i*1.53+(2.9 if i%2==0 else -2.9)*f,99.+(306.+43.*i)*Cue.ease(f),1.05-.08*i,13.*sin(PI*f),FX[1+i])
	if after>=.66: return
	for i in DARTS:
		var p:=seeds[i]
		var f:=Cue.phase(after,p.z*.10,.32+.24*p.w)
		if f<=0. or f>=1.: continue
		var dir:=Vector2.from_angle(p.x*TAU)
		var head:=dir*(45.+(312.+p.y*560.)*Cue.ease(f))
		var tail:=head-dir*(48.+108.*p.z)*sin(PI*f)
		var alpha:=(1.-f*f)*(1.-smoothstep(235.,293.,absf(head.y)))
		if alpha<.02: continue
		ink.draw_line(tail,head,Color(FX[i%7],alpha),1.+p.w*5.,true)

func _spray(after:float):
	for i in GLINTS+STARS+PAPER:
		var p:=seeds[DARTS+i]
		var f:=Cue.phase(after,.13*p.y,1.43+.78*p.z)
		if f<=0. or f>=1.: continue
		var angle:=p.x*TAU
		var reach:=(.22+.36*p.w)*design_width
		var motion:=1.-pow(1.-f,4.)
		var at:=Vector2(cos(angle)*reach,(sin(angle)-.44)*(235.+p.z*333.))*motion
		at.y+=(440.+p.w*302.)*f*f
		at.x+=sin(f*7.+p.y*8.)*29.
		var alpha:=smoothstep(0.,.09,f)*(1.-smoothstep(.62,1.,f))
		alpha*=1.-smoothstep(211.,278.,absf(at.y))
		if alpha<.02: continue
		var color:=Color(FX[i%7],alpha)
		if i<GLINTS:
			spark(ink,at,(5.+14.*p.y)*(.56+.44*sin(25.*f+i)),color,.2)
		elif i<GLINTS+STARS:
			spark(ink,at,5.+12.*p.y,color,5.*f+i,5,1.6)
		else:
			var forward:=Vector2.from_angle(i+f*(p.y*15.+6.))
			var half_width:=forward.orthogonal()*(1.+4.*absf(cos(i+f*19.)))
			var end:=at+forward*(8.+p.y*14.)
			ink.draw_line(at,end,color,half_width.length()*2.,true)

func foreground(s:Control):
	if t>=Cue.CRACK and t<Cue.FREEZE:
		_lightning(s)

func _lightning(s:Control):
	var k:=Cue.ease((t-Cue.CRACK)/.4)*(1.-smoothstep(Cue.IMPACT,Cue.FREEZE,t))
	# Three short, local impact accents instead of full-screen black/white strobing.
	var hit:=floori((t-Cue.IMPACT)/Cue.STRIKE)
	if hit>=0:
		var shade:Color=[INK,WHITE,FX[1]][mini(2,hit)]
		spark(s,Vector2.ZERO,122.*k+hit*5.,Color(shade,.82),.17*hit,12,3.)
	var cycle:=(t-Cue.CRACK)*13.
	var tick:=floori(cycle)
	var blend:=smoothstep(0.,1.,cycle-tick)
	var retract:=1.-smoothstep(Cue.IMPACT,Cue.FREEZE,t)
	if retract<.03: return
	for i in 6:
		var v:=Vector2.from_angle((i+.26)*TAU/6.+.2*lerpf(seeds[i+tick].z,seeds[i+tick+1].z,blend))
		var reach:=minf(140.+k*(137.+112.*seeds[i+10].y),246./maxf(.01,absf(v.y)))
		var path:=PackedVector2Array()
		for j in 15:
			var f:=j/14.
			var p:=seeds[(i*81+j*13+tick*23)%seeds.size()]
			var next:=seeds[(i*81+j*13+(tick+1)*23)%seeds.size()]
			var side:=v.orthogonal()*(lerpf(p.x,next.x,blend)-.5)*74.*sin(f*PI)
			path.append((side+v*f*reach)*retract)
		s.draw_polyline(path,INK,8.,true)
		s.draw_polyline(path,FX[1+i%5],5.4,true)
		s.draw_polyline(path,WHITE,1.8,true)
	for i in 8:
		var axis:=Vector2.from_angle(i*PI*.25)
		var radius:float=[285.,174.,178.,188.][i%4]*(.47+.53*k)*retract
		var width:float=[20.,9.,15.,9.][i%4]*(.24+.76*k)
		for j in 2:
			var wing:=axis.orthogonal()*width*(1. if j==0 else .56)
			var v:=axis*radius*(1. if j==0 else .89)
			s.draw_colored_polygon(PackedVector2Array([-wing,v*.34-wing*.29,v,v*.34+wing*.29,wing]),FX[1+i%5] if j==0 else WHITE)
	spark(s,Vector2.ZERO,(42.+82.*k)*retract,WHITE,.0)
