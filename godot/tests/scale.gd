extends SceneTree
const C=preload("res://core/codec.gd")
const Core=preload("res://core/lottery.gd")
const Importer=preload("res://core/importer.gd")
func _init():
	for n in [1000,10000]:
		var path="user://capacity_"+str(Time.get_ticks_usec())
		var s=Core.new(path)
		var cfg=event_template()
		cfg.prizes[0].total=n
		assert(s.setup(cfg))
		var f=FileAccess.open(path+"/in.csv",FileAccess.WRITE)
		f.store_csv_line(["submitted_at","credential"])
		for p in C.demo_people(n):
			f.store_csv_line(["2026-01-01 00:00:00",JSON.stringify({"v":1,"event":C.DEMO,"ticket":p.ticket,"id":p.id,"name":p.name,"type":p.type,"ts":1777777777000})])
		f.close()
		var t0=Time.get_ticks_msec()
		var importer=Importer.new()
		assert(importer.load_file(path+"/in.csv").is_empty())
		var report=importer.process(s.config,1,0)
		assert(report.people.size()==n)
		var t1=Time.get_ticks_msec()
		assert(s.lock_pool(report.people,report.source))
		var t2=Time.get_ticks_msec()
		assert(s.draw(0,10))
		var t3=Time.get_ticks_msec()
		var recovered=Core.new(path)
		assert(recovered.unpublished() and recovered.pool.size()==n and recovered.eligible_count()==n-10)
		print("N=",n," | import ",t1-t0," ms | lock ",t2-t1," ms | draw+commit ",t3-t2," ms | recover ",Time.get_ticks_msec()-t3," ms")
		for file in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path+"/"+file)
		DirAccess.remove_absolute(path)
	quit()

static func event_template() -> Dictionary:
	return {"id":"STUDIO-DEMO","name":"测试活动","start":"2020-01-01 00:00:00","end":"2099-12-31 23:59:59","form_url":"https://example.org/form","prizes":[{"name":"星光幸运奖","total":30,"batch":10},{"name":"二等奖","total":5,"batch":5},{"name":"一等奖","total":1,"batch":1}]}

