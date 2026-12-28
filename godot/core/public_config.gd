extends RefCounted

static func activity(raw:String) -> String:
	var s:=raw.strip_edges()
	if RegEx.create_from_string("^[A-Za-z0-9_-]{1,64}$").search(s):
		return s
	var m:=RegEx.create_from_string("(?:^|[\"'])https://tp[.]wjx[.]com/handler/jqemed[.]ashx[?]activity=([A-Za-z0-9_-]{1,64})(?:&|[\"']|$)").search(s)
	return m.get_string(1) if m else ""

static func issue(cfg:Dictionary) -> String:
	var code:String=cfg.get("wjx_activity","")
	if code=="":
		return ""
	if activity(code)!=code or not RegEx.create_from_string("^https://([a-zA-Z0-9_-]+[.])*wjx[.](cn|com)/").search(cfg.form_url):
		return "请检查问卷星活动码和 HTTPS 问卷链接"
	var m:=RegEx.create_from_string("(?i)^https://[^/]+/(vm|vj)/([a-z0-9_-]+)[.]aspx([?#]|$)").search(cfg.form_url)
	if m and m.get_string(2)!=code:
		return "嵌入活动码与问卷链接不一致"
	return ""

static func export_event(cfg:Dictionary,locked:bool) -> Dictionary:
	var result:={"status":"closed" if locked else "open"}
	for key in ["id","name","ticket_title","start","end","event_date","banner_url","form_url","wjx_activity"]:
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
