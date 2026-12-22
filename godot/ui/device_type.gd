extends RefCounted
## Use the user's message font. SystemFont by itself doesn't resolve CSS system-ui on Windows.
static var families:=PackedStringArray()

static func _windows_family() -> String:
	var reg:=OS.get_environment("SystemRoot").path_join("System32/reg.exe")
	if not FileAccess.file_exists(reg): return ""
	var out:=[]
	if OS.execute(reg,["query","HKCU\\Control Panel\\Desktop\\WindowMetrics","/v","MessageFont"],out)!=0:
		return ""
	# MessageFont is a LOGFONTW. Its 32-character UTF-16 face starts at byte 28.
	for chunk in out:
		for line in str(chunk).split("\n"):
			if not line.contains("REG_BINARY"): continue
			var hex:=line.strip_edges().get_slice("REG_BINARY",1).strip_edges()
			if hex.length()!=184 or not hex.is_valid_hex_number(false): continue
			var face:=hex.substr(56).hex_decode().get_string_from_utf16().strip_edges()
			if not face.is_empty() and not OS.get_system_font_path(face).is_empty(): return face
	return ""

static func make(weight:=400) -> SystemFont:
	if families.is_empty():
		if OS.get_name()=="Windows":
			var face:=_windows_family()
			if not face.is_empty(): families.append(face)
			families.append("Segoe UI")
		families.append_array(PackedStringArray(["system-ui","sans-serif"]))
	var f:=SystemFont.new()
	f.font_names=families
	f.allow_system_fallback=true
	f.font_weight=weight
	f.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
	f.hinting=TextServer.HINTING_LIGHT
	return f
