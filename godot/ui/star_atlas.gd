extends SubViewport
## A single orthographic view of the five flying stars.
## Draw regions from the GPU texture so the stars can cross in front of the
## tickets, with the trails behind them and the numbers kept at native resolution.
const Cue = preload("res://ui/reveal_timing.gd")
const TILES := 5
const SPAN := 1.60
const TIP := .70

var models:Array[Node3D]=[]
var foils:Array[ShaderMaterial]=[]
var sheet:=CanvasTexture.new()

func setup(machine):
	name="StarAtlas"
	own_world_3d=true
	transparent_bg=true
	msaa_3d=Viewport.MSAA_4X
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	size=Vector2i(TILES,1)*96
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=SPAN
	camera.position.z=3.
	add_child(camera)
	for i in TILES:
		var model:=Node3D.new()
		add_child(model)
		model.position.x=(i-(TILES-1)*.5)*SPAN
		models.append(model)
		foils.append(machine.build_star(model))
	sheet.diffuse_texture=get_texture()
	sheet.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR

func sample_at(age:float,count:int,scale_px:float):
	var solo:=count==1
	# Ticket stars and the resting crown are drawn at native screen resolution.
	var finish:=Cue.takeoff(0,true)+Cue.LAND-Cue.RELEASE if solo else Cue.SETTLED
	if age<Cue.LIGHTS or count==0 or age>=finish:
		render_target_update_mode=SubViewport.UPDATE_DISABLED
		for star in models: star.visible=false
		return
	var pixels:=clampi(ceili(142.*scale_px/8.)*8,80,360)
	if size.y!=pixels: size=Vector2i(TILES,1)*pixels
	for i in models.size():
		var star:=models[i]
		star.visible=true
		star.rotation=_pose(age,i,solo,count>10)
		foils[i].set_shader_parameter("seconds",age-i*.09)
	render_target_update_mode=SubViewport.UPDATE_ONCE

func _pose(t:float,i:int,solo:bool,sweep:bool) -> Vector3:
	var j:=float(i-2)
	var lift:=Cue.takeoff(i,solo)
	var land:=lift+Cue.LAND-Cue.RELEASE
	var tilt:=-.09*j
	if t<lift:
		# Turn from the edge to the face, then lean into the next hop.
		var birth:=Cue.light_in(t,i)
		var wind:=smoothstep(lift-.09,lift,t)
		var wave:=sin((t-Cue.LIGHTS-i*.09)*12.)*(1.-wind)
		return Vector3(-.15*wave,1.28*(1.-Cue.ease(birth))+.34*wave-.07*j,.26*(1.-birth)+tilt+.12*wind)
	if t<land:
		var u:=smoothstep(lift,land,t)
		var arc:=sin(PI*u)
		var yaw:=lerpf(-.07*j,0.,u)
		yaw+=.41*j*arc if solo else -TAU*u
		return Vector3(-.24*arc,yaw,lerpf(tilt+.12,tilt if solo else 0.,u)+.23*arc)
	if solo: return Vector3(0.,0.,tilt)
	var elapsed:=t-land
	var u:=elapsed/Cue.SWEEP if sweep else Cue.phase(fmod(elapsed,Cue.HOP),Cue.HOLD,Cue.HOP-Cue.HOLD)
	var bank:=sin(u*PI)
	return Vector3(.19*bank,.87*sin(TAU*u),-.34*bank)

func paint(surface:Control,tile:int,at:Vector2,radius:float):
	if radius<1.: return
	var src:=Rect2(tile*size.y,0,size.y,size.y)
	var side:=Vector2.ONE*(radius*SPAN/TIP)
	surface.draw_texture_rect_region(sheet,Rect2(at-side*.5,side),src)
