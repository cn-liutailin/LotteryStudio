extends RefCounted
## The same five stars travel from the capsule to the winning tickets. Everything
## is sampled from the publication clock so replay and late frames use the same paths.
const Cue = preload("res://ui/reveal_timing.gd")
const Shapes = preload("res://ui/toy_mesh.gd")
const FX = preload("res://ui/five_star.gd")
const INK := Color("392560")
const GOLD := Color("ffe175")
const PAPER := Color("faf8ff")
const WHITE := Color.WHITE
const STUB_X := -.436
const COMPACT_STUB := Vector2(-.394,-.151)
const TRAILS := [Color("ff98c3"),Color("87c9ff"),Color("ffcb58"),Color("ad92f4"),Color("62dcbc")]

var count:=0
var columns:=0
var rows:=0
var middle:=Vector2.ZERO
var pitch:=Vector2.ZERO
var cell:=Vector2.ZERO
var face:=StyleBoxFlat.new()
var flying:=PackedVector4Array()
var outline:=Shapes.star_profile(1.)
var gold_face:=PackedColorArray()

func _init():
	for point in outline:
		gold_face.append(Color("ffc22e").lerp(Color("ffeb78"),.5+.5*point.y))

func layout(width:float,n:int,mid_y:float):
	count=n
	middle=Vector2(width*.5,mid_y)
	if n<2: return
	columns=1 if n<=5 else 2
	if n>10:
		columns=clampi(ceili(sqrt(n*width/900./2.85)),3,10)
	rows=ceili(n/float(columns))
	pitch.x=minf(width*.89/columns,918. if columns==1 else 696.)
	pitch.y=minf(604./rows,184.)
	cell=Vector2(pitch.x-minf(30.,pitch.x*.047),pitch.y*(.855 if n<=10 else .90))

# For a two-column roll, read down the first five tickets before crossing over.
# Larger batches retain their original reading order, including a short final row.
func center(i:int) -> Vector2:
	var row:=i%rows
	var col:=floori(i/float(rows))
	var across:=columns
	if count>10:
		row=floori(i/float(columns))
		col=i%columns
		across=mini(columns,count-row*columns)
	var in_column:=count-rows if count<=10 and col==1 else rows
	return middle+Vector2(col-(across-1)*.5,row-(in_column-1)*.5)*pitch

func badge(i:int) -> Vector2:
	return center(i)+stamp_center()

func hit(i:int) -> float:
	if count==1: return Cue.LAND
	if count<=10: return Cue.LAND+(i%rows)*Cue.STAGGER+floori(i/float(rows))*Cue.HOP
	# A single wave crosses a large batch. Duration is independent of batch size.
	var pos:=center(i)
	var u:=(pos.x-middle.x)/(pitch.x*columns)+.5
	var v:=(pos.y-middle.y)/(pitch.y*rows)+.5
	return Cue.LAND+v*4.*Cue.STAGGER+u*Cue.SWEEP

func draw(s):
	var t:float=s.age
	# Trails run under the paper. Only the five solid tips travel in front.
	flying.clear()
	if t<(Cue.SINGLE_SETTLED if count==1 else Cue.SETTLED):
		for i in 5: _light(s,i,t)
	if count==1:
		_solo(s,t)
	elif t>=Cue.LAND:
		_style(cell.y,s.sc)
		for i in count:
			var elapsed:=t-hit(i)
			if elapsed<0.: continue
			s._transform(center(i))
			var person:Dictionary=s.view.recipients[i]
			if count>10:
				_small(s,person,i,elapsed)
			else:
				_ticket(s,person,i,elapsed)
		s._transform()
	for star in flying:
		s.stars.paint(s,roundi(star.w),Vector2(star.x,star.y),star.z)

# The first pose is the row under the rotating foil sticker. It does not fade
# with the cabinet, so there is no cut between the prize and the recipient list.
func home(i:int) -> Vector2:
	var j:=i-2
	return Vector2(middle.x+84.*j,658.-5.*j*j)

func crown(i:int,solo:bool) -> Vector2:
	var j:=i-2
	return Vector2(middle.x+96.*j,(242. if solo else 214.)+8.*j*j)

func _light(s,i:int,t:float):
	var j:=i-2
	var radius:=39.-absf(j)*2.5
	var born:=Cue.light_in(t,i)
	if born<=0.: return
	var start:=home(i)
	var launch:=Cue.takeoff(i,count==1)
	if t<launch:
		var grow:=1.+2.7*pow(born-1.,3.)+1.7*pow(born-1.,2.)
		var salute:=Cue.swell(t,Cue.LIGHTS+.36,Cue.LIGHTS+.47,Cue.LIGHTS+.67)
		grow+=salute*(.14 if i==4 else .046)
		if i==4 and salute>.01:
			FX.spark(s,start+Vector2(29.,-29.),23.*salute,WHITE,.27)
		var wind:=smoothstep(launch-.072,launch,t)
		start.y+=24.*(1.-born)-12.*sin(PI*born)+9.*wind
		start.y-=7.*Cue.swell(t-Cue.LIGHTS,.34+.025*i,.45+.025*i,.66+.025*i)*(1.-wind)
		s.stars.paint(s,i,start,radius*grow)
		if born<1.: FX.spark(s,start+Vector2(21.,-23.),16.*sin(PI*born),WHITE,0.)
		return
	start.y+=9.
	if count==1:
		var target:=crown(i,s.view.get("single",false))
		var land:=launch+(Cue.LAND-Cue.RELEASE)
		if t<land:
			_flight(s,i,start,target,Vector2(j*89.,-25.),(t-launch)/(land-launch),radius)
		else:
			var bounce:=_pulse(t-land)
			var fade:=smoothstep(.11,.43,t-land)
			_sticker(s,target+Vector2.DOWN*fade*54.,radius*(1.+.16*bounce-.46*fade),j*.09+.12*bounce,1.-fade)
			_glints(s,target,radius,t-land,i)
		return
	var land:=Cue.LAND+i*Cue.STAGGER
	if count<=10 and i>=rows:
		# Extra lights peel away on the opposite side of a shorter list.
		var end:=Vector2(s.w+75.,230.+97.*(i-rows))
		if t<land+.15:
			_flight(s,i,start,end,Vector2(0.,-205.+j*32.),(t-launch)/(land+.15-launch),radius)
		return
	var first:=badge(i) if count<=10 else middle+Vector2(-columns*pitch.x*.5,116.*j)
	if t<land:
		_flight(s,i,start,first,Vector2(-32.,-137.+j*10.),(t-launch)/(land-launch),radius)
		return
	if count>10:
		var u:=(t-land)/Cue.SWEEP
		if u<=1.:
			_flight(s,i,first,Vector2(s.w+76.,first.y),Vector2(0.,-43.),u,lerpf(radius,28.,smoothstep(0.,.14,u)),true)
		return
	var second:=i+rows
	var has_second:=second<count
	var at:=first
	var elapsed:=t-land
	if has_second and elapsed>=Cue.HOP:
		at=badge(second)
		elapsed-=Cue.HOP
		has_second=false
	if elapsed<Cue.HOLD:
		flying.append(Vector4(at.x,at.y,radius*(1.-.18*sin(PI*elapsed/Cue.HOLD)),i))
	elif elapsed<Cue.HOP:
		var end:=badge(second) if has_second else Vector2(s.w+74.,at.y-12.)
		var u:=(elapsed-Cue.HOLD)/(Cue.HOP-Cue.HOLD)
		var lift:=minf(pitch.y*.37,at.y-199.)
		_flight(s,i,at,end,Vector2(0.,-lift),u,radius)

static func _pulse(seconds:float) -> float:
	var u:=Cue.phase(seconds,0.,.22)
	return sin(u*PI)*(1.-u)*1.85

static func _arc(a:Vector2,b:Vector2,bend:Vector2,u:float) -> Vector2:
	return a.lerp(b,u)+bend*(4.*u*(1.-u))

func _flight(s,i:int,a:Vector2,b:Vector2,bend:Vector2,u:float,r:float,linear:=false):
	var k:=u if linear else smoothstep(0.,1.,u)
	var at:=_arc(a,b,bend,k)
	var speed:=sin(u*PI)
	var left:=PackedVector2Array()
	var right:=PackedVector2Array()
	var hue:Color=TRAILS[i]
	var length:=minf(k,.24)*(1.-smoothstep(.76,1.,u))
	if length>.005:
		for p in 13:
			var l:=p/12.
			var sample:=k-length*(1.-l)
			var pos:=_arc(a,b,bend,sample)
			var tangent:=(b-a+bend*(4.-8.*sample)).normalized()
			var wing:=tangent.orthogonal()*(1.+speed*l*9.)
			left.append(pos+wing)
			right.append(pos-wing)
			if p==2 or p==6:
				FX.spark(s,pos+wing*(3. if p==2 else -2.6),speed*(6.+p),hue,u)
		s.draw_polyline(left,Color(hue,.8),2.,true)
		s.draw_polyline(right,Color(hue,.8),2.,true)
		right.reverse()
		left.append_array(right)
		s.draw_colored_polygon(left,Color(hue,.35))
	flying.append(Vector4(at.x,at.y,r*(1.+.16*speed),i))

static func _glints(s:Control,at:Vector2,r:float,elapsed:float,i:int):
	var u:=Cue.phase(elapsed,0.,.31)
	if u<=0. or u>=1.: return
	for j in 5:
		var v:=Vector2.from_angle(j*TAU/5.+i*.17)
		var p:=at+v*r*(.66+.83*Cue.ease(u))
		FX.spark(s,p,(.22+.1*(j%2))*r*sin(PI*u),TRAILS[(i+j)%5],.19*u)

# The leading edge of each ticket follows the departing star. The text is
# rasterized at its final point size and only moves a few pixels as it lands.
func _style(h:float,scale:float):
	face.bg_color=WHITE
	face.set_corner_radius_all(roundi(minf(h*.20,24.)))
	face.corner_detail=15
	face.set_border_width_all(2 if h>=82 else 1)
	face.border_color=Color("cfc4eb")
	face.anti_aliasing_size=clampf(1./scale,.4,2.5)

# The watermark expands into the paper as the white rim and dark keyline fade.
# Keep these times inside the existing presentation clock, including auto-play.
func print_progress(elapsed:float) -> float:
	if count==1: return smoothstep(.16,.46,elapsed)
	if count>10: return smoothstep(.09,.35,elapsed)
	return smoothstep(.24,.60,elapsed)

# The watermark and the arriving sticker use the same center.
func stamp_center() -> Vector2:
	return cell*COMPACT_STUB if count>10 else Vector2(cell.x*STUB_X,0.)

func _watermark(s,shape:PackedVector2Array,strength:float,voided:=false):
	if strength<.002 or shape.size()<3: return
	# Mix into the paper first so the anti-aliased edge never darkens the print.
	var tint:=face.bg_color.lerp(Color("b9aed6" if voided else "ffcd42"),strength)
	s.draw_colored_polygon(shape,tint)
	shape.append(shape[0])
	s.draw_polyline(shape,tint,.8/s.sc,true)

func _pattern(s,rect:Rect2,amount:float,voided:bool):
	if amount<=0.: return
	# A one-person round or the last ticket on a page still uses the group design.
	if not s.view.get("single",false):
		var pos:=stamp_center()
		var r:=minf(cell.y*.48,cell.x*.067)
		if count>10:
			pos.y+=rect.get_center().y
			r=minf(cell.y*.205,cell.x*.079)
		elif count==1:
			pos=rect.get_center()+Vector2(rect.size.x*STUB_X,0.)
			r=minf(rect.size.y*.48,rect.size.x*.067)
		_watermark(s,Transform2D(-.09,Vector2(r,-r),0.,pos)*outline,.215*amount,voided)
		return
	var w:=rect.size.x
	var h:=rect.size.y
	for i in 5:
		var j:=i-2
		var weight:=absf(j)*.5
		var pos:=rect.get_center()+Vector2(j*w*.216,(.15 if i%2 else -.025)*h)
		var r:=h*(.20+.30*weight)*amount
		_watermark(s,Transform2D(j*.21,Vector2(r,-r),0.,pos)*outline,(.09+.11*weight)*amount)

func _paper(s,rect:Rect2,split:float,accent:Color,amount:float,voided:=false):
	var h:=rect.size.y
	s.draw_style_box(face,rect)
	_pattern(s,rect,amount,voided)
	if split==INF: return
	var cut:=minf(11.,h*.083)
	var dash:=minf(8.,h*.064)
	var mid:=rect.get_center().y
	if split-rect.position.x>cut and rect.end.x-split>cut*2.:
		for side in [-1.,1.]:
			var top:=Vector2(split,mid+side*h*.5)
			var a:=0. if side<0. else PI
			s.draw_circle(top,cut+.9,PAPER,true,-1.,true)
			s.draw_arc(top,cut,a,a+PI,26,face.border_color,2.,true)
		for i in range(-2,3):
			var p:=Vector2(split,mid+dash*2.*i)
			s.draw_line(p-Vector2.DOWN*dash*.5,p+Vector2.DOWN*dash*.5,Color("d5cae8"),2.3,true)
	# A short strip of foil marks the tear-off end.
	if rect.size.x>h:
		var p:=Vector2(rect.end.x-minf(rect.size.x*.018,h*.125),mid)
		s.draw_line(p-Vector2.DOWN*h*.235,p+Vector2.DOWN*h*.235,accent,4.,true)

# A glint travels just inside the unfolding edge and fades before the text arrives.
func _foil(s,rect:Rect2,k:float,i:int):
	if k<.045 or k>.999: return
	var h:=rect.size.y
	var u:=sin(k*PI)
	var p:=Vector2(rect.end.x-h*.32,0.)
	var slash:=Vector2(h*.145,-h*.466)
	var band:=Vector2(h*.31,0.)
	var tint:Color=TRAILS[i%5]
	var near:=Color(tint,.38*u)
	var far:=Color(tint,0.)
	s.draw_polygon(PackedVector2Array([p+slash,p-slash,p-slash-band,p+slash-band]),PackedColorArray([near,near,far,far]))
	FX.spark(s,p+slash*.87+Vector2(19.,0.),u*18.,tint,.17)
	FX.spark(s,p-slash+Vector2(23.,0.),u*10.,GOLD,.17)

# The 2D impression keeps the same die-cut edge as its 3D counterpart during
# the brief bounce. The border and fill fade without dimming the ticket number.
func _sticker(s,at:Vector2,r:float,angle:float,alpha:float,voided:=false):
	var pixels:float=r*s.sc
	if pixels<1. or alpha<=0.: return
	var tr:Transform2D=s.canvas_transform
	var pose:=Transform2D(angle,Vector2(pixels,-pixels),0.,tr*at)
	var ink:=Color(Color("8c7aa6") if voided else INK,alpha)
	s.draw_set_transform_matrix(Transform2D.IDENTITY)
	var edge:=pose*outline
	s.draw_colored_polygon(edge,Color(WHITE,alpha))
	edge.append(edge[0])
	s.draw_polyline(edge,ink,maxf(1.,pixels*.043),true)
	var points:=pose.scaled_local(Vector2.ONE*.86)*outline
	if voided:
		s.draw_colored_polygon(points,Color("e8e2f1",alpha))
	else:
		var colors:=gold_face.duplicate()
		for i in colors.size(): colors[i].a=alpha
		s.draw_polygon(points,colors)
	points.append(points[0])
	s.draw_polyline(points,ink,maxf(1.,pixels*.046),true)
	s.draw_set_transform_matrix(tr)

func _stamp(s,index:int,at:Vector2,r:float,t:float,voided:bool):
	var k:=Cue.phase(t,Cue.HOLD-.018,.135)
	if k<=0.: return
	var size:=r*(Cue.ease(k)+.1*_pulse(t-Cue.HOLD))
	_sticker(s,at,size*1.08,-.09,1.-print_progress(t),voided)
	var opacity:=smoothstep(Cue.HOLD+.036,Cue.HOLD+.13,t)
	if opacity>0.:
		s._word("%02d"%index,at+Vector2(0.,r*.04),roundi(r*.60),Color(INK,opacity),r*.89)
	_glints(s,at,r,t,index)

func _ticket(s,person:Dictionary,i:int,t:float):
	var punch:=stamp_center()
	var r:=minf(cell.y*.448,cell.x*.081)
	var k:=smoothstep(.086,.488,t)
	var settle:=_pulse(t+hit(i)-hit(count-1)-.48)
	var h:=cell.y*(.85+.15*smoothstep(.0,.24,t)+.028*_pulse(t-.265)+.031*settle)
	var width:=lerpf(r*1.95,cell.x,k)+8.*_pulse(t-.40)
	var rect:=Rect2(Vector2(-cell.x*.5,-h*.5),Vector2(width,h))
	var split:=cell.x*.014
	if t>.10:
		_paper(s,rect,split,s.THEMES[s.skin][0],print_progress(t),person.is_empty())
		_foil(s,rect,k,i%rows)
	_stamp(s,s.view.offset+i+1,punch,r,t,person.is_empty())
	var ink:=smoothstep(.322,.413,t)
	if ink<=0.: return
	var name_at:=Vector2(-cell.x*.18-12.*(1.-ink),0.)
	if person.is_empty():
		s._word("已取消",name_at,roundi(cell.y*.38),Color("896787",ink),cell.x*.315)
		return
	s._winner_name(person.name,name_at,roundi(minf(cell.y*.535,cell.x*.112)),cell.x*.329,minf(cell.y*.445,cell.x*.128),ink)
	var details:=smoothstep(.488,.578,t)
	if details>0.:
		var p:=Vector2(cell.x*.242-9.*(1.-details),0.)
		var fs:=roundi(minf(cell.y*.26,cell.x*.046))
		var dy:=Vector2.DOWN*minf(cell.y*.176,cell.x*.034)
		s._detail("学工号","******"+person.tail,p-dy,cell.x*.414,fs,details)
		s._detail("幸运号码",person.ticket,p+dy,cell.x*.414,fs,details)

func _small(s,person:Dictionary,i:int,t:float):
	var progress:=Cue.ease(t/.21)
	if progress<.08: return
	var rise:=cell.y*(.26*(1.-progress)-.035*_pulse(t-.09))
	var extent:=cell*Vector2(.84+.16*progress,.68+.32*progress)
	_paper(s,Rect2(Vector2(0.,rise)-extent*.5,extent),INF,WHITE,print_progress(t),person.is_empty())
	var ink:=smoothstep(.055,.205,t)
	if ink<=0.: return
	var at:=Vector2(0.,rise)
	if person.is_empty():
		s._word("已取消",at,roundi(cell.y*.42),Color("896787",ink),cell.x*.8)
		return
	var radius:=minf(cell.y*.205,cell.x*.079)
	var badge_at:=at+stamp_center()
	_sticker(s,badge_at,radius*ink,-.09,1.-print_progress(t))
	_glints(s,badge_at,radius,t,i)
	s._word(person.name,at+Vector2(0.,-cell.y*.164),roundi(cell.y*.459),Color(INK,ink),cell.x*.746)
	var line_y:=cell.y*.257
	var fs:=roundi(cell.y*.223)
	var line_w:=minf(cell.x*.94,fs*13.5)
	s._word("尾号 "+person.tail,at+Vector2(-line_w*.308,line_y),fs,Color("78658f",ink),line_w*.36)
	s._word(person.ticket,at+Vector2(line_w*.196,line_y),fs,Color("58457c",ink),line_w*.56,s.ticket_font)

func _solo(s,t:float):
	var elapsed:=t-Cue.LAND
	if elapsed<0.: return
	var step:bool=not s.still and s.view.has("item_t")
	if step: elapsed=2.*(s.now-s.view.item_t)
	var person:Dictionary=s.view.recipients[0]
	var x:=middle.x
	var ink:=smoothstep(0.,.16,elapsed)
	var rise:=35.*(1.-Cue.ease(elapsed/.23))-6.*_pulse(elapsed-.115)
	if s.view.get("single",false):
		s._word("第 %d 位   /   共 %d 位"%[s.view.offset+1,s.view.total],Vector2(x,181.),29,Color("715c95",ink),s.w-120.)
	if person.is_empty():
		s._word("已取消",Vector2(x,442.+rise),100,Color("896787",ink),s.w-160.)
		return
	s._winner_name(person.name,Vector2(x,425.+rise),162,s.w*.84,118.,ink)
	var mid:=Vector2(x,622.)
	var span:=minf(1050.,s.w*.84)
	var u:=smoothstep(.06,.365,elapsed)
	if u<=0.: return
	var half:=Vector2(span*.5*(.085+.915*u)+7.*_pulse(elapsed-.29),54.)
	_style(half.y*2.,s.sc)
	_paper(s,Rect2(mid-half,half*2.),x,s.THEMES[s.skin][0],print_progress(elapsed))
	var details:=smoothstep(.28,.42,elapsed)
	if details>0.:
		s._detail("学工号","******"+person.tail,mid-Vector2(span*.25,0.),span*.43,47,details)
		s._detail("幸运号码",person.ticket,mid+Vector2(span*.25,0.),span*.43,47,details)
	for side in [-1,1]:
		_glints(s,mid+Vector2((half.x-9.)*side,0.),36.,elapsed-.13,side+2)
