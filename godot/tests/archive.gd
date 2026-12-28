extends SceneTree
const A=preload("res://core/archive.gd")
const P=preload("res://core/public_config.gd")
const C=preload("res://core/codec.gd")
const Core=preload("res://core/lottery.gd")
var failures:=0
func check(ok:bool,label:String):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _init():
	var root:=OS.get_user_data_dir().path_join("archive-"+str(Time.get_ticks_usec()))
	var db=Core.new(root.path_join("src"))
	var cfg=preload("res://tests/run.gd").event_template()
	cfg.id="TEST-01"
	cfg.ticket_title="上行\n下行"
	cfg.form_url="https://www.wjx.cn/vm/YrZQG9Z.aspx"
	cfg.wjx_activity=P.activity("<script type='text/javascript' src='https://tp.wjx.com/handler/jqemed.ashx?activity=YrZQG9Z&width=750&source=iframe'></script>")
	check(cfg.wjx_activity=="YrZQG9Z" and P.activity("<script>alert(1)</script>")=="","snippet")
	check(db.setup(cfg),"setup")
	cfg.wjx_activity="OTHER"
	check(not db.setup(cfg),"mismatch")
	check(P.export_event(db.config,true).ticket_title==cfg.ticket_title,"title")
	check(not P.export_event(db.config,true).has("prizes"),"private")
	var person=C.participant({"event":cfg.id,"name":"模拟","type":"student","id":"0000123456"})
	check(db.lock_pool([person],"fixture") and db.draw(0,1),"draw")
	var path:=root.path_join("test.zip")
	check(A.save(db,path) and not A.save(db,path),"save and prevent overwrite")
	check(A.inspect(path).get("pending",false),"pending")
	check(A.inspect(path,root,"changed").is_empty(),"changed")
	check(not A.inspect(path,root,db.storage.digest).is_empty(),"restore")
	check(A.inspect(path,root,db.storage.digest).is_empty(),"collision")
	var restored=Core.new(root.path_join("live/event_TEST-01"))
	check(restored.unpublished() and not restored.draw(0,1) and restored.publish() and restored.change_status(person.key,"redeemed","test"),"recover pending")
	check(A.save(restored,path+"2.zip"),"redeemed")
	var z:=ZIPPacker.new()
	z.open(path+"legacy.zip")
	for file in DirAccess.get_files_at(db.storage.folder):
		z.start_file(file)
		z.write_file(FileAccess.get_file_as_bytes(db.storage.folder.path_join(file)))
		z.close_file()
	z.close()
	check(A.inspect(path+"legacy.zip").get("legacy",false),"legacy")
	z.open(path+"short.zip")
	var original:=ZIPReader.new()
	original.open(path)
	for file in original.get_files():
		if file.begins_with("00000003"): continue
		z.start_file(file)
		z.write_file(original.read_file(file))
		z.close_file()
	z.close()
	check(A.inspect(path+"short.zip").is_empty(),"missing last transaction")
	z.open(path+"bad.zip")
	z.start_file("../escape.json")
	z.write_file("bad".to_utf8_buffer())
	z.close_file()
	z.close()
	check(A.inspect(path+"bad.zip").is_empty(),"traversal")
	print("Archive failures: ",failures)
	quit(1 if failures else 0)
