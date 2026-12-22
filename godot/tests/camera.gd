extends SceneTree
# Run via tests/camera.cjs, in an isolated profile containing synthetic fixtures.
const Codec = preload("res://core/codec.gd")
const Core = preload("res://core/lottery.gd")
var base := OS.get_environment("LOTTERY_TEST").replace("\\","/")
var failures := 0
var checks := 0
var cam
var main
var received := []

func _initialize():
	run.call_deferred()

func expect(ok: bool, what: String):
	checks += 1
	if not ok:
		printerr("FAIL ",what)
		failures += 1

func drain():
	var start := Time.get_ticks_msec()
	while not cam.process.is_empty() and Time.get_ticks_msec()-start < 8000:
		await create_timer(0.02).timeout
	expect(cam.process.is_empty(),"pipe finished")

func scan_fixture(id: String):
	received.clear()
	cam.starting.emit()
	cam._launch(["--image",base.path_join(id + ".gif")],true)
	await drain()
	expect(cam.preview.texture == null and not cam.preview.visible and not cam.scanning, "closed preview")

func run():
	if base.is_empty() or not OS.get_user_data_dir().replace("\\","/").to_lower().begins_with(base.to_lower()+"/"):
		printerr("Refusing to write to a real profile. Run tests/camera.cjs.")
		quit(1)
		return
	main = load("res://ui/main.tscn").instantiate()
	root.add_child(main)
	main.mode="live"
	main.event_id=Codec.DEMO
	main.active = Core.new("user://camera-test")
	var entry = Codec.demo_people(1)[0]
	var model = main.active
	expect(model.setup(event_template()) and model.lock_pool([entry],"synthetic") and model.draw(0,1),"test round")
	main.waiting()
	main.show_section(3)
	cam = main.body.find_child("ClaimCamera",true,false)
	cam.ticket.connect(func(v):received.append(v))
	await drain()
	expect(cam.devices.item_count == 0 or not cam.toggle.disabled,"device enumeration")
	cam.devices.clear()
	cam._message("END")
	expect(cam.toggle.disabled and not cam.refresh.disabled,"no camera")
	cam._message("ERROR DENIED")
	expect(cam.privacy.visible and not cam.scanning,"denial hint")
	cam._message("ERROR SYSTEM")
	expect(cam.privacy.visible and cam.status.text.contains("系统限制"),"system access restriction")
	cam._message("ERROR LOST")
	expect(not cam.privacy.visible and not cam.scanning,"disconnect")
	cam._message("DEVICE "+"A".repeat(64)+" "+Marshalls.utf8_to_base64("内置相机"))
	cam._message("DEVICE "+"B".repeat(64)+" "+Marshalls.utf8_to_base64("USB UVC"))
	cam._message("END")
	expect(cam.devices.item_count == 2 and cam.devices.get_item_text(0).ends_with("内置相机"),"device picker")
	await scan_fixture("valid")
	expect(received == [entry.qr] and main.scanner.text.is_empty(),"no lookup before reveal")
	expect(model.publish(),"publish")
	await scan_fixture("valid")
	expect(received == [entry.qr] and main.scanner.text == entry.display,"web QR to Godot display")
	expect(model.winners[entry.key].state == "pending","scan never redeems")
	var results = main.body.find_child("ClaimDetails",true,false)
	expect(results.get_child_count() == 1,"one result")
	main.scanner.text_changed.emit("manual")
	expect(results.get_child_count() == 0,"clear stale result")
	for sample in ["link","invalid","other"]:
		await scan_fixture(sample)
		expect(received.is_empty() and results.get_child_count()==0 and main.scanner.text.is_empty(),sample+" rejected")
	await scan_fixture("unknown")
	expect(received.size()==1 and main.scanner.text.is_empty() and model.find(received[0]).is_empty(),"unknown ticket")
	expect(model.change_status(entry.key,"redeemed","test"),"manual authorization")
	await scan_fixture("valid")
	expect(main.scanner.text==entry.display and model.winners[entry.key].state=="redeemed" and not model.change_status(entry.key,"redeemed","repeat"),"duplicate blocked")
	main.scanner.text = entry.id
	main.scanner.text_submitted.emit(entry.id)
	expect(results.get_child_count()==1 and model.find(entry.id)==[entry.key],"manual lookup")
	cam._launch(["--image",base.path_join("valid.gif")],true)
	cam.stop()
	expect(cam.process.is_empty() and not cam.scanning,"explicit stop")
	cam._launch(["--image",base.path_join("valid.gif")],true)
	cam.deadline=0
	cam._process(0)
	expect(cam.process.is_empty() and not cam.scanning,"timeout")
	cam._launch(["--image",base.path_join("valid.gif")],true)
	main.show_section(0)
	expect(cam.process.is_empty() and not cam.scanning,"leave section")
	print("CAMERA PASS " if failures==0 else "CAMERA FAIL ",checks," checks, failures ",failures)
	quit(1 if failures else 0)

static func event_template() -> Dictionary:
	return {"id":"STUDIO-DEMO","name":"测试活动","start":"2020-01-01 00:00:00","end":"2099-12-31 23:59:59","form_url":"https://example.org/form","prizes":[{"name":"星光幸运奖","total":30,"batch":10},{"name":"二等奖","total":5,"batch":5},{"name":"一等奖","total":1,"batch":1}]}

