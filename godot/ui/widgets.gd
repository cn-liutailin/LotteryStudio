extends Control
const Choice=preload("res://ui/choice.gd")
const Glyph=preload("res://ui/glyph.gd")
const INK := Color("33254b")
const VIOLET := Color("6943bd")
const SOFT := Color("f4f0fd")
const EDGE := Color("ded9e9")
const HAIR := Color("eae6f2")
const MUTED := Color("6f6682")
const ACCENT := Color("0e7057")
const DANGER := Color("ab2354")
const PAPER := Color("fff9ef")
const NAVY := Color("392560")
const BORDER := Color("392560")
const GOLD := Color("ffe680")
const PINK := Color("ffa6ca")
const MINT := Color("9cebd4")
const SKY := Color("add9ff")
const LILAC := Color("dac9ff")
var bold := SystemFont.new()

func set_up_type():
	bold.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC"])
	bold.font_weight=750
	theme.set_stylebox("panel","PopupMenu",inked(PAPER,13,9,0))
	theme.set_stylebox("hover","PopupMenu",flat(MINT,9))
	theme.set_constant("v_separation","PopupMenu",11)
	theme.set_stylebox("panel","TooltipPanel",flat(INK,9,INK,9))
	theme.set_color("font_color","TooltipLabel",Color.WHITE)
	for key in ["font_color","font_hover_color","font_accelerator_color"]:
		theme.set_color(key,"PopupMenu",INK)
	theme.set_stylebox("grabber","VScrollBar",flat(LILAC,6,INK))
	theme.set_stylebox("grabber_highlight","VScrollBar",flat(PINK,6,INK))
	theme.set_stylebox("scroll","VScrollBar",flat(Color("f1ebff"),6,Color.TRANSPARENT,4))

func inked(bg:Color,r:int,pad:int,drop:=3,stroke:=2) -> StyleBoxFlat:
	var sb:=flat(bg,r,INK,pad)
	sb.corner_detail=10
	sb.set_border_width_all(stroke)
	if drop>0:
		sb.shadow_color=INK
		sb.shadow_size=1
		sb.shadow_offset=Vector2(0,drop)
	return sb

func capsule_logo(parent) -> Control:
	var logo:=Control.new()
	logo.custom_minimum_size=Vector2(40,44)
	logo.mouse_filter=Control.MOUSE_FILTER_IGNORE
	logo.draw.connect(func():
		var c:=Vector2(19,23)
		logo.draw_circle(c+Vector2(0,2),17,INK,true,-1,true)
		logo.draw_circle(c,17,PAPER,true,-1,true)
		var points:=PackedVector2Array()
		for i in 33:
			points.append(c+Vector2.from_angle(PI*0.78+PI*i/32.0)*17)
		logo.draw_colored_polygon(points,PINK)
		logo.draw_circle(c,17,INK,false,2.5,true)
		logo.draw_line(points[0],points[-1],INK,2.7,true)
		logo.draw_circle(c+Vector2(-8,-5),3.2,Color.WHITE,true,-1,true)
		var star:=PackedVector2Array()
		for i in 10:
			star.append(Vector2(31,11)+Vector2.from_angle(-PI/2+TAU*i/10.0)*(10.5 if i%2==0 else 5.6))
		logo.draw_colored_polygon(star,GOLD)
		star.append(star[0])
		logo.draw_polyline(star,INK,2,true))
	return mount(parent,logo)

func chip(parent,txt:String,bg:Color,fs:=14) -> Label:
	var tag:=label(parent,txt,fs,INK)
	tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	tag.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	tag.add_theme_font_override("font",bold)
	var sb:=inked(bg,19,10,0)
	sb.content_margin_top=4
	sb.content_margin_bottom=4
	tag.add_theme_stylebox_override("normal",sb)
	return tag

func glyph(parent,kind:String,col:=INK,dim:=20) -> Control:
	var art:=Glyph.new()
	art.kind=kind
	art.tint=col
	art.custom_minimum_size=Vector2(dim,dim)
	art.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	return mount(parent,art)

func badge(parent,txt:String,fill:Color,fg:Color,fs:=13) -> Label:
	var l:=label(parent,txt,fs,fg)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	l.add_theme_font_override("font",bold)
	var sb:=flat(fill,14,Color.TRANSPARENT,10)
	sb.content_margin_top=5
	sb.content_margin_bottom=5
	l.add_theme_stylebox_override("normal",sb)
	return l

func nav_button(parent,caption:String,index:int,current:bool,action:Callable):
	var b:=button(parent,"",action)
	b.tooltip_text=caption
	b.accessibility_name=caption
	b.custom_minimum_size.y=48
	var row:=line(b,13)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_left=14
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var fg:=VIOLET if current else Color("605475")
	glyph(row,["stage","calendar","users","cup","scan","display"][index],fg,22)
	var title:=label(row,caption,16,fg)
	if current: title.add_theme_font_override("font",bold)
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for state in ["normal","hover","pressed","hover_pressed"]:
		var bg:=Color("eee8ff") if current else (Color.TRANSPARENT if state=="normal" else Color("f6f3fc"))
		if state in ["pressed","hover_pressed"]: bg=Color("e3d8ff")
		b.add_theme_stylebox_override(state,flat(bg,12))
	return b

func flow(parent,gap:=9,expand:=true) -> HFlowContainer:
	var node:=HFlowContainer.new()
	node.add_theme_constant_override("h_separation",gap)
	node.add_theme_constant_override("v_separation",gap)
	return mount(parent,node,expand)

func rule(parent):
	var r:=ColorRect.new()
	r.color=HAIR
	r.custom_minimum_size.y=1
	r.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return mount(parent,r,true)

func wrap_label(parent,txt:String,fs:=16,col:=INK) -> Label:
	var l:=label(parent,txt,fs,col,true)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return l

func muted_box(e:TextEdit):
	for state in ["normal","read_only","focus"]:
		e.add_theme_stylebox_override(state,flat(Color("faf9fd"),11,VIOLET if state=="focus" else EDGE,10))
	for key in ["font_color","font_readonly_color","caret_color"]:
		e.add_theme_color_override(key,INK)
	e.add_theme_color_override("selection_color",Color("ddd1fe"))
	e.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY

func mount(parent:Node, child, expand := false):
	if expand:
		child.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(child)
	return child

func flat(color:Color, radius:=9, edge:=Color.TRANSPARENT, pad:=0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color=color
	sb.set_corner_radius_all(radius)
	sb.border_color=edge
	sb.set_border_width_all(1 if edge.a else 0)
	sb.content_margin_left=pad
	sb.content_margin_right=pad
	sb.content_margin_top=pad
	sb.content_margin_bottom=pad
	return sb

func stack(parent, gap:=12, expand:=false) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",gap)
	return mount(parent,v,expand)

func line(parent,gap:=12,expand:=false) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation",gap)
	return mount(parent,h,expand)

func card(parent, expand:=true, color:=Color.WHITE, pad:=19) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style:=flat(color,18,EDGE,pad)
	style.shadow_color=Color(0.19,0.11,0.32,0.045)
	style.shadow_size=3
	style.shadow_offset=Vector2(0,2)
	panel.add_theme_stylebox_override("panel",style)
	mount(parent,panel,expand)
	return stack(panel,12,true)

func label(parent,text:String, size:=16, col:=INK, expand:=false) -> Label:
	var l := Label.new()
	l.text=text
	if size>=19:
		l.add_theme_font_override("font",bold)
	l.add_theme_color_override("font_color",col)
	l.add_theme_font_size_override("font_size",size)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return mount(parent,l,expand)

func hint(parent,text:String,col:=MUTED) -> Label:
	var l := label(parent,text,15,col,true)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return l

func button(parent,text:String,fn:Callable,active:=false,expand:=false) -> Button:
	var b := Button.new()
	b.text=text
	b.custom_minimum_size = Vector2(0,40)
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",15)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	style_button(b,"primary" if active else "normal")
	if fn.is_valid(): b.pressed.connect(fn)
	return mount(parent,b,expand)

func style_button(b:Button,variant:String):
	var colors:Array={
		"normal":[Color.WHITE,SOFT,LILAC,INK,EDGE],
		"primary":[VIOLET,Color("5531a9"),Color("46288c"),Color.WHITE,VIOLET],
		"subtle":[Color("f4f1fb"),Color("eae2ff"),LILAC,VIOLET,Color.TRANSPARENT],
		"quiet":[Color.TRANSPARENT,SOFT,LILAC,MUTED,Color.TRANSPARENT],
		"draw":[GOLD,Color("ffda57"),Color("ffc54d"),INK,INK],
		"danger":[Color("fff1f4"),Color("ffdeea"),Color("ffcbda"),DANGER,Color("f4cad7")]
	}[variant]
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var index:=0 if state=="normal" else (1 if state=="hover" else 2)
		var off:bool=state=="disabled"
		var edge:Color=colors[4] if state=="normal" or variant=="draw" else (VIOLET if variant=="normal" else colors[4])
		var sb:=flat(Color("f6f5fa") if off else colors[index],11,Color("ece9f1") if off else edge,12)
		if variant=="draw" and not off:
			sb=inked(colors[index],14,14,0 if index==2 else 3)
		sb.content_margin_top=7
		sb.content_margin_bottom=7
		b.add_theme_stylebox_override(state,sb)
		b.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",Color("948da4") if off else colors[3])
	b.add_theme_color_override("font_focus_color",colors[3])
	var focus:=flat(Color.TRANSPARENT,11,Color("b590fb"))
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)

func edit(parent,value:String,placeholder:String="",width:=120,expand:=true) -> LineEdit:
	var e := LineEdit.new()
	e.text=value
	e.placeholder_text=placeholder
	e.custom_minimum_size=Vector2(width,43)
	e.add_theme_stylebox_override("normal",flat(Color("fcfbff"),11,Color("cfc7de"),12))
	e.add_theme_stylebox_override("focus",inked(Color.TRANSPARENT,11,12,0,2))
	e.add_theme_color_override("font_color",INK)
	e.add_theme_color_override("caret_color",VIOLET)
	e.add_theme_color_override("selection_color",Color("d7caf8"))
	e.add_theme_color_override("font_selected_color",INK)
	e.add_theme_stylebox_override("read_only",flat(Color("f3f1f9"),11,EDGE,12))
	e.add_theme_color_override("font_placeholder_color",Color("8d809f"))
	e.add_theme_color_override("font_uneditable_color",MUTED)
	return mount(parent,e,expand)

func picker(parent,entries:Array,idx:=0,expand:=true) -> Choice:
	var b:=Choice.new()
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",15)
	for item in entries:
		b.add_item(str(item))
	b.select(idx)
	return mount(parent,b,expand)

func spacer(parent):
	var s := Control.new()
	s.size_flags_vertical=Control.SIZE_EXPAND_FILL
	mount(parent,s)

func clear(parent: Node):
	for c in parent.get_children():
		parent.remove_child(c)
		c.queue_free()

func form_row(parent,caption:String,default_value:String="",placeholder:String="") -> LineEdit:
	var h = line(parent)
	label(h,caption,15,MUTED).custom_minimum_size.x=95
	return edit(h,default_value,placeholder)

func check(parent,txt:String) -> CheckBox:
	var c := CheckBox.new()
	c.text=txt
	c.add_theme_color_override("checkbox_checked_color",VIOLET)
	c.add_theme_color_override("checkbox_unchecked_color",INK)
	for state in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color"]:
		c.add_theme_color_override(state,INK)
	c.add_theme_stylebox_override("normal",flat(Color("f6f4fb"),10,Color.TRANSPARENT,9))
	for state in ["pressed","hover","hover_pressed"]:
		c.add_theme_stylebox_override(state,flat(Color("ede6ff"),10,Color.TRANSPARENT,9))
	return mount(parent,c)
