extends RefCounted

static func issue(cfg:Dictionary) -> String:
	var field=cfg.get("feishu_field","")
	if not field is String or field.length()>100 or "\n" in field or "\r" in field:
		return "飞书问题名称须为单行，最多 100 字"
	return ""

static func export_event(cfg:Dictionary,locked:bool) -> Dictionary:
	var result:={"status":"closed" if locked else "open"}
	for key in ["id","name","ticket_title","start","end","event_date","banner_url","form_url","feishu_field"]:
		if cfg.has(key):
			result[key]=cfg[key]
	return result

static func export_issues(path:String,rows:Array) -> bool:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if not file:
		return false
	file.store_string("\uFEFF")
	file.store_csv_line(["源行号","排除原因"])
	for row in rows:
		file.store_csv_line([str(row[0]),str(row[1])])
	file.flush()
	return file.get_error()==OK
