extends SceneTree
## Integration checks. Only run in an isolated, empty Windows profile (see docs).
var count:=0
var failures:=0
func check(ok:bool,what:String):
	count+=1
	if not ok:
		failures+=1
		printerr("FAIL ",what)

func _initialize():
	run.call_deferred()

func run():
	var base:=OS.get_environment("LOTTERY_TEST").replace("\\","/").to_lower()
	if base.is_empty() or not OS.get_user_data_dir().replace("\\","/").to_lower().begins_with(base+"/") or FileAccess.file_exists("user://settings.cfg"):
		printerr("Use an empty isolated APPDATA directory and set LOTTERY_TEST to that same path.")
		quit(1)
		return
	var main=load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	main.muted=true
	check(main.active==null and main.mode=="setup","empty workbench")
	var fields=event_inputs(main.body)
	var title=main.body.find_child("EventTitle",true,false)
	check(fields.size()==7 and title.text=="" and fields[1].text=="" and fields[2].text=="","no fabricated event")
	var cfg:=event_template()
	cfg.id="GALA-TEST"
	var manual:="“活力北青”总结表彰大会\n暨新年文艺晚会"
	cfg.name=manual.replace("\n","")
	cfg.event_date="2026-12-31"
	cfg.banner_url="https://images.example.org/gala.png?size=1600&v=2"
	var values:=[cfg.id,cfg.claim_url,cfg.form_url,cfg.banner_url,cfg.event_date,cfg.start,cfg.end]
	for i in values.size(): fields[i].text=values[i]
	var save=main.body.find_children("*","Button",true,false)[0]
	check(save.text=="保存活动","create event button")
	title.text="一\n二\n三\n四"
	save.pressed.emit()
	check(main.active==null and main.note.text.contains("3 行"),"reject excess ticket lines")
	title.text=manual
	fields[1].text="http://example.org/ticket"
	save.pressed.emit()
	check(main.active==null and main.note.text.contains("领号链接"),"reject invalid claim link")
	fields[1].text="  "+cfg.claim_url+"  "
	fields[3].text="http://images.example.org/banner.png"
	save.pressed.emit()
	check(main.active==null and main.note.text.contains("横幅"),"invalid banner URL blocked")
	fields[3].text="  "+cfg.banner_url+"  "
	fields[4].text="31/12/2026"
	save.pressed.emit()
	check(main.active==null and main.note.text.contains("活动日期"),"invalid event date blocked")
	fields[4].text=cfg.event_date
	save.pressed.emit()
	check(main.active!=null and main.mode=="live" and main.section==1,"create through form")
	check(main.active.config.prizes==main.Core.default_round_prizes(),"three rounds by default")
	check(main.Core.parse_prize("旧奖项 | 8")=={"name":"旧奖项","total":8,"batch":10},"legacy two-column prize")
	check(main.Core.parse_prize("三等奖 | 10 | 3 |  ").batch==3,"empty fourth field preserves batch")
	check(main.Core.parse_prize("二等奖｜10｜ ｜蓝牙音箱").item_name=="蓝牙音箱","full-width separators")
	check(main.Core.parse_prize("无效 | 10 | x | 奖品").is_empty() and main.Core.parse_prize("无效 | 10 | 3 | 奖品 | 其他").is_empty(),"bad columns rejected")
	var items:=["无线蓝牙耳机","校园纪念杯, 限定款",""]
	var prize_lines=main.body.find_child("PrizeLines",true,false)
	var update=main.body.find_children("*","Button",true,false).filter(func(b):return b.text=="保存活动")[0]
	prize_lines.text="第一轮抽奖 | 10 | 4 | 无线蓝牙耳机  \n第二轮抽奖 | 10 | | 校园纪念杯, 限定款\n第三轮抽奖 | 10 | 10 | "
	update.pressed.emit()
	main.open_session(cfg.id,"live",{},1)
	var saved=main.active.config.prizes
	check(saved[0].get("item_name","")==items[0] and saved[0].batch==4 and saved[1].batch==10,"item and batch survive save and reload")
	check(not saved[2].has("item_name") and main.Core.prize_label(saved[2])=="第三轮抽奖","blank item keeps original title")
	check(main.body.find_child("PrizeLines",true,false).text.strip_edges()=="第一轮抽奖 | 10 | 4 | 无线蓝牙耳机\n第二轮抽奖 | 10 | 10 | 校园纪念杯, 限定款\n第三轮抽奖 | 10 | 10","canonical editor round trip")
	main.write_config(base.path_join("events.json"))
	var exported=JSON.parse_string(FileAccess.get_file_as_string(base.path_join("events.json")))
	check(exported.events.size()==1 and exported.events[0].event_date==cfg.event_date and not exported.events[0].has("prizes"),"only public config exported")
	check(exported.events[0].form_url==cfg.form_url and not exported.events[0].has("claim_url"),"website still uses the survey URL only")
	check(main.body.find_child("ClaimUrl",true,false).text==cfg.claim_url and main.body.find_child("FormUrl",true,false).text==cfg.form_url,"separate links survive reload")
	check(exported.events[0].banner_url==cfg.banner_url,"event banner survives storage and export")
	check(exported.events[0].name==cfg.name and exported.events[0].ticket_title==manual,"ticket breaks survive export with flat event name")
	check(main.id_names[cfg.id]==cfg.name and main.body.find_child("EventTitle",true,false).text==manual,"list and editor have distinct formats")
	var edit_fields=event_inputs(main.body)
	check(edit_fields[3].text==cfg.banner_url,"edit form restores the saved URL")
	main.body.find_child("EventTitle",true,false).text=cfg.name
	main.body.find_children("*","Button",true,false).filter(func(b):return b.text=="保存活动")[0].pressed.emit()
	check(not main.active.config.has("ticket_title"),"clearing a manual break removes old layout")
	var people=main.Codec.demo_people(1000)
	for person in people:
		person.merge(main.Codec.identifiers(cfg.id,person.type,person.id),true)
		person.display=person.ticket
	check(main.active.lock_pool(people,"fixture"),"test pool")
	main.show_section(4)
	var saved_view=main.view.duplicate(true)
	var saved_revision=main.active.storage.revision
	main.muted=false
	main.body.find_child("AudioOffset",true,false).value=90
	main.body.find_child("VenueMix",true,false).button_pressed=true
	main.body.find_children("*","Button",true,false).filter(func(b):return b.text=="试播开奖")[0].pressed.emit()
	check(main.audition.due_ms>=0 and main.audition.stream==main.Chimes.PA,"calibrated PA test")
	check(main.view==saved_view and main.active.storage.revision==saved_revision,"test playback isolated")
	main.toggle_black()
	main._process(0.)
	check(not main.audition.busy(),"blackout cancels test")
	main.toggle_black()
	main.muted=true
	main.show_section(0)
	var titles:=["第一轮抽奖","第二轮抽奖","第三轮抽奖"]
	for i in 3:
		var before_choice=main.view.duplicate(true)
		main.body.find_child("PrizeChoice",true,false).item_selected.emit(i)
		check(main.prize==i and main.view==before_choice,"prize selection leaves the live stage unchanged")
		check(main.active.draw(i,10),"draw ten")
		main.charge()
		main.show_section(0)
		check(main.view.title==titles[i] and main.view.item_name==items[i] and main.view.hint=="即将揭晓 10 位幸运观众","charge without round number")
		check(main.stage_status.text=="第 %02d 轮 · 等待揭晓"%(i+1),"operator charge round")
		check(not main.view.has("recipients") and main.view.mode=="charge","charge hides previous results")
		if i==1:
			main.open_session(cfg.id,"live")
			check(main.active.unpublished() and main.view.item_name==items[i] and main.prize==1 and main.view.mode=="charge","resume after restart")
		main.reveal()
		var all_winners=main.view.recipients.duplicate()
		var revision=main.active.storage.revision
		check(main.view.title==titles[i] and main.view.item_name==items[i] and all_winners.size()==10,"ten visible after reveal")
		main._set_single(true)
		check(main.view.title==titles[i] and main.stage_status.text=="第 %02d 轮 · 中奖名单"%(i+1),"single winner and backstage round")
		check(main.view.recipients==[all_winners[0]] and main.view.total==10,"only first public winner")
		main._step_number(1)
		check(main.view.recipients==[all_winners[1]],"next public winner")
		main._step_number(-1)
		main._step_number(-1)
		check(main.winner_index==0,"first winner boundary")
		main._toggle_auto()
		main._process(3.1)
		check(main.winner_index==1 and main.auto_left>0,"3 second autoplay")
		main.toggle_black()
		main._process(4.0)
		main.toggle_black()
		check(main.auto_left==0 and main.winner_index==1,"blackout stopped autoplay")
		main._toggle_auto()
		for j in 10: main._process(3.1)
		check(main.winner_index==9 and main.view.recipients==[all_winners[9]] and main.auto_left==0,"stop at last winner")
		main._set_single(false)
		check(main.view.recipients==all_winners and main.active.storage.revision==revision,"same draw, same order")
		main.waiting()
	check(not main.view.has("item_name"),"standby clears prize item")
	var csv_path:=base.path_join("items.csv")
	check(main.active.export_csv(csv_path),"item CSV exported")
	var report=main.Importer.new()
	check(report.load_file(csv_path).is_empty() and report.headers.size()==12 and report.headers[11]=="奖品名称" and report.headers[6]=="学工号","optional CSV column appended")
	check(report.rows.size()==30 and report.rows.all(func(row):return row.size()==12 and row[11]==items[int(row[1])-1]),"item CSV matches rounds including blank and comma")
	check(main.active.eligible_count()==970 and main.active.winners.size()==30,"30 unique winners")
	check(not main.active.draw(2,10) and not main.active.draw(3,10),"no fourth round")
	main._set_single(true)
	main.open_session(cfg.id,"live")
	check(main.active.rounds.size()==3 and main.view.title==cfg.name,"complete on reload")
	main.display_round(0,-1,true)
	check(main.view.recipients.size()==1 and main.view.title==titles[0] and main.view.item_name==items[0] and main.stage_status.text=="第 01 轮 · 中奖名单","review a prior round")
	var prefs:=ConfigFile.new()
	check(prefs.load("user://settings.cfg")==OK and prefs.get_value("studio","single_mode",false),"mode saved to disk")
	main._set_single(false)
	var trial:=event_template()
	trial.id="TRIAL-001"
	main.open_session(trial.id,"rehearsal",trial)
	check(main.active.pool.size()==1000 and main.active.eligible_count()==1000,"rehearsal starts with 1000 unique candidates")
	var stage=load("res://ui/stage.gd").new()
	root.add_child(stage)
	stage.view=main.view
	stage.set_process(false)
	stage.size=Vector2(1280,720)
	stage.sync_frame(0)
	var face:Font=stage.ticket_font
	print("Ticket font: ",face.get_font_name()," / ",face.get_font_style_name())
	check(face!=stage.font,"ticket face independent of Chinese UI")
	for pixels in [16,38,60,139,418]:
		var width:=face.get_string_size("1111-1111",HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
		var equal:=width>0
		for code in ["WWWW-WWWW","J7V2-98MA","00GQ-X2Z3","MMTT-0101"]:
			equal=equal and is_equal_approx(width,face.get_string_size(code,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x)
		check(equal,"equal ticket advances at %d pixels"%pixels)
	var rig=stage.machine
	check(rig is Node3D and rig.get_node("StageLens") is Camera3D,"3D rig and camera")
	check(rig.balls.size()==16 and rig.lamps.size()==5,"capsules and lights")
	check(stage.view.mode=="ready" and not rig.prize.visible,"idle")
	check(main.active.draw(0,21),"draw 21")
	main.charge()
	var order=main.active.rounds[0].keys_drawn.duplicate()
	check(not main.view.has("recipients"),"no private winners before publication")
	var before=rig.pos.duplicate()
	for tick in 90:
		stage.sync_frame(tick/60.0)
	check(rig.pos!=before and rig.spinning,"active mixing")
	check(rig.pos.all(func(p):return p.length()<1.11 and p.y>=-0.67),"inside chamber")
	check(stage.view.mode=="charge" and not stage.view.has("recipients") and main.active.unpublished(),"no early result")
	main.reveal()
	var start:float=stage.view.t
	var rev:int=main.active.storage.revision
	stage.sync_frame(start+0.7)
	check(rig.prize.visible and not rig.stamp.visible,"release")
	var cue=stage.Timing
	stage.sync_frame(start+cue.CHARGE)
	check(stage.effects.visible and rig.lens.cull_mask==rig.HERO and not rig.stamp.visible,"capsule in isolation")
	for i in 4:
		var strike:float=cue.CHARGE+cue.BEATS[i]
		check(cue.lift(strike+.115)>cue.lift(strike+.268)+6.,"charge falls before next beat")
	var last_size:=5.36
	for i in 4:
		stage.sync_frame(start+cue.CHARGE+cue.BEATS[i]+.135)
		check(rig.prize.scale.x>last_size+.14 and rig.prize.scale.x<6.4,"progressive charge")
		check((rig.upper.position.y>.02)==(i>=2),"seam only on final pair")
		check((rig.upper.position.x>.01)==(i==1),"second latch shifts")
		last_size=rig.prize.scale.x
	stage.sync_frame(start+stage.POP-.09)
	var held=rig.prize.transform
	stage.sync_frame(start+stage.POP-.04)
	check(rig.prize.visible and not rig.stamp.visible and rig.prize.transform.is_equal_approx(held) and rig.prize.scale.x<4.7 and rig.upper.position.y>.045,"compressed and cracked")
	stage.sync_frame(start+stage.POP+.03)
	check(rig.upper.position.x<0. and is_zero_approx(rig.lower.position.x),"delayed cup")
	stage.sync_frame(start+stage.POP+.22)
	check(rig.upper.position.x<0 and rig.lower.position.x>0 and rig.lower.position.y<0 and not rig.stamp.visible,"opposite shell paths")
	stage.sync_frame(start+cue.REWARD+.19)
	var crest:float=rig.stamp.position.y
	check(rig.stamp.basis.z.normalized().z>.95,"hero faces audience at crest")
	check(stage.effects.particle_view.size.y>stage.size.y and stage.effects.particle_view.size.x<=4096,"particle supersampling")
	stage.sync_frame(start+cue.REWARD+.4)
	check(crest>rig.stamp.position.y+.22,"hero settles after the rise")
	check(is_equal_approx(rig.lens.size,6.28),"restore hero sampling after throw")
	check(not rig.prize.visible and rig.stamp.visible and rig.stamp.scale.x>2.,"foil star after shells clear")
	stage.sync_frame(start+cue.REWARD+.94)
	check(rig.eyes.size()==2 and rig.eyes[0].scale.y<.25,"hero blinks")
	stage.sync_frame(start+stage.SHOW_NAMES-.33)
	check(rig.eyes[1].scale.y>.9,"eyes open")
	check(rig.stamp.visible and stage.effects.visible,"five star hold")
	var stars=stage.stars
	check(stars.models.size()==5 and stars.foils.size()==5,"five companions share one render target")
	check(rig.stamp.get_child_count()==7 and rig.stamp.get_child(1).material_override==rig.star_ink,"only hero has eyes and cheeks")
	var white_rim:ShaderMaterial=rig.stamp.get_child(0).material_override
	check(white_rim.get_shader_parameter("base")==Color.WHITE and white_rim.next_pass!=null,"white sticker rim around the hero")
	var hero_foil:ShaderMaterial=rig.stamp.get_child(2).material_override
	for i in 5:
		var star:Node3D=stars.models[i]
		var rim:ShaderMaterial=star.get_child(0).material_override
		var same:bool=star.get_child_count()==3 and rim.get_shader_parameter("base")==Color.WHITE and rim.next_pass!=null
		for part in 3:
			same=same and star.get_child(part).mesh==rig.stamp.get_child(part).mesh
		check(same and stars.foils[i].shader==hero_foil.shader,"faceless companions share all three meshes, including the white rim")
		check(stars.foils[i]!=hero_foil and stars.foils[i]!=stars.foils[(i+1)%5] and stars.foils[i].get_shader_parameter("companion"),"independent gold highlights")
	check(cue.light_in(cue.LIGHTS+.21,0)>cue.light_in(cue.LIGHTS+.21,1) and cue.light_in(cue.LIGHTS+.21,4)==0.,"staggered entrance")
	var entry:Basis=stars.models[0].basis
	stage.sync_frame(start+lerpf(cue.RELEASE,cue.LAND,.5))
	check(stars.models[0].basis.z.z<-.9 and stars.models[4].basis.z.z>.8,"stars turn in 3D at staggered times")
	stage.sync_frame(start+cue.REWARD+.94)
	check(rig.eyes.size()==2 and rig.eyes[0].scale.y<.25,"hero blinks")
	stage.sync_frame(start+stage.SHOW_NAMES-.33)
	check(rig.eyes[1].scale.y>.9,"eyes open")
	check(stars.models[0].basis.is_equal_approx(entry),"identical pose on replay")
	check(cue.RELEASE>cue.REWARD+1.15 and cue.RELEASE<cue.SHOW_NAMES and cue.LAND>cue.SHOW_NAMES,"star handoff bridges the fade")
	var tickets=stage.winners
	for width in [1200.,1600.,2100.,2440.]:
		tickets.layout(width,10,461.)
		for lane in 5:
			var left:Vector2=tickets.badge(lane)
			var right:Vector2=tickets.badge(lane+5)
			check(left.x<width*.5 and right.x>width*.5 and is_equal_approx(left.y,right.y),"five matching star paths")
			check(is_equal_approx(tickets.hit(lane+5)-tickets.hit(lane),cue.HOP),"stamp timing follows the jump")
		tickets.layout(width,1,461.)
		check(tickets.home(2).is_equal_approx(Vector2(width*.5,658.)) and tickets.crown(2,true).y<300.,"single winner crown")
		check(tickets.print_progress(0.)==0. and tickets.print_progress(cue.SINGLE_SETTLED-cue.LAND)==1.,"solo stars fade into the ticket before paging")
		var safe:=true
		var printed:=true
		var aligned:=true
		for number in range(2,101):
			tickets.layout(width,number,461.)
			var anchor:Vector2=tickets.stamp_center()/tickets.cell
			aligned=aligned and anchor.is_equal_approx(Vector2(-.436,0.) if number<=10 else Vector2(-.394,-.151))
			for idx in number:
				var pos:Vector2=tickets.center(idx)
				var half:Vector2=tickets.cell*.5
				var end:float=tickets.hit(idx)+(.60 if number<=10 else .41)
				printed=printed and tickets.print_progress(cue.SETTLED-tickets.hit(idx))==1.
				safe=safe and pos.x>half.x and pos.x+half.x<width and pos.y-half.y>146. and pos.y+half.y<777. and end<cue.SETTLED
		check(aligned,"group watermark aligns with the stamp at "+str(width))
		check(printed,"all stickers fade to paper by the end of the reveal at "+str(width))
		check(safe,"2 to 100 recipients fit stage and finish on time at "+str(width))
	stage.sync_frame(start+cue.LAND+.1)
	check(stage.age<stage.SETTLED and not stage.effects.visible and not stage.toy.visible,"tickets continue after the cabinet and rays leave")
	stage.view.skip=true
	stage.sync_frame(start+cue.LAND+.11)
	check(stage.age>=stage.SETTLED and stage.view.recipients.size()==21,"skip during star flight shows all recipients")
	check(stars.models.all(func(star):return not star.visible),"skip releases all traveling stars")
	for age in [cue.SINGLE_SETTLED,10.]:
		stars.sample_at(age,1,stage.sc)
		check(stars.render_target_update_mode==SubViewport.UPDATE_DISABLED and stars.models.all(func(star):return not star.visible),"solo ticket replaces the crown after landing")
	check(tickets.outline==rig.Shapes.star_profile(1.) and tickets.gold_face.size()==tickets.outline.size(),"badge profile matches the 3D star")
	stage.view.skip=false
	stage.sync_frame(start+stage.SETTLED+.01)
	check(not stage.toy.visible and not stage.effects.visible and not rig.stamp.visible,"clear frame for names")
	check(stage.effects.particle_view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"stop particle target")
	check(not rig.prize.visible and not rig.stamp.visible and not rig.spinning,"settled")
	check(not stage.toy.visible and stage.layer.render_target_update_mode==SubViewport.UPDATE_DISABLED,"results release the stage")
	check(stage.view.title==trial.prizes[0].name and main.active.eligible_count()==979,"rehearsal title and pool after 21 winners")
	check(stage.view.recipients.size()==21 and stage.view.offset==0,"all winners including larger live batches")
	main.display_round(0,0,true)
	check(stage.view.recipients.size()==10 and stage.view.offset==0,"first page")
	for i in stage.view.recipients.size():
		var source=main.active.pool[order[i]]
		var row=stage.view.recipients[i]
		check(row=={"name":source.name,"tail":source.id.right(4),"ticket":source.display},"only name, last four and ticket are public")
	var first=stage.view.recipients.duplicate()
	main.display_round(0,1,true)
	check(stage.view.title==trial.prizes[0].name and stage.view.footer=="第 2 / 3 页","paged replay only shows page number")
	check(stage.view.recipients.size()==10 and stage.view.offset==10 and not first.has(stage.view.recipients[0]),"second page")
	main.display_round(0,2,true)
	check(stage.view.recipients.size()==1 and stage.view.offset==20,"last page")
	main.display_round(0,0)
	check(stage.view.recipients==first and main.active.storage.revision==rev and order==main.active.rounds[0].keys_drawn,"replay preserves lottery")
	stage.sync_frame(stage.view.t+cue.CRACK+.10)
	check(stage.effects.visible and rig.prize.visible,"replay lightning")
	stage.view.skip=true
	stage.sync_frame(stage.view.t+cue.CRACK+.15)
	check(not rig.prize.visible and not stage.effects.visible and stage.age>stage.SETTLED,"skip")
	main.toggle_black()
	stage.sync_frame(6.0)
	check(stage.view.black and not stage.effects.visible and stage.layer.render_target_update_mode==SubViewport.UPDATE_DISABLED and stage.cabinet_view.render_target_update_mode==SubViewport.UPDATE_DISABLED and stars.render_target_update_mode==SubViewport.UPDATE_DISABLED,"blackout stops 3D")
	main.toggle_black()
	main.low_motion=true
	main.waiting()
	main.display_round(0,0)
	stage.sync_frame(stage.view.t+0.2)
	check(stage.view.still and stage.view.skip and not rig.prize.visible,"reduced motion")
	for i in 3:
		stage.view.palette=i
		stage.sync_frame(8.0)
		check(rig.last_skin==i,"palette")
	check(main.active.change_status(order[0],"invalid","test"),"disqualify")
	main.display_round(0,0,true)
	check(stage.view.recipients[0].is_empty(),"voided ticket")
	for dims in [Vector2(1024,768),Vector2(1366,768),Vector2(1890,810)]:
		stage.size=dims
		stage.sync_frame(10.0)
		await process_frame
		check(stage.view.recipients.size()==10 and stage.view.recipients[1]==first[1],"resize retains page")
	check(main.screen.content_scale_mode==Window.CONTENT_SCALE_MODE_DISABLED and main.screen.content_scale_factor==1.0,"presentation scale independent of console zoom")
	check(main.ui_font.font_names==stage.font.font_names and main.bold.font_names==stage.font.font_names,"one device UI family for controls, title and tickets")
	check(stage.layer.msaa_3d==Viewport.MSAA_4X and stage.toy.material is ShaderMaterial,"supersampled 3D with local resolve")
	main.waiting()
	for dims in [Vector2(1280,720),Vector2(1920,1080),Vector2(2560,1440),Vector2(3840,2160)]:
		stage.size=dims
		stage.sync_frame(20.0)
		await process_frame
		check(stage.layer.size.x>=stage.toy.size.x*1.6 and stage.layer.size.x<=4096,"supersampling "+str(dims))
		check(stage.toy.size.x>=dims.y*0.61 and stage.toy.size.x<=dims.y*0.62 and is_equal_approx(stage.sc,dims.y/900.0),"screen-space scale "+str(dims))
	main.show_section(0)
	var first_image:=ImageTexture.create_from_image(Image.create(64,64,false,Image.FORMAT_RGBA8))
	var legacy_path=main.active.storage.folder.path_join("intro-claim.png")
	check(first_image.get_image().save_png(legacy_path)==OK,"legacy image fixture")
	var saved_url=main.active.config.claim_url
	var old_mode=main.view.mode
	main.active.config.erase("claim_url")
	main.show_join()
	check(main.view.mode==old_mode and main.note.text.contains("领号链接"),"old event cannot fall back to the survey")
	main.active.config.claim_url="https://example.org/"+"a".repeat(2400)
	main.show_join()
	check(main.view.mode==old_mode,"oversized link preserves stage")
	main.active.config.claim_url=saved_url
	main.body.find_child("ShowClaim",true,false).pressed.emit()
	check(main.stage_status.text=="领号" and main.section==0,"claim shown from control page")
	check(main.view.mode=="join" and main.view.title=="请扫码领号\n参与活动抽奖" and not main.view.has("recipients"),"claim QR replaces result")
	check(not main.view.has("item_name") and main.view.hint=="" and main.view.footer=="","join has no extra instructions")
	var original=main.view.qr.get_image()
	check(original.get_width()!=64 and original.get_width()==original.get_height(),"legacy QR ignored")
	main.active.config.claim_url="https://example.org/new?id=活动&x=2#test"
	main.show_join()
	check(main.view.qr.get_image().get_data()!=original.get_data(),"QR follows changed link")
	main.active.config.claim_url=saved_url
	main.show_join()
	check(main.view.qr.get_image().get_data()==original.get_data(),"same URL gives same QR")
	stage.sync_frame(22.0)
	check(not stage.toy.visible and stage.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST and stage.layer.render_target_update_mode==SubViewport.UPDATE_DISABLED,"QR bypasses 3D filters")
	main.toggle_black()
	stage.sync_frame(23.0)
	check(not stage.toy.visible and not stage.backdrop.visible,"blackout also hides the background")
	var origin:=OS.get_user_data_dir().path_join("legacy")
	var dest:=OS.get_user_data_dir().path_join("portable-copy")
	var event:=origin.path_join("live/event-MOCK")
	DirAccess.make_dir_recursive_absolute(event)
	for path in ["settings.cfg","live/event-MOCK/00000001.json","live/event-MOCK/00000001.json.bak","live/event-MOCK/00000002.json.tmp","logs.txt"]:
		var file:=FileAccess.open(origin.path_join(path),FileAccess.WRITE)
		file.store_string("fixture-"+path)
		file.close()
	check(main.Portable.prepare(dest,origin).is_empty(),"copy legacy profile")
	for path in ["settings.cfg","live/event-MOCK/00000001.json","live/event-MOCK/00000001.json.bak","live/event-MOCK/00000002.json.tmp"]:
		check(FileAccess.get_file_as_string(dest.path_join(path))=="fixture-"+path and FileAccess.file_exists(origin.path_join(path)),"source and target "+path)
	check(not FileAccess.file_exists(dest.path_join("logs.txt")),"skip engine files")
	var newer:=FileAccess.open(dest.path_join("settings.cfg"),FileAccess.WRITE)
	newer.store_string("carried")
	newer.close()
	check(main.Portable.prepare(dest,origin).is_empty() and FileAccess.get_file_as_string(dest.path_join("settings.cfg"))=="carried","do not overwrite carried data")
	# Exercise the controls on isolated data, including a real reload from disk.
	main.show_section(1)
	check(main.body.find_child("DeleteEvent",true,false)==null,"rehearsal cannot delete live data")
	main.body.find_child("OpenEvent",true,false).pressed.emit()
	check(main.section==1 and main.mode=="live" and main.event_id==cfg.id,"open stays on configuration")
	check(main.body.find_children("*","Label",true,false).any(func(l):return l.text.contains(items[0])),"locked summary includes item")
	var before_claim=main.active.fingerprint
	var claim=main.body.find_child("ClaimUrl",true,false)
	cfg.claim_url="https://example.org/new?event=GALA-TEST"
	claim.text=cfg.claim_url
	main.body.find_child("SaveClaim",true,false).pressed.emit()
	main.open_session(cfg.id,"live",{},1)
	check(main.active.config.claim_url==cfg.claim_url and main.active.config.form_url==cfg.form_url,"edit only claim link on locked event")
	check(main.active.fingerprint==before_claim and main.active.winners.size()==30 and main.active.locked(),"link edit preserves lock and winners")
	var digest_before=main.active.storage.digest
	var live_path=main.active.storage.folder
	var qr_file=live_path.path_join("intro-claim.png")
	check(first_image.get_image().save_png(qr_file)==OK,"create QR fixture")
	var qr_digest=FileAccess.get_sha256(qr_file)
	var archive_path=base.path_join("backup.zip")
	main.backup(archive_path)
	var archive:=ZIPReader.new()
	check(archive.open(archive_path)==OK,"backup available")
	check(not archive.get_files().is_empty() and not archive.file_exists("intro-claim.png"),"backup contains journal without obsolete QR")
	archive.close()
	var other:=event_template()
	other.id="OTHER-123"
	other.erase("claim_url")
	other.name="第二场"
	main.open_session(other.id,"live",other,1)
	check(main.body.find_child("ClaimUrl",true,false).text.is_empty(),"legacy event loads with empty claim URL")
	var other_path=main.active.storage.folder
	var other_digest=main.active.storage.digest
	var pick=main.body.find_child("EventChoice",true,false)
	pick.select(0)
	pick.item_selected.emit(0)
	var remove=main.body.find_child("DeleteEvent",true,false)
	check(remove.disabled,"mismatched selector blocks deletion")
	main.body.find_child("OpenEvent",true,false).pressed.emit()
	check(main.section==1 and main.event_id==cfg.id and main.active.locked(),"opened correct live event in configuration")
	remove=main.body.find_child("DeleteEvent",true,false)
	remove.pressed.emit()
	var typed=main.body.find_child("DeleteID",true,false)
	var ack=main.body.find_child("DeleteAcknowledge",true,false)
	var submit=main.body.find_child("ConfirmDelete",true,false)
	check(submit.disabled and ack.visible,"locked event requires acknowledgement")
	typed.text=cfg.id.to_lower()
	typed.text_changed.emit(typed.text)
	ack.button_pressed=true
	submit.pressed.emit()
	check(submit.disabled and main.event_id==cfg.id,"incorrect ID rejected even if signaled")
	main.body.find_child("CancelDelete",true,false).pressed.emit()
	check(typed.text=="" and not ack.button_pressed and submit.disabled and main.active.storage.digest==digest_before,"cancel clears confirmation")
	remove.pressed.emit()
	typed.text=cfg.id
	typed.text_changed.emit(typed.text)
	check(submit.disabled,"correct ID alone insufficient for locked event")
	ack.button_pressed=true
	check(not submit.disabled,"fully confirmed deletion enabled")
	submit.pressed.emit()
	check(main.section==1 and main.active==null and main.event_id=="" and not main.screen.visible,"no auto-switch or presentation after deletion")
	check(not DirAccess.dir_exists_absolute(live_path) and main.id_names.keys()==[other.id],"only selected live directory removed")
	var archived=main.Portable.trash_entries(main.data_root)
	check(archived.size()==1 and main.Portable.trash_id(archived[0])==cfg.id,"trash index")
	check(main.Portable.trash_id("../event_BAD.1234567890123456").is_empty(),"reject foreign path")
	check(not main.Portable.move_event(main.data_root,other.id,archived[0],true),"refuse mismatched destination")
	var path:=base.path_join("remaining.json")
	main.write_config(path)
	var rows=JSON.parse_string(FileAccess.get_file_as_string(path)).events
	check(rows.size()==1 and rows[0].id==other.id,"web export omits deleted event")
	main.find_child("OpenEvent",true,false).pressed.emit()
	check(main.section==1 and main.active.storage.digest==other_digest,"setup open stays on configuration and preserves data")
	main.body.find_child("DeleteEvent",true,false).pressed.emit()
	typed=main.body.find_child("DeleteID",true,false)
	typed.text=other.id
	typed.text_changed.emit(typed.text)
	main.body.find_child("ConfirmDelete",true,false).pressed.emit()
	check(main.active==null and main.id_names.is_empty() and main.section==1,"last deletion returns to creation")
	main.write_config(path)
	check(JSON.parse_string(FileAccess.get_file_as_string(path)).events.is_empty(),"can export empty configuration")
	main.free()
	main=load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	main.muted=true
	check(main.active==null and main.id_names.is_empty() and main.Portable.trash_entries(main.data_root).size()==2,"deleted items stay out after restart")
	main.body.find_child("ShowTrash",true,false).pressed.emit()
	var choice=main.body.find_child("TrashChoice",true,false)
	choice.select(main.Portable.trash_entries(main.data_root).find(archived[0]))
	choice.item_selected.emit(choice.selected)
	main.body.find_child("RestoreEvent",true,false).pressed.emit()
	check(main.id_names.keys()==[cfg.id] and main.id_names[cfg.id]==cfg.name,"restore name and ID")
	main.find_child("OpenEvent",true,false).pressed.emit()
	check(main.section==1 and main.active.storage.digest==digest_before and main.active.winners.size()==30,"restore unchanged journal")
	check(FileAccess.get_sha256(qr_file)==qr_digest and main.active.config.form_url==cfg.form_url,"restore form URL and leave legacy files intact")
	main.open_session(other.id,"live",other,1)
	main.body.find_child("ShowTrash",true,false).pressed.emit()
	main.body.find_child("RestoreEvent",true,false).pressed.emit()
	check(main.Portable.trash_entries(main.data_root).size()==1 and main.note.text.contains("未覆盖"),"same ID never overwritten")
	check(DirAccess.dir_exists_absolute(other_path),"new live event retained")


	print("STAGE ",count," checks, failures ",failures)
	quit(1 if failures else 0)

static func event_template() -> Dictionary:
	return {"id":"STUDIO-DEMO","name":"测试活动","start":"2020-01-01 00:00:00","end":"2099-12-31 23:59:59","claim_url":"https://example.org/ticket","form_url":"https://example.org/form","prizes":[{"name":"星光幸运奖","total":30,"batch":10},{"name":"二等奖","total":5,"batch":5},{"name":"一等奖","total":1,"batch":1}]}


func event_inputs(panel:Control) -> Array:
	var inputs:=panel.find_children("*","LineEdit",true,false)
	var ordered:=[]
	for caption in ["活动 ID","领号链接","问卷链接","票根横幅","活动日期","报名开始","报名截止"]:
		for entry in inputs:
			if entry.accessibility_name.begins_with(caption+"，"):
				ordered.append(entry)
	return ordered
