extends RefCounted
const Codec = preload("res://core/codec.gd")
var headers := PackedStringArray()
var rows := []
var source_hash := ""
var encoding := "UTF-8"


var sheets:=[]
var excel
func load_file(path: String, sheet:=0) -> String:
	sheets=[]
	excel=null
	headers.clear()
	rows.clear()
	source_hash=""
	encoding="UTF-8"
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() == 0:
		return "请检查文件是否存在并包含数据"
	if file.get_length() > 32000000:
		return "文件超过 32 MB，请仅导出本场数据"
	if path.get_extension().to_lower()=="xlsx":
		excel=preload("res://core/xlsx.gd").new()
		var err:String=excel.open(path,file)
		if err.is_empty():
			sheets=excel.sheets.keys()
			err=excel.read_sheet(sheet)
		excel.zip.close()
		excel.shared.clear()
		if err: return err
		encoding="XLSX"
		headers=excel.records.pop_front()
		rows=excel.records
		source_hash=FileAccess.get_sha256(path)
		return ""
	# Keep the original file untouched and hash its bytes, not the converted stream.
	if OS.get_name()=="Windows" and file.get_buffer(3)!=PackedByteArray([239,187,191]):
		var exe:=preload("res://core/platform_paths.gd").helper_path()
		var output:=[]
		if not FileAccess.file_exists(exe) or OS.execute(exe,["--csv",ProjectSettings.globalize_path(path).simplify_path()],output,false,false)!=0:
			return "无法检测 CSV 编码，请检查 camera 组件或另存为带 BOM 的 UTF-8 CSV。"
		var result:="".join(output).strip_edges()
		if result.begins_with("GB "):
			var bytes:=Marshalls.base64_to_raw(result.substr(3))
			file=FileAccess.create_temp(FileAccess.WRITE_READ,"LotteryStudio-",".csv")
			if file==null or bytes.is_empty() or not file.store_buffer(bytes):
				return "CSV 转码失败，请检查临时目录或另存为 UTF-8 CSV。"
			encoding="GBK / GB18030"
		elif result!="UTF8":
			return "无法识别 CSV 编码，请另存为 UTF-8 CSV 后重新导入。"
	file.seek(0)
	headers = file.get_csv_line()
	if headers.size() == 0:
		return "CSV 缺少表头"
	headers[0] = headers[0].trim_prefix("\uFEFF")
	while file.get_position() < file.get_length():
		var row := file.get_csv_line()
		if row.size() == 1 and row[0].strip_edges().is_empty():
			continue
		rows.append(row)
		if rows.size() > 30000:
			return "请将单次导入控制在三万条以内"
	file.close()
	source_hash = FileAccess.get_sha256(path)
	return "没有答卷" if rows.is_empty() else ""

func process(cfg: Dictionary, credential_col: int, time_col: int, allow_partial_day:=false) -> Dictionary:
	var result := {"partial_days":0,"total":rows.size(),"people":[],"rejected":[],"duplicates":0,"conflicts":0,"collisions":0,"fatal":"","source":source_hash}
	if credential_col == time_col or mini(credential_col,time_col) < 0 or maxi(credential_col,time_col) >= headers.size():
		result.fatal = "请分别指定凭证和平台提交时间列"
		return result
	var seen := {}
	var conflicts := {}
	for i in rows.size():
		var row = rows[i]
		var line_no:int=excel.lines[i] if excel else i+2
		var reason := ""
		var c
		if row.size() != headers.size():
			reason = "列数与表头不符"
		else:
			var s: String = row[credential_col].strip_edges()
			# Normalize only the outer delimiters, never values inside the credential.
			if s.begins_with("｛"): s="{"+s.substr(1)
			if s.ends_with("｝"): s=s.left(-1)+"}"
			var raw:String=row[time_col]
			if excel and excel.numeric_rows[i].has(time_col):
				var days:=raw.to_float()
				if days>=0 and days<2958466:
					raw=Time.get_datetime_string_from_unix_time(roundi((days-excel.epoch)*86400),true)
			var submitted := Codec.time_text(raw)
			if submitted.is_empty() and Codec.matches(raw.strip_edges(),"^[0-9]{4}[-/][0-9]{1,2}[-/][0-9]{1,2}$"):
				var first:=Codec.time_text(raw.strip_edges()+" 00:00:00")
				var last:=first.left(10)+" 23:59:59"
				if first.is_empty():
					reason="平台日期无效"
				elif last<cfg.start or first>cfg.end:
					reason="不在报名时间内"
				elif first<cfg.start or last>cfg.end:
					result.partial_days+=1
					if not allow_partial_day:
						reason="仅有日期，无法确认是否在报名时段内"
			elif submitted.is_empty():
				reason = "平台时间无法解析"
			elif submitted < cfg.start or submitted > cfg.end:
				reason = "不在报名时间内"
			if not reason.is_empty():
				result.rejected.append([line_no,reason])
				continue
			if s.to_utf8_buffer().size() > 1024:
				reason = "凭证超过 1024 字节"
			else:
				var json := JSON.new()
				c = json.data if json.parse(s) == OK else null
				reason = Codec.validate(c,cfg) if c is Dictionary else "凭证格式错误，请核对凭证列和完整的 JSON 内容"
		if not reason.is_empty():
			result.rejected.append([line_no,reason])
			continue
		var p := Codec.participant(c)
		if seen.has(p.id):
			if seen[p.id].name != p.name:
				conflicts[p.id] = true
			else:
				result.duplicates += 1
				result.rejected.append([line_no,"学工号重复，保留首条有效凭证"])
				continue
		else:
			seen[p.id] = p
			p.lines = []
		seen[p.id].lines.append(line_no)
	var shorts := {}
	var long_codes := {}
	for p in seen.values():
		if conflicts.has(p.id):
			for line in p.lines:
				result.rejected.append([line,"同一学工号姓名冲突，整组暂排除"])
			result.conflicts += 1
			continue
		p.erase("lines")
		if shorts.has(p.ticket):
			var other = shorts[p.ticket]
			other.display = other.ticket + " · " + other.suffix
			p.display = p.ticket + " · " + p.suffix
			result.collisions += 1
		shorts[p.ticket] = p
		if long_codes.has(p.ticket+p.suffix):
			result.fatal = "出现十二位号码冲突，禁止锁定"
		long_codes[p.ticket+p.suffix] = true
		result.people.append(p)
	result.people.sort_custom(func(a,b):return a.key < b.key)
	return result
