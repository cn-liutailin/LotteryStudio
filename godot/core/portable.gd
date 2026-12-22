extends RefCounted
## Only operator data travels with the program. Never copy the old process
## lock, log files, renderer cache or unrelated files in the Godot profile.
const FOLDERS := ["live","rehearsal"]
const RECORDS := [".json",".json.bak",".json.tmp"]

static func root() -> String:
	if OS.has_feature("template"):
		return OS.get_executable_path().get_base_dir().path_join("data")
	# Test profiles must never write beside the editor or to a working event.
	var profile:=OS.get_environment("LOTTERY_TEST").replace("\\","/").to_lower()
	if not profile.is_empty() and OS.get_user_data_dir().replace("\\","/").to_lower().begins_with(profile+"/"):
		return OS.get_user_data_dir()
	return ProjectSettings.globalize_path("res://").get_base_dir().path_join("data").simplify_path()

static func _verified(src:String,dst:String) -> bool:
	var digest:=FileAccess.get_sha256(src)
	return not digest.is_empty() and DirAccess.copy_absolute(src,dst)==OK and FileAccess.get_sha256(dst)==digest

static func _copy_events(src:String,dst:String) -> bool:
	var parent:=DirAccess.open(src)
	if not parent or DirAccess.make_dir_absolute(dst)!=OK: return false
	for event in parent.get_directories():
		if parent.is_link(event): return false
		var folder:=DirAccess.open(src.path_join(event))
		var to:=dst.path_join(event)
		if not folder or DirAccess.make_dir_absolute(to)!=OK: return false
		for file in folder.get_files():
			if not RECORDS.any(func(ext): return file.ends_with(ext)): continue
			if folder.is_link(file) or not _verified(folder.get_current_dir().path_join(file),to.path_join(file)):
				return false
	return true

static func prepare(dest:String,legacy:String) -> String:
	# A carried directory always wins over any existing records on the new PC.
	if DirAccess.dir_exists_absolute(dest): return ""
	var temp:=dest+".import-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	if not legacy.is_empty():
		var owner:=legacy.path_join("writer/pid")
		if FileAccess.file_exists(owner) and OS.is_process_running(int(FileAccess.get_file_as_string(owner))):
			return "旧版工作台正在使用数据，请关闭旧版后重新打开。"
	if DirAccess.make_dir_absolute(temp)!=OK:
		return "无法在程序旁创建 data 文件夹。请把整个程序移到可写位置。"
	if not legacy.is_empty() and DirAccess.dir_exists_absolute(legacy):
		var old:=DirAccess.open(legacy)
		if not old: return "旧数据目录不可读，请检查访问权限。"
		var prefs:=legacy.path_join("settings.cfg")
		if FileAccess.file_exists(prefs) and (old.is_link("settings.cfg") or not _verified(prefs,temp.path_join("settings.cfg"))):
			return "旧设置复制校验失败，原文件已保留。"
		for name in FOLDERS:
			var src:=legacy.path_join(name)
			if DirAccess.dir_exists_absolute(src) and (old.is_link(name) or not _copy_events(src,temp.path_join(name))):
				return "活动记录迁移未完成，旧版数据未改动。请检查空间及权限。"
	# The new location becomes active only after every copy has been checked.
	if DirAccess.dir_exists_absolute(dest) or DirAccess.rename_absolute(temp,dest)!=OK:
		return "无法启用新的 data 目录，请检查目录权限或其他实例。"
	return ""

# Keep deleted journals on the same volume. Renaming the whole folder preserves
# revision files, mirrors, and both QR images without rebuilding any records.
const Codec=preload("res://core/codec.gd")

static func trash_id(entry:String) -> String:
	var id:=entry.get_basename().trim_prefix("event_")
	if not Codec.valid_event(id) or id==Codec.DEMO: return ""
	if not Codec.matches(entry.get_extension(),"^[0-9]{16}\\z"): return ""
	return id if entry=="event_"+id+"."+entry.get_extension() else ""

static func trash_entries(base:String) -> Array[String]:
	var entries:Array[String]=[]
	var root_dir:=DirAccess.open(base)
	if not root_dir or not root_dir.dir_exists("trash") or root_dir.is_link("trash"): return entries
	var bin_dir:=DirAccess.open(base.path_join("trash"))
	if not bin_dir: return entries
	for entry in bin_dir.get_directories():
		if not trash_id(entry).is_empty() and not bin_dir.is_link(entry): entries.append(entry)
	entries.sort_custom(func(a,b):return a.get_extension()>b.get_extension())
	return entries

static func move_event(base:String,id:String,entry:String,restore:bool) -> bool:
	if id.is_empty() or trash_id(entry)!=id: return false
	var dir:=DirAccess.open(base)
	if not dir or dir.is_link("live") or dir.is_link("trash"): return false
	var live:="live/event_"+id
	var archived:="trash/"+entry
	var src:=archived if restore else live
	var dst:=live if restore else archived
	if not dir.dir_exists(src) or dir.is_link(src) or dir.is_link(dst): return false
	if dir.dir_exists(dst) or dir.file_exists(dst): return false
	if not dir.dir_exists(dst.get_base_dir()) and dir.make_dir(dst.get_base_dir())!=OK: return false
	return dir.rename(src,dst)==OK
