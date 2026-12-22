extends RefCounted
const Journal = preload("res://core/journal.gd")
const Codec = preload("res://core/codec.gd")
var storage
var config := {}
var pool := {}
var fingerprint := ""
var rounds := []
var winners := {}
var blocked := false
var error := ""
var crypto := Crypto.new()

static func demo_config() -> Dictionary:
	var cfg:=event_template()
	cfg["demo_schedule"]=true
	cfg.prizes=[]
	for title in ["第一轮抽奖","第二轮抽奖","第三轮抽奖"]:
		cfg.prizes.append({"name":title,"total":10,"batch":10})
	return cfg

func scheduled() -> bool:
	return config.get("id","")==Codec.DEMO and config.get("demo_schedule",false)

static func event_template() -> Dictionary:
	return {"id":Codec.DEMO,"name":"星愿之夜 · 演示场","start":"2020-01-01 00:00:00","end":"2099-12-31 23:59:59","min_year":1900,"max_year":2099,"form_url":"","prizes":[{"name":"星光幸运奖","total":30,"batch":10},{"name":"二等奖","total":5,"batch":5},{"name":"一等奖","total":1,"batch":1}]}

static func check_config(cfg: Dictionary) -> String:
	if not Codec.valid_event(cfg.id) or cfg.name.strip_edges().is_empty() or cfg.name.length() > 36:
		return "活动名限 1–36 字，ID 限 3–48 位大写字母、数字、横线或下划线，首位为字母或数字"
	if not Codec.date_valid(cfg.start) or not Codec.date_valid(cfg.end) or cfg.start >= cfg.end:
		return "请检查起止时间，格式为 YYYY-MM-DD HH:MM:SS"
	if int(cfg.min_year) < 1000 or int(cfg.max_year) > 9999 or int(cfg.min_year) > int(cfg.max_year):
		return "请检查学工号年份"
	if cfg.id != Codec.DEMO and not Codec.matches(cfg.form_url,"^https://[^ /?#]+/[^ ]*$"):
		return "请填写完整的 HTTPS 问卷链接"
	var names := {}
	if cfg.prizes.is_empty():
		return "至少需要一种奖项"
	for p in cfg.prizes:
		if p.name.strip_edges().is_empty() or p.name.length()>18 or names.has(p.name) or int(p.total)<1 or int(p.total)>30000 or int(p.batch)<1 or int(p.batch)>100:
			return "奖项名请勿重复，限 18 字。名额 1–30000，每批 1–100"
		names[p.name] = true
	return ""

func _init(path: String):
	storage = Journal.new(path)
	for op in storage.read_all():
		_apply(op)
	if storage.error:
		_fail(storage.error,true)

func _fail(reason: String, permanent := false) -> bool:
	error = reason
	blocked = blocked or permanent
	return false

func _commit(op: Dictionary) -> bool:
	if blocked:
		return false
	if not storage.append(op):
		return _fail(storage.error,true)
	_apply(op)
	error = ""
	return true

func _apply(op: Dictionary) -> void:
	match op.kind:
		"setup":
			config = op.config
		"lock":
			fingerprint = op.hash
			for p in op.people:
				pool[p.key] = p
		"draw":
			rounds.append(op)
			for k in op.keys_drawn:
				winners[k] = {"prize":int(op.prize),"round":rounds.size(),"state":"pending","ts":op.ts,"changed":"","reason":""}
		"publish":
			rounds.back().published = true
		"status":
			winners[op.key].state = op.state
			winners[op.key].changed = op.ts
			winners[op.key].reason = op.reason
		_:
			_fail("无法识别存档操作",true)

func setup(cfg: Dictionary) -> bool:
	if locked() or (config and cfg.id != config.id):
		return _fail("活动已锁定或 ID 不符")
	var issue := check_config(cfg)
	if issue:
		return _fail(issue)
	return _commit({"kind":"setup","config":cfg.duplicate(true)})

func locked() -> bool:
	return not fingerprint.is_empty()

func lock_pool(people: Array, source: String, excluded := 0) -> bool:
	if locked() or people.is_empty() or config.is_empty():
		return _fail("名单为空或已锁定")
	var keys := {}
	var codes := {}
	var ids := PackedStringArray()
	for p in people:
		var check := Codec.identifiers(config.id,p.type,p.id)
		if keys.has(p.key) or codes.has(p.display) or check.key != p.key or check.ticket != p.ticket:
			return _fail("名单重复或号码冲突")
		keys[p.key] = true
		codes[p.display] = true
		ids.append(p.key)
	ids.sort()
	var fp: String = (config.id+"\n"+"\n".join(ids)).sha256_text()
	return _commit({"kind":"lock","hash":fp,"people":people.duplicate(true),"source":source,"excluded":excluded})

func unpublished() -> bool:
	return not rounds.is_empty() and not rounds.back().published

func slots(index: int) -> int:
	var available := int(config.prizes[index].total)
	for w in winners.values():
		if w.prize == index and w.state not in ["invalid","expired"]:
			available -= 1
	return available

func eligible_count() -> int:
	return pool.size()-winners.size()

func _uniform(n: int) -> int:
	@warning_ignore("integer_division")
	var limit := (4294967296 / n) * n
	while true:
		var data := crypto.generate_random_bytes(4)
		if data.size() != 4:
			return -1
		var x := data.decode_u32(0)
		if x < limit:
			return x % n
	return -1

func draw(index: int, count: int) -> bool:
	if blocked:
		return false
	if unpublished() or not locked() or index < 0 or index >= config.prizes.size():
		return _fail("请先锁定名单并公布上一轮结果")
	if scheduled() and (index!=rounds.size() or count!=10):
		return _fail("演示场按顺序开奖，每轮固定抽取 10 名")
	if count < 1 or count > 100 or count > slots(index) or count > eligible_count():
		return _fail("人数须在 1–100 之间，且不得超过剩余名额或候选人数")
	var candidates := []
	for k in pool:
		if not winners.has(k):
			candidates.append(k)
	var selected := []
	for i in count:
		var idx := _uniform(candidates.size())
		if idx == -1:
			return _fail("随机源不可用")
		selected.append(candidates[idx])
		candidates[idx] = candidates.back()
		candidates.pop_back()
	var refill := 0
	for w in winners.values():
		if w.prize == index:
			refill += 1
	refill = maxi(0,refill+count-int(config.prizes[index].total))
	return _commit({"kind":"draw","prize":index,"keys_drawn":selected,"eligible":eligible_count(),"extra":refill,"ts":Time.get_datetime_string_from_system(true)+"Z","published":false,"algorithm":"fy-u32-v1","pool_hash":fingerprint})

func publish() -> bool:
	if not unpublished():
		return _fail("当前没有待公布结果")
	return _commit({"kind":"publish","round":rounds.size()})

func find(raw: String) -> Array:
	var q := raw.strip_edges()
	if q.is_empty() or q.length() > 160:
		return []
	var found := []
	for k in winners:
		var p = pool[k]
		if not rounds[winners[k].round-1].published:
			continue
		if q.to_upper() == p.qr or q.to_upper().replace("-","") == p.ticket.replace("-","") or q == p.id or q == p.name:
			found.append(k)
	return found

func change_status(k: String, status: String, reason: String) -> bool:
	if not winners.has(k) or winners[k].state != "pending" or not rounds[winners[k].round-1].published:
		return _fail("未公布、未中奖或已处理")
	if status not in ["redeemed","invalid","expired"] or reason.strip_edges().is_empty():
		return _fail("请填写处理依据")
	return _commit({"kind":"status","key":k,"state":status,"ts":Time.get_datetime_string_from_system(true)+"Z","reason":reason})

static func safe_cell(value) -> String:
	var s := str(value)
	if s.strip_edges().left(1) in ["=","+","-","@"]:
		return "'"+s
	return s

func export_csv(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if not f:
		return false
	f.store_string("\uFEFF")
	f.store_csv_line(["活动","轮次","奖项","抽奖号","识别码","身份","姓名","学工号","开奖UTC","状态","处理UTC","依据"])
	for k in winners:
		var w = winners[k]
		if not rounds[w.round-1].published:
			continue
		var p = pool[k]
		var row := PackedStringArray()
		for x in [config.id,w.round,config.prizes[w.prize].name,p.ticket,p.suffix,p.type,p.name,p.id,w.ts,w.state,w.changed,w.reason]:
			row.append(safe_cell(x))
		f.store_csv_line(row)
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	return ok
