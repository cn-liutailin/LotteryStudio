extends Button
## A local overlay keeps lists in this window even with an external projector.
signal item_selected(index:int)
const INK:=Color("34244f")
const VIOLET:=Color("6745bb")
const ACTIVE:=Color("eee8ff")
const HEIGHT:=42
const PAD:=6
const EDGE:=10
var items:Array[String]=[]
var metadata:=[]
var selected:=-1
var item_count:int:
	get: return items.size()
var placeholder:="请选择"
var overlay:CanvasLayer
var sheet:Panel
var scroller:ScrollContainer
var rows:VBoxContainer
var cursor:=-1
var motion_allowed:Callable
var max_text:=0.0
var last_anchor:=Rect2()
var last_bounds:=Vector2.ZERO

func _ready():
	alignment=HORIZONTAL_ALIGNMENT_LEFT
	clip_text=true
	text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	custom_minimum_size=Vector2(116,42)
	for state in ["normal","focus","hover","disabled","pressed","hover_pressed"]:
		var sb:=StyleBoxFlat.new()
		sb.bg_color=Color("f4f2f8") if state=="disabled" else (Color("f9f7ff") if state!="normal" else Color.WHITE)
		sb.border_color=Color("d1c9e0") if state in ["disabled","normal"] else VIOLET
		sb.set_border_width_all(2 if state in ["focus","pressed"] else 1)
		sb.set_corner_radius_all(13)
		sb.corner_detail=18
		sb.content_margin_left=13
		sb.content_margin_right=39
		sb.content_margin_top=7
		sb.content_margin_bottom=7
		if state=="focus":
			sb.bg_color=Color.TRANSPARENT
		add_theme_stylebox_override(state,sb)
		add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",Color("776c88") if state=="disabled" else INK)
	pressed.connect(open_list)
	visibility_changed.connect(func():
		if not is_visible_in_tree(): dismiss(false))
	get_window().focus_exited.connect(dismiss.bind(false))
	set_process_input(false)
	set_process(false)
	_sync()

func _exit_tree():
	dismiss(false)

func _draw():
	var x:=size.x-21
	var y:=roundf(size.y/2)
	var d:= -1.0 if overlay else 1.0
	var ink:=Color("958ba8") if disabled else VIOLET
	draw_polyline(PackedVector2Array([Vector2(x-5,y-2*d),Vector2(x,y+3*d),Vector2(x+5,y-2*d)]),ink,2.4,true)

func _sync():
	text=items[selected] if selected>=0 else placeholder
	tooltip_text=text
	queue_redraw()

func add_item(value:String):
	items.append(value.replace("\n"," ").replace("\r"," "))
	metadata.append(null)
	if selected<0 and items.size()==1:
		select(0)

func get_item_text(index:int) -> String:
	return items[index]

func get_item_metadata(index:int):
	return metadata[index]

func set_item_metadata(index:int,value):
	metadata[index]=value

func clear():
	dismiss(false)
	items.clear()
	metadata.clear()
	select(-1)

func select(index:int):
	selected=index if index>=0 and index<items.size() else -1
	_sync()

func _gui_input(event:InputEvent):
	if disabled or overlay or not event is InputEventKey or not event.pressed:
		return
	if event.keycode in [KEY_DOWN,KEY_UP,KEY_F4]:
		open_list()
		accept_event()

func open_list():
	if disabled or items.is_empty() or overlay or not is_visible_in_tree():
		return
	grab_focus()
	overlay=CanvasLayer.new()
	overlay.layer=50
	add_child(overlay)
	var shield:=Control.new()
	overlay.add_child(shield)
	shield.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shield.mouse_filter=Control.MOUSE_FILTER_STOP
	shield.mouse_force_pass_scroll_events=false
	shield.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			shield.accept_event()
			dismiss())
	sheet=Panel.new()
	shield.add_child(sheet)
	sheet.mouse_filter=Control.MOUSE_FILTER_STOP
	var sb:=StyleBoxFlat.new()
	sb.bg_color=Color.WHITE
	sb.set_corner_radius_all(15)
	sb.corner_detail=20
	sb.border_color=Color("9180be")
	sb.set_border_width_all(1)
	sb.shadow_size=10
	sb.shadow_color=Color(0.16,0.10,0.30,0.17)
	sb.shadow_offset=Vector2(0,4)
	sheet.add_theme_stylebox_override("panel",sb)
	scroller=ScrollContainer.new()
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.mouse_force_pass_scroll_events=false
	scroller.follow_focus=true
	sheet.add_child(scroller)
	scroller.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,PAD)
	rows=VBoxContainer.new()
	rows.size_flags_horizontal=SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",0)
	scroller.add_child(rows)
	cursor=maxi(0,selected)
	var face:=get_theme_font("font")
	var fs:=get_theme_font_size("font")
	max_text=0
	for i in items.size():
		var b:=Button.new()
		b.text=items[i]
		b.tooltip_text=items[i]
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text=true
		b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size.y=HEIGHT
		b.add_theme_font_override("font",face)
		b.add_theme_font_size_override("font_size",fs)
		max_text=maxf(max_text,face.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)
		for state in ["normal","pressed","hover","focus","hover_pressed"]:
			var style:=StyleBoxFlat.new()
			style.bg_color=(ACTIVE if i==selected else Color.WHITE) if state=="normal" else Color("f4f1fa")
			if state=="pressed": style.bg_color=Color("e5dcfe")
			if state=="focus":
				style.bg_color=Color.TRANSPARENT
				style.border_color=Color("af9bdf")
				style.set_border_width_all(2)
			style.set_corner_radius_all(9)
			style.content_margin_left=11
			style.content_margin_right=34
			b.add_theme_stylebox_override(state,style)
			b.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",VIOLET if i==selected else INK)
		if i==selected:
			b.draw.connect(func():
				var at:=Vector2(b.size.x-18,b.size.y*0.5)
				b.draw_polyline(PackedVector2Array([at+Vector2(-6,0),at+Vector2(-2,4),at+Vector2(6,-5)]),VIOLET,2.4,true))
		b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		b.pressed.connect(_commit.bind(i))
		rows.add_child(b)
	_place()
	if motion_allowed.is_valid() and motion_allowed.call():
		sheet.modulate.a=0.32
		sheet.create_tween().tween_property(sheet,"modulate:a",1.0,0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	set_process(true)
	set_process_input(true)
	queue_redraw()
	_focus_row.call_deferred(cursor)

func _place():
	last_anchor=get_global_rect()
	last_bounds=get_viewport_rect().size
	var natural:=float(mini(item_count,7)*HEIGHT+PAD*2)
	var below:=last_bounds.y-last_anchor.end.y-EDGE-6
	var above:=last_anchor.position.y-EDGE-6
	var up:=below<natural and above>below
	var height:=minf(natural,maxf(above,below))
	var width:=minf(last_bounds.x-2*EDGE,maxf(size.x,minf(max_text+76,maxf(460,size.x))))
	sheet.size=Vector2(width,maxf(HEIGHT+PAD*2,height)).floor()
	sheet.position=Vector2(clampf(last_anchor.position.x,EDGE,last_bounds.x-EDGE-sheet.size.x),
		clampf(last_anchor.position.y-6-sheet.size.y if up else last_anchor.end.y+6,EDGE,last_bounds.y-EDGE-sheet.size.y)).floor()

func _process(_delta):
	if disabled or not is_visible_in_tree():
		dismiss(false)
	elif get_global_rect()!=last_anchor or get_viewport_rect().size!=last_bounds:
		_place()

func _focus_row(index:int):
	if not overlay or not is_instance_valid(rows):
		return
	cursor=clampi(index,0,item_count-1)
	var row:=rows.get_child(cursor) as Button
	row.grab_focus()
	scroller.ensure_control_visible(row)

func _input(event:InputEvent):
	if not overlay or not event is InputEventKey or not event.pressed:
		return
	match event.keycode:
		KEY_ESCAPE, KEY_F4: dismiss()
		KEY_TAB:
			dismiss()
			return
		KEY_DOWN: _focus_row(cursor+1)
		KEY_UP: _focus_row(cursor-1)
		KEY_HOME: _focus_row(0)
		KEY_END: _focus_row(item_count-1)
		KEY_PAGEUP: _focus_row(cursor-maxi(1,floori(scroller.size.y/HEIGHT)))
		KEY_PAGEDOWN: _focus_row(cursor+maxi(1,floori(scroller.size.y/HEIGHT)))
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			if not event.echo: _commit(cursor)
			return
		_:
			if event.unicode>=32 and not event.ctrl_pressed and not event.alt_pressed:
				for j in item_count:
					var i:=(cursor+1+j)%item_count
					if items[i].to_lower().begins_with(String.chr(event.unicode).to_lower()):
						_focus_row(i)
						break
			else:
				return
	get_viewport().set_input_as_handled()

func _commit(index:int):
	if not overlay: return
	var changed:=index!=selected
	select(index)
	dismiss()
	if changed:
		item_selected.emit(index)

func dismiss(restore:=true):
	if not overlay: return
	overlay.hide()
	overlay.queue_free()
	overlay=null
	set_process_input(false)
	set_process(false)
	queue_redraw()
	if restore and is_inside_tree() and is_visible_in_tree():
		grab_focus()
