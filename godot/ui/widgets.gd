extends Control
const INK := Color("19283c")
const MUTED := Color("617185")
const ACCENT := Color("11685c")
const DANGER := Color("ab4036")
const NAVY := Color("142337")
const BORDER := Color("dce3e9")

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
	panel.add_theme_stylebox_override("panel",flat(color,14,BORDER,pad))
	mount(parent,panel,expand)
	return stack(panel,12,true)

func label(parent,text:String, size:=16, col:=INK, expand:=false) -> Label:
	var l := Label.new()
	l.text=text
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
	var fg := Color.WHITE if active else INK
	var bg := ACCENT if active else Color("eaf0f5")
	for st in ["normal","hover","pressed","disabled"]:
		var c:Color = {"normal":bg,"hover":bg.lightened(0.13) if active else Color("dbe7ee"),"pressed":bg.darkened(0.12),"disabled":Color("edf0f4")}[st]
		b.add_theme_stylebox_override(st,flat(c,8,Color.TRANSPARENT,11))
		b.add_theme_color_override("font_"+("" if st=="normal" else st+"_")+"color",Color("8993a1") if st=="disabled" else fg)
	b.add_theme_stylebox_override("focus",flat(Color.TRANSPARENT,8,Color("63b6ae")))
	b.pressed.connect(fn)
	return mount(parent,b,expand)

func edit(parent,value:String,placeholder:String="",width:=120,expand:=true) -> LineEdit:
	var e := LineEdit.new()
	e.text=value
	e.placeholder_text=placeholder
	e.custom_minimum_size=Vector2(width,43)
	e.add_theme_stylebox_override("normal",flat(Color("f7f9fa"),8,BORDER,10))
	e.add_theme_stylebox_override("focus",flat(Color.TRANSPARENT,8,ACCENT,10))
	e.add_theme_color_override("font_color",INK)
	e.add_theme_color_override("caret_color",ACCENT)
	e.add_theme_color_override("font_placeholder_color",Color("7f91a0"))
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
		b.add_theme_stylebox_override(st,flat(Color("273b51"),8,Color.TRANSPARENT,10))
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
	for state in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color"]:
		c.add_theme_color_override(state,INK)
	c.add_theme_stylebox_override("normal",flat(Color("edf4f4"),6,Color.TRANSPARENT,6))
	for state in ["pressed","hover","hover_pressed"]:
		c.add_theme_stylebox_override(state,flat(Color("c2e1df"),6,Color.TRANSPARENT,6))
	return mount(parent,c)
