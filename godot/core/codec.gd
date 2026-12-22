extends RefCounted

const ABC = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const DEMO = "STUDIO-DEMO"

static func matches(value, pattern: String) -> bool:
	if typeof(value) != TYPE_STRING:
		return false
	var regex := RegEx.new()
	return regex.compile(pattern) == OK and regex.search(value) != null

static func valid_event(id) -> bool:
	return matches(id, "^[A-Z0-9][A-Z0-9_-]{2,47}\\z")

static func date_valid(value: String) -> bool:
	if not matches(value, "^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}\\z"):
		return false
	var unix := Time.get_unix_time_from_datetime_string(value.replace(" ", "T"))
	return Time.get_datetime_string_from_unix_time(unix, true) == value

static func time_text(value: String) -> String:
	# Wall clock in UTC+8, including the common unpadded Excel/WPS export.
	var text := value.strip_edges().replace("/", "-").replace("T", " ").trim_suffix("+08:00")
	var re := RegEx.new()
	re.compile("^([0-9]{4})-([0-9]{1,2})-([0-9]{1,2}) +([0-9]{1,2}):([0-9]{2})(?::([0-9]{2}))?$")
	var m := re.search(text)
	if not m:
		return ""
	var parts := []
	for i in range(1,7):
		parts.append(int(m.get_string(i)))
	var out := "%04d-%02d-%02d %02d:%02d:%02d" % parts
	return out if date_valid(out) else ""

static func identifiers(event_id: String, role: String, number: String) -> Dictionary:
	var raw := ("LS1|%s|%s|%s" % [event_id, role, number]).sha256_buffer()
	var bits := 0
	var buffer := 0
	var code := ""
	for byte in raw:
		buffer = (buffer << 8) | byte
		bits += 8
		while bits >= 5:
			bits -= 5
			code += ABC[(buffer >> bits) & 31]
		if code.length() >= 12:
			break
		buffer &= (1 << bits) - 1
	var short := code.substr(0,4) + "-" + code.substr(4,4)
	var key := raw.hex_encode().to_upper()
	return {"key":key, "ticket":short, "suffix":code.substr(8,4), "qr":"LS1:"+event_id+":"+key}

static func validate(c, cfg: Dictionary) -> String:
	if not c is Dictionary:
		return "凭证不是 JSON 对象"
	if c.get("v") != 1:
		return "凭证版本无效"
	if c.get("event") != cfg.id:
		return "活动不匹配"
	if c.get("type") not in ["student","staff"]:
		return "身份类型无效"
	if not matches(c.get("id"), "^[0-9]{10}\\z"):
		return "学工号应为十位数字文本"
	var year := int(c.id.left(4))
	if year < int(cfg.min_year) or year > int(cfg.max_year):
		return "入学或入职年份越界"
	if not c.get("name") is String or c.name.strip_edges().is_empty() or c.name.length() > 60 or matches(c.name,".*[\\x00-\\x1f\\x7f]"):
		return "姓名无效"
	if typeof(c.get("ts")) not in [TYPE_FLOAT,TYPE_INT] or c.ts < 0 or c.ts > 9999999999999 or c.ts != floor(c.ts):
		return "生成时间无效"
	if c.get("ticket") != identifiers(c.event, c.type, c.id).ticket:
		return "号码与学工号不符"
	return ""

static func participant(c: Dictionary) -> Dictionary:
	var p := identifiers(c.event,c.type,c.id)
	p.merge({"name":c.name.strip_edges(),"id":c.id,"type":c.type,"display":p.ticket})
	return p

static func demo_people(n := 1000) -> Array:
	var list := []
	for i in n:
		var role := "staff" if i%5 == 0 else "student"
		list.append(participant({"name":"演示嘉宾 %03d"%(i+1),"id":"2025%06d"%(i+1),"event":DEMO,"type":role}))
	return list
