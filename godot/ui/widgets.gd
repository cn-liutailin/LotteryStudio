extends Control
const INK := Color("392560")
const MUTED := Color("695982")
const ACCENT := Color("146356")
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

func nav_button(parent,caption:String,index:int,current:bool,action:Callable):
	var b:=button(parent,"",action)
	b.custom_minimum_size.y=51
	var content:=line(b,11)
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	content.offset_left=10
	content.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var tag:=chip(content,"%02d"%(index+1),[SKY,MINT,PINK,GOLD,LILAC,SKY][index],13)
	tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var title:=label(content,caption,16,INK)
	title.add_theme_font_override("font",bold)
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for state in ["normal","hover","pressed"]:
		var bg:Color=MINT if current else (PAPER if state=="normal" else Color("f2eafe"))
		b.add_theme_stylebox_override(state,inked(bg,18,0,3 if current else 0) if current or state!="normal" else flat(bg,18))
	return b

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
	panel.add_theme_stylebox_override("panel",inked(color,20,pad,3))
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
	b.custom_minimum_size = Vector2(0,42)
	b.add_theme_font_override("font",bold)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var bg:Color=GOLD if active else PAPER
	for st in ["normal","hover","pressed","disabled"]:
		var col:Color={"normal":bg,"hover":PINK if active else MINT,"pressed":SKY,"disabled":Color("eee9f4")}[st]
		var sb:=inked(col,19,10,0 if st in ["disabled","pressed"] else 3)
		sb.content_margin_top=7
		sb.content_margin_bottom=7
		if st=="disabled":
			sb.border_color=Color("c9bdd8")
		if st=="pressed":
			sb.content_margin_top+=2
			sb.content_margin_bottom-=2
		b.add_theme_stylebox_override(st,sb)
		b.add_theme_color_override("font_"+("" if st=="normal" else st+"_")+"color",Color("8d809d") if st=="disabled" else INK)
	b.add_theme_color_override("font_focus_color",INK)
	b.add_theme_color_override("font_hover_pressed_color",INK)
	b.add_theme_stylebox_override("focus",flat(Color.TRANSPARENT,19,Color("9570c2")))
	b.pressed.connect(fn)
	return mount(parent,b,expand)

func edit(parent,value:String,placeholder:String="",width:=120,expand:=true) -> LineEdit:
	var e := LineEdit.new()
	e.text=value
	e.placeholder_text=placeholder
	e.custom_minimum_size=Vector2(width,43)
	e.add_theme_stylebox_override("normal",inked(Color("fcfaff"),13,10,0))
	e.add_theme_stylebox_override("focus",inked(Color("f0fff9"),13,10,0,3))
	e.add_theme_color_override("font_color",INK)
	e.add_theme_color_override("caret_color",ACCENT)
	e.add_theme_color_override("font_placeholder_color",Color("8d809f"))
	e.add_theme_color_override("font_uneditable_color",MUTED)
	return mount(parent,e,expand)

func picker(parent,entries:Array,idx:=0,expand:=true) -> OptionButton:
	var b := OptionButton.new()
	b.custom_minimum_size=Vector2(136,42)
	b.fit_to_longest_item=false
	b.clip_text=true
	for item in entries:
		b.add_item(str(item))
	for st in ["normal","hover","pressed","disabled"]:
		b.add_theme_stylebox_override(st,inked(MINT if st in ["pressed","hover"] else Color("f1ecff"),13,10,2))
		b.add_theme_color_override("font_"+("" if st=="normal" else st+"_")+"color",MUTED if st=="disabled" else INK)
	b.add_theme_color_override("font_focus_color",INK)
	b.add_theme_color_override("font_hover_pressed_color",INK)
	b.add_theme_color_override("arrow",INK)
	b.add_theme_color_override("arrow_hover",INK)
	b.add_theme_constant_override("modulate_arrow",1)
	b.add_theme_font_override("font",bold)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if idx>=0 and idx<entries.size():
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
	c.add_theme_color_override("checkbox_checked_color",INK)
	c.add_theme_color_override("checkbox_unchecked_color",INK)
	for state in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color"]:
		c.add_theme_color_override(state,INK)
	c.add_theme_stylebox_override("normal",flat(Color("f2eaff"),6,Color.TRANSPARENT,6))
	for state in ["pressed","hover","hover_pressed"]:
		c.add_theme_stylebox_override(state,flat(MINT,6,Color.TRANSPARENT,6))
	return mount(parent,c)
