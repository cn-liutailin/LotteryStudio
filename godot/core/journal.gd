extends RefCounted
# One immutable file per committed action. Only the primary filename commits an action.
# Replica recovery is permitted only for a committed filename. Orphan temporary files are ignored.
var folder: String
var revision := 0
var digest := ""
var error := ""
var warning := ""

func _init(path: String):
	folder = path
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		error = "无法创建活动数据目录"

func _write(path: String, text: String) -> bool:
	var f := FileAccess.open(path,FileAccess.WRITE)
	if not f:
		return false
	f.store_string(text)
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	return ok and FileAccess.get_file_as_string(path) == text

func append(action: Dictionary) -> bool:
	if not error.is_empty():
		return false
	var path := folder.path_join("%08d.json" % (revision + 1))
	if FileAccess.file_exists(path):
		error = "已有更新记录，请重新加载"
		return false
	var payload := JSON.stringify({"v":1,"seq":revision+1,"prev":digest,"time":Time.get_datetime_string_from_system(true)+"Z","action":action})
	var message := payload.sha256_text()
	var record := JSON.stringify({"sha256":message,"body":payload})
	if not _write(path+".tmp",record) or not _write(path+".bak",record):
		error = "写入或回读失败，未提交。检查磁盘后重新打开活动"
		return false
	if DirAccess.rename_absolute(path+".tmp",path) != OK:
		error = "提交失败，请重新加载活动"
		return false
	digest = message
	revision += 1
	return true

func _json(text: String):
	var parser := JSON.new()
	return parser.data if parser.parse(text) == OK else null

func _decode(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var record = _json(FileAccess.get_file_as_string(path))
	if not record is Dictionary or not record.get("body") is String or record.get("sha256") != record.body.sha256_text():
		return {}
	var body = _json(record.body)
	if not body is Dictionary or body.get("v") != 1 or body.get("prev") != digest or body.get("seq") != revision+1 or not body.get("action") is Dictionary:
		return {}
	return {"digest":record.sha256,"action":body.action}

func read_all() -> Array:
	var actions := []
	if not error.is_empty():
		return actions
	var names := DirAccess.get_files_at(folder)
	names.sort()
	for filename in names:
		if filename.ends_with(".json.bak"):
			var main := folder.path_join(filename.trim_suffix(".bak"))
			if not FileAccess.file_exists(main) and not FileAccess.file_exists(main+".tmp"):
				error = "正式记录缺失，不能确认最后一次提交。请恢复备份"
				return []
		if not filename.ends_with(".json"):
			continue
		if filename != "%08d.json"%(revision+1):
			error = "存档序号中断，已停止加载"
			return []
		var path := folder.path_join(filename)
		var item := _decode(path)
		if item.is_empty():
			item = _decode(path+".bak")
			warning = "使用校验通过的备份恢复了记录 %d" % (revision+1)
		if item.is_empty():
			error = "存档及备份异常，已阻止开奖  ·  " + filename
			return []
		actions.append(item.action)
		revision += 1
		digest = item.digest
	return actions
