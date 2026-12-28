extends SceneTree
const Core = preload("res://core/lottery.gd")
const Importer = preload("res://core/importer.gd")
const C = preload("res://core/codec.gd")
var failures:=0
var checks:=0
var work:=""

func expect(value:bool, label:String):
	checks+=1
	if not value:
		printerr("FAIL "+label)
		failures+=1

func _init():
	work="user://test_"+str(int(Time.get_unix_time_from_system()*1000000))
	var fixture=ProjectSettings.globalize_path("res://").path_join("../tests/")
	var v=JSON.parse_string(FileAccess.get_file_as_string(fixture+"vectors.json"))
	for item in v:
		var c=item.credential
		var p=C.identifiers(c.event,c.type,c.id)
		expect(p.key==item.key and p.suffix==item.suffix and p.qr==item.qr and p.ticket==c.ticket,"JS / Godot vector")
	expect(C.valid_event("GALA-20261231-001") and not C.valid_event("../abc"),"id safety")
	expect(C.time_text("2026/1/9 7:08")=="2026-01-09 07:08:00","time normalization")
	expect(C.time_text("2026-12-31T12:59:00+08:00")=="2026-12-31 12:59:00","ISO")
	var s=Core.new(work)
	expect(s.setup(event_template()),"setup")
	expect(not s.draw(0,1),"block before lock")
	# One campus number may only enter once, also across old LS1 formats.
	var mixed=Importer.new()
	mixed.headers=PackedStringArray(["time","ticket"])
	var legacy:=[]
	for kind in ["campus","staff","student"]:
		var idnum:="0000112233"
		var token={"v":1,"event":C.DEMO,"type":kind,"name":"样例甲","id":idnum,"ts":1001,"ticket":C.identifiers(C.DEMO,kind,idnum).ticket}
		expect(C.validate(token,s.config)=="","valid format "+kind)
		legacy.append(C.participant(token))
		mixed.rows.append(["2026-01-01 10:00:00",JSON.stringify(token)])
	var survey=Importer.new()
	if OS.get_name()=="Windows":
		var path=work+"/问卷.csv"
		var file=FileAccess.open(path,FileAccess.WRITE)
		# GBK header and a quoted field containing a comma and escaped quotes.
		file.store_buffer(PackedByteArray([204, 225, 189, 187, 180, 240, 190, 237, 202, 177, 188, 228, 44, 179, 233, 189, 177, 198, 190, 214, 164, 13, 10, 50, 48, 50, 54, 47, 49, 47, 49, 32, 49, 48, 58, 48, 48, 58, 48, 48, 44, 34, 123, 34, 34, 110, 97, 109, 101, 34, 34, 58, 34, 34, 188, 215, 44, 210, 210, 34, 34, 163, 253, 34, 13, 10]))
		file.close()
		expect(survey.load_file(path)=="" and survey.headers[1]=="抽奖凭证" and survey.rows[0][1]=='{"name":"甲,乙"｝' and survey.source_hash==FileAccess.get_sha256(path),"legacy GBK survey and source hash")
	survey.headers=mixed.headers
	var raw:String=mixed.rows[0][1]
	survey.rows=[[mixed.rows[0][0],raw.left(-1)+"｝"],[mixed.rows[0][0],raw.left(-1)]]
	var repaired=survey.process(s.config,1,0)
	expect(repaired.people.size()==1 and repaired.rejected.size()==1 and repaired.rejected[0][0]==3,"accept full-width closing brace only, reject incomplete token")
	var merged=mixed.process(s.config,1,0)
	expect(merged.people.size()==1 and merged.duplicates==2 and merged.people[0].ticket==legacy[0].ticket,"one ID, first valid ticket")
	expect(not s.lock_pool(legacy,"duplicate"),"refuse duplicate campus ID at lock")
	var old=Core.new(work+"_old")
	expect(old.setup(event_template()) and old.lock_pool([legacy[1]],"old") and old.draw(0,1) and old.publish() and old.find(legacy[1].qr)==[legacy[1].key],"legacy QR")
	mixed.rows[2][1]=mixed.rows[2][1].replace("样例甲","样例乙")
	var conflict=mixed.process(s.config,1,0)
	expect(conflict.conflicts==1 and conflict.people.is_empty() and conflict.rejected.size()==3,"cross-format names conflict")

	var data=Importer.new()
	expect(data.load_file(fixture+"rehearsal.csv")=="","CSV read")
	var days=Importer.new()
	days.headers=["提交时间","凭证"]
	days.rows=[["2026/12/27",data.rows[0][2]]]
	var period=s.config.duplicate(true)
	expect(days.process(period,1,0).people.size()==1,"whole date")
	period.start="2026-12-27 09:00:00"
	period.end="2026-12-27 12:00:00"
	var partial=days.process(period,1,0)
	expect(partial.partial_days==1 and partial.people.is_empty(),"partial date blocked")
	expect(days.process(period,1,0,true).people.size()==1,"confirmed date")
	for stamp in ["2026/12/26","2026/12/27 12:00:01","2026/13/27"]:
		days.rows[0][0]=stamp
		expect(days.process(period,1,0,true).people.is_empty(),"reject "+stamp)
	var result=data.process(s.config,2,1)
	print("CSV: ",result.total," records / ",result.people.size()," accepted / ",result.rejected.size()," excluded")
	expect(result.total==109 and result.people.size()==100 and result.rejected.size()==9 and result.conflicts==1 and result.duplicates==1,"CSV import")
	expect(not data.process(s.config,1,1).fatal.is_empty(),"same column")
	expect(s.lock_pool(result.people,result.source,9),"lock")
	expect(not s.setup(s.config),"block setup after lock")
	expect(not s.lock_pool(result.people,"again"),"block relock")
	expect(not s.draw(1,6) and not s.draw(0,0),"block overdraft")
	expect(s.draw(0,10),"first ten")
	var original=s.rounds[0].keys_drawn.duplicate()
	var k=original[0]
	var p=s.pool[k]
	expect(not s.draw(0,10) and s.find(p.qr).is_empty(),"no redraw or premature search")
	s=Core.new(work)
	expect(not s.blocked and s.unpublished() and s.rounds[0].keys_drawn==original,"resume pending")
	expect(s.publish(),"reveal")
	expect(s.find(p.qr)==[k] and s.find(p.ticket)==[k] and s.find(p.name)==[k] and s.find(p.id)==[k],"scan and manual")
	expect(s.find(p.qr.replace("STUDIO-DEMO","BAD")).is_empty(),"wrong event")
	expect(s.change_status(k,"redeemed","学校凭证") and not s.change_status(k,"redeemed","重复"),"single redemption")
	expect(s.change_status(original[1],"invalid","核验失败") and s.slots(0)==21,"invalid releases one seat")
	for n in [10,10,1]:
		expect(s.draw(0,n) and s.publish(),"next round "+str(n))
	expect(not s.draw(0,1),"quota reached")
	expect(s.draw(1,5) and s.publish() and s.draw(2,1) and s.publish(),"other prizes")
	s=Core.new(work)
	expect(s.rounds.size()==6 and s.winners.size()==37 and s.slots(0)==0 and s.winners[k].state=="redeemed" and s.eligible_count()==63,"unique across rounds and restart")
	expect(s.export_csv(work+"/out.csv"),"report")
	var csv_bytes:=FileAccess.get_file_as_bytes(work+"/out.csv")
	var expected:=PackedByteArray([0xEF,0xBB,0xBF])
	expected.append_array("活动,轮次,奖项,".to_utf8_buffer())
	expect(csv_bytes.slice(0,expected.size())==expected,"exactly one UTF-8 BOM before Chinese CSV headers")
	var out=Importer.new()
	expect(out.load_file(work+"/out.csv").is_empty() and out.rows.size()==37,"report readback")
	expect(out.headers.size()==11 and out.headers[0]=="活动" and out.headers[6]=="学工号","BOM-free CSV column names on import")
	expect(out.rows.any(func(row):return row[2]=="星光幸运奖" and row[5]==p.name and row[10]=="学校凭证"),"Chinese prize, name and reason survive CSV export")
	var last=work+"/%08d.json"%s.storage.revision
	var f=FileAccess.open(last,FileAccess.WRITE)
	f.store_string("broken")
	f.close()
	var recovered=Core.new(work)
	expect(not recovered.blocked and not recovered.storage.warning.is_empty() and recovered.storage.digest==s.storage.digest,"recover from mirror")
	f=FileAccess.open(last+".bak",FileAccess.WRITE)
	f.store_string("broken")
	f.close()
	expect(Core.new(work).blocked,"refuse double corruption")
	for file in DirAccess.get_files_at(work):
		DirAccess.remove_absolute(work+"/"+file)
	DirAccess.remove_absolute(work)
	print("Checks: ",checks,", failures: ",failures)
	quit(1 if failures else 0)

static func event_template() -> Dictionary:
	return {"id":"STUDIO-DEMO","name":"测试活动","start":"2020-01-01 00:00:00","end":"2099-12-31 23:59:59","form_url":"https://example.org/form","prizes":[{"name":"星光幸运奖","total":30,"batch":10},{"name":"二等奖","total":5,"batch":5},{"name":"一等奖","total":1,"batch":1}]}

