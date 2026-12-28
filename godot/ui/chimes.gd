extends AudioStreamPlayer
# One contiguous track keeps the reveal synchronized even during a frame hitch.
const REVEAL = preload("res://ui/reveal.wav")
const REVEAL_DB := -5.0
const UI_DB := -10.0
var cues := {}
func _ready():
	volume_db = UI_DB
	cues.reveal = REVEAL
	cues.start = chord([220,330,440],0.16)
	cues.win = chord([523.25,659.25,784,1046.5,1318.51],0.19)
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

func cue(id: String):
	stop()
	volume_db = REVEAL_DB if id=="reveal" else UI_DB
	stream = cues[id]
	play()
