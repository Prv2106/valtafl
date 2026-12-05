class_name Sfx
extends Node
## Procedural sound effects: wooden knocks and bells synthesised into AudioStreamWAVs at startup.

const RATE: int = 22050

var volume: float = 0.8: ## 0..1; 0 mutes
	set(value):
		volume = clampf(value, 0.0, 1.0)
		if _player != null:
			_player.volume_db = linear_to_db(maxf(volume, 0.0001))

var _streams: Dictionary[String, AudioStreamWAV] = {}
var _player: AudioStreamPlayer


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.max_polyphony = 4
	add_child(_player)
	volume = volume
	# [duration s, partials as [freq Hz, amplitude, decay /s], noise amount]
	_streams["move"] = synth(0.14, [[190.0, 0.7, 38.0], [420.0, 0.25, 60.0]], 0.35)
	_streams["capture"] = synth(0.22, [[125.0, 0.8, 22.0], [300.0, 0.3, 40.0]], 0.6)
	_streams["check"] = synth(0.6, [[660.0, 0.45, 6.0], [990.0, 0.25, 8.0]], 0.0)
	_streams["end"] = synth(1.1, [[330.0, 0.5, 3.0], [495.0, 0.25, 4.0], [660.0, 0.12, 5.0]], 0.0)


func play(kind: String) -> void:
	if volume <= 0.0 or not _streams.has(kind):
		return
	_player.stream = _streams[kind]
	_player.play()


## Sum of exponentially decaying sines plus a short decaying noise click, as 16-bit mono PCM.
static func synth(duration: float, partials: Array, noise: float) -> AudioStreamWAV:
	var count: int = int(duration * RATE)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in count:
		var t: float = float(i) / RATE
		var v: float = noise * rng.randf_range(-1.0, 1.0) * exp(-t * 90.0)
		for p: Array in partials:
			v += (p[1] as float) * sin(TAU * (p[0] as float) * t) * exp(-t * (p[2] as float))
		v *= minf(1.0, t * RATE / 32.0) # 1.5 ms attack ramp avoids a click
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
