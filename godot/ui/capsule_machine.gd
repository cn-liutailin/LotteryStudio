@tool
extends Node3D
## Original stage rig. No IDs, prize pool or draw methods are available here.
const Shapes = preload("res://ui/toy_mesh.gd")
const INK := Color("392560")
const CREAM := Color("fff8e9")
const GOLD := Color("ffdf76")
const PINK := Color("f498c1")
const MINT := Color("72dfc3")
const BODIES := [PINK,Color("91caff"),MINT]
const COLORS := [Color("ff777c"),Color("b79aff"),Color("83bdfc"),MINT,GOLD,PINK]
const RAD := 0.293
const CENTER := Vector3(0,1.17,0)
const Cue = preload("res://ui/reveal_timing.gd")
const FOIL = preload("res://ui/platinum_foil.gdshader")
const CABINET := 1
const HERO := 2
const STEP := 1.0/60.0
const TOON = """
shader_type spatial;
render_mode unshaded,cull_back;
uniform vec4 base : source_color;
uniform bool cabinet_panel = false;
varying float left_facing;
void vertex(){
	left_facing = -NORMAL.x;
}
void fragment(){
	vec3 n=normalize(NORMAL);
	float l=dot(n,normalize(vec3(0.28,0.68,0.72)));
	// Keep the broad left panel on the shadow side of the toon ramp.
	// Fade back to moving light across the bevel in object space.
	if (cabinet_panel) {
		l = mix(l, -0.16, smoothstep(0.94, 0.999, left_facing));
	}
	float shadow=1.0-smoothstep(0.03,0.08,l);
	float deep=1.0-smoothstep(-0.60,-0.50,l);
	vec3 col=mix(base.rgb,base.rgb*vec3(0.73,0.64,0.86)+vec3(0.013,0.001,0.027),shadow);
	col=mix(col,col*0.83+vec3(0.02,0.0,0.036),deep);
	col=mix(col,vec3(1.0,0.989,0.96),0.18*smoothstep(0.80,0.85,l));
	float gloss=smoothstep(0.96,0.978,dot(n,normalize(vec3(-0.46,0.44,0.82))));
	col=mix(col,vec3(1.0),0.68*gloss);
	ALBEDO=col;
}
"""
const LINE = """
shader_type spatial;
render_mode unshaded,cull_front;
uniform float thick;
uniform vec4 edge : source_color;
void vertex(){VERTEX+=NORMAL*thick;}
void fragment(){ ALBEDO=edge.rgb; }
"""
const GLASS = """
shader_type spatial;
render_mode unshaded,cull_back,depth_draw_never;
uniform vec4 edge : source_color;
void fragment(){
	vec3 n=normalize(NORMAL);
	float rim=1.0-smoothstep(0.10,0.5,n.z);
	float gloss=smoothstep(0.989,0.993,dot(normalize(vec3(n.x*1.6,n.y*0.52,n.z)),normalize(vec3(-0.82,0.23,0.55))));
	float dotlight=smoothstep(0.996,0.997,dot(n,normalize(vec3(-0.39,0.64,0.7))));
	float arc=1.0-smoothstep(0.016,0.036,abs(n.z-0.34));
	float shine=clamp(gloss+dotlight+arc*smoothstep(0.6,0.85,n.x-n.y),0.0,1.0);
	float seam=1.0-smoothstep(0.165,0.205,n.z);
	vec3 tint=mix(vec3(0.82,0.86,1.0),vec3(0.66,0.76,0.99),rim);
	ALBEDO=mix(mix(tint,vec3(1.0),shine),edge.rgb,seam);
	ALPHA=clamp(0.019+0.16*rim+shine+seam,0.0,1.0);
}
"""
var rig:Node3D
var lamps:=[]
var skins:=[]
var balls:=[]
var pos:=[]
var vel:=[]
var prize:Node3D
var foils:Array[ShaderMaterial]=[]
var lens:Camera3D
var upper:Node3D
var lower:Node3D
var eyes:Array[MeshInstance3D]=[]
var stamp:Node3D
var star_ink:=StandardMaterial3D.new()
var toy_shader:=Shader.new()
var ink_shader:=Shader.new()
var mats:={}
var last_skin:=-1
var previous_time:=-1.0
var spinning:=false
var rest_at:=-1.0
var turns:=0.0

func _paint(color:Color,outline:float=0.0,panel:=false) -> ShaderMaterial:
	var id:=str([color,outline,panel])
	if mats.has(id):
		return mats[id]
	var mat:=ShaderMaterial.new()
	mat.shader=toy_shader
	mat.set_shader_parameter("base",color)
	mat.set_shader_parameter("cabinet_panel",panel)
	if outline>0:
		var line:=ShaderMaterial.new()
		line.shader=ink_shader
		line.set_shader_parameter("edge",INK)
		line.set_shader_parameter("thick",outline)
		mat.next_pass=line
	mats[id]=mat
	return mat

func _group(parent:Node3D,title:String,at:=Vector3.ZERO) -> Node3D:
	var node:=Node3D.new()
	node.name=title
	parent.add_child(node)
	node.position=at
	return node

func _part(parent:Node3D,mesh:Mesh,offset:Vector3,color:Color,outline:=0.0,panel:=false) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.mesh=mesh
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.material_override=_paint(color,outline,panel)
	parent.add_child(piece)
	piece.position=offset
	return piece

func _plate(dim:Vector3,r:float,b:float,at:Vector3,col:Color,ink:float) -> MeshInstance3D:
	return _part(rig,Shapes.new().block(dim,r,b),at,col,ink,true)

func _rim(bottom:float,top:float,h:float,b:float,y:float,col:Color,ink:float) -> MeshInstance3D:
	return _part(rig,Shapes.new().drum(bottom,top,h,b),Vector3.UP*y,col,ink)

func _foil(surface:MeshInstance3D,badge:=false,underside:=false) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=FOIL
	mat.set_shader_parameter("badge",badge)
	mat.set_shader_parameter("underside",underside)
	mat.next_pass=surface.material_override.next_pass
	surface.material_override=mat
	return mat

func _capsule(root:Node3D,color:Color,split:=false):
	var shell:=Shapes.new().shell(RAD,0.0,PI/2,32 if split else 16,96 if split else 48)
	for side in [-1,1]:
		var half_node:=_group(root,"Lid" if side==1 else "Cup",Vector3.UP*0.009*side)
		var surface:=_part(half_node,shell,Vector3.ZERO,color if side==1 else CREAM,0.015)
		if split:
			foils.append(_foil(surface,false,side<0))
			# A rolled lip and concave inner wall remain visible as the cup turns towards us.
			var inside:=[]
			for j in 25:
				var angle:float=PI*.5*(1.-j/24.)
				inside.append(Vector4(.269*cos(angle),.269*sin(angle),-cos(angle),-sin(angle)))
			inside.append_array([Vector4(.269,-.006,0,-1),Vector4(.288,-.006,0,-1),Vector4(.296,0,1,0),Vector4(.293,.009,1,0)])
			_part(half_node,Shapes.new().lathe("open_cup",inside,96),Vector3.ZERO,Color("ffe4a4") if side>0 else Color("d6c5fc"))
			var band:=[Vector4(.264,0,0,-1),Vector4(.297,0,0,-1),Vector4(.299,.005,1,0),Vector4(.299,.012,1,0),Vector4(.29,.016,0,1)]
			_part(half_node,Shapes.new().lathe("lip",band,96),Vector3.DOWN*.009,INK)
		else:
			_part(half_node,Shapes.new().drum(RAD+0.005,RAD+0.005,0.02,0.006),Vector3.ZERO,INK)
		if side==-1:
			half_node.rotation.x=PI
		if split:
			if side==1:
				upper=half_node
			else:
				lower=half_node

# Animated stars have a die-cut white margin between the two ink contours.
func build_star(root:Node3D,hero:=false) -> ShaderMaterial:
	_part(root,Shapes.new().star(.736,.073),Vector3.ZERO,Color.WHITE,.018 if hero else .033)
	var rim:=_part(root,Shapes.new().star(.693,.098),Vector3.ZERO,INK)
	rim.material_override=star_ink
	var front:=_part(root,Shapes.new().star(.66,.116),Vector3.ZERO,GOLD)
	if hero:
		for side in [-1,1]:
			eyes.append(_part(root,Shapes.new().block(Vector3(.054,.124,.056),.025,.01),Vector3(.116*side,0,.068),INK))
			_part(root,Shapes.new().block(Vector3(.102,.048,.03),.022,.01),Vector3(.224*side,-.081,.064),PINK)
	else:
		front.scale=Vector3(.968,.968,1.)
	var foil:=_foil(front,true)
	foil.set_shader_parameter("companion",not hero)
	return foil

func _ready():
	lens=$StageLens
	star_ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	star_ink.albedo_color=INK
	toy_shader.code=TOON
	ink_shader.code=LINE
	rig=_group(self,"StarCabinet")
	skins.append(_plate(Vector3(3.16,2.32,1.91),0.44,0.14,Vector3(0,-1.19,0),PINK,0.04))
	_plate(Vector3(3.075,2.263,0.083),0.406,0.031,Vector3(0,-1.19,0.933),INK,0)
	skins.append(_plate(Vector3(3.02,2.20,0.115),0.39,0.045,Vector3(0,-1.19,0.946),PINK,0.019))
	# Sunk dispenser, gold lip, and the raised enamel light bank.
	_plate(Vector3(1.29,0.94,0.067),0.25,0.03,Vector3(0,-1.57,1.033),INK,0)
	_plate(Vector3(1.22,0.88,0.12),0.22,0.045,Vector3(0,-1.57,1.023),Color("553b89"),0.028)
	_plate(Vector3(1.49,0.289,0.452),0.14,0.047,Vector3(0,-1.96,1.201),INK,0)
	_plate(Vector3(1.43,0.22,0.50),0.105,0.043,Vector3(0,-1.96,1.214),GOLD,0.03)
	_plate(Vector3(2.674,0.946,0.20),0.234,0.04,Vector3(0,-0.675,1.071),INK,0)
	_plate(Vector3(2.60,0.86,0.27),0.21,0.056,Vector3(0,-0.675,1.073),CREAM,0.032)
	for i in 5:
		var p:=Vector3((i-2)*0.475,-0.675,1.232)
		_part(rig,Shapes.new().star(0.236,0.055),p,INK)
		lamps.append(_part(rig,Shapes.new().star(0.171,0.043),p+Vector3.BACK*0.045,GOLD))
	for s in [-1,1]:
		for j in 3:
			_plate(Vector3(0.068,0.23,0.035),0.033,0.012,Vector3(s*(0.945+j*0.116),-1.64,1.018),Color("a34f93"),0.008)
		for j in 3:
			_plate(Vector3(0.03,0.082,0.76),0.014,0.012,Vector3(1.581*s,-1.21+0.182*j,0),Color("a34f93"),0.006)
	_rim(1.265,1.205,0.22,0.05,0.037,GOLD,0.032)
	_rim(1.16,1.15,0.061,0.018,0.172,INK,0)
	var globe:=_part(rig,Shapes.new().shell(1.39,-0.875,1.26,64,144),CENTER,CREAM)
	var glass:=ShaderMaterial.new()
	glass.shader=Shader.new()
	glass.shader.code=GLASS
	glass.set_shader_parameter("edge",INK)
	globe.material_override=glass
	skins.append(_rim(0.635,0.482,0.32,0.057,2.595,PINK,0.035))
	_rim(0.625,0.635,0.05,0.018,2.455,Color("dd78ac"),0.018)
	_part(rig,Shapes.new().star(0.209,0.095),Vector3(0,2.645,0.69),GOLD,0.025)
	# A reproducible, visual-only granular simulation. No link to the lottery RNG.
	for i in 16:
		var layer:=0 if i<5 else (1 if i<12 else 2)
		var angle:float=TAU*i/[5,7,4][layer]+0.51*layer
		var ball:=_group(rig,"Capsule%02d"%i)
		balls.append(ball)
		_capsule(ball,COLORS[(i*5+layer*2)%6])
		var v:Vector3=Vector3(sin(angle),0,cos(angle))*[0.56,0.825,0.57][layer]
		pos.append(v+Vector3.UP*(-0.62+0.535*layer))
		vel.append(Vector3.ZERO)
	for f in 90:
		_step(f*STEP,false)
	prize=_group(self,"Prize")
	_capsule(prize,Color("ff839a"),true)
	stamp=_group(self,"LuckyStar")
	foils.append(build_star(stamp,true))
	for group in [prize,stamp]:
		for part in group.find_children("*","MeshInstance3D",true,false):
			part.layers=HERO
	update_show(0.0,false,-1.0,0,false)

func _step(t:float,charge:bool):
	for i in pos.size():
		var p:Vector3=pos[i]
		var v:Vector3=vel[i]
		var force:=Vector3.DOWN*10.7
		if charge:
			# Air jets accelerate the balls in the bowl, and cut off near the lid.
			force+=Vector3(p.z*12.0+sin(7*t+i)*7,(24+sin(t*7+i)*20)*maxf(0.0,0.265-p.y),-p.x*12+cos(6*t+i)*6)
		v=(v+force*STEP)*(0.974 if charge else 0.985)
		vel[i]=v.limit_length(5.0)
		pos[i]=p+vel[i]*STEP
	for iteration in 3:
		for i in pos.size():
			for j in i:
				var d:Vector3=pos[i]-pos[j]
				var d2:=d.length_squared()
				if d2>=0.38 or d2<0.0000001:
					continue
				var normal:=d/sqrt(d2)
				var correction:=normal*(0.616-sqrt(d2))*0.5
				pos[i]+=correction
				pos[j]-=correction
				var rel:Vector3=vel[i]-vel[j]
				var impulse:=normal*minf(rel.dot(normal),0.0)*(0.78 if charge else 0.55)
				vel[i]-=impulse
				vel[j]+=impulse
			var p:Vector3=pos[i]
			if p.length()>1.08:
				var n:=p.normalized()
				pos[i]=n*1.08
				vel[i]-=n*maxf(vel[i].dot(n),0)*(1.67 if charge else 1.24)
			if pos[i].y< -0.666:
				pos[i].y=-0.666
				vel[i].y=absf(vel[i].y)*0.45

func update_show(clock:float,charge:bool,age:float,skin:int,still:bool):
	if last_skin!=skin:
		for i in skins.size():
			skins[i].material_override=_paint(BODIES[skin],[0.04,0.019,0.035][i],i<2)
		last_skin=skin
	var t:=0.0 if still else clock
	var stir:=not still and (charge or (age>=0 and age<0.4))
	if previous_time<0 or clock<previous_time or still:
		previous_time=clock
	if stir!=spinning:
		rest_at=clock+1.65
		spinning=stir
		if stir:
			for i in balls.size():
				vel[i]=Vector3(sin(i*2.72),2.4+cos(i*2.8),cos(i*3.2))
	if stir or clock<rest_at:
		previous_time=maxf(clock-0.1,previous_time)
		while clock-previous_time>=STEP:
			previous_time+=STEP
			_step(previous_time,stir)
			if stir:
				turns=fposmod(turns+STEP*3.45,TAU)
	else:
		previous_time=clock
	var kick:=sin(clampf(age/.38,0,1)*PI)
	var face_front:=smoothstep(0.,.32,age)
	var sway:=(1.-face_front)
	rig.rotation=Vector3(0,(.28+sin(t*.79)*.16)*sway,(.021*sin(t*1.36)+(.047*sin(t*13.) if stir else 0.))*sway)
	rig.position.y=-.19+.073*sin(t*1.72)*sway-kick*.13
	rig.scale=Vector3(1.+kick*.045,1.-kick*.07,1.)*(1.+.09*kick)
	# The small defocus pass can still see layer 1 during the close-up.
	lens.cull_mask=HERO if age>=Cue.LAUNCH else CABINET|HERO
	for i in balls.size():
		balls[i].position=CENTER+pos[i]
		var angle:float=i*1.851+turns
		balls[i].rotation=Vector3(0.29*sin(angle*1.4),0.0,angle)
	for i in 5:
		var lit:=age>=i*.052 if age>=0 else (i<=int(fposmod(t*5,5)) if charge and not still else i<3)
		lamps[i].material_override=_paint(GOLD if lit else Color.WHITE)
	_open_capsule(Cue.pose(age))

func _open_capsule(age:float):
	prize.visible=age>=.235 and age<Cue.REWARD
	stamp.visible=age>=Cue.REWARD and age<Cue.SHOW_NAMES
	if not prize.visible and not stamp.visible: return
	var beat:=Cue.beat(age)
	var pulse:=0.
	if beat>=0:
		pulse=Cue.impulse(age,beat)
	var pressure:=Cue.phase(age,Cue.CRACK,.4)
	var seam:=pulse*pulse*maxf(beat-1.,0.)*.42
	for mat in foils:
		mat.set_shader_parameter("seconds",age)
		mat.set_shader_parameter("heat",(pressure+seam)*(1.-smoothstep(Cue.POP,Cue.POP+.15,age)))
	if stamp.visible:
		_present(age-Cue.REWARD)
		return
	# Drop into the tray and rebound twice, then arc away from the receding machine.
	var fall:=Cue.phase(age,.235,.255)
	var bounce:=Cue.phase(age,.49,.38)
	var lift:=absf(sin(bounce*TAU))*(1.-bounce)*.22
	var start:=Vector3(0,-1.70+.37*(1.-fall*fall)+lift,1.39)
	var flight:=Cue.phase(age,Cue.LAUNCH,Cue.FLY)
	var k:=Cue.ease(flight)
	var size_factor:=(.42+.58*fall)*(1.+4.36*(1.+2.2*pow(flight-1.,3.)+1.2*pow(flight-1.,2.)))
	var wind:=Cue.swell(age,.79,.884,Cue.LAUNCH)
	size_factor*=1.-.058*wind+.026*smoothstep(Cue.CHARGE,Cue.CRACK,age)
	var roll:=(.48*(1.-bounce)) if age<Cue.LAUNCH else TAU*(1.-k)
	var yaw:=k*TAU
	var z:=lerpf(start.z,3.5,k)+1.2*sin(PI*flight)
	var arc:=Cue.swell(flight,.0,.48,.87)-.21*Cue.swell(flight,.70,.865,1.)
	var y:=lerpf(start.y,.356,k)+.66*arc-.064*wind+Cue.lift(age)*6.28/(659.*.84)
	var shake:=0.
	var slip_x:=0.
	if beat>=0:
		var f:=Cue.phase(age,Cue.CHARGE+Cue.BEATS[beat],Cue.BEAT_TIME)
		roll=sin(f*TAU)*(.24+.056*beat)*pulse*(-1. if beat%2 else 1.)
		shake=(.009+.013*beat)*pulse
		slip_x=.022*pulse if beat==1 else 0.
		size_factor*=1.-.036*Cue.swell(f,.65,.84,1.)
		size_factor*=1.+pulse*(.035+beat*.035)
	var compression:=Cue.ease(pressure)
	if age>=Cue.CRACK:
		roll=.12*sin(pressure*3.*TAU)*sin(pressure*PI)
		shake=.043*compression*(1.-smoothstep(Cue.IMPACT,Cue.FREEZE,age))
		size_factor*=1.-.16*compression
	prize.position=Vector3(shake*sin(age*55.),y+shake*cos(age*39.),z)
	prize.rotation=Vector3(-.1015,yaw,roll)
	var squash:=.085*sin(PI*Cue.phase(age,.49,.083))+.056*wind
	prize.scale=Vector3(1.+squash*.5,1.-squash,1.)*size_factor
	# Throw the two halves in opposite directions. Gravity acts throughout the spin.
	var f:=Cue.phase(age,Cue.POP,Cue.THROW)
	var cup:=Cue.phase(age,Cue.POP+.042,Cue.THROW-.042)
	var turn:=smoothstep(0.,.30,f)
	var slip:=compression*(1.-turn)
	var taper:=maxf(.001,1.-smoothstep(.60,1.,f))
	upper.position=Vector3(slip_x-1.10*f,.009+.042*slip+.043*seam+(1.24-.75*f)*f,0.)
	lower.position=Vector3(.74*cup,-.009-.67*cup*cup-.10*smoothstep(0.,.32,cup),0.)
	upper.rotation=Vector3(-.72*turn,0.,.16*slip-13.*f)
	lower.rotation=Vector3(PI+.56*smoothstep(0.,.32,cup),0.,5.8*cup)
	upper.scale=Vector3.ONE*taper
	lower.scale=Vector3.ONE*taper

func _present(elapsed:float):
	var f:=clampf(elapsed/Cue.SPIN,0.,1.)
	var rise:=Cue.phase(elapsed,0.,.286)
	var spring:=smoothstep(0.,.17,elapsed)+.135*Cue.swell(elapsed,.08,.192,.316)-.045*Cue.swell(elapsed,.254,.326,.445)
	var accent:=Cue.swell(elapsed,.72,.84,1.08)
	var blink:=sin(PI*Cue.phase(elapsed,.88,.115))
	for eye in eyes:
		eye.scale.y=.12+.88*smoothstep(.26,.39,elapsed)*(1.-blink)
	var tilt:=Cue.swell(elapsed,.73,.95,1.19)
	var exit:=smoothstep(Cue.SPIN-.03,Cue.SPIN+.25,elapsed)
	var bob:=.26*Cue.swell(elapsed,.03,.19,.37)-.114*Cue.swell(elapsed,.28,.394,.566)
	bob+=.133*accent-.067*Cue.swell(elapsed,.94,1.107,1.26)
	stamp.position=Vector3(0,.24+.94*(Cue.ease(rise)-1.)+.08*sin(f*PI)+bob+.23*exit,3.5)
	stamp.rotation=Vector3(-.1015,TAU*(1.-Cue.ease(Cue.phase(elapsed,0.,.235)))-.10,-.12*sin(2.*PI*f)+.13*tilt)
	stamp.scale=Vector3.ONE*maxf(.001,2.68*(spring+.047*accent)*(1.-exit))
