extends RefCounted

var zip := ZIPReader.new()
var sheets := {}
var shared := PackedStringArray()
var epoch := 25569
var numeric_rows := {}
var lines := []

func bounded(f:FileAccess) -> bool:
	return preload("res://core/zip_limits.gd").bounded(f)

func parse(path:String, visit:Callable) -> bool:
	if not zip.file_exists(path):
		return false
	var p:=XMLParser.new()
	if p.open_buffer(zip.read_file(path))!=OK:
		return false
	var stack:=[]
	var root:=false
	while true:
		var err:=p.read()
		if err!=OK:
			return err==ERR_FILE_EOF and root and stack.is_empty()
		match p.get_node_type():
			XMLParser.NODE_ELEMENT:
				var tag:=p.get_node_name().get_slice(":",p.get_node_name().count(":"))
				if stack.is_empty():
					if root: return false
					root=true
				if visit.call(tag,p)==false: return false
				if p.is_empty():
					if visit.call("/"+tag,p)==false: return false
				else:
					stack.append(tag)
			XMLParser.NODE_ELEMENT_END:
				var tag:=p.get_node_name().get_slice(":",p.get_node_name().count(":"))
				if stack.pop_back()!=tag or visit.call("/"+tag,p)==false: return false
			XMLParser.NODE_TEXT, XMLParser.NODE_CDATA:
				if stack.back() in ["t","v"]:
					if visit.call("#",p)==false: return false
	return false

func open(path:String,f:FileAccess) -> String:
	if not bounded(f) or zip.open(path)!=OK:
		return "无法打开 XLSX，请检查是否加密、损坏或解压后超过 96 MB。"
	var links:={}
	if not parse("xl/_rels/workbook.xml.rels",func(tag,p):
		if tag=="Relationship" and p.get_named_attribute_value_safe("Type").ends_with("/worksheet"):
			var target:String=p.get_named_attribute_value_safe("Target")
			links[p.get_named_attribute_value_safe("Id")]=target.trim_prefix("/") if target.begins_with("/") else ("xl/"+target).simplify_path()
	):
		return "无法读取 Excel 工作表索引"
	if not parse("xl/workbook.xml",func(tag,p):
		if tag=="workbookPr" and p.get_named_attribute_value_safe("date1904") in ["1","true"]:
			epoch=24107
		if tag=="sheet":
			var id:String=p.get_named_attribute_value_safe("r:id")
			if links.has(id):
				sheets[p.get_named_attribute_value_safe("name")]=links[id]
	) or sheets.is_empty():
		return "未找到可读取的工作表"
	return ""

var value:=""
var phonetic:=false
func strings(tag,p):
	match tag:
		"si": value=""
		"rPh": phonetic=true
		"/rPh": phonetic=false
		"#":
			if not phonetic: value+=p.get_node_data()
		"/si": shared.append(value)

var row:=PackedStringArray()
var col:=-1
var kind:=""
var number:=0
var width:=0
var records:=[]
var nums:={}
var error:="工作表损坏或超出限制（最多 512 列、3 万条数据）"

func cell(tag,p):
	match tag:
		"row":
			var ref:String=p.get_named_attribute_value_safe("r")
			number=number+1 if ref=="" else int(ref)
			row=PackedStringArray()
			nums={}
			col=-1
		"c":
			var ref:String=p.get_named_attribute_value_safe("r")
			var index:=0
			for ch in ref:
				if ch<"A" or ch>"Z": break
				index=index*26+ch.unicode_at(0)-64
				if index>512: return false
			col=index-1 if index else col+1
			if col>=512: return false
			kind=p.get_named_attribute_value_safe("t")
			value=""
		"rPh": phonetic=true
		"/rPh": phonetic=false
		"#":
			if not phonetic: value+=p.get_node_data()
		"/c":
			if col<0: return false
			if kind=="s":
				if not value.is_valid_int() or int(value)<0 or int(value)>=shared.size(): return false
				value=shared[int(value)]
			elif kind=="e":
				value=""
			elif kind in ["","n"] and value.is_valid_float():
				nums[col]=true
			if value!="":
				if row.size()<=col: row.resize(col+1)
				row[col]=value
		"/row":
			if row.is_empty(): return true
			if not width: width=row.size()
			if records.size()>30000 or (records.size()+1)*width>3000000:
				error="工作表超过 3 万行数据或 300 万个单元格，请精简后导入。"
				return false
			if row.size()<width: row.resize(width)
			if records.size()>0:
				numeric_rows[lines.size()]=nums
				lines.append(number)
			records.append(row)
	return true

func read_sheet(index:int) -> String:
	if index<0 or index>=sheets.size(): return "请选择工作表"
	if zip.file_exists("xl/sharedStrings.xml") and not parse("xl/sharedStrings.xml",strings):
		return "无法读取 Excel 文本"
	if not parse(sheets.values()[index],cell): return error
	if records.size()<2: return "工作表缺少表头或数据"
	return ""
