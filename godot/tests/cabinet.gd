extends SceneTree
# Probe the same point on the flat side as the cabinet rocks under stage lighting.
func _initialize():
	run.call_deferred()

func run():
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(640,640)
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d=true
	root.add_child(viewport)
	var machine=load("res://ui/capsule_machine.tscn").instantiate()
	viewport.add_child(machine)
	var failed:=false
	var folder:=OS.get_environment("CAP_DIR")
	for skin in 3:
		var lo:=1.0
		var hi:=0.0
		for i in 49:
			var t:=0.5+i/24.0
			machine.update_show(t,true,-1.0,skin,false)
			await RenderingServer.frame_post_draw
			var frame:=viewport.get_texture().get_image()
			var pixel:Vector2i=Vector2i(machine.lens.unproject_position(machine.rig.to_global(Vector3(-1.58,-0.62,0))))
			var value:=frame.get_pixelv(pixel).get_luminance()
			if folder and skin==0 and i in [0,23,42]:
				frame.save_png(folder.path_join("frame-%d.png"%i))
			lo=minf(lo,value)
			hi=maxf(hi,value)
		print("Skin ",skin," luminance ",lo," .. ",hi)
		if hi-lo>0.02 or hi<0.15: failed=true
	quit(1 if failed else 0)
