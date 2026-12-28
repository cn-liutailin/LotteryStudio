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
	main.view.mode="charge"
	main.play("start")
	check(player.pickup.playing and player.pickup.stream==Chimes.START,"pickup")
	await create_timer(.10).timeout
	main.view.mode="result"
	main.play("reveal")
	check(player.pickup.playing,"no hard cut")
	check(player.playing and player.stream.stereo and is_equal_approx(player.stream.get_length(),8.),"stereo playback")
	main._process(0.)
	check(player.playing,"continue")
	await create_timer(.12).timeout
	check(player.pickup.playing and player.pickup.volume_db<Chimes.START_DB,"overlap fades")
	await create_timer(.42).timeout
	check(not player.pickup.playing and player.playing,"clean handoff")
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
	check(player.playing and player.volume_db==Chimes.REVEAL_DB and player.stream==Chimes.WIN,"short cue")
	main.play("ok")
	check(player.volume_db==Chimes.UI_DB,"UI gain reset")
	main.play("start")
	main.muted=true
	main._process(0.)
	check(not player.pickup.playing,"mute both voices")
	player.cue("reveal",10,true,100)
	check(player.revealing() and not player.playing,"pending reveal")
	main._process(0.)
	check(not player.busy(),"mute cancels delayed playback")
	check(Cue.pose(Cue.POP-.02)==Cue.FREEZE and Cue.pose(Cue.POP)==Cue.POP,"hit stop")
	for n in [1,2,5,6,7,10,12,1000]:
		player.cue("reveal",n,true)
		var stamps=player.events.filter(func(e):return e.clip in [Chimes.LEFT,Chimes.RIGHT,Chimes.PAPER])
		check(stamps.size()==(0 if n==1 else (n if n<=10 else 5)),"stamp count "+str(n))
		check(player.events.back().at+Chimes.SEAL.get_length()<=player.stream.get_length(),"tail fits")
		check(player.stream==Chimes.PA,"venue mix")
	player.cue("reveal",10,false,40)
	await create_timer(.12).timeout
	check(player.playing and player.due_ms<0,"delayed playback")
	player.seek(Cue.LAND)
	await create_timer(.17).timeout
	check(player.voices.any(func(v):return v.playing),"ticket layer playing")
	player.stop_all()
	check(not player.voices.any(func(v):return v.playing),"ticket layer stopped")
	main.free()
	player.queue_free()
	await create_timer(.4).timeout
	print("Reveal audio failures: ",failures)
	quit(1 if failures else 0)
