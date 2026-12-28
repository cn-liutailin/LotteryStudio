extends SceneTree
## Interactive layout tests. Run with a real renderer and an empty temporary Windows profile.
var count:=0
var failures:=0
var main
var surface:=SubViewport.new()

func _initialize():
	run.call_deferred()

func check(ok:bool,what:String):
	count+=1
	if not ok:
		failures+=1
		printerr("FAIL ",root.size," ",what)

func settle():
	for i in 7: await process_frame

func key(code:Key):
	for down in [true,false]:
		var k:=InputEventKey.new()
		k.keycode=code
		k.pressed=down
		surface.push_input(k,true)

func click(at:Vector2,expected:Control=null):
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	surface.push_input(motion,true)
	var hovered:=surface.gui_get_hovered_control()
	check(hovered!=null and (hovered==expected if expected else not hovered is Button),"pointer hit target at "+str(at)+" got "+str(hovered))
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=at
		event.global_position=at
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		surface.push_input(event,true)
		if down and expected:
			check(surface.gui_get_focus_owner()==expected,"press routes focus to "+expected.name)

func in_bounds(c:Control) -> bool:
	var r:=c.get_global_rect()
	return r.position.x>=-1 and r.end.x<=main.size.x+1

func fit(name:String):
	var ok:bool=in_bounds(main.scroll) and in_bounds(main.black_button) and not main.scroll.get_h_scroll_bar().visible
	for el in main.body.find_children("*","Control",true,false):
		if (el is BaseButton or el is LineEdit or el is TextEdit) and el.is_visible_in_tree() and not in_bounds(el):
			printerr("crop ",el.get_class()," ",el.get_global_rect())
			ok=false
	check(ok,name+" fits")

func menu_fits(c):
	var r:Rect2=c.sheet.get_global_rect()
	return r.position.x>=9 and r.position.y>=9 and r.end.x<main.size.x and r.end.y<main.size.y and not c.scroller.get_h_scroll_bar().visible

func find_claim(node_name:String):
	return main.body.find_child(node_name,true,false)

func run():
	var base:=OS.get_environment("LOTTERY_TEST").replace("\\","/").to_lower()
	if base.is_empty() or not OS.get_user_data_dir().replace("\\","/").to_lower().begins_with(base+"/") or FileAccess.file_exists("user://settings.cfg") or DisplayServer.get_name()=="headless":
		printerr("Use a graphical renderer with fresh APPDATA and LOTTERY_TEST pointing to the same directory.")
		quit(1)
		return
	main=load("res://ui/main.tscn").instantiate()
	# Route test input independently of Windows foreground focus and the actual pointer.
	surface.size=root.size
	surface.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(surface)
	root.size_changed.connect(func(): surface.size=Vector2i(root.get_visible_rect().size))
	surface.add_child(main)
	check(main.active==null and not main.rail.visible,"clean start")
	var form=main.body.find_child("FormUrl",true,false)
	var question=main.body.find_child("FeishuField",true,false)
	check(not question.is_visible_in_tree(),"question hidden for empty form")
	form.text="https://my.feishu.cn/share/base/form/sample"
	form.text_changed.emit(form.text)
	check(question.is_visible_in_tree(),"question visible for Feishu")
	var initial_save=main.body.find_children("*","Button",true,false).filter(func(b):return b.text=="保存活动")[0]
	initial_save.pressed.emit()
	await settle()
	check(main.body.find_child("EventTitle",true,false).has_focus(),"missing title receives focus")
	check(not main.scroll.get_h_scroll_bar().visible and in_bounds(form),"create activity fits")
	check(main.body.find_child("FieldWarning",true,false).is_visible_in_tree(),"inline validation")
	main.body.find_child("EventTitle",true,false).insert_text_at_caret("春季校园音乐节")
	await settle()
	check(not main.body.find_child("FieldWarning",true,false).visible,"inline error clears on input")
	if OS.get_environment("LS_IMAGES")!="":
		surface.get_texture().get_image().save_png(OS.get_environment("LS_IMAGES").path_join("setup.png"))
	var initial:=event_template()
	initial.id="TRIAL-000"
	initial.prizes[0].item_name="无线降噪耳机"
	main.open_session(initial.id,"rehearsal",initial)
	surface.notify_mouse_entered()
	main.muted=true
	await settle()
	var cues=main.body.find_child("StageCues",true,false)
	var actions=cues.get_children().filter(func(c):return c is Button).map(func(c):return c.text)
	check(actions==["待机","领号","重播","跳过动画"],"claim without image import on preview toolbar")
	var one=main.body.find_child("OneNumber",true,false)
	click(one.get_global_rect().get_center(),one)
	await settle()
	check(main.single_mode and one.button_pressed,"single choice selected")
	check(main.active.draw(0,10),"draw 10 in fixed schedule")
	main.charge()
	main.reveal()
	main.view.skip=true
	await settle()
	check(main.view.recipients.size()==1,"one code on air")
	click(main.next_btn.get_global_rect().get_center(),main.next_btn)
	await settle()
	check(main.view.offset==1,"next from pointer")
	for dims in [Vector2i(440,490),Vector2i(1024,600),Vector2i(3840,2160),Vector2i(1320,810)]:
		root.size=dims
		await settle()
		fit("one winner")
	var show_all=main.body.find_child("AllNumbers",true,false)
	click(show_all.get_global_rect().get_center(),show_all)
	await settle()
	check(not main.single_mode and main.view.recipients.size()==10,"switch to all by pointer")
	if OS.get_environment("LS_IMAGES")!="":
		root.size=Vector2i(1280,720)
		await settle()
		surface.get_texture().get_image().save_png(OS.get_environment("LS_IMAGES").path_join("controls.png"))
		var preview=main.Stage.new()
		preview.size=Vector2(1280,720)
		preview.view=main.view.duplicate(true)
		preview.view.still=true
		surface.add_child(preview)
		await settle()
		surface.get_texture().get_image().save_png(OS.get_environment("LS_IMAGES").path_join("prize-stage.png"))
		preview.queue_free()
		root.size=Vector2i(1320,810)
		await settle()
	for id in main.Glyph.NAMES:
		var clean:=true
		for dim in [17,20,24,30,36,48,57]:
			var icon:Texture2D=main.Glyph.texture_for(id,dim)
			if not icon or icon.get_size()!=Vector2(dim,dim) or icon.get_image().get_used_rect().size.x<dim*0.25:
				clean=false
				printerr("icon ",id," @ ",dim)
		check(clean,"IconPark SVG raster at native size "+id)
	main.id_names["TRIAL-001"]="测试活动"
	var trial:=event_template()
	trial.id="TRIAL-001"
	trial.prizes[0].item_name="无线降噪耳机"
	main.open_session(trial.id,"rehearsal",trial)
	await settle()
	check(DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE),"Windows supports native file dialogs")
	for save in [false,true]:
		var dlg=main._file_dialog(save,"*.csv ; CSV","test.csv" if save else "","")
		check(dlg.use_native_dialog and dlg.access==FileDialog.ACCESS_FILESYSTEM and dlg.file_mode==(FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE),"open / save native file picker")
		dlg.queue_free()
	var incoming:=Vector2i(1320,810)
	root.size=incoming
	await settle()
	var pick=main.body.find_child("PrizeChoice",true,false)
	check(pick.text.contains("无线降噪耳机"),"picker includes item")
	var field=main.body.find_child("Count",true,false)
	var draw=main.body.find_child("Draw",true,false)
	var rev=main.active.storage.revision
	for value in ["0","1000","31","-2","3.5","8"]:
		field.text=value
		field.text_changed.emit(value)
		check(draw.disabled==(value!="8"),"count validates "+value)
	click(pick.get_global_rect().get_center(),pick)
	await settle()
	check(pick.overlay!=null and menu_fits(pick),"mouse opens prize menu")
	click(draw.get_global_rect().get_center())
	await settle()
	check(pick.overlay==null and not main.has_pending_action and main.active.storage.revision==rev,"outside click consumed")
	pick.grab_focus()
	key(KEY_DOWN)
	await settle()
	key(KEY_END)
	key(KEY_ESCAPE)
	check(pick.selected==0 and pick.overlay==null and pick.has_focus(),"keyboard cancellation")
	for dims in [Vector2i(440,490),Vector2i(585,670),Vector2i(700,850),Vector2i(820,590),Vector2i(1024,600),Vector2i(1366,768),Vector2i(1920,1080),Vector2i(3840,2160),incoming]:
		root.size=dims
		await settle()
		fit("control")
		check(field.text=="8" and field.is_visible_in_tree() and main.mode_badge.visible and main.rail.visible!=main.section_picker.visible,"resize retains edits and indicators")
		pick.open_list()
		await settle()
		check(menu_fits(pick),"prize menu")
		key(KEY_ESCAPE)
	pick.open_list()
	await settle()
	key(KEY_DOWN)
	key(KEY_ENTER)
	await settle()
	check(main.prize==1 and main.body.find_child("PrizeChoice",true,false).selected==1 and main.active.storage.revision==rev,"Enter commits once without drawing")
	main.show_section(1)
	main.event_form(true)
	var prizes=main.body.find_child("PrizeLines",true,false)
	check(prizes.editable and prizes.text.strip_edges()=="第一轮抽奖 | 10 | 10\n第二轮抽奖 | 10 | 10\n第三轮抽奖 | 10 | 10","three editable default prize rounds")
	var title=main.body.find_child("EventTitle",true,false)
	title.text="迎新晚会"
	title.grab_focus()
	title.set_caret_column(4)
	key(KEY_ENTER)
	await settle()
	check(title.text=="迎新晚会\n","Enter adds a line without submitting")
	title.insert_text_at_caret("未保存")
	root.size=Vector2i(440,490)
	await settle()
	check(title.text=="迎新晚会\n未保存" and title.is_visible_in_tree(),"resize preserves new event title")
	fit("event form")
	main.section_picker.open_list()
	await settle()
	check(menu_fits(main.section_picker),"compact navigation")
	key(KEY_END)
	key(KEY_ENTER)
	await settle()
	check(main.section==4,"keyboard navigation")
	var choices=[]
	for b in main.body.find_children("*","Button",true,false):
		if b.has_method("open_list"): choices.append(b)
	var palette=choices.back()
	palette.open_list()
	await settle()
	check(menu_fits(palette) and palette.sheet.get_global_rect().end.y<=palette.global_position.y,"opens upward near bottom")
	click(palette.rows.get_child(1).get_global_rect().get_center(),palette.rows.get_child(1))
	await settle()
	check(main.view.palette==1 and palette.overlay==null,"click commits selected theme")
	main.show_section(1)
	var long_items:=[]
	for n in 36:
		long_items.append("活动 %02d / "%n+"迎新晚会 · 现场演示".repeat(10))
	var list=main.picker(main.body,long_items,32)
	await settle()
	main.scroll.ensure_control_visible(list)
	list.open_list()
	await settle()
	check(menu_fits(list) and list.scroller.scroll_vertical>0,"long options open at current selection")
	key(KEY_HOME)
	await settle()
	check(list.cursor==0 and list.scroller.scroll_vertical==0,"Home")
	key(KEY_END)
	await settle()
	check(list.cursor==35 and list.scroller.scroll_vertical>0,"End")
	root.size=incoming
	await settle()
	check(menu_fits(list),"open list follows resize")
	key(KEY_ENTER)
	check(list.selected==35 and list.overlay==null,"long selection")
	list.open_list()
	main.show_section(0)
	await settle()
	check(main.active.storage.revision==rev and main.active.draw(0,21),"selection teardown + synthetic draw")
	main.charge()
	main.show_section(0)
	await settle()
	check(main.body.find_child("PrizeChoice",true,false).disabled,"pending results lock prize")
	main.show_section(3)
	await settle()
	check(main.MENU[3]=="兑奖核验" and not main.MENU.has("中奖记录"),"one claims page")
	check(main.body.find_child("Filter_all",true,false).text.ends_with(" 0") and not main.body.find_child("Ticket_*",true,false),"no unpublished tickets")
	main.reveal()
	var keys=main.active.rounds[0].keys_drawn
	var winner=keys[0]
	for k in keys.slice(1,6): check(main.active.change_status(k,"redeemed","校园卡"),"redeemed fixture")
	check(main.active.change_status(keys[6],"expired","超时"),"expired fixture")
	check(main.active.change_status(keys[7],"invalid","信息不符"),"invalid fixture")
	main.show_section(3)
	await settle()
	check(main.body.find_child("Filter_pending",true,false).text.ends_with(" 14"),"count only pending")
	check(main.body.find_child("Filter_redeemed",true,false).text.ends_with(" 5"),"count only redeemed")
	for dims in [Vector2i(440,490),Vector2i(1320,810)]:
		root.size=dims
		await settle()
		fit("claim history")
		if dims.x==440:
			var jump=main.body.find_child("ShowRecords",true,false)
			click(jump.get_global_rect().get_center(),jump)
			await settle()
			check(main.scroll.get_global_rect().encloses(main.body.find_child("Filter_all",true,false).get_global_rect()),"jump to records")
			fit("compact claim history")
		else:
			main.scroll.scroll_vertical=0
			await settle()
		if OS.get_environment("LS_IMAGES")!="":
			surface.get_texture().get_image().save_png(OS.get_environment("LS_IMAGES").path_join("claims-%d.png"%dims.x))
	var old_scanner=main.scanner
	for state in ["expired","invalid","redeemed","pending"]:
		var filter=main.body.find_child("Filter_"+state,true,false)
		main.scroll.ensure_control_visible(filter)
		await settle()
		click(filter.get_global_rect().get_center(),filter)
		await settle()
		var shown=main.body.find_children("Ticket_*","Button",true,false)
		check(shown.size()==int(main.body.find_child("Filter_"+state,true,false).text.get_slice("   ",1)) and shown.all(func(b):return b.text.ends_with(main.STATUS[state])),"filter "+state)
	check(main.scanner==old_scanner,"filters preserve scanner")
	var ticket=main.body.find_child("Ticket_pending_*",true,false)
	main.scroll.ensure_control_visible(ticket)
	await settle()
	click(ticket.get_global_rect().get_center(),ticket)
	await settle()
	check(main.scanner.text==main.active.pool[winner].display and main.body.find_child("ClaimState",true,false).text=="待兑奖","direct lookup")
	var authorize=main.body.find_children("*","Button",true,false).filter(func(b):return b.text=="确认兑奖")[0]
	check(authorize.disabled and main.active.winners[winner].state=="pending","click never redeems")
	# Keep dialogs inside the test viewport. Exercise actual UI callbacks on synthetic tickets.
	surface.gui_embed_subwindows=true
	check(find_claim("ExceptionReason")==null,"no reason on normal claim")
	check(find_claim("ClaimDetails").find_children("*","Label",true,false).any(func(l):return l.text.contains("无线降噪耳机")),"redeem detail has physical item")
	check(main.body.find_children("*","Label",true,false).any(func(l):return l.text.contains("第 01 轮") and l.text.contains("无线降噪耳机")),"published history includes item")
	if OS.get_environment("LS_IMAGES")!="":
		surface.get_texture().get_image().save_png(OS.get_environment("LS_IMAGES").path_join("normal.png"))
	var verify=find_claim("VerifyClaim")
	click(verify.get_global_rect().get_center(),verify)
	await settle()
	check(not authorize.disabled,"verified claim enabled")
	var waiver=find_claim("WaivePrize")
	click(waiver.get_global_rect().get_center(),waiver)
	await settle()
	var reason=find_claim("ExceptionReason")
	var submit=find_claim("SubmitException")
	check(find_claim("IssuePrize")==null and find_claim("VerifyClaim")==null,"no award controls during waiver")
	check(reason.has_focus() and submit.disabled,"reason focused, submission initially blocked")
	reason.text="    "
	reason.text_changed.emit(reason.text)
	submit.pressed.emit()
	check(submit.disabled and not main.has_pending_action,"whitespace rejected")
	reason.text="本人自愿放弃领奖"
	reason.text_changed.emit(reason.text)
	key(KEY_ENTER)
	await settle()
	check(not submit.disabled and not main.has_pending_action and main.active.winners[winner].state=="pending","Enter in reason field does not submit")
	if OS.get_environment("LS_IMAGES")!="":
		surface.get_texture().get_image().save_png(OS.get_environment("LS_IMAGES").path_join("waive.png"))
	click(submit.get_global_rect().get_center(),submit)
	await settle()
	check(main.has_pending_action and main.dialog.ok_button_text=="确认弃奖" and main.dialog.dialog_text.contains(reason.text),"specific waiver confirmation")
	main.dialog.canceled.emit()
	await settle()
	check(reason.text=="本人自愿放弃领奖" and not main.has_pending_action,"dialog cancel keeps reason")
	find_claim("CancelException").pressed.emit()
	await settle()
	check(find_claim("IssuePrize").disabled and not find_claim("VerifyClaim").button_pressed and find_claim("ExceptionReason")==null,"cancel resets verification")
	find_claim("InvalidatePrize").pressed.emit()
	await settle()
	check(find_claim("ExceptionReason").text=="" and find_claim("SubmitException").text=="确认资格无效" and find_claim("IssuePrize")==null,"invalid has its own empty form")
	main.scanner.text=main.active.pool[keys[8]].id
	main.scanner.text_changed.emit(main.scanner.text)
	main.scanner.text_submitted.emit(main.scanner.text)
	await settle()
	check(find_claim("IssuePrize").disabled and find_claim("ExceptionReason")==null,"new ticket clears prior mode")
	main.scanner.text=main.active.pool[winner].id
	main.scanner.text_submitted.emit(main.scanner.text)
	await settle()
	find_claim("VerifyClaim").button_pressed=true
	find_claim("IssuePrize").pressed.emit()
	await settle()
	check(main.has_pending_action and main.dialog.ok_button_text=="确认发奖" and main.dialog.dialog_text.contains("无线降噪耳机") and main.dialog.dialog_text.contains(main.active.pool[winner].id),"award confirmation identifies recipient")
	main.dialog.confirmed.emit()
	await settle()
	check(main.record_filter=="pending" and main.body.find_children("Ticket_*","Button",true,false).size()==13 and main.body.find_child("Filter_redeemed",true,false).text.ends_with(" 6"),"refresh counts and preserve filter")
	main.scanner.text=main.active.pool[winner].id
	main.scanner.text_submitted.emit(main.scanner.text)
	await settle()
	check(main.body.find_child("ClaimState",true,false).text=="已兑奖" and not main.body.find_children("*","Button",true,false).any(func(b):return b.text=="确认兑奖"),"lookup independent of filter and processed ticket read-only")
	main.body.find_child("Filter_redeemed",true,false).pressed.emit()
	await settle()
	check(main.body.find_children("Ticket_*","Button",true,false).size()==6,"redeemed list refreshed")
	var neighbor=keys[9]
	var original_name=main.active.pool[neighbor].name
	main.active.pool[neighbor].name=main.active.pool[keys[8]].name
	main.scanner.text=main.active.pool[neighbor].name
	main.scanner.text_submitted.emit(main.scanner.text)
	await settle()
	var matches=find_claim("ClaimDetails").find_children("*","Button",true,false).filter(func(b):return b.text=="查看")
	check(matches.size()==2 and find_claim("IssuePrize")==null and find_claim("WaivePrize")==null,"require a single matching identity")
	matches[1].pressed.emit()
	await settle()
	check(main.scanner.text==main.active.pool[neighbor].display and find_claim("IssuePrize").disabled,"exact identity from matching list")
	main.active.pool[neighbor].name=original_name
	winner=keys[8]
	for dims in [Vector2i(440,490),Vector2i(650,670),Vector2i(1024,600),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size=dims
		for i in main.MENU.size():
			main.show_section(i)
			if i==3:
				# Allow the Windows device-list helper to finish before switching away.
				var camera=main.body.find_child("ClaimCamera",true,false)
				while not camera.process.is_empty(): await process_frame
				main.scanner.text=main.active.pool[winner].id
				main.scanner.text_submitted.emit(main.scanner.text)
			await settle()
			fit(main.MENU[i])
			if i==2:
				main.inspect_file(ProjectSettings.globalize_path("res://../tests/rehearsal.csv"))
				await settle()
				check(main.body.find_children("*","Button",true,false).any(func(b):return b.has_method("open_list")),"CSV columns available")
				fit("CSV")
	for i in 6:
		check(main.active.draw(0,1) and main.active.publish(),"additional published round")
	main.show_section(3)
	await settle()
	var next=main.body.find_children("*","Button",true,false).filter(func(b):return b.text=="下一页")[0]
	next.pressed.emit()
	await settle()
	check(main.record_page==1 and main.body.find_children("Ticket_*","Button",true,false).size()==21,"oldest round via pager")
	main.body.find_child("Filter_redeemed",true,false).pressed.emit()
	check(main.record_page==0 and main.body.find_children("Ticket_*","Button",true,false).size()==6,"filter resets page")
	root.size=Vector2i(440,490)
	for state in ["expired","invalid"]:
		var chosen=keys[9] if state=="expired" else keys[10]
		main.scanner.text=main.active.pool[chosen].id
		main.scanner.text_submitted.emit(main.scanner.text)
		await settle()
		find_claim("WaivePrize" if state=="expired" else "InvalidatePrize").pressed.emit()
		await settle()
		fit("compact exception "+state)
		check(not main.note.text.contains("已兑奖") and not main.note.text.contains("已弃奖"),"clear previous outcome")
		var field_reason=find_claim("ExceptionReason")
		field_reason.text="  核对记录  "
		field_reason.text_changed.emit(field_reason.text)
		key(KEY_ENTER)
		await settle()
		check(not main.has_pending_action and find_claim("IssuePrize")==null and main.scroll.get_global_rect().encloses(find_claim("SubmitException").get_global_rect()),"only exception controls "+state)
		if OS.get_environment("LS_IMAGES")!="" and state=="invalid":
			surface.get_texture().get_image().save_png(OS.get_environment("LS_IMAGES").path_join("invalid-440.png"))
		find_claim("SubmitException").pressed.emit()
		await settle()
		check(main.has_pending_action and main.dialog.ok_button_text==find_claim("SubmitException").text,"matching confirmation "+state)
		main.dialog.confirmed.emit()
		await settle()
		check(main.active.winners[chosen].state==state and main.active.winners[chosen].reason=="核对记录","correct stored state and reason "+state)
	check(main.body.find_child("Filter_redeemed",true,false).text.ends_with(" 6"),"exceptions never count as awards")
	var real:=event_template()
	real.id="DELETE-CONFIG-TEST"
	real.prizes[0].item_name="无线降噪耳机"
	real.prizes[1].item_name="校园纪念杯"
	main.open_session(real.id,"live",real,1)
	for dims in [Vector2i(440,490),Vector2i(1024,600),Vector2i(1320,810)]:
		root.size=dims
		main.show_section(1)
		await settle()
		fit("live event management")
		if dims.x==1320 and OS.get_environment("LS_IMAGES")!="":
			main.scroll.ensure_control_visible(main.body.find_child("PrizeLines",true,false))
			await settle()
			surface.get_texture().get_image().save_png(OS.get_environment("LS_IMAGES").path_join("prize-form.png"))
		var remove=main.body.find_child("DeleteEvent",true,false)
		main.scroll.ensure_control_visible(remove)
		await settle()
		click(remove.get_global_rect().get_center(),remove)
		await settle()
		fit("delete guard")
		check(main.body.find_child("DeleteID",true,false).is_visible_in_tree(),"deletion prompt visible")
		check(main.body.find_child("ConfirmDelete",true,false).disabled,"delete disabled initially")
		for control in ["DeleteID","ConfirmDelete"]:
			check(main.scroll.get_global_rect().encloses(main.body.find_child(control,true,false).get_global_rect()),control+" scrolled into view")
		if OS.get_environment("LS_IMAGES")!="":
			surface.get_texture().get_image().save_png(OS.get_environment("LS_IMAGES").path_join("delete-%d.png"%dims.x))
	main.show_section(4)
	for dims in [Vector2i(440,490),Vector2i(1024,600),Vector2i(1320,810)]:
		root.size=dims
		await settle()
		fit("audio controls")
	main.body.find_child("MuteAudio",true,false).button_pressed=false
	main.view.black=false
	main.body.find_children("*","Button",true,false).filter(func(b):return b.text=="试播开奖")[0].pressed.emit()
	await settle()
	var frame=main.body.find_child("AuditionFrame",true,false)
	check(frame.visible and main.audition.playing,"private audition")
	main.scroll.ensure_control_visible(frame)
	await settle()
	if OS.get_environment("LS_IMAGES")!="":
		surface.get_texture().get_image().save_png(OS.get_environment("LS_IMAGES").path_join("audio.png"))
	main.body.find_children("*","Button",true,false).filter(func(b):return b.text=="停止试播")[0].pressed.emit()
	check(not frame.visible and not main.audition.busy(),"stop audition")
	print("LAYOUT ",count," checks, failures ",failures)
	quit(1 if failures else 0)

static func event_template() -> Dictionary:
	return {"id":"STUDIO-DEMO","name":"测试活动","start":"2020-01-01 00:00:00","end":"2099-12-31 23:59:59","form_url":"https://example.org/form","prizes":[{"name":"星光幸运奖","total":30,"batch":10},{"name":"二等奖","total":5,"batch":5},{"name":"一等奖","total":1,"batch":1}]}

