extends VBoxContainer
## Mounted only in the operator's redemption view. No frames enter the stage scene.
const Codec = preload("res://core/codec.gd")
const HELPER = "camera/LotteryCamera.exe"
const ERRORS = {
	"MISSING":"摄像头已断开或未找到，请插好设备后点「刷新」。",
	"BUSY":"摄像头被占用，请关闭其他取景软件后重试。",
	"DENIED":"访问被拒绝，请检查 Windows 相机隐私设置是否允许桌面应用访问。",
	"SYSTEM":"系统限制了摄像头访问。请检查相机权限，若由组织管理请联系管理员。可手动查询。",
	"FORMAT":"该摄像头未提供兼容的彩色视频流，请更换设备。",
	"LOST":"取景中断，请检查连接并刷新设备。",
	"TIMEOUT":"扫码已超时，摄像头已关闭。可重新扫码或手动查询。",
	"FAILED":"无法取景，请检查相机权限、设备占用和连接后重试。"
}
signal starting
signal ticket(value: String)

static var last_key := ""
var event_id := ""
const DeviceChoice=preload("res://ui/choice.gd")
var devices: DeviceChoice
var refresh: Button
var toggle: Button
var privacy: Button
var status: Label
var preview: TextureRect
var process := {}
var scanning := false
var pending := ""
var deadline := 0
var ended_at := 0

func setup(ui, event: String):
	event_id = event
	add_theme_constant_override("separation", 10)
	var row = ui.adaptive(self, 565)
	devices = ui.picker(row, [])
	devices.placeholder = "暂无可用摄像头"
	devices.accessibility_name = "扫码摄像头"
	var actions = ui.line(row,9)
	refresh = ui.button(actions, "刷新", list_devices)
	toggle = ui.button(actions, "开始扫码", _toggle, true)
	status = ui.hint(self, "")
	privacy = ui.button(self, "打开 Windows 相机隐私设置", func(): OS.shell_open("ms-settings:privacy-webcam"))
	privacy.hide()
	preview = TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size.y = 225
	preview.hide()
	add_child(preview)
	list_devices()

static func helper_path() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://../" + HELPER).simplify_path()
	return OS.get_executable_path().get_base_dir().path_join(HELPER)

func _launch(args: PackedStringArray, scan: bool):
	privacy.hide()
	var path := helper_path()
	if OS.get_name() != "Windows" or not FileAccess.file_exists(path) or not FileAccess.file_exists(path.get_base_dir().path_join("zxing.dll")):
		_finish("找不到 Windows 扫码组件，请保留完整的 camera 文件夹。可手动查询。")
		return
	process = OS.execute_with_pipe(path, args, false)
	if process.is_empty():
		_finish("无法启动扫码组件，请手动查询。")
		return
	scanning = scan
	deadline = Time.get_ticks_msec() + (70000 if scan else 10000)
	ended_at = 0
	refresh.disabled = true
	devices.disabled = true
	toggle.disabled = not scan
	toggle.text = "停止扫码" if scan else "开始扫码"
	status.text = "正在打开摄像头，请将票券二维码对准镜头…" if scan else "正在查找摄像头…"
	set_process(true)

func list_devices():
	_close()
	devices.clear()
	_launch(["--list"], false)

func _toggle():
	if scanning:
		stop()
		return
	if devices.selected < 0 or not process.is_empty():
		return
	last_key = devices.get_item_metadata(devices.selected)
	starting.emit()
	_launch(["--scan", last_key], true)

func stop():
	if scanning:
		_finish("已停止扫码。")

func _close(kill := true):
	set_process(false)
	if not process.is_empty():
		if kill and OS.is_process_running(process.pid):
			OS.kill(process.pid)
		process.clear()
	pending = ""
	scanning = false
	if is_instance_valid(preview):
		preview.texture = null
		preview.hide()

func _finish(message: String, kill := true):
	_close(kill)
	status.text = message
	toggle.text = "开始扫码"
	refresh.disabled = false
	devices.disabled = devices.item_count == 0
	toggle.disabled = devices.disabled

func _exit_tree():
	_close()

func _process(_delta: float):
	if process.is_empty():
		return
	if not is_visible_in_tree() or Time.get_ticks_msec() >= deadline:
		_finish(ERRORS.TIMEOUT if scanning else "设备查询超时，请刷新。")
		return
	# Reads are non-blocking. A record may span several Windows pipe buffers.
	for _i in range(4):
		var chunk: PackedByteArray = process.stdio.get_buffer(65536)
		if chunk.is_empty():
			break
		pending += chunk.get_string_from_ascii()
		while pending.contains("\n"):
			var cut := pending.find("\n")
			var line := pending.left(cut).trim_suffix("\r")
			pending = pending.substr(cut + 1)
			_message(line)
			if process.is_empty():
				return
		if pending.length() > 524288:
			_finish("扫码组件返回异常，请重试。")
			return
	if not OS.is_process_running(process.pid):
		# Drain buffered output after the process exits, even on a slow machine.
		if ended_at == 0:
			ended_at = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - ended_at > 300:
			_finish("扫码组件意外退出，请检查 camera 文件夹后重试。", false)

func _message(line: String):
	if line.begins_with("ERROR "):
		privacy.visible = line in ["ERROR DENIED", "ERROR SYSTEM"]
		_finish(ERRORS.get(line.substr(6), ERRORS.FAILED), false)
		return
	if not scanning:
		if line.begins_with("DEVICE "):
			var parts := line.split(" ", true, 2)
			if parts.size() == 3 and Codec.matches(parts[1], "^[0-9A-F]{64}\\z"):
				var title := Marshalls.base64_to_utf8(parts[2]).strip_edges()
				var index := devices.item_count
				devices.add_item("%d  ·  %s" % [index + 1, title if title else "摄像头"])
				devices.set_item_metadata(index, parts[1])
				if index == 0 or parts[1] == last_key:
					devices.select(index)
		elif line == "END":
			_finish("选择内置或 USB 摄像头，点「开始扫码」。仅在此处预览，60 秒后自动关闭。" if devices.item_count else "未发现摄像头，请连接后刷新，或手动查询。", false)
		return
	if line.begins_with("FRAME "):
		var img := Image.new()
		if img.load_jpg_from_buffer(Marshalls.base64_to_raw(line.substr(6))) != OK:
			return
		if not preview.visible:
			status.text = "请将完整兑奖码放在画面中央，保持清晰，避开反光。"
		preview.texture = ImageTexture.create_from_image(img)
		preview.show()
	elif line == "BAD":
		status.text = "未识别为兑奖码，请出示票券上的二维码。"
	elif line.begins_with("QR "):
		var value := line.substr(3)
		if not Codec.matches(value, "^LS1:[A-Z0-9][A-Z0-9_-]{2,47}:[0-9A-F]{64}\\z"):
			_finish("二维码内容无效，请重新扫码。")
		elif value.get_slice(":", 1) != event_id:
			_finish("这张票券属于其他场次，请核对活动后重新扫码。", false)
		else:
			_finish("已识别票券，摄像头已关闭。请核对下方记录及本人校园卡。", false)
			ticket.emit(value)
	elif line == "END":
		_finish("图片中未找到有效兑奖码。", false)
