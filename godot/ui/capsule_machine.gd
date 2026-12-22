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
const STEP := 1.0/60.0
const TOON = """
shader_type spatial;
render_mode unshaded,cull_back;
uniform vec4 base : source_color;
void fragment(){
	vec3 n=normalize(NORMAL);
	float l=dot(n,normalize(vec3(0.28,0.68,0.72)));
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
var upper:Node3D
var lower:Node3D
var stamp:Node3D
var toy_shader:=Shader.new()
var ink_shader:=Shader.new()
var mats:={}
var last_skin:=-1
var previous_time:=-1.0
var spinning:=false
var rest_at:=-1.0
var turns:=0.0

func _paint(color:Color,outline:float=0.0) -> ShaderMaterial:
	var id:=str([color,outline])
	if mats.has(id):
		return mats[id]
	var mat:=ShaderMaterial.new()
	mat.shader=toy_shader
	mat.set_shader_parameter("base",color)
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

func _part(parent:Node3D,mesh:Mesh,offset:Vector3,color:Color,outline:=0.0) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.mesh=mesh
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.material_override=_paint(color,outline)
	parent.add_child(piece)
	piece.position=offset
	return piece

func _plate(dim:Vector3,r:float,b:float,at:Vector3,col:Color,ink:float) -> MeshInstance3D:
	return _part(rig,Shapes.new().block(dim,r,b),at,col,ink)

func _rim(bottom:float,top:float,h:float,b:float,y:float,col:Color,ink:float) -> MeshInstance3D:
	return _part(rig,Shapes.new().drum(bottom,top,h,b),Vector3.UP*y,col,ink)

func _capsule(root:Node3D,color:Color,split:=false):
	var shell:=Shapes.new().shell(RAD,0.0,PI/2,10,28)
	for side in [-1,1]:
		var half_node:=_group(root,"Lid" if side==1 else "Cup",Vector3.UP*0.009*side)
		_part(half_node,shell,Vector3.ZERO,color if side==1 else CREAM,0.015)
		_part(half_node,Shapes.new().drum(RAD+0.005,RAD+0.005,0.02,0.006),Vector3.ZERO,INK)
		if side==-1:
			half_node.rotation.x=PI
		if split:
			if side==1:
				upper=half_node
			else:
				lower=half_node

func _ready():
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
	var globe:=_part(rig,Shapes.new().shell(1.39,-0.875,1.26,40,80),CENTER,CREAM)
	var glass:=ShaderMaterial.new()
	glass.shader=Shader.new()
	glass.shader.code=GLASS
	glass.set_shader_parameter("edge",INK)
	globe.material_override=glass
	skins.append(_rim(0.635,0.482,0.32,0.057,2.595,PINK,0.035))
	_rim(0.625,0.635,0.05,0.018,2.455,Color("dd78ac"),0.018)
	_part(rig,Shapes.new().star(0.209,0.095),Vector3(0,2.645,0.605),GOLD,0.025)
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
	_part(stamp,Shapes.new().star(0.66,0.11),Vector3.ZERO,GOLD,0.044)
	for s in [-1,1]:
		_part(stamp,Shapes.new().block(Vector3(0.054,0.124,0.056),0.025,0.01),Vector3(0.116*s,0,0.068),INK)
		_part(stamp,Shapes.new().block(Vector3(0.102,0.048,0.03),0.022,0.01),Vector3(0.224*s,-0.081,0.064),PINK)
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
			skins[i].material_override=_paint(BODIES[skin],[0.04,0.019,0.035][i])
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
	var kick:=sin(clampf(age/0.38,0,1)*PI)
	rig.rotation=Vector3(0,0.28+sin(t*0.79)*0.16,0.021*sin(t*1.36)+(0.047*sin(t*13.0) if stir else 0.0))
	rig.position.y=-0.19+0.073*sin(t*1.72)-kick*0.13
	var focus:=smoothstep(0.48,0.94,age)*(1.0-smoothstep(1.53,2.05,age))
	rig.scale=Vector3(1.0+kick*0.045,1.0-kick*0.07,1.0)*(1.0-focus*0.21)
	for i in balls.size():
		balls[i].position=CENTER+pos[i]
		var angle:float=i*1.851+turns
		balls[i].rotation=Vector3(0.29*sin(angle*1.4),0.0,angle)
	for i in 5:
		var lit:=age>=0 or (i<=int(fposmod(t*5,5)) if charge and not still else i<3)
		lamps[i].material_override=_paint(GOLD if lit else Color.WHITE)
	prize.visible=age>=0.24 and age<1.58
	stamp.visible=age>=1.0 and age<1.83
	if not prize.visible and not stamp.visible:
		return
	var leap:=clampf((age-0.25)/0.72,0,1)
	var rise:=smoothstep(0,1,leap)
	var launch:=rig.transform*Vector3(0,-1.46,1.38)
	var center:=launch.lerp(Vector3(0,0.02,3.5),rise)
	center.y+=sin(PI*leap)*0.92
	var split:=smoothstep(1.06,1.58,age)
	prize.position=center
	prize.scale=Vector3.ONE*maxf(0.001,smoothstep(0.235,0.39,age)*(1.02+rise*3.16)*(1.0-smoothstep(1.18,1.59,age)*0.998))
	prize.rotation.z=(1.0-rise)*TAU+0.13
	upper.position=Vector3(-0.39,0.42,0.0)*split+Vector3.UP*0.009
	lower.position=-upper.position
	upper.rotation.z=-split*0.53
	lower.rotation.z=PI-split*0.53
	lower.rotation.x=0.0
	stamp.position=Vector3(0,0.06,4.92)
	stamp.rotation=Vector3(0,sin((age-1.04)*9)*0.43,-0.21+0.26*sin(age*6.9))
	stamp.scale=Vector3.ONE*maxf(0.001,3.32*smoothstep(1.01,1.32,age)*(1-smoothstep(1.53,1.83,age)))
