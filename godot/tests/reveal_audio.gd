extends SceneTree
const Cue=preload("res://ui/reveal_timing.gd")
const Chimes=preload("res://ui/chimes.gd")
var failures:=0
func check(ok:bool,label:String):
	if not ok:
		printerr(label)
		failures+=1

func _initialize():
	run.call_deferred()

func run():
	check(is_equal_approx(Cue.LAUNCH,.93) and is_equal_approx(Cue.CHARGE,1.71) and Cue.BEATS==[0.,.410,.792,1.146],"launch and shakes")
	check(is_equal_approx(Cue.CRACK,3.182) and is_equal_approx(Cue.IMPACT,3.637) and is_equal_approx(Cue.POP,3.823) and is_equal_approx(Cue.REWARD,4.483),"shell and reward")
	var player:=Chimes.new()
	root.add_child(player)
	var main=preload("res://ui/main.gd").new()
	main.sound=player
	main.view={"mode":"result","black":false,"skip":false}
	main.play("reveal")
	check(player.playing and player.stream.stereo and is_equal_approx(player.stream.get_length(),6.4),"stereo playback")
	main._process(0.)
	check(player.playing,"continue")
	await create_timer(.12).timeout
	main.play("reveal")
	check(player.get_playback_position()<.08,"restart")
	for key in ["skip","black","mode"]:
		main.play("reveal")
		main.view[key]="ready" if key=="mode" else true
		main._process(0.)
		check(not player.playing,"stop on "+key)
		main.view[key]="result" if key=="mode" else false
	main.muted=true
	main.play("reveal")
	check(not player.playing,"muted")
	main.muted=false
	main.play("win")
	check(player.playing and player.volume_db==Chimes.UI_DB and player.stream!=Chimes.REVEAL,"short cue")
	player.stop()
	main.free()
	player.queue_free()
	await create_timer(.4).timeout
	print("Reveal audio failures: ",failures)
	quit(1 if failures else 0)
