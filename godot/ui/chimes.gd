extends AudioStreamPlayer
# One contiguous track keeps the reveal synchronized even during a frame hitch.
const REVEAL = preload("res://ui/reveal.wav")
const START = preload("res://ui/draw_start.wav")
const WIN = preload("res://ui/draw_win.wav")
const REVEAL_DB := -6.0
const START_DB := -4.5
const UI_DB := -10.0
var cues := {}
var pickup:=AudioStreamPlayer.new()
var release:Tween

func _ready():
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

func stop_all():
	if release: release.kill()
	pickup.stop()
	stop()

func cue(id: String):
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
	stream = cues[id]
	play()
