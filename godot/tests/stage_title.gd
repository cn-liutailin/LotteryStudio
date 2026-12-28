extends SceneTree
const Stage=preload("res://ui/stage.gd")
func _initialize():
	run.call_deferred()

func run():
	var cfg:={"name":"校园晚会"}
	if Stage.activity_title(cfg)!="校园晚会":
		quit(1)
		return
	cfg.ticket_title="校园\n晚会"
	if Stage.activity_title(cfg)!=cfg.ticket_title:
		quit(1)
		return
	var original:="2026 年度活力北青\n之星表彰活动\n暨新年晚会"
	cfg.ticket_title=original
	var title:=Stage.activity_title(cfg)
	if title!="2026 年度活力北青\n之星表彰活动暨新年晚会" or cfg.ticket_title!=original:
		quit(1)
		return
	var surface:=SubViewport.new()
	root.add_child(surface)
	surface.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var stage:=Stage.new()
	surface.add_child(stage)
	stage.view={"mode":"ready","practice":false,"title":title,"hint":"扭蛋就绪  ·  敬请期待","footer":"","still":true}
	for dims in [Vector2i(960,540),Vector2i(720,540)]:
		surface.size=dims
		stage.size=dims
		stage.sync_frame(0.)
		for i in 4: await RenderingServer.frame_post_draw
		var dir:=OS.get_environment("CAP_DIR")
		if dir: surface.get_texture().get_image().save_png(dir.path_join("title-%d.png"%dims.x))
		# Compare identical text against the draw screen, including color and baselines.
		var header:=Rect2i(0,0,dims.x,92)
		for text in [title,"校园晚会"]:
			var parts:PackedStringArray=text.split("\n")
			var reference:PackedByteArray
			for mode in ["charge","ready"]:
				stage.view.mode=mode
				stage.view.title=parts[0] if mode=="charge" else text
				stage.view.item_name=parts[1] if mode=="charge" and parts.size()>1 else ""
				stage.sync_frame(0.)
				for i in 3: await RenderingServer.frame_post_draw
				var pixels:=surface.get_texture().get_image().get_region(header).get_data()
				if mode=="charge":
					reference=pixels
				elif pixels!=reference:
					printerr("Mismatched title ",dims,text)
					quit(1)
					return
	print("Stage titles PASS")
	quit()
