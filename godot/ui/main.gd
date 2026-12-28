extends "res://ui/widgets.gd"
const PublicConfig = preload("res://core/public_config.gd")
const Archive = preload("res://core/archive.gd")
const Core = preload("res://core/lottery.gd")
const Codec = preload("res://core/codec.gd")
const Importer = preload("res://core/importer.gd")
const Stage = preload("res://ui/stage.gd")
const Chimes = preload("res://ui/chimes.gd")
const TicketCamera = preload("res://ui/camera.gd")
const REHEARSAL_SIZE := 1000
const MENU = ["开奖控制","活动配置","报名导入","兑奖核验","大屏与备份"]
const STATUS = {"pending":"待兑奖","redeemed":"已兑奖","invalid":"资格无效","expired":"已弃奖"}
var active
var mode := "setup"
var event_id := ""
var section := 0
var body:VBoxContainer
var note:Label
var nav:VBoxContainer
var scroll:ScrollContainer
var content:VBoxContainer
var screen:Window
var stage:Control
var sound:Chimes
var muted := false
var venue_mix:=false
var audio_offset:=0
var audition:Chimes
var audition_frame:AspectRatioContainer
var palette := 0
var view := {"black":false}
const Portable=preload("res://core/portable.gd")
var data_root:=Portable.root()
var last_directory:=""
var prize := 0
var selected_round := -1
# A negative page means the whole published round. Page 0+ is an optional 10-up view.
var page := -1
var single_mode := false
var winner_index := 0
var auto_left := 0.0
var back_btn:Button
var next_btn:Button
var auto_btn:Button
var winner_pos:Label
var display_index := 0
var dialog
var scanner:LineEdit
var record_filter:="all"
var record_page:=0
var owns_lock := false
var has_pending_action := false
var ui_font: SystemFont
var id_names := {}
var settings := ConfigFile.new()

signal arrange(width:float,height:float)
var rail:PanelContainer
var margin:MarginContainer
var event_label:Label
var section_title:Label
var section_picker:Choice
var lock_badge:Label
var mode_badge:Label
var black_button:Button
var stage_status:Label

func _ready():
	get_window().title="LotteryStudio   /   晚会抽奖工作台"
	get_window().min_size=Vector2i(440,490)
	get_viewport().gui_embed_subwindows=false
	ui_font=DeviceType.make()
	theme=Theme.new()
	theme.default_font=ui_font
	theme.default_font_size=16
	set_up_type()
	var migration:=Portable.prepare(data_root,OS.get_user_data_dir() if OS.has_feature("template") else "")
	if not migration.is_empty():
		wrap_label(self,migration,20,DANGER)
		return
	if not claim_lock():
		label(self,"已有工作台在使用数据目录，或当前目录无法写入。请关闭其他实例后重试。",22,DANGER)
		return
	settings.load(data_root.path_join("settings.cfg"))
	single_mode=settings.get_value("studio","single_mode",false)
	# Reconstruct the activity index after migration, including a manually restored archive.
	for dir in DirAccess.get_directories_at(data_root.path_join("live")) if DirAccess.dir_exists_absolute(data_root.path_join("live")) else []:
		var eid:String = dir.trim_prefix("event_")
		if dir.begins_with("event_") and eid!=Codec.DEMO and Codec.valid_event(eid):
			id_names[eid]=settings.get_value("studio","events",{}).get(eid,eid)
	display_index=clampi(int(settings.get_value("studio","display",1)),0,DisplayServer.get_screen_count()-1)
	venue_mix=settings.get_value("studio","venue_mix",false)
	audio_offset=clampi(int(settings.get_value("studio","audio_offset",0)),-250,250)
	muted=settings.get_value("studio","mute",false)
	palette=clampi(int(settings.get_value("studio","palette",0)),0,2)
	low_motion=settings.get_value("studio","low_motion",false)
	sound=mount(self,Chimes.new())
	setup_screen()
	var base := line(self,0)
	base.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	rail=PanelContainer.new()
	var rail_style:=flat(Color.WHITE,0,EDGE,14)
	rail_style.set_border_width_all(0)
	rail_style.border_width_right=1
	rail.add_theme_stylebox_override("panel",rail_style)
	rail.custom_minimum_size.x=204
	mount(base,rail)
	nav=stack(rail,7,true)
	margin=MarginContainer.new()
	for n in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+n,22)
	mount(base,margin,true)
	content=stack(margin,12,true)
	resized.connect(_layout)
	var previous:String=settings.get_value("studio","last","")
	if id_names.has(previous):
		open_session(previous,"live")
	else:
		_setup_page()

func _setup_page():
	screen.hide()
	auto_left=0
	active=null
	mode="setup"
	event_id=""
	section=1
	view.clear()
	view.merge({"black":true,"mode":"ready"})
	clear(nav)
	clear(content)
	section_picker=null
	var heading:=line(content,10)
	capsule_logo(heading)
	label(heading,"LotteryStudio",21,INK,true)
	label(heading,"正式版   v"+ProjectSettings.get_setting("application/config/version"),14,MUTED)
	if not id_names.is_empty():
		var row:=line(content,10)
		var ids:=id_names.keys()
		var options:=[]
		for id in ids:
			options.append(id_names[id]+"  /  "+id)
		var choice:=picker(row,options)
		choice.name="EventChoice"
		choice.accessibility_name="已有活动"
		button(row,"打开活动",func():open_session(ids[choice.selected],"live",{},1)).name="OpenEvent"
	scroll=mount(content,ScrollContainer.new(),true)
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.follow_focus=true
	body=stack(scroll,16,true)
	note=label(content,"保存活动后，请导出网页配置并发布到领号页。",13,MUTED)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_layout()
	event_form(true)
	button(body,"从备份恢复活动",restore_picker)
	if not Portable.trash_entries(data_root).is_empty():
		_trash_panel()
		body.move_child(body.get_child(-1),0)
		button(body,"导出网页配置",func():choose(true,"*.json ; 网页配置",write_config,"events.json"))

func claim_lock() -> bool:
	var lock:=data_root.path_join("writer")
	if DirAccess.dir_exists_absolute(lock):
		var file := lock+"/pid"
		if not FileAccess.file_exists(file):
			return false
		var pid:=int(FileAccess.get_file_as_string(file))
		if OS.is_process_running(pid):
			return false
		DirAccess.remove_absolute(file)
		if DirAccess.remove_absolute(lock) != OK:
			return false
	if DirAccess.make_dir_absolute(lock)!=OK:
		return false
	var f=FileAccess.open(lock+"/pid",FileAccess.WRITE)
	if f==null:
		return false
	f.store_string(str(OS.get_process_id()))
	f.close()
	owns_lock=true
	return true

func _exit_tree():
	if owns_lock:
		DirAccess.remove_absolute(data_root.path_join("writer/pid"))
		DirAccess.remove_absolute(data_root.path_join("writer"))

func setup_screen():
	screen=Window.new()
	screen.title="LotteryStudio  |  演出"
	screen.visible=false
	screen.size=Vector2i(1280,720)
	# Keep the audience display independent from the control room's UI scale.
	screen.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	screen.content_scale_size=Vector2i.ZERO
	screen.content_scale_factor=1.0
	screen.close_requested.connect(func():screen.hide())
	screen.exclusive=false
	screen.transient=false
	add_child(screen)
	stage=Stage.new()
	stage.view=view
	screen.add_child(stage)
	stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	screen.window_input.connect(func(ev):
		if ev is InputEventKey and ev.pressed and not ev.echo:
			if ev.keycode==KEY_ESCAPE:
				screen.hide()
			elif ev.keycode==KEY_F9:
				toggle_black()
			elif ev.keycode in [KEY_PAGEUP,KEY_PAGEDOWN] and section==0 and not has_pending_action:
				_step_number(1 if ev.keycode==KEY_PAGEDOWN else -1))

func present():
	screen.hide()
	screen.mode=Window.MODE_WINDOWED
	var count:=DisplayServer.get_screen_count()
	display_index=clampi(display_index,0,count-1)
	var area:=DisplayServer.screen_get_usable_rect(display_index)
	screen.size=area.size if display_index!=get_window().current_screen and count>1 else Vector2i(1280,720).min(area.size)
	screen.position=area.position+(area.size-screen.size)/2
	screen.show()
	screen.current_screen=display_index
	if display_index!=get_window().current_screen and count>1:
		screen.mode=Window.MODE_FULLSCREEN
	else:
		screen.grab_focus()
	notify("已打开演出窗口，单屏预览按 Esc 关闭")

func _process(delta):
	if is_instance_valid(audition) and audition.busy() and (muted or view.get("black",false) or low_motion):
		audition.stop_all()
		audition_frame.hide()
	if sound and sound.busy():
		var mode_now:String=view.get("mode","")
		if muted or view.get("black",false) or (sound.pickup.playing and mode_now not in ["charge","result"]):
			sound.stop_all()
		elif sound.revealing() and (mode_now!="result" or view.get("skip",false)):
			sound.stop_all()
	if auto_left>0:
		if has_pending_action or view.black or section!=0 or view.mode!="result" or not single_mode:
			_pause_auto()
		else:
			auto_left-=delta
			if auto_left<=0:
				_step_number(1,true)
	if is_instance_valid(screen) and screen.visible and screen.mode==Window.MODE_FULLSCREEN:
		if DisplayServer.get_screen_count()<=1 or screen.current_screen==get_window().current_screen:
			screen.hide()
			notify("扩展屏已断开，已隐藏演出窗口",true)

func confirm(title:String,msg:String,fn:Callable,accept_text:="确认"):
	if has_pending_action:
		return
	var d:=ConfirmationDialog.new()
	has_pending_action=true
	dialog=d
	d.title=title
	d.dialog_text=msg
	d.dialog_autowrap=true
	d.add_theme_constant_override("buttons_min_width",116)
	d.add_theme_constant_override("buttons_min_height",40)
	d.add_theme_stylebox_override("panel",flat(Color.WHITE,16,EDGE,20))
	d.get_label().add_theme_color_override("font_color",INK)
	for action in [d.get_ok_button(),d.get_cancel_button()]:
		action.add_theme_font_override("font",bold)
		action.add_theme_font_size_override("font_size",15)
		action.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		style_button(action,"primary" if action==d.get_ok_button() else "normal")
		action.button_down.connect(_press.bind(action))
	d.ok_button_text=accept_text
	d.cancel_button_text="取消"
	d.theme=theme
	d.exclusive=true
	add_child(d)
	d.confirmed.connect(func():
		has_pending_action=false
		d.queue_free()
		fn.call())
	d.canceled.connect(func():
		has_pending_action=false
		d.queue_free())
	d.popup_centered(Vector2i(mini(490,int(size.x)-36),190))
	if accept_text!="确认": d.get_cancel_button().grab_focus()

func _file_dialog(save:bool,filter:String,default_file:String,caption:String) -> FileDialog:
	var d := FileDialog.new()
	d.access=FileDialog.ACCESS_FILESYSTEM
	d.file_mode=FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
	d.filters=PackedStringArray([filter])
	d.use_native_dialog=OS.get_name()=="Windows"
	d.title=caption if caption else ("保存文件" if save else "选择文件")
	d.theme=theme
	d.exclusive=true
	add_child(d)
	d.current_dir=last_directory if not last_directory.is_empty() and DirAccess.dir_exists_absolute(last_directory) else OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	d.current_file=default_file
	return d

func choose(save:bool,filter:String,fn:Callable,default_file:="",caption:=""):
	var d:=_file_dialog(save,filter,default_file,caption)
	d.file_selected.connect(func(path):
		last_directory=path.get_base_dir()
		d.queue_free()
		fn.call(path))
	d.canceled.connect(d.queue_free)
	d.popup_centered_ratio(0.72)

func notify(msg:String,bad:=false):
	if is_instance_valid(note):
		note.text=msg
		note.visible=true
		note.tooltip_text=msg
		note.add_theme_color_override("font_color",DANGER if bad else ACCENT)

func play(cue:String):
	if not muted and not view.black:
		sound.cue(cue,view.get("recipients",[]).size(),venue_mix,audio_offset)

func save_settings():
	settings.set_value("studio","single_mode",single_mode)
	settings.set_value("studio","events",id_names)
	settings.set_value("studio","display",display_index)
	settings.set_value("studio","venue_mix",venue_mix)
	settings.set_value("studio","audio_offset",audio_offset)
	settings.set_value("studio","mute",muted)
	settings.set_value("studio","palette",palette)
	settings.set_value("studio","low_motion",low_motion)
	settings.set_value("studio","last",event_id)
	if settings.save(data_root.path_join("settings.cfg"))!=OK:
		notify("偏好保存失败。活动流水独立保存",true)

func storage_path(id:String,kind:String) -> String:
	return data_root.path_join("%s/event_%s"%[kind,id])

func open_session(id:String,kind:String,new_config:Dictionary={},destination:=0):
	if kind not in ["live","rehearsal"] or not Codec.valid_event(id) or id==Codec.DEMO:
		return
	var path:=storage_path(id,kind)
	if kind=="rehearsal":
		path+="_"+str(int(Time.get_unix_time_from_system()*1000000))
	var next = Core.new(path)
	if not next.blocked and next.config.is_empty():
		if kind=="live" and new_config.is_empty():
			next._fail("未找到正式数据，请核对工作目录",true)
		elif not next.setup(new_config):
			next.blocked=true
		elif kind!="live":
			var people:=Codec.demo_people(REHEARSAL_SIZE)
			for p in people:
				var data=Codec.identifiers(id,p.type,p.id)
				p.merge(data,true)
				p.display=p.ticket
			next.lock_pool(people,"synthetic")
	active=next
	event_id=id
	mode=kind
	prize=0
	selected_round=-1
	page=-1
	winner_index=0
	if not active.blocked:
		if active.config.id!=id:
			active._fail("活动目录与实际 ID 不符",true)
		if kind=="live":
			id_names[id]=active.config.name
		if active.unpublished():
			prize=int(active.rounds.back().prize)
		save_settings()
	waiting()
	show_section(destination)
	if active.storage.warning:
		notify(active.storage.warning,true)
	elif active.unpublished():
		notify("此场次有已保存、待揭晓的中奖结果，请继续本轮。")

func waiting():
	view.clear()
	view.merge({"palette":palette,"still":low_motion,"black":false,"mode":"ready","practice":mode!="live","practice_label":mode_label(),"title":Stage.activity_title(active.config),"hint":"扭蛋就绪  ·  敬请期待","footer":"L U C K Y    D R A W"})
	if active.blocked:
		view.black=true
	elif active.unpublished():
		charge()

func _stage_prize(index:int):
	var award=active.config.prizes[index]
	view.title=award.name
	view.item_name=award.get("item_name","")

func charge():
	view.erase("qr")
	view.erase("recipients")
	view.erase("offset")
	view.erase("single")
	view.mode="charge"
	_stage_prize(active.rounds.back().prize)
	view.hint="即将揭晓 %d 位幸运观众"%active.rounds.back().keys_drawn.size()
	view.footer=active.config.name

func _build_navigation():
	var brand:=line(nav,6)
	capsule_logo(brand)
	label(brand,"LotteryStudio",18,INK).add_theme_font_override("font",bold)
	var cap:=label(nav,"    晚会工作台",13,MUTED)
	cap.custom_minimum_size.y=31
	for i in MENU.size():
		nav_button(nav,MENU[i],i,section==i,show_section.bind(i))
	spacer(nav)
	rule(nav)
	var local:=line(nav,8)
	glyph(local,"done",ACCENT,17)
	label(local,"本地运行   v"+ProjectSettings.get_setting("application/config/version"),13,MUTED)

func _usable() -> float:
	return maxf(280,size.x-(rail.custom_minimum_size.x if rail.visible else 0.0)-2*margin.get_theme_constant("margin_left")-15.0)

func responsive(target:Control,fn:Callable):
	arrange.connect(fn)
	target.tree_exiting.connect(func():
		if arrange.is_connected(fn): arrange.disconnect(fn),CONNECT_ONE_SHOT)
	fn.call(_usable(),size.y)

func adaptive(parent,threshold:float,gap:=10) -> BoxContainer:
	var box:=BoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	mount(parent,box,true)
	responsive(box,func(width,_height):box.vertical=width<threshold)
	return box

func _layout():
	if not is_instance_valid(rail) or not is_inside_tree():
		return
	var pixels:=get_window().size
	var zoom:=clampf(minf(pixels.x/1580.0,pixels.y/906.0),1.0,3.25)
	if not is_equal_approx(get_window().content_scale_factor,zoom):
		get_window().content_scale_factor=zoom
	var full:=active!=null and size.x>=1024 and size.y>=565
	rail.visible=full
	rail.custom_minimum_size.x=202 if size.x<1270 else 218
	var pad:=12 if size.x<740 else (18 if size.x<1270 else 25)
	var side:=maxi(pad,roundi((size.x-1680)/2.0))
	for edge in ["left","right"]: margin.add_theme_constant_override("margin_"+edge,side)
	margin.add_theme_constant_override("margin_top",12 if size.y<720 else 20)
	margin.add_theme_constant_override("margin_bottom",7 if size.y<720 else 13)
	content.add_theme_constant_override("separation",9 if size.y<720 else 13)
	if is_instance_valid(section_picker) and section_picker.is_inside_tree():
		section_picker.visible=not full
		section_title.visible=full
		event_label.visible=size.x>=620
		lock_badge.visible=size.x>=780
		section_picker.custom_minimum_size.x=140 if size.x>=570 else 132
		margin.get_parent().queue_sort()
		body.add_theme_constant_override("separation",12 if size.y<720 else 17)
		arrange.emit(_usable(),size.y)

func show_section(index:int):
	if active==null:
		_setup_page()
		return
	auto_left=0
	back_btn=null
	next_btn=null
	auto_btn=null
	winner_pos=null
	var changing:=section!=index
	section=index
	clear(nav)
	clear(content)
	_build_navigation()
	var h:=line(content,9)
	section_title=label(h,MENU[section],25)
	section_title.visible=rail.visible
	section_picker=picker(h,MENU,index,false)
	section_picker.visible=not rail.visible
	section_picker.accessibility_name="切换工作区"
	section_picker.item_selected.connect(show_section)
	event_label=label(h,str(active.config.get("name","未载入")),15,MUTED,true)
	event_label.clip_text=true
	event_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	event_label.tooltip_text=event_label.text
	var space:=Control.new()
	mount(h,space,true)
	event_label.visible=size.x>=620
	event_label.visibility_changed.connect(func():space.visible=not event_label.visible)
	space.visible=not event_label.visible
	mode_badge=badge(h,mode_label(),Color("f1eaff") if mode!="live" else Color("fff1cb"),VIOLET if mode!="live" else Color("8a480d"))
	lock_badge=badge(h,"名单已锁定" if active.locked() else "待导入",Color("def7ed") if active.locked() else Color("fff0e2"),ACCENT if active.locked() else Color("965322"))
	lock_badge.visible=size.x>=780
	var present_btn:=button(h,"打开大屏",present,true)
	present_btn.tooltip_text="在已选择的显示器打开演出窗口"
	black_button=button(h,"恢复画面" if view.black else "大屏黑屏",toggle_black)
	style_button(black_button,"danger" if view.black else "normal")
	black_button.tooltip_text="F9  切换大屏黑屏"
	scroll=mount(content,ScrollContainer.new(),true)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.follow_focus=true
	var inset:=MarginContainer.new()
	for edge in ["top","left","right","bottom"]:
		inset.add_theme_constant_override("margin_"+edge,6 if edge=="bottom" else 3)
	mount(scroll,inset,true)
	body=stack(inset,16,true)
	note=label(content,"已保存到本机   ·   "+event_id+"    /    "+mode_label(),13,MUTED)
	note.clip_text=true
	note.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	note.tooltip_text=note.text
	note.custom_minimum_size.y=22
	_layout()
	if active.blocked:
		notify(active.error,true)
		hint(body,"数据异常，已停止该场次的写入和开奖。"+active.error,DANGER)
		button(body,"打开数据目录",open_data)
		button(body,"返回活动配置",_setup_page)
		return
	match section:
		0: control_room()
		1: events()
		2: imports()
		3:
			if changing:
				record_filter="all"
				record_page=0
			redeem()
		4: devices()
	if changing and not low_motion:
		body.modulate.a=0.4
		body.create_tween().tween_property(body,"modulate:a",1.0,0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func mode_label() -> String:
	return {"live":"正式活动","rehearsal":"彩排模式"}[mode]

func toggle_black():
	if active==null or active.blocked:
		return
	view.black=not view.black
	_pause_auto()
	black_button.text="恢复画面" if view.black else "大屏黑屏"
	style_button(black_button,"danger" if view.black else "normal")
	_stage_badge()
	notify("大屏已黑屏，按 F9 恢复" if view.black else "已恢复演出画面")

func open_data():
	OS.shell_open(data_root)

func _input(ev):
	if owns_lock and not has_pending_action and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode==KEY_F9:
		toggle_black()
		get_viewport().set_input_as_handled()

func _unhandled_key_input(ev):
	if active==null or not owns_lock or not ev.pressed or ev.echo or has_pending_action or active.blocked:
		return
	if section==0 and not get_viewport().gui_get_focus_owner() is LineEdit:
		if view.mode=="result" and single_mode and ev.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			_step_number(1 if ev.keycode==KEY_PAGEDOWN else -1)
			get_viewport().set_input_as_handled()
		if ev.keycode==KEY_F6 and view.mode=="result":
			view.skip=true
		if ev.keycode==KEY_F5 and view.mode=="result":
			display_round(selected_round,page)
		if ev.keycode==KEY_SPACE and active.unpublished():
			reveal()

func _metrics():
	var grid:=GridContainer.new()
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",9)
	mount(body,grid,true)
	var redeemed:=0
	for win in active.winners.values():
		if win.state=="redeemed": redeemed+=1
	var counts:=[]
	var icons:=[]
	for a in [["入池人数",active.pool.size(),"users","e6efff","4667ac"],["剩余候选",active.eligible_count(),"pool","e0f8ef","147459"],["已抽轮次",active.rounds.size(),"cup","fff0d3","a56217"],["已兑奖",redeemed,"ticket","f4e8fc","9057b8"]]:
		var metric:=line(card(grid,true,Color.WHITE,12),9,true)
		var tile:=PanelContainer.new()
		tile.add_theme_stylebox_override("panel",flat(Color(a[3]),12,Color.TRANSPARENT,8))
		tile.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		mount(metric,tile)
		glyph(tile,a[2],Color(a[4]),20)
		icons.append(tile)
		label(metric,a[0],14,MUTED,true)
		counts.append(label(metric,str(a[1]),24))
	responsive(grid,func(width,height):
		grid.columns=2 if width<630 else 4
		var display_icons:bool=(width/grid.columns)>203 and height>=690
		for i in counts.size():
			grid.get_child(i).visible=i<2 or grid.columns==4 or height>=605
		for tile in icons: tile.visible=display_icons
		for number in counts:
			number.add_theme_font_size_override("font_size",21 if width/grid.columns<195 else 25)
		grid.add_theme_constant_override("h_separation",8 if width<770 else 13))

func _stage_badge():
	if not is_instance_valid(stage_status): return
	var names:={"ready":"待机","join":"领号"}
	var status:String=names.get(view.mode,"待机")
	if view.mode=="charge":
		status="第 %02d 轮 · 等待揭晓"%active.rounds.size()
	elif view.mode=="result":
		status="第 %02d 轮 · 中奖名单"%(selected_round+1)
	stage_status.text="已黑屏" if view.black else status
	stage_status.add_theme_color_override("font_color",DANGER if view.black else ACCENT)

func _preview(parent:BoxContainer):
	var panel:=card(parent,true,Color.WHITE,13)
	var top:=line(panel,8)
	glyph(top,"display",VIOLET,20)
	label(top,"大屏预览",16,INK,true).add_theme_font_override("font",bold)
	stage_status=badge(top,"待机",Color("e5f8ef"),ACCENT,13)
	_stage_badge()
	var bezel:=card(panel,true,Color.WHITE,3)
	bezel.get_parent().add_theme_stylebox_override("panel",flat(Color("faf8ff"),8,Color("e2dcec"),3))
	var frame:=AspectRatioContainer.new()
	frame.ratio=16.0/9
	frame.stretch_mode=AspectRatioContainer.STRETCH_FIT
	frame.custom_minimum_size.y=230
	mount(bezel,frame,true)
	var preview:=Stage.new()
	preview.view=view
	frame.add_child(preview)
	var fit:=func():
		var limit:=maxf(212,size.y-315)
		if parent.vertical: limit=clampf(size.y*0.38,200,390)
		frame.custom_minimum_size.y=floorf(minf(frame.size.x*9/16,limit))
	frame.resized.connect(fit)
	var cues:=flow(panel,7)
	cues.name="StageCues"
	var standby:=button(cues,"待机",func():waiting();show_section(0))
	var join:=button(cues,"领号",show_join)
	join.name="ShowClaim"
	join.tooltip_text="在大屏展示本场领号网页的二维码"
	var spring:=mount(cues,Control.new(),true) as Control
	spring.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var replay:=button(cues,"重播",func():display_round(selected_round,page))
	replay.disabled=view.mode!="result"
	replay.tooltip_text="F5  重播本页，保持原结果"
	var skip:=button(cues,"跳过动画",func():view.skip=true)
	skip.disabled=view.mode!="result"
	skip.tooltip_text="F6  直接显示本页中奖名单"
	if view.mode=="join": style_button(join,"subtle")
	if view.mode=="ready": style_button(standby,"subtle")
	var cue_icons:=[]
	for pair in [[standby,"display"],[join,"join"],[replay,"replay"],[skip,"next"]]:
		var action:Button=pair[0]
		cue_icons.append(action_icon(action,pair[1],action.get_theme_color("font_color"),20))
	var paged:bool=view.mode=="result" and not single_mode and active.rounds[selected_round].keys_drawn.size()>10
	if paged:
		var pages:=ceili(active.rounds[selected_round].keys_drawn.size()/10.0)
		var caption:="分页查看" if page<0 else "下一页  %d/%d"%[page+1,pages]
		style_button(button(cues,caption,func():display_round(selected_round,(page+1)%pages,true)),"subtle")
		if page>=0: button(cues,"整轮",func():display_round(selected_round,-1,true))
	var help:=hint(panel,"F5  重播      F6  跳过动画      F9  大屏黑屏")
	help.add_theme_font_size_override("font_size",13)
	panel.get_parent().size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	responsive(panel,func(width,height):
		help.visible=width>=810 and height>=765
		panel.add_theme_constant_override("separation",9 if height<740 else 12)
		var room:float=width if parent.vertical else width-clampf(width*0.30,282,385)-16
		var available:=room-35
		for icon in cue_icons: icon.visible=available>=(550 if paged else 428)
		spring.visible=available>=(436 if paged else 317)
		for b in cues.get_children():
			if b==spring: continue
			b.add_theme_font_size_override("font_size",14 if width<980 else 15)
			b.custom_minimum_size.y=36
		fit.call())

func _count_field(parent:VBoxContainer,max_n:int):
	var count_title:=line(parent)
	label(count_title,"本轮抽取人数",15,INK,true)
	label(count_title,"最多 %d 人"%max_n,13,MUTED)
	var stepper:=line(parent,7)
	var minus:=button(stepper,"",Callable())
	var count:=edit(stepper,str(mini(max_n,int(active.config.prizes[prize].batch))),"人数",70)
	count.name="Count"
	count.alignment=HORIZONTAL_ALIGNMENT_CENTER
	count.add_theme_font_override("font",bold)
	count.add_theme_font_size_override("font_size",19)
	count.accessibility_name="抽取人数"
	var plus:=button(stepper,"",Callable())
	for b in [minus,plus]:
		style_button(b,"subtle")
		b.custom_minimum_size=Vector2(44,44)
		b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		b.draw.connect(func():
			Glyph.paint(b,"plus" if b==plus else "minus",b.size*0.5,21,Color("aea7bb") if b.disabled else VIOLET))
	minus.accessibility_name="减少一人"
	plus.accessibility_name="增加一人"
	minus.tooltip_text="减少一人"
	plus.tooltip_text="增加一人"
	var tip:=hint(parent,"")
	tip.add_theme_font_size_override("font_size",14)
	var go:=button(parent,"抽取并保存",func():request_draw(count.text))
	go.name="Draw"
	go.custom_minimum_size.y=50
	go.add_theme_font_size_override("font_size",18)
	style_button(go,"primary")
	action_arrow(go)
	var update:=func(_value:String=""):
		var valid:=count.text.length()<=3 and count.text.is_valid_int() and int(count.text)>0 and int(count.text)<=max_n
		go.disabled=not valid
		minus.disabled=max_n<=0 or int(count.text)<=1
		plus.disabled=max_n<=0 or int(count.text)>=max_n
		tip.add_theme_color_override("font_color",MUTED if valid else DANGER)
		tip.text="确认保存后，由主持人手动揭晓。" if valid else ("请填写 1 至 %d 的整数。"%max_n if max_n>0 else "没有可抽名额，请检查奖项或名单。")
	var step:=func(delta:int):
		count.text=str(clampi(int(count.text)+delta,1,max_n))
		update.call()
	minus.pressed.connect(step.bind(-1))
	plus.pressed.connect(step.bind(1))
	count.text_changed.connect(update)
	update.call()

func control_room():
	_metrics()
	var row:=adaptive(body,765,16)
	_preview(row)
	var ops:=card(row,false,Color.WHITE,18)
	ops.get_parent().size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	responsive(ops,func(width,height):
		# Put the live controls first on narrow screens. Reveal the preview after a draw.
		row.move_child(ops.get_parent(),0 if row.vertical and view.mode!="result" else 1)
		ops.get_parent().custom_minimum_size.x=0 if row.vertical else clampf(width*0.30,282,385)
		ops.add_theme_constant_override("separation",6 if height<555 else (9 if height<735 else 13)))
	_presentation_switch(ops)
	rule(ops)
	var op_title:=line(ops)
	label(op_title,"下轮开奖" if view.mode=="result" and not active.unpublished() else "本轮开奖",20,INK,true)
	badge(op_title,"待揭晓" if active.unpublished() else "第 %02d 轮"%(active.rounds.size()+1),Color("fff0d0") if active.unpublished() else SOFT,Color("8b5610") if active.unpublished() else VIOLET)
	rule(ops)
	label(ops,"选择奖项",15)
	var names:=[]
	for p in active.config.prizes:
		names.append(Core.prize_label(p))
	var pick:=picker(ops,names,prize)
	pick.name="PrizeChoice"
	pick.accessibility_name="选择奖项"
	pick.disabled=active.unpublished()
	pick.item_selected.connect(func(i):prize=i;show_section(0))
	var left_slots:int=active.slots(prize)
	var total:int=active.config.prizes[prize].total
	var quota:=line(ops)
	label(quota,"剩余名额",14,MUTED,true)
	label(quota,"%d / %d"%[left_slots,total],15,VIOLET).add_theme_font_override("font",bold)
	if not active.locked():
		hint(ops,"导入报名表，检查异常记录后锁定名单。")
		button(ops,"导入报名数据",show_section.bind(2),true)
	elif active.unpublished():
		var n:int=active.rounds.back().keys_drawn.size()
		wrap_label(ops,"已抽取 %d 人"%n,24)
		hint(ops,"结果已保存。主持人准备好后即可公布。",ACCENT)
		var reveal_btn:=button(ops,"揭晓本轮名单",reveal)
		style_button(reveal_btn,"primary")
		action_arrow(reveal_btn)
		reveal_btn.custom_minimum_size.y=52
		reveal_btn.add_theme_font_size_override("font_size",18)
		hint(ops,"快捷键   空格")
		if view.mode=="result":
			hint(ops,"当前正在回看往期结果。")
	else:
		_count_field(ops,mini(100,mini(left_slots,active.eligible_count())))
		if active.rounds.size():
			style_button(button(ops,"查看最近一轮",func():display_round(active.rounds.size()-1,-1,true)),"subtle")

func _presentation_switch(ops):
	label(ops,"名单展示",15,MUTED)
	var modes:=line(ops,6)
	var all:=button(modes,"全部展示",Callable(),not single_mode,true)
	var one:=button(modes,"逐个展示",Callable(),single_mode,true)
	all.name="AllNumbers"
	one.name="OneNumber"
	for b in [all,one]:
		b.toggle_mode=true
		b.button_pressed=(b==one)==single_mode
		b.pressed.connect(func():
			_set_single(b==one)
			if is_instance_valid(all) and all.is_inside_tree():
				all.set_pressed_no_signal(not single_mode)
				one.set_pressed_no_signal(single_mode)
				style_button(all,"primary" if not single_mode else "normal")
				style_button(one,"primary" if single_mode else "normal"))
	if view.mode!="result" or not single_mode: return
	var pos:=line(ops,5)
	back_btn=button(pos,"上一位",_step_number.bind(-1))
	winner_pos=label(pos,"",15,INK,true)
	winner_pos.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	next_btn=button(pos,"下一位",_step_number.bind(1))
	back_btn.tooltip_text="Page Up"
	next_btn.tooltip_text="Page Down"
	auto_btn=button(ops,"自动播放",_toggle_auto)
	style_button(auto_btn,"subtle")
	auto_btn.tooltip_text="每 3 秒展示下一位，最后一位自动停止"
	_update_position()

func _set_single(value:bool):
	if single_mode==value and not (not value and page>=0): return
	single_mode=value
	save_settings()
	if view.mode=="result":
		winner_index=0
		display_round(selected_round,-1,true)

func _update_position():
	if not is_instance_valid(winner_pos): return
	winner_pos.text="%d / %d"%[winner_index+1,view.total]
	back_btn.disabled=view.black or winner_index<=0
	next_btn.disabled=view.black or winner_index+1>=view.total
	auto_btn.disabled=next_btn.disabled
	auto_btn.text="暂停播放" if auto_left>0 else "自动播放"

func _pause_auto():
	auto_left=0
	_update_position()

func _toggle_auto():
	if not single_mode or view.mode!="result" or view.black or winner_index+1>=view.total: return
	var wait:=0.0 if view.skip else maxf(0,Stage.Timing.SINGLE_SETTLED-(Time.get_ticks_msec()*0.001-view.t))
	auto_left=0.0 if auto_left>0 else 3.0+wait
	_update_position()

func _step_number(delta:int,automatic:=false):
	if view.mode!="result" or not single_mode or view.black: return
	winner_index=clampi(winner_index+delta,0,view.total-1)
	view.skip=true
	view.item_t=Time.get_ticks_msec()*0.001
	_public_winners()
	auto_left=3.0 if automatic and winner_index+1<view.total else 0.0
	_update_position()

func _public_winners():
	# Never pass pool records, full IDs or redemption QR payloads to either stage.
	view.erase("qr")
	var keys:Array=active.rounds[selected_round].keys_drawn
	var first:=winner_index if single_mode else maxi(0,page)*10
	var count:=1 if single_mode else (keys.size() if page<0 else 10)
	var list:=[]
	for k in keys.slice(first,first+count):
		if active.winners[k].state in ["invalid","expired"]:
			list.append({})
			continue
		var person:Dictionary=active.pool[k]
		list.append({"name":person.name,"tail":person.id.right(4),"ticket":person.display})
	view.recipients=list
	view.single=single_mode
	view.offset=first
	view.total=keys.size()

func request_draw(text:String):
	if text.length()>3 or not text.is_valid_int() or int(text)<1 or int(text)>mini(100,mini(active.eligible_count(),active.slots(prize))):
		notify("人数须为正整数，不得超过 100、奖项剩余名额或候选人数",true)
		return
	if view.black:
		notify("大屏处于黑屏，请先恢复画面",true)
		return
	var n:=int(text)
	var title:String=Core.prize_label(active.config.prizes[prize])
	title+=" · 第 %02d 轮"%(active.rounds.size()+1)
	confirm("确认抽取  /  "+mode_label(),"%s\n从 %d 人中抽取 %d 人。保存后不能重抽。"%[title,active.eligible_count(),n],func():
		if active.draw(prize,n):
			checkpoint()
			charge()
			play("start")
			show_section(0)
		else:
			notify(active.error,true))

func reveal():
	if view.black:
		notify("大屏处于黑屏，请先恢复画面",true)
		return
	if active.publish():
		checkpoint()
		display_round(active.rounds.size()-1,-1)
	else:
		notify(active.error,true)

func display_round(index:int,at:int,skip:=false):
	if index<0 or index>=active.rounds.size() or not active.rounds[index].published:
		return
	var r=active.rounds[index]
	if selected_round!=index or view.mode!="result": winner_index=0
	selected_round=index
	page=-1 if single_mode else clampi(at,-1,ceili(r.keys_drawn.size()/10.0)-1)
	_public_winners()
	view.mode="result"
	_stage_prize(r.prize)
	view.erase("item_t")
	view.t=Time.get_ticks_msec()*0.001
	view.skip=skip or low_motion
	if not view.skip and not muted and not view.black:
		view.t+=maxi(0,-audio_offset)*.001
	view.hint="请凭截图及本人校园卡兑奖" if mode=="live" else ""
	view.footer="" if page<0 else "第 %d / %d 页"%[page+1,ceili(r.keys_drawn.size()/10.0)]
	if not skip:
		if low_motion:
			play("win")
		else:
			play("reveal")
	show_section(0)

func _claim_qr(url:String) -> Texture2D:
	var issue:=Core.claim_issue(url)
	if issue:
		notify(issue,true)
		return null
	var data:=url.to_utf8_buffer()
	var exe:=TicketCamera.helper_path()
	var output:=[]
	if FileAccess.file_exists(exe) and OS.execute(exe,["--form-qr",Marshalls.raw_to_base64(data)],output,false,false)==0:
		var result:="".join(output).strip_edges()
		if result.begins_with("PNG "):
			var img:=Image.new()
			if img.load_png_from_buffer(Marshalls.base64_to_raw(result.substr(4)))==OK:
				return ImageTexture.create_from_image(img)
		if result=="ERROR LENGTH":
			notify("领号链接过长，请缩短网址后重试。",true)
			return null
		if result=="ERROR URL":
			notify("请在「活动配置」中检查领号链接。",true)
			return null
	notify("无法生成二维码，请检查程序目录中的 camera 文件夹是否完整且为当前版本。",true)
	return null

func show_join():
	var qr:=_claim_qr(active.config.get("claim_url",""))
	if qr==null: return
	view.erase("recipients")
	view.mode="join"
	view.qr=qr
	view.erase("item_name")
	view.title="请扫码领号\n参与活动抽奖"
	view.hint=""
	view.footer=""
	show_section(0)

func events():
	var panel:=card(body)
	label(panel,"切换活动",19)
	var switcher:=adaptive(panel,790)
	var ids := []
	var names := []
	for id in id_names:
		ids.append(id)
		names.append(id_names[id]+"  /  "+id)
	var select:=picker(switcher,names,maxi(0,ids.find(event_id)))
	select.name="EventChoice"
	select.accessibility_name="活动名称"
	var row:=flow(switcher,9,false)
	responsive(row,func(_w,_h):
		row.custom_minimum_size.x=0 if switcher.vertical else (396 if mode=="live" else 177))
	button(row,"打开活动",func():
		var id=ids[select.selected]
		open_session(id,"live",{},1)).name="OpenEvent"
	button(row,"创建活动",func():event_form(true),true)
	if mode=="live":
		button(row,"独立彩排",func():open_session(event_id,"rehearsal",active.config))
		button(row,"导出网页配置",func():choose(true,"*.json ; 网页配置",write_config,"events.json"))
	hint(panel,"选择后点击「打开活动」切换。独立彩排使用 %d 名虚拟参与者。"%REHEARSAL_SIZE)
	if mode=="live" and not active.locked():
		event_form(false)
	else:
		var summary:=card(body)
		wrap_label(summary,active.config.name,21)
		wrap_label(summary,active.config.start+"  —  "+active.config.end,16,MUTED)
		for p in active.config.prizes:
			wrap_label(summary,"%s    /    %d 个名额    /    每轮 %d 人"%[Core.prize_label(p),p.total,p.batch])
		var claim:=_claim_field(summary,active.config)
		var actions:=flow(summary)
		button(actions,"保存领号链接",func():
			if not active.set_claim_url(claim.text.strip_edges()):
				notify(active.error,true)
				return
			claim.text=active.config.claim_url
			notify("已保存，点击「领号」更新大屏。" if mode=="live" else "仅本次彩排生效，点击「领号」更新大屏。")).name="SaveClaim"
		if not id_names.is_empty() and mode!="live":
			button(summary,"导出全部正式活动配置",func():choose(true,"*.json ; 网页配置",write_config,"events.json"))
	if mode=="live":
		_delete_panel(select,ids)
		_trash_panel()

# Only the opened live event is eligible. An uncommitted dropdown choice is never a target.
func _delete_panel(select:Choice,ids:Array):
	var target:=event_id
	var model=active
	var zone:=card(body,true,Color("fffafb"),16)
	var header:=adaptive(zone,610)
	var caption:=wrap_label(header,"当前活动   "+active.config.name+"   /   "+target,16)
	var start:=button(header,"删除活动",Callable())
	start.name="DeleteEvent"
	style_button(start,"danger")
	var guard:=stack(zone,10,true)
	guard.hide()
	rule(guard)
	wrap_label(guard,"移入回收站后，活动将从本机列表和后续导出的网页配置中移除。名单、开奖记录和核销记录可一并恢复。",15,INK)
	var redeemed:=0
	for winner in model.winners.values():
		if winner.state=="redeemed": redeemed+=1
	wrap_label(guard,"名单 %d 人    ·    已抽 %d 轮    ·    已兑奖 %d 人"%[model.pool.size(),model.rounds.size(),redeemed],16,DANGER)
	if model.unpublished():
		hint(guard,"本场有待揭晓的结果。恢复活动后才能继续揭晓。",DANGER)
	hint(guard,"删除会关闭本场大屏。已发布的网页需重新导出并发布配置，问卷需另行关闭。")
	var ack:=check(guard,"我已核对锁定名单和开奖状态")
	ack.name="DeleteAcknowledge"
	ack.visible=model.locked()
	wrap_label(guard,"请输入完整活动 ID 确认删除（区分大小写）",15,INK)
	wrap_label(guard,target,18,DANGER)
	var typed:=edit(guard,"","输入上方活动 ID")
	typed.name="DeleteID"
	typed.accessibility_name="确认删除的活动 ID"
	var row:=flow(guard)
	var cancel:=button(row,"取消",Callable())
	cancel.name="CancelDelete"
	var submit:=button(row,"确认移入回收站",Callable())
	submit.name="ConfirmDelete"
	style_button(submit,"danger")
	submit.disabled=true
	var matches_selection:=func():
		return select.selected>=0 and select.selected<ids.size() and ids[select.selected]==target
	var allowed:=func():
		return guard.is_visible_in_tree() and matches_selection.call() and typed.text==target and (not model.locked() or ack.button_pressed)
	var close:=func():
		guard.hide()
		typed.clear()
		ack.set_pressed_no_signal(false)
		submit.disabled=true
		start.show()
	start.pressed.connect(func():
		if not matches_selection.call(): return
		start.hide()
		guard.show()
		typed.grab_focus()
		_reveal_actions(submit))
	cancel.pressed.connect(func():
		close.call()
		start.grab_focus())
	select.item_selected.connect(func(_index):
		close.call()
		start.disabled=not matches_selection.call()
		caption.text="请先打开选中的活动，再执行删除。" if start.disabled else "当前活动   "+model.config.name+"   /   "+target)
	typed.text_changed.connect(func(_value):submit.disabled=not allowed.call())
	ack.toggled.connect(func(_checked):submit.disabled=not allowed.call())
	submit.pressed.connect(func():
		if allowed.call(): _trash_current(target,model))

func _trash_current(target:String,model):
	if not owns_lock or has_pending_action or section!=1 or mode!="live" or model!=active or event_id!=target:
		return
	if active.blocked or active.config.id!=target or active.storage.folder!=storage_path(target,"live"):
		return
	var entry:="event_%s.%d"%[target,int(Time.get_unix_time_from_system()*1000000)]
	if not Portable.move_event(data_root,target,entry,false):
		notify("未能移入回收站。请检查活动目录是否被占用或缺少写入权限。",true)
		return
	settings.set_value("trash",entry,active.config.name)
	id_names.erase(target)
	_setup_page()
	notify("已移入回收站，可在本页恢复。请重新导出并发布网页配置。")
	save_settings()

func _trash_panel():
	var entries:=Portable.trash_entries(data_root)
	if entries.is_empty(): return
	var panel:=card(body,true,Color("f9f7ff"),16)
	var heading:=line(panel,8)
	label(heading,"回收站  ·  %d"%entries.size(),18,INK,true)
	var toggle:=button(heading,"查看已删除活动",Callable())
	toggle.name="ShowTrash"
	style_button(toggle,"subtle")
	var details:=stack(panel,10,true)
	details.hide()
	hint(details,"仅保存在本机。恢复时保留原活动 ID，不会覆盖同名 ID 的活动。")
	var options:=[]
	for entry in entries:
		var id:=Portable.trash_id(entry)
		var stamp:=int(entry.get_extension())/1000000+28800
		var date:=Time.get_datetime_string_from_unix_time(stamp,true).left(16)
		options.append("%s   /   %s   ·   %s"%[settings.get_value("trash",entry,"已删除活动"),id,date])
	var choice:=picker(details,options)
	choice.name="TrashChoice"
	choice.accessibility_name="选择要恢复的活动"
	var info:=wrap_label(details,options[0],15,INK)
	choice.item_selected.connect(func(i):info.text=options[i])
	var row:=flow(details)
	var restore:=button(row,"恢复活动",func():
		if choice.is_inside_tree() and choice.selected>=0: _restore_event(entries[choice.selected]))
	restore.name="RestoreEvent"
	button(row,"打开数据目录",open_data)
	toggle.pressed.connect(func():
		details.visible=not details.visible
		toggle.text="收起回收站" if details.visible else "查看已删除活动"
		if details.visible:
			choice.grab_focus()
			_reveal_actions(restore))

# The scroll range is updated after the newly expanded controls are laid out.
func _reveal_actions(action:Control):
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(action) and action.is_visible_in_tree() and scroll.is_ancestor_of(action):
		scroll.ensure_control_visible(action)

func _restore_event(entry:String):
	if not owns_lock or has_pending_action or section!=1: return
	var id:=Portable.trash_id(entry)
	if id.is_empty(): return
	if id_names.has(id) or DirAccess.dir_exists_absolute(storage_path(id,"live")):
		notify("活动 ID 已存在，未覆盖任何数据。请先核对当前活动。",true)
		return
	if not Portable.move_event(data_root,id,entry,true):
		notify("恢复失败。请检查目录或写入权限，回收站记录已保留。",true)
		return
	id_names[id]=settings.get_value("trash",entry,id)
	if settings.has_section_key("trash",entry): settings.erase_section_key("trash",entry)
	show_section(1)
	notify("已恢复 "+id+"，可从活动列表打开。")
	save_settings()



func _form_section(parent,number:String,title:String) -> VBoxContainer:
	var group:=card(parent,true,Color.WHITE,16)
	group.add_theme_constant_override("separation",10)
	var head:=line(group,9)
	badge(head,number,SOFT,VIOLET,14)
	label(head,title,19)
	rule(group)
	return group

func _field_group(parent,title:String,status:String) -> VBoxContainer:
	var group:=stack(parent,5,true)
	var header:=line(group,8)
	label(header,title,15,INK)
	match status:
		"必填": badge(header,status,Color("ffeaf1"),DANGER,12)
		"选填": badge(header,status,Color("f1f0f6"),MUTED,12)
		_: badge(header,status,SOFT,VIOLET,12)
	return group

func _form_input(parent,title:String,status:String,value:String,placeholder:String="",help:String="") -> LineEdit:
	var group:=_field_group(parent,title,status)
	var entry:=edit(group,value,placeholder)
	entry.accessibility_name=title+"，"+status
	if help!="":
		wrap_label(group,help,13,MUTED)
		entry.tooltip_text=help
	return entry

func _claim_field(panel:Control,cfg:Dictionary) -> LineEdit:
	var field:=_form_input(panel,"领号链接","选填",cfg.get("claim_url",""),"https://…  已发布的领号网页","用于大屏二维码，可在网页发布后补填。")
	field.name="ClaimUrl"
	return field

func _form_error(control:Control,message:String):
	notify(message,true)
	var group:=control.get_parent()
	var warning:=group.get_node_or_null("FieldWarning") as Label
	if not warning:
		warning=wrap_label(group,message,14,DANGER)
		warning.name="FieldWarning"
		group.move_child(warning,control.get_index()+1)
		var dismiss:=func():
			warning.hide()
			if note.text==warning.text: note.text=""
		if control is LineEdit:
			control.text_changed.connect(func(_value):dismiss.call())
		elif control is TextEdit:
			control.text_changed.connect(dismiss)
	warning.text=message
	warning.show()
	control.grab_focus()
	_reveal_actions(group)

func event_form(fresh:bool):
	if fresh:
		clear(body)
		scroll.scroll_vertical=0
	var cfg:Dictionary=Core.event_template() if fresh else active.config.duplicate(true)
	var today:=Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system())+28800)
	if fresh:
		cfg.id="GALA-"+today.replace("-","")+"-"+str(Time.get_unix_time_from_system()).left(10).right(5)
		cfg.name=""
		cfg.start=today+" 17:00:00"
		cfg.end=today+" 20:00:00"
	var heading:=flow(body,10)
	label(heading,"创建正式活动" if fresh else "编辑当前活动",20)
	if not fresh:
		var current_id:=badge(heading,event_id,SOFT,VIOLET)
		current_id.tooltip_text=event_id
		current_id.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		current_id.custom_minimum_size.x=clampf(current_id.get_minimum_size().x+event_id.length()*9,130,270)
	var top:=adaptive(body,850,14)
	var basic:=_form_section(top,"01","活动信息")
	var title_row:=_field_group(basic,"活动名称","必填")
	var namebox:=TextEdit.new()
	namebox.name="EventTitle"
	namebox.accessibility_name="活动名称，按 Enter 设置票根换行"
	muted_box(namebox)
	namebox.wrap_mode=TextEdit.LINE_WRAPPING_NONE
	namebox.custom_minimum_size.y=96
	namebox.add_theme_color_override("font_placeholder_color",MUTED)
	namebox.placeholder_text="例如  校园迎新晚会"
	namebox.text=cfg.get("ticket_title",cfg.name)
	mount(title_row,namebox,true)
	wrap_label(title_row,"按 Enter 换行，最多 3 行、共 36 字。票根保留原分行，大屏将第 2、3 行合为一行。",13,MUTED)
	var idbox:=_form_input(basic,"活动 ID","自动生成" if fresh else "只读",cfg.id,"","可修改，保存后固定。支持 3–48 位大写字母、数字、横线和下划线。" if fresh else "用于识别本场凭证，保存后不可更改。")
	idbox.editable=fresh
	var registration:=_form_section(top,"02","报名与问卷")
	var times:=adaptive(registration,510,10)
	var start:=_form_input(times,"报名开始","必填",cfg.start)
	var end:=_form_input(times,"报名截止","必填",cfg.end)
	wrap_label(registration,"北京时间，格式为 YYYY-MM-DD HH:MM:SS。",13,MUTED)
	var url:=_form_input(registration,"问卷链接","必填",cfg.form_url,"https://…  参与者提交凭证的问卷地址")
	url.name="FormUrl"
	wrap_label(url.get_parent(),"填写收集凭证的问卷分享链接，领号网页地址请填在第 04 区。",13,MUTED)
	var field:=_form_input(registration,"飞书题名","选填",cfg.get("feishu_field","抽奖凭证"),"抽奖凭证","与表单题名保持一致。留空默认使用「抽奖凭证」。")
	field.name="FeishuField"
	var update_field:=func(value:String):
		field.get_parent().visible=Codec.matches(value.strip_edges(),"(?i)^https://([a-z0-9-]+[.])*feishu[.]cn/share/base/form/[a-z0-9_-]+/?([?#].*)?$")
	url.text_changed.connect(update_field)
	update_field.call(url.text)
	var bottom:=adaptive(body,850,14)
	var awards:=_form_section(bottom,"03","奖项设置")
	var prize_group:=_field_group(awards,"奖项列表","必填")
	wrap_label(prize_group,"每行一个奖项，用竖线分隔。",13,MUTED)
	var box:=TextEdit.new()
	box.name="PrizeLines"
	box.accessibility_name="奖项名称、总名额必填，每轮人数和奖品名称选填"
	muted_box(box)
	box.custom_minimum_size.y=140
	for p in cfg.prizes:
		box.text+=Core.prize_line(p)+"\n"
	mount(prize_group,box,true)
	wrap_label(prize_group,"奖项名称 | 总名额 | 每轮人数 | 奖品名称",14,VIOLET)
	wrap_label(prize_group,"前两项必填。每轮人数默认 10 人，奖品名称可省略。",13,MUTED)
	var extras:=_form_section(bottom,"04","领号与票根")
	var claim:=_claim_field(extras,cfg)
	var banner:=_form_input(extras,"票根横幅","选填",cfg.get("banner_url",""),"https://…  图片直链","建议 1600 × 900，需允许跨域读取。留空使用默认插画。")
	var datebox:=_form_input(extras,"活动日期","选填",cfg.get("event_date",""),"YYYY-MM-DD","印在票根右下角，留空使用领票日期。")
	var row:=flow(body)
	button(row,"保存活动",func():
		cfg.id=idbox.text.strip_edges().to_upper()
		var lines:=PackedStringArray()
		for raw in namebox.text.replace("\r","\n").split("\n",false):
			var part:=raw.strip_edges()
			if not part.is_empty():
				lines.append(part)
		if lines.size()>3:
			_form_error(namebox,"活动名称最多 3 行，请减少换行。")
			return
		cfg.name="".join(lines)
		cfg.erase("ticket_title")
		if lines.size()>1:
			cfg.ticket_title="\n".join(lines)
		cfg.claim_url=claim.text.strip_edges()
		cfg.form_url=url.text.strip_edges()
		cfg.erase("wjx_activity")
		cfg.feishu_field=field.text.strip_edges() if field.get_parent().visible else ""
		cfg.banner_url=banner.text.strip_edges()
		cfg.event_date=datebox.text.strip_edges()
		cfg.start=Codec.time_text(start.text)
		cfg.end=Codec.time_text(end.text)
		if cfg.name.is_empty() or cfg.name.length()>36:
			_form_error(namebox,"请输入 1–36 字的活动名称。")
			return
		if not Codec.valid_event(cfg.id):
			_form_error(idbox,"请检查活动 ID，首位必须为字母或数字。")
			return
		if cfg.start.is_empty() or cfg.end.is_empty() or cfg.start>=cfg.end:
			_form_error(start if cfg.start.is_empty() else end,"请检查报名时间，截止时间须晚于开始时间。")
			return
		if not Codec.matches(cfg.form_url,"^https://[^ /?#]+/[^ ]*$"):
			_form_error(url,"请填写完整的 HTTPS 问卷链接。")
			return
		cfg.erase("min_year")
		cfg.erase("max_year")
		cfg.prizes=[]
		for raw in box.text.split("\n",false):
			if raw.strip_edges().is_empty():
				continue
			var award:=Core.parse_prize(raw)
			if award.is_empty():
				_form_error(box,"请检查奖项格式  ·  "+raw)
				return
			cfg.prizes.append(award)
		var problem:=Core.check_config(cfg)
		if problem:
			var target:Control=box
			if problem.contains("活动日期"): target=datebox
			elif problem.contains("领号"): target=claim
			elif problem.contains("横幅"): target=banner
			elif problem.contains("飞书"): target=field
			_form_error(target,problem)
		elif fresh:
			if cfg.id==Codec.DEMO or DirAccess.dir_exists_absolute(storage_path(cfg.id,"live")):
				_form_error(idbox,"活动 ID 已占用，请更换")
				return
			open_session(cfg.id,"live",cfg,1)
		elif active.setup(cfg):
			id_names[event_id]=cfg.name
			save_settings()
			waiting()
			show_section(1)
		else:
			notify(active.error,true),true)
	if active!=null: button(row,"取消",show_section.bind(1))

func write_config(path:String):
	var list:=[]
	for id in id_names:
		var db=Core.new(storage_path(id,"live"))
		if db.blocked or db.config.is_empty():
			notify("无法读取 "+id+"，未导出",true)
			return
		list.append(PublicConfig.export_event(db.config,db.locked()))
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:
		notify("保存失败",true)
		return
	var text:=JSON.stringify({"v":1,"events":list},"  ")
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(path)!=text:
		notify("导出校验失败",true)
		return
	notify("已导出 %d 场活动，请发布至 web/config/events.json"%list.size())

func imports():
	var box:=card(body)
	label(box,"单字段问卷   /   Excel / CSV",21)
	if active.locked():
		hint(box,"当前名单已经锁定，共 %d 人。已抽中的学工号不会进入后续抽奖池。"%active.pool.size())
		hint(box,"名单指纹  "+active.fingerprint)
		button(box,"前往开奖控制",show_section.bind(0),true)
		return
	hint(box,"请先关闭问卷并导出 XLSX 或 CSV。观众只填写凭证，提交时间使用平台自带列。若没有时间列，无法校验报名截止时间。")
	button(box,"选择 Excel 或 CSV 文件",func():choose(false,"*.xlsx,*.csv ; Excel / CSV",inspect_file),true)

func inspect_file(path:String,sheet:=0):
	var data=Importer.new()
	var err:String=data.load_file(path,sheet)
	if err and data.sheets.size()<=1:
		notify(err,true)
		return
	clear(body)
	var box:=card(body)
	wrap_label(box,path.get_file(),20)
	if data.sheets.size()>1:
		label(box,"选择工作表")
		var tabs:=picker(box,data.sheets,sheet)
		tabs.item_selected.connect(func(i):inspect_file(path,i))
		if err:
			hint(box,err,DANGER)
			button(box,"重新选择文件",show_section.bind(section))
			return
	elif data.sheets.is_empty():
		hint(box,"文件编码  "+data.encoding)
	var names:=[]
	var cred:=-1
	var when:=-1
	for col in data.headers:
		if col.contains("凭证") or col.to_lower()=="credential":
			cred=names.size()
		if col.strip_edges() in ["提交时间","提交答卷时间","提交日期"] or col.to_lower()=="submitted_at" or (when<0 and (col.strip_edges() in ["创建时间","创建日期","答题结束时间"] or (col.contains("提交") and col.contains("时间")))):
			when=names.size()
		names.append(col)
	var h:=adaptive(box,720)
	var first:=line(h,10,true)
	var second:=line(h,10,true)
	label(first,"凭证列").custom_minimum_size.x=86
	var a:=picker(first,names,cred)
	a.accessibility_name="凭证列"
	label(second,"提交时间列").custom_minimum_size.x=86
	var b:=picker(second,names,when)
	b.accessibility_name="提交时间列"
	var day_box:=card(body)
	var day_note:=label(day_box,"",14,MUTED)
	day_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var day_check:=check(day_box,"已核实，允许仅按日期校验这些记录")
	var preview:=stack(body)
	var report:=func():
		clear(preview)
		var r:Dictionary=data.process(active.config,a.selected,b.selected,day_check.button_pressed)
		day_box.visible=r.partial_days>0
		day_note.text="%d 条只有日期，无法核实具体报名时段。默认排除，建议导出含时分秒的文件。"%r.partial_days
		var panel:=card(preview)
		if r.fatal:
			hint(panel,r.fatal,DANGER)
			return
		var stats:=flow(panel,8)
		badge(stats,"共 %d 条"%r.total,SOFT,VIOLET,15)
		badge(stats,"有效 %d 人"%r.people.size(),Color("def7ed"),ACCENT,15)
		badge(stats,"排除 %d 条"%r.rejected.size(),Color("fff0e2"),Color("965322"),15)
		hint(panel,"合并重复 %d 条，姓名冲突 %d 组，短号冲突 %d 次。姓名冲突整组排除，短号冲突附加票面识别码。"%[r.duplicates,r.conflicts,r.collisions])
		if r.rejected.size():
			var issues:=TextEdit.new()
			issues.editable=false
			muted_box(issues)
			issues.custom_minimum_size.y=105
			var lines:=PackedStringArray()
			for issue in r.rejected:
				lines.append("第 %d 条（含表头）    %s"%issue)
			issues.text="\n".join(lines)
			mount(panel,issues,true)
			button(panel,"导出排除明细（不含个人信息）",func():
				choose(true,"*.csv ; 排除明细",func(path):
					if PublicConfig.export_issues(path,r.rejected):
						notify("排除明细已导出")
					else:
						notify("导出失败",true),event_id+"-issues.csv"))
		hint(panel,"有效记录预览（前 5 条）")
		for p in r.people.slice(0,5):
			wrap_label(panel,"%s     %s     %s"%[p.display,p.name,p.id],14)
		button(panel,"确认并锁定 %d 人"%r.people.size(),func():
			confirm("锁定后不可更改","仅纳入 %d 人，排除 %d 条。\n如有异常请先核对来源，必要时更正后重新导入。"%[r.people.size(),r.rejected.size()],func():
				if active.lock_pool(r.people,r.source,r.rejected.size()):
					checkpoint()
					show_section(0)
				else:
					notify(active.error,true)),true).disabled=r.people.is_empty()
	day_check.toggled.connect(func(_on):report.call())
	for selector in [a,b]:
		selector.item_selected.connect(func(_i):
			day_check.set_pressed_no_signal(false)
			report.call())
	button(h,"重新选文件",show_section.bind(2))
	report.call()

const ROUNDS_PER_PAGE:=6
const CLAIM_COLORS:={
	"pending":[Color("fff2d8"),Color("914807")],
	"redeemed":[Color("def7ed"),ACCENT],
	"invalid":[Color("ffebf1"),DANGER],
	"expired":[Color("f0edf6"),Color("605475")]
}

func history(parent:Control,open_ticket:Callable):
	clear(parent)
	var panel:=card(parent)
	var row:=adaptive(panel,370)
	label(row,"中奖记录",20,INK,true)
	button(row,"导出已公布名单 CSV",func():
		choose(true,"*.csv ; 中奖报表",func(path):
			if active.export_csv(path):
				notify("已导出，含身份信息，请限制访问")
			else:
				notify("保存失败",true),event_id+"-winners.csv")).tooltip_text="导出全部已公布记录，不受下方筛选影响"
	var counts:={"all":0,"pending":0,"redeemed":0,"invalid":0,"expired":0}
	var rounds:=[]
	for i in range(active.rounds.size()-1,-1,-1):
		var r=active.rounds[i]
		if not r.published:
			wrap_label(panel,"第 %02d 轮   %s   ·   %d 人待揭晓"%[i+1,Core.prize_label(active.config.prizes[r.prize]),r.keys_drawn.size()],15,VIOLET)
			continue
		var keys:=[]
		for k in r.keys_drawn:
			var state:String=active.winners[k].state
			counts.all+=1
			counts[state]+=1
			if record_filter=="all" or state==record_filter: keys.append(k)
		if not keys.is_empty(): rounds.append([i,keys])
	var tabs:=flow(panel,8)
	for state in counts:
		if state in ["invalid","expired"] and counts[state]==0: continue
		var caption:String=STATUS.get(state,"全部")
		var tab:=button(tabs,"%s   %d"%[caption,counts[state]],_filter_history.bind(parent,open_ticket,state,0),state==record_filter)
		tab.name="Filter_"+state
		tab.accessibility_name=tab.text+("，已选择" if state==record_filter else "")
	if rounds.is_empty():
		hint(panel,"暂无已公布的中奖记录。" if record_filter=="all" else "暂无「"+STATUS[record_filter]+"」记录。")
		return
	hint(panel,"点击号码查看核验详情。大屏回看始终展示该轮完整名单。")
	var pages:=ceili(float(rounds.size())/ROUNDS_PER_PAGE)
	record_page=clampi(record_page,0,pages-1)
	if pages>1:
		var pager:=line(panel,9)
		button(pager,"上一页",_filter_history.bind(parent,open_ticket,record_filter,record_page-1)).disabled=record_page==0
		label(pager,"%d / %d"%[record_page+1,pages],15,MUTED)
		button(pager,"下一页",_filter_history.bind(parent,open_ticket,record_filter,record_page+1)).disabled=record_page+1==pages
	for entry in rounds.slice(record_page*ROUNDS_PER_PAGE,(record_page+1)*ROUNDS_PER_PAGE):
		var index:int=entry[0]
		var round_data=active.rounds[index]
		rule(panel)
		var h:=adaptive(panel,712)
		var title:String=Core.prize_label(active.config.prizes[round_data.prize])
		var total:int=round_data.keys_drawn.size()
		var count_text:="%d 人"%total if record_filter=="all" else "%s %d / %d 人"%[STATUS[record_filter],entry[1].size(),total]
		wrap_label(h,"第 %02d 轮   %s   ·   %s"%[index+1,title,count_text],17,INK)
		label(h,round_data.ts.replace("T"," ").trim_suffix("Z")+" UTC",14,MUTED)
		button(h,"大屏回看",display_round.bind(index,-1,true))
		var tickets:=flow(panel,8)
		for key in entry[1]:
			var state:String=active.winners[key].state
			var ticket:=button(tickets,active.pool[key].display+"   "+STATUS[state],open_ticket.bind(key))
			ticket.name="Ticket_"+state+"_"+str(tickets.get_child_count())
			ticket.tooltip_text="查看核验详情"
			ticket.custom_minimum_size.x=177
			var colors:Array=CLAIM_COLORS[state]
			for style in ["normal","hover","pressed"]:
				var background:=ticket.get_theme_stylebox(style) as StyleBoxFlat
				background.bg_color=colors[0]
				background.border_color=Color.TRANSPARENT if style=="normal" else colors[1]
				ticket.add_theme_color_override("font_"+("" if style=="normal" else style+"_")+"color",colors[1])
			ticket.add_theme_color_override("font_focus_color",colors[1])

func _filter_history(parent:Control,open_ticket:Callable,state:String,at:int):
	record_filter=state
	record_page=at
	history(parent,open_ticket)
	parent.find_child("Filter_"+state,true,false).grab_focus()

func redeem():
	var inputs:=adaptive(body,960,16)
	var box:=card(inputs)
	var heading:=line(box)
	label(heading,"摄像头扫码",20,INK,true)
	var camera:=TicketCamera.new()
	camera.name="ClaimCamera"
	box.add_child(camera)
	camera.setup(self,event_id)
	var manual:=card(inputs)
	label(manual,"手动查询",20)
	var row:=line(manual,8)
	scanner=edit(row,"","抽奖号 / 学工号 / 姓名 / LS1 码")
	scanner.max_length=160
	hint(manual,"查询全部已公布记录。核对截图和本人校园卡后再发奖。")
	var results:=stack(body)
	results.name="ClaimDetails"
	results.hide()
	var records:=stack(body)
	var jump:=button(heading,"查看中奖记录",func():
		scroll.scroll_vertical+=roundi(records.global_position.y-scroll.global_position.y))
	jump.name="ShowRecords"
	style_button(jump,"subtle")
	responsive(jump,func(width,height):jump.visible=width<960 or height<620)
	var default_note:=note.text
	var reset:=func():
		clear(results)
		results.hide()
		note.text=default_note
		note.tooltip_text=default_note
		note.add_theme_color_override("font_color",MUTED)
	var open_ticket:=func(k:String):
		if not active.rounds[active.winners[k].round-1].published: return
		camera.stop()
		reset.call()
		scanner.text=active.pool[k].display
		redeem_card(results,k)
		results.show()
		_reveal_actions(results.get_child(0))
	history(records,open_ticket)
	var search:=func(scanned:String=""):
		camera.stop()
		reset.call()
		results.show()
		var keys=active.find(scanned if not scanned.is_empty() else scanner.text)
		if not scanned.is_empty() and keys.size()==1:
			scanner.text=active.pool[keys[0]].display
		scanner.select_all()
		if keys.is_empty():
			hint(card(results),"本场已公布记录中未找到匹配项，请核对场次与号码。",DANGER)
		elif keys.size()>15:
			hint(card(results),"匹配记录较多，请使用学工号或抽奖号查询。",DANGER)
		elif keys.size()==1:
			redeem_card(results,keys[0])
		else:
			var choices:=card(results)
			hint(choices,"匹配到多条记录，请先核对号码与学工号，再选择一人。")
			for key in keys:
				var person=active.pool[key]
				var match_row:=line(choices)
				wrap_label(match_row,"%s   ·   %s   ·   %s"%[person.display,person.name,person.id])
				button(match_row,"查看",open_ticket.bind(key))
		_reveal_actions(results.get_child(0))
	button(row,"查询",search,true)
	button(row,"清空",func():
		camera.stop()
		scanner.clear()
		reset.call()
		scanner.grab_focus())
	scanner.text_submitted.connect(func(_s):search.call())
	scanner.text_changed.connect(func(_s):
		camera.stop()
		reset.call())
	camera.starting.connect(func():
		scanner.clear()
		reset.call())
	camera.ticket.connect(func(value:String):search.call(value))
	scanner.grab_focus()

func redeem_card(parent,k:String):
	var w=active.winners[k]
	var p=active.pool[k]
	var box:=card(parent)
	var row:=line(box)
	wrap_label(row,p.display+"    /    "+Core.prize_label(active.config.prizes[w.prize]),22,INK)
	var colors:Array=CLAIM_COLORS[w.state]
	badge(row,STATUS[w.state],colors[0],colors[1],16).name="ClaimState"
	wrap_label(box,"%s    ·    学工号 %s"%[p.name,p.id],19)
	if w.state!="pending":
		if w.state=="redeemed": hint(box,"此号码已完成兑奖，请勿重复发奖。",ACCENT)
		hint(box,"处理时间  "+w.changed.replace("T"," ").trim_suffix("Z")+" UTC    "+w.reason)
		return
	rule(box)
	_claim_actions(stack(box,12,true),k)

# Rebuild this area on each mode change so a previous check or input cannot carry over.
func _claim_actions(area:VBoxContainer,k:String):
	clear(area)
	var normal:=adaptive(area,545)
	var verified:=check(normal," 已核对截图、校园卡、姓名和学工号")
	verified.name="VerifyClaim"
	var issue:=button(normal,"确认兑奖",func():
		if verified.is_visible_in_tree() and verified.button_pressed:
			_confirm_claim(k,"redeemed","已核验截图及本人校园卡",verified),true)
	issue.name="IssuePrize"
	issue.disabled=true
	verified.toggled.connect(func(on):issue.disabled=not on)
	rule(area)
	var other:=flow(area,8)
	label(other,"不发奖",15,MUTED)
	var waive:=button(other,"登记弃奖",_exception_form.bind(area,k,"expired"))
	waive.name="WaivePrize"
	var invalid:=button(other,"标记资格无效",_exception_form.bind(area,k,"invalid"))
	invalid.name="InvalidatePrize"

func _exception_form(area:VBoxContainer,k:String,state:String):
	if has_pending_action or not area.is_visible_in_tree() or state not in ["expired","invalid"]: return
	clear(area)
	var waived:=state=="expired"
	var title:="登记弃奖" if waived else "标记资格无效"
	var heading:=line(area,10)
	badge(heading,title,Color("ffebf1"),DANGER,16)
	wrap_label(heading,"不发放奖品，名额可补抽。",15)
	var reason:=edit(area,"","必填，请说明弃奖原因" if waived else "必填，请说明资格无效的原因")
	reason.name="ExceptionReason"
	reason.accessibility_name=title+"原因（必填）"
	reason.keep_editing_on_text_submit=true
	var controls:=flow(area)
	var cancel:=button(controls,"取消",func():
		_claim_actions(area,k)
		area.find_child("WaivePrize" if waived else "InvalidatePrize",true,false).grab_focus())
	cancel.name="CancelException"
	var submit:=button(controls,"确认弃奖" if waived else "确认资格无效",func():
		if reason.is_visible_in_tree() and not reason.text.strip_edges().is_empty():
			_confirm_claim(k,state,reason.text.strip_edges(),reason))
	submit.name="SubmitException"
	style_button(submit,"danger")
	submit.disabled=true
	reason.text_changed.connect(func(value):submit.disabled=value.strip_edges().is_empty())
	reason.grab_focus()
	_reveal_actions(submit)

func _confirm_claim(k:String,state:String,reason:String,origin:Control):
	if has_pending_action or not origin.is_visible_in_tree(): return
	var model=active
	var person=model.pool[k]
	var award:String=Core.prize_label(model.config.prizes[model.winners[k].prize])
	var action:String={"redeemed":"确认发奖","expired":"确认弃奖","invalid":"确认资格无效"}[state]
	var summary:="%s  ·  %s  ·  %s\n%s"%[person.display,person.name,person.id,award]
	if state=="redeemed":
		summary+="\n已核对本人信息，确认发放奖品？"
	else:
		summary+="\n原因："+reason.left(80)+("…" if reason.length()>80 else "")
		summary+="\n不发奖。该名额可补抽，此人不再入池。"
	confirm(action+"  /  "+person.display,summary,func():
		if active!=model or not is_instance_valid(origin) or not origin.is_visible_in_tree(): return
		if state=="redeemed":
			if not (origin as CheckBox).button_pressed: return
		elif (origin as LineEdit).text.strip_edges()!=reason: return
		commit_status(k,state,reason),action)

func commit_status(k:String,state:String,reason:String):
	if active.change_status(k,state,reason):
		play("ok")
		if state!="redeemed" and view.mode=="result":
			waiting()
		show_section(3)
		notify(active.pool[k].display+"  ·  "+STATUS[state]+"，已保存")
	else:
		notify(active.error,true)

func devices():
	var box:=card(body)
	label(box,"演出窗口",21)
	var h:=adaptive(box,748)
	var screens:=[]
	for i in DisplayServer.get_screen_count():
		screens.append("显示器 %d    %s"%[i+1,str(DisplayServer.screen_get_size(i))])
	var monitors:=picker(h,screens,display_index)
	monitors.item_selected.connect(func(i):display_index=i;save_settings())
	monitors.accessibility_name="演出显示器"
	var windows:=flow(h,9,false)
	responsive(windows,func(_w,_h):windows.custom_minimum_size.x=0 if h.vertical else 230)
	button(windows,"显示演出窗口",present,true)
	button(windows,"隐藏窗口",screen.hide)
	hint(box,"请使用扩展桌面，避免将工作台和核验信息投到大屏。异屏全屏显示，同屏以独立窗口预览。揭晓时大屏将公开姓名、学工号后四位及幸运号码。")
	var opts:=adaptive(box,635)
	var palette_row:=line(opts,10,true)
	label(palette_row,"舞台配色",15,MUTED)
	var options:=line(opts,9)
	var colors:=picker(palette_row,["草莓粉","晴空蓝","薄荷绿"],palette)
	colors.accessibility_name="舞台配色"
	colors.item_selected.connect(func(i):palette=i;view.palette=i;save_settings())
	var reduced:=check(options," 精简动效")
	reduced.button_pressed=low_motion
	reduced.toggled.connect(func(on):
		low_motion=on
		view.still=on
		if on and view.mode=="result":
			view.skip=true
		save_settings())
	var silence:=check(options," 关闭音效")
	silence.name="MuteAudio"
	silence.button_pressed=muted
	silence.toggled.connect(func(on):muted=on;sound.stop_all();save_settings())
	_audio_controls()
	var files:=card(body)
	label(files,"本机数据与校验",21)
	var location:=wrap_label(files,"数据目录    "+("程序目录 / data" if OS.has_feature("template") else data_root),14,MUTED)
	location.tooltip_text=data_root
	hint(files,"关闭程序后复制整个 data 文件夹，即可带走活动、中奖记录和设置。")
	hint(files,"已提交 %d 次操作。开奖前请确认报名数据、名额及演出窗口。备份含姓名和学工号，请保存在受控位置。"%active.storage.revision)
	var buttons:=flow(files)
	button(buttons,"打开数据目录",open_data)
	button(buttons,"从备份恢复活动",restore_picker)
	button(buttons,"导出活动备份",func():choose(true,"*.zip ; 活动存档",backup,event_id+"-backup.zip"),true)
	button(buttons,"重新校验记录",func():
		var checkdb=Core.new(active.storage.folder)
		if checkdb.blocked or checkdb.storage.digest!=active.storage.digest:
			active._fail("记录校验未通过，停止操作并检查存档",true)
			view.black=true
			show_section(4)
		else:
			notify(checkdb.storage.warning if checkdb.storage.warning else "当前活动记录完整"))
	if active.locked():
		hint(files,"名单 SHA-256   "+active.fingerprint)

func checkpoint():
	if mode!="live": return
	var dir:=data_root.path_join("backups").path_join(event_id)
	var path:=dir.path_join("%08d-%s.zip"%[active.storage.revision,active.storage.digest.left(12)])
	if DirAccess.make_dir_recursive_absolute(dir)!=OK or not Archive.save(active,path):
		call_deferred("notify","本次操作已保存，但自动备份失败。请检查磁盘并手动导出。",true)

func backup(path:String):
	if Archive.save(active,path):
		notify("已导出并校验，请妥善保管含个人信息的备份")
	else:
		notify("备份失败，请使用新文件名并检查存档与磁盘空间",true)

func restore_picker():
	choose(false,"*.zip ; 活动存档",preview_backup)

func preview_backup(path:String):
	var info:=Archive.inspect(path,data_root)
	if not info:
		notify("备份校验失败或为演练数据，未恢复",true)
		return
	if id_names.has(info.id) or DirAccess.dir_exists_absolute(storage_path(info.id,"live")):
		notify("同 ID 活动已存在，禁止覆盖。请在空工作目录恢复。",true)
		return
	var msg:="%s  /  %s\n%d 人 · %d 轮 · 记录 %d\n"%[info.name,info.id,info.people,info.rounds,info.revision]
	if info.pending: msg+="末轮已抽取，尚未揭晓。\n"
	if info.legacy: msg+="旧版备份无清单，请核对记录数。\n"
	if info.warning: msg+=info.warning+"\n"
	confirm("从可信备份恢复正式活动",msg+"请确认这是最新备份，避免遗漏后续兑奖记录。",func():
		if Archive.inspect(path,data_root,info.digest).is_empty():
			notify("文件已变化、目标已存在或无法写入，未恢复",true)
			return
		open_session(info.id,"live",{},1),"确认恢复")

# Private, synthetic stage. Never publish a test draw or replace the projector view.
func _audio_controls():
	var box:=card(body)
	label(box,"开奖音效与校准",20)
	var opts:=flow(box,10)
	var pa:=check(opts," 现场扩声")
	pa.name="VenueMix"
	pa.button_pressed=venue_mix
	pa.toggled.connect(func(on):venue_mix=on;save_settings())
	var offset:=label(opts,"",15,INK)
	offset.custom_minimum_size.x=136
	var slider:=HSlider.new()
	slider.custom_minimum_size=Vector2(184,36)
	slider.add_theme_stylebox_override("slider",flat(LILAC,4,Color.TRANSPARENT,3))
	for style in ["grabber_area","grabber_area_highlight"]:
		slider.add_theme_stylebox_override(style,flat(VIOLET,4,Color.TRANSPARENT,3))
	var knob:=Image.create(40,40,false,Image.FORMAT_RGBA8)
	for y in 40:
		for x in 40:
			var d:=Vector2(x-19.5,y-19.5).length()
			knob.set_pixel(x,y,Color(Color.WHITE if d<12. else VIOLET,1.-smoothstep(18.,20.,d)))
	knob.resize(20,20,Image.INTERPOLATE_LANCZOS)
	var thumb:=ImageTexture.create_from_image(knob)
	slider.add_theme_icon_override("grabber",thumb)
	slider.add_theme_icon_override("grabber_highlight",thumb)
	slider.name="AudioOffset"
	slider.min_value=-250
	slider.max_value=250
	slider.step=10
	slider.value=audio_offset
	slider.accessibility_name="开奖声音偏移（毫秒）"
	mount(opts,slider)
	var describe:=func():
		offset.text="声音同步" if audio_offset==0 else "声音%s %d ms"%[("提前" if audio_offset<0 else "延后"),absi(audio_offset)]
	describe.call()
	slider.value_changed.connect(func(v):audio_offset=int(v);describe.call();save_settings())
	button(opts,"归零",func():slider.value=0)
	hint(box,"现场扩声会减少低频和混响。声音比画面早时向右调，声音晚时向左调。下次揭晓或试播时生效。")
	var actions:=flow(box)
	hint(box,"模拟名单仅在工作台显示，声音通过当前音响播放。")
	var frame:=AspectRatioContainer.new()
	frame.name="AuditionFrame"
	frame.ratio=16./9.
	frame.stretch_mode=AspectRatioContainer.STRETCH_FIT
	frame.custom_minimum_size.y=246
	mount(box,frame)
	frame.hide()
	var preview:=Stage.new()
	frame.add_child(preview)
	audition=mount(box,Chimes.new())
	audition_frame=frame
	audition.finished.connect(frame.hide)
	var demo:={"mode":"result","skip":false,"practice":false,"title":"音画校准","hint":"","footer":"","item_name":"模拟开奖","single":false,"total":10,"offset":0,"recipients":[],"still":false}
	for i in 10:
		demo.recipients.append({"name":"嘉宾 %02d"%(i+1),"tail":str(1000+i),"ticket":"A%04d"%(i+1)})
	var halt:=func():
		audition.stop_all()
		frame.hide()
	button(actions,"试播开奖",func():
		if muted or view.black or low_motion or sound.busy() or view.get("mode","")=="charge":
			notify("请在非开奖时试播，并关闭静音、黑屏和精简动效。",true)
			return
		demo.t=Time.get_ticks_msec()*.001+maxi(0,-audio_offset)*.001
		demo.palette=palette
		preview.view=demo
		frame.show()
		audition.cue("reveal",10,venue_mix,audio_offset),true)
	button(actions,"停止试播",halt)
