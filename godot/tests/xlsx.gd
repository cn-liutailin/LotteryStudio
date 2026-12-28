extends SceneTree
const I=preload("res://core/importer.gd")
var z:=ZIPPacker.new()
func part(path,text):
	z.start_file(path)
	z.write_file(text.to_utf8_buffer())
	z.close_file()

func _init():
	var csv=I.new()
	var path="user://演练.xlsx"
	var cfg=preload("res://tests/run.gd").event_template()
	if csv.load_file("res://../tests/rehearsal.csv") or z.open(path)!=OK:
		quit(1)
		return
	part("xl/workbook.xml",'<workbook xmlns:r="rel"><workbookPr date1904="1"/><sheets><sheet name="说明" r:id="a"/><sheet name="报名" r:id="b"/></sheets></workbook>')
	part("xl/_rels/workbook.xml.rels",'<Relationships><Relationship Id="a" Type="x/worksheet" Target="worksheets/empty.xml"/><Relationship Id="b" Type="x/worksheet" Target="/xl/worksheets/data.xml"/></Relationships>')
	part("xl/worksheets/empty.xml","<worksheet/>")
	part("xl/sharedStrings.xml","<sst><si><t>提交时间</t></si></sst>")
	var xml='<worksheet><sheetData><row r="1"><c r="B1" t="s"><v>0</v></c><c r="C1" t="inlineStr"><is><t>凭证</t></is></c></row>'
	for i in csv.rows.size():
		var row=csv.rows[i]
		var t='<c t="inlineStr"><is><t>'+row[1].xml_escape()+'</t></is></c>'
		if i==0: t="<c><v>44925.77083333333</v></c>"
		xml+='<row r="%d"><c/>%s<c t="inlineStr"><is><t>%s</t></is></c></row>'%[i+3,t,row[2].xml_escape()]
	part("xl/worksheets/data.xml",xml+"</sheetData></worksheet>")
	z.close()
	var x=I.new()
	var empty=x.load_file(path)
	var err=x.load_file(path,1)
	print(empty," / ",err," ",x.headers," ",x.rows.size())
	var a=csv.process(cfg,2,1)
	var b=x.process(cfg,2,1)
	for item in a.rejected: item[0]+=1
	print("Accepted ",b.people.size()," excluded ",b.rejected.size())
	quit(0 if empty and not err and x.headers==PackedStringArray(["","提交时间","凭证"]) and a.people==b.people and a.rejected==b.rejected and b.total==109 else 1)
