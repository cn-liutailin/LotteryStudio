extends RefCounted
const Core=preload("res://core/lottery.gd")
const Codec=preload("res://core/codec.gd")
const Journal=preload("res://core/journal.gd")
const Limits=preload("res://core/zip_limits.gd")

static func _entry(zip:ZIPPacker,name:String,data:PackedByteArray) -> bool:
	return not data.is_empty() and zip.start_file(name)==OK and zip.write_file(data)==OK and zip.close_file()==OK

static func save(db,path:String) -> bool:
	if db.blocked or db.config.is_empty() or FileAccess.file_exists(path):
		return false
	var tmp:=path+".part-"+str(Time.get_ticks_usec())
	var zip:=ZIPPacker.new()
	if zip.open(tmp)!=OK:
		return false
	var meta:={"v":1,"id":db.config.id,"revision":db.storage.revision,"digest":db.storage.digest}
	var ok:=_entry(zip,"manifest.json",JSON.stringify(meta).to_utf8_buffer())
	for i in range(1,db.storage.revision+1):
		for ext in [".json",".json.bak"]:
			var name:String="%08d"%i+ext
			var src:String=db.storage.folder.path_join(name)
			if ext==".json.bak" and not FileAccess.file_exists(src):
				continue
			if not _entry(zip,name,FileAccess.get_file_as_bytes(src)):
				ok=false
				break
		if not ok: break
	if zip.close()!=OK: ok=false
	if ok:
		var check:=inspect(tmp,db.storage.folder.get_base_dir())
		ok=check.get("digest","")==db.storage.digest
	if ok and not FileAccess.file_exists(path) and DirAccess.rename_absolute(tmp,path)==OK:
		return true
	DirAccess.remove_absolute(tmp)
	return false

static func _extract(path:String,stage:String) -> Dictionary:
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>96000000 or not Limits.bounded(file,32001):
		return {}
	file.close()
	var zip:=ZIPReader.new()
	if zip.open(path)!=OK: return {}
	var seen:={}
	var pattern:=RegEx.create_from_string("^[0-9]{8}[.]json([.]bak)?$")
	var meta:={}
	for name in zip.get_files():
		if seen.has(name): return {}
		seen[name]=true
		if name=="manifest.json":
			var data=JSON.parse_string(zip.read_file(name).get_string_from_utf8())
			if not data is Dictionary or data.get("v")!=1: return {}
			meta=data
			continue
		if not pattern.search(name): return {}
		var dest:=FileAccess.open(stage.path_join(name),FileAccess.WRITE)
		if not dest or not dest.store_buffer(zip.read_file(name)): return {}
		dest.close()
	zip.close()
	var log=Journal.new(stage)
	var ops:Array=log.read_all()
	if log.error or ops.is_empty(): return {}
	var id:=""
	var people:={}
	var winners:={}
	var rounds:=0
	var pending:=false
	var cfg:={}
	var fingerprint:=""
	for op in ops:
		match op.get("kind"):
			"setup":
				var c=op.get("config")
				if not c is Dictionary or not c.get("id") is String or not Codec.valid_event(c.id) or c.id==Codec.DEMO or (id!="" and c.id!=id): return {}
				if not c.has_all(["name","form_url","start","end","prizes"]) or not c.prizes is Array: return {}
				for key in ["name","form_url","start","end","claim_url","event_date","ticket_title","wjx_activity","banner_url"]:
					if not c.get(key,"") is String: return {}
				for prize in c.prizes:
					if not prize is Dictionary or not prize.get("name") is String or not prize.has_all(["total","batch"]): return {}
					if typeof(prize.total) not in [TYPE_INT,TYPE_FLOAT] or typeof(prize.batch) not in [TYPE_INT,TYPE_FLOAT]: return {}
				if Core.check_config(c)!="": return {}
				if people and c.prizes!=cfg.prizes: return {}
				id=c.id
				cfg=c
			"lock":
				if id=="" or people or op.get("source")=="synthetic" or not op.get("people") is Array or op.people.is_empty(): return {}
				var keys:=PackedStringArray()
				for p in op.people:
					if not p is Dictionary or not p.has_all(["key","id","type","display","ticket","name","qr"]) or people.has(p.key): return {}
					for field in ["key","id","type","display","ticket","name","qr"]:
						if not p[field] is String: return {}
					var ids:=Codec.identifiers(id,p.type,p.id)
					if ids.key!=p.key or ids.ticket!=p.ticket or ids.qr!=p.qr: return {}
					people[p.key]=true
					keys.append(p.key)
				keys.sort()
				fingerprint=(id+"\n"+"\n".join(keys)).sha256_text()
				if op.get("hash")!=fingerprint: return {}
			"draw":
				if pending or not people or not op.has_all(["prize","ts","published","keys_drawn"]) or op.published or op.get("pool_hash")!=fingerprint: return {}
				if typeof(op.prize) not in [TYPE_INT,TYPE_FLOAT] or not op.keys_drawn is Array or op.keys_drawn.is_empty() or op.prize<0 or op.prize>=cfg.prizes.size(): return {}
				for k in op.keys_drawn:
					if not people.has(k) or winners.has(k): return {}
					winners[k]="pending"
				rounds+=1
				pending=true
			"publish":
				if not pending or op.get("round")!=rounds: return {}
				pending=false
			"status":
				if not op.has_all(["key","state","ts","reason"]) or winners.get(op.key)!="pending" or op.state not in ["expired","invalid","redeemed"]: return {}
				winners[op.key]=op.state
			_: return {}
	if id=="" or (meta and (meta.get("id")!=id or meta.get("revision")!=log.revision or meta.get("digest")!=log.digest)): return {}
	return {"id":id,"name":cfg.name,"digest":log.digest,"revision":log.revision,"people":people.size(),"rounds":rounds,"pending":pending,"legacy":meta.is_empty(),"warning":log.warning}

# Always re-read after confirmation. A changed archive must never replace the preview.
static func inspect(path:String,root:="",expected:="") -> Dictionary:
	var base:String=root if root else OS.get_user_data_dir()
	var stage:=base.path_join(".restore-"+str(Time.get_ticks_usec()))
	if DirAccess.dir_exists_absolute(stage) or DirAccess.make_dir_recursive_absolute(stage)!=OK: return {}
	var result:=_extract(path,stage)
	if expected!="":
		if result and result.digest==expected:
			var dst:=base.path_join("live/event_"+str(result.id))
			if DirAccess.make_dir_recursive_absolute(dst.get_base_dir())==OK and not DirAccess.dir_exists_absolute(dst) and DirAccess.rename_absolute(stage,dst)==OK:
				return result
		result={}
	for name in DirAccess.get_files_at(stage):
		DirAccess.remove_absolute(stage.path_join(name))
	DirAccess.remove_absolute(stage)
	return result
