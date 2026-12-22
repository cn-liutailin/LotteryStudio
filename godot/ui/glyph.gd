extends Control
## Icons drawn on a shared 24-unit grid. No icon font or external file required.
var kind:="stage"
var tint:=Color("44345c")
func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
func _line(points:Array):
	draw_polyline(PackedVector2Array(points),tint,1.9,true)
	for p in points:
		draw_circle(p,0.95,tint,true,-1,true)
func _ring(x:float,y:float,r:float):
	draw_circle(Vector2(x,y),r,tint,false,1.9,true)
func _frame(x,y,w,h,r:=2):
	var sb:=StyleBoxFlat.new()
	sb.draw_center=false
	sb.set_border_width_all(2)
	sb.border_color=tint
	sb.set_corner_radius_all(r)
	draw_style_box(sb,Rect2(x,y,w,h))
func _draw():
	var k:=minf(size.x,size.y)/24
	draw_set_transform((size-Vector2.ONE*24*k)/2,0,Vector2.ONE*k)
	match kind:
		"stage":
			_line([Vector2(12,2),Vector2(15,8.5),Vector2(22,9.5),Vector2(17,14.4),Vector2(18,21.5),Vector2(12,18),Vector2(6,21.5),Vector2(7,14.4),Vector2(2,9.5),Vector2(9,8.5),Vector2(12,2)])
		"calendar":
			_frame(3,5,18,16,4)
			_line([Vector2(4,10),Vector2(20,10)])
			for x in [8,16]: _line([Vector2(x,3),Vector2(x,7)])
			_line([Vector2(8,15),Vector2(10.5,17.5),Vector2(15,13)])
		"users":
			_ring(9,8,3.8)
			draw_arc(Vector2(9,20),6.8,PI,TAU,18,tint,2,true)
			draw_arc(Vector2(15.5,8),3.5,-1.38,1.32,14,tint,2,true)
			draw_arc(Vector2(15.5,20),6.2,-1.37,0,16,tint,2,true)
		"cup":
			_line([Vector2(6,4),Vector2(18,4),Vector2(17,11),Vector2(15,14),Vector2(12,15.5),Vector2(9,14),Vector2(7,11),Vector2(6,4)])
			_line([Vector2(12,16),Vector2(12,21)])
			_line([Vector2(8,21),Vector2(16,21)])
			_line([Vector2(6,6),Vector2(2.6,6),Vector2(3.5,10),Vector2(7,12)])
			_line([Vector2(18,6),Vector2(21.4,6),Vector2(20.5,10),Vector2(17,12)])
		"scan","expand":
			for x in [-1,1]:
				for y in [-1,1]:
					var p:=Vector2(12+9*x,12+9*y)
					_line([p-Vector2(x*5,0),p,p-Vector2(0,y*5)])
			if kind=="scan":
				_line([Vector2(3,12),Vector2(21,12)])
				_frame(8,7,8,10,1)
		"display":
			_frame(2,4,20,14,3)
			_line([Vector2(12,18),Vector2(12,21)])
			_line([Vector2(8,21),Vector2(16,21)])
		"pool":
			_ring(12,12,9)
			_ring(12,12,5.4)
			draw_circle(Vector2(12,12),1.9,tint,true,-1,true)
		"done":
			_ring(12,12,9)
			_line([Vector2(7.8,12),Vector2(10.7,15),Vector2(16.5,9)])
		"ticket":
			_frame(2,5,20,14,3)
			_line([Vector2(9,6),Vector2(9,9)])
			_line([Vector2(9,15),Vector2(9,18)])
			_line([Vector2(13,12),Vector2(17,12)])
		"replay":
			draw_arc(Vector2(12,12),8.3,-2.51,2.54,32,tint,2,true)
			_line([Vector2(5,3),Vector2(5,8),Vector2(10,8)])
		"next":
			_line([Vector2(5,5),Vector2(15,12),Vector2(5,19),Vector2(5,5)])
			_line([Vector2(19,5),Vector2(19,19)])
		"join":
			_frame(3,3,7,7,1)
			_frame(14,3,7,7,1)
			_frame(3,14,7,7,1)
			_line([Vector2(14,14),Vector2(17,14),Vector2(17,18),Vector2(21,18),Vector2(21,21)])
			_line([Vector2(14,19),Vector2(14,21)])
