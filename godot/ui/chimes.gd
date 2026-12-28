extends AudioStreamPlayer
# One contiguous track keeps the reveal synchronized even during a frame hitch.
const REVEAL = preload("res://ui/reveal.wav")
const Cue=preload("res://ui/reveal_timing.gd")
const PA=preload("res://ui/reveal_pa.wav")
const TRAIL=preload("res://ui/star_trail.wav")
const PAPER=preload("res://ui/paper.wav")
const LEFT=preload("res://ui/paper_left.wav")
const RIGHT=preload("res://ui/paper_right.wav")
const SEAL=preload("res://ui/seal.wav")
const START = preload("res://ui/draw_start.wav")
const WIN = preload("res://ui/draw_win.wav")
const REVEAL_DB := -6.0
const START_DB := -4.5
const UI_DB := -10.0
var cues := {}
var pickup:=AudioStreamPlayer.new()
var release:Tween
var due_ms:=-1
var events:Array[Dictionary]=[]
var voices:Array[AudioStreamPlayer]=[]
var variation:=RandomNumberGenerator.new()

func busy() -> bool:
	return playing or pickup.playing or due_ms>=0 or not events.is_empty()

func revealing() -> bool:
	return due_ms>=0 or (playing and stream in [REVEAL,PA])

func _schedule(count:int):
	events.clear()
	if count<1: return
	events.append({"at":Cue.RELEASE,"clip":TRAIL})
	var end:=Cue.LAND
	if count==1:
		end+=.15
	elif count<=10:
		var rows:=count if count<=5 else ceili(count*.5)
		for i in count:
			if i==rows:
				events.append({"at":Cue.LAND+Cue.HOLD,"clip":TRAIL})
			var at:=Cue.LAND+(i%rows)*Cue.STAGGER+(Cue.HOP if i>=rows else 0.)
			var clip:=PAPER if count<=5 else (LEFT if i<rows else RIGHT)
			events.append({"at":at,"clip":clip})
			end=at+.48
	else:
		# A bounded sweep for dense grids, regardless of how many names are displayed.
		for i in 5:
			events.append({"at":Cue.LAND+.09+i*Cue.SWEEP/5.,"clip":LEFT if i<2 else RIGHT})
		end+=Cue.SWEEP+.21
	events.append({"at":end,"clip":SEAL})
	events.sort_custom(func(a,b):return a.at<b.at)

func _process(_delta):
	if due_ms>=0:
		var late:=Time.get_ticks_msec()-due_ms
		if late<0: return
		due_ms=-1
		if late>=stream.get_length()*1000.:
			events.clear()
			return
		play(late*.001)
	if events.is_empty(): return
	if not playing:
		events.clear()
		return
	var pos:=get_playback_position()
	while not events.is_empty() and pos>=events[0].at:
		var event:Dictionary=events.pop_front()
		var late:float=pos-event.at
		if late>.10: continue
		for voice in voices:
			if voice.playing: continue
			voice.stream=event.clip
			voice.pitch_scale=1. if event.clip==SEAL else variation.randf_range(.977,1.023)
			voice.play(late)
			break

func _ready():
	# Shared ceiling for the overlapping pickup, score and ticket players.
	const OUTPUT:=&"LotteryStudio"
	if AudioServer.get_bus_index(OUTPUT)<0:
		AudioServer.add_bus()
		var idx:=AudioServer.bus_count-1
		AudioServer.set_bus_name(idx,OUTPUT)
		var guard:=AudioEffectHardLimiter.new()
		guard.ceiling_db=-1.5
		AudioServer.add_bus_effect(idx,guard)
	bus=OUTPUT
	pickup.bus=OUTPUT
	variation.randomize()
	for i in 8:
		var voice:=AudioStreamPlayer.new()
		voice.bus=OUTPUT
		voice.volume_db=REVEAL_DB
		add_child(voice)
		voices.append(voice)
	volume_db = UI_DB
	cues.reveal = REVEAL
	add_child(pickup)
	pickup.stream=START
	cues.win = WIN
	cues.ok = chord([784,1046.5],0.10)

func chord(notes: Array, gap: float) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.mix_rate = 22050
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes := PackedByteArray()
	bytes.resize(int((gap*notes.size()+1.3)*sound.mix_rate)*2)
	for i in notes.size():
		var base := int(gap*i*sound.mix_rate)
		for j in int(sound.mix_rate*1.25):
			var t := j/float(sound.mix_rate)
			var phase:float = t*TAU*notes[i]
			var env := minf(1,t*50)*exp(-4.5*t)
			var val := (sin(phase)+0.23*sin(phase*2.01))*env
			var offset := (base+j)*2
			bytes.encode_s16(offset,clampi(bytes.decode_s16(offset)+int(val*9800),-32000,32000))
	sound.data = bytes
	return sound

func _stop_layers():
	due_ms=-1
	events.clear()
	for voice in voices: voice.stop()

func stop_all():
	_stop_layers()
	if release: release.kill()
	pickup.stop()
	stop()

func cue(id: String,count:=10,venue:=false,delay_ms:=0):
	_stop_layers()
	if id=="start":
		stop_all()
		pickup.volume_db=START_DB
		pickup.play()
		return
	# The operator decides when to reveal. Let a short wait overlap naturally.
	if pickup.playing:
		if release: release.kill()
		release=create_tween()
		release.tween_property(pickup,"volume_db",-55.,.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		release.tween_callback(pickup.stop)
	stop()
	volume_db = REVEAL_DB if id in ["reveal","win"] else UI_DB
	stream = PA if venue and id=="reveal" else cues[id]
	if id=="reveal":
		_schedule(count)
		if delay_ms>0:
			due_ms=Time.get_ticks_msec()+delay_ms
			return
	play()
