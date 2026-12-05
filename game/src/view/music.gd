class_name Music
extends Node
## Background piano: an original 16-bar piece in A minor (written for Valtafl, so no rights issues),
## synthesised note by note on a worker thread at startup and then looped.

const RATE: int = 22050
const BPM: float = 66.0
const BEATS_PER_BAR: int = 4
const TAIL: float = 2.2 ## seconds a struck note may ring on
const RELEASE: float = 0.25 ## fade after the note's written length

## Chord per bar: [bass root MIDI, third in semitones]. Am F C G | Am Dm E Am | F G Em Am | Dm Am E Am
const CHORDS: Array[Array] = [
	[45, 3], [41, 4], [48, 4], [43, 4], [45, 3], [50, 3], [40, 4], [45, 3],
	[41, 4], [43, 4], [40, 3], [45, 3], [50, 3], [45, 3], [40, 4], [45, 3],
]
## Melody per bar: [beat, MIDI note, length in beats].
const MELODY: Array[Array] = [
	[[0, 76, 1.5], [1.5, 74, 0.5], [2, 72, 1], [3, 74, 1]],
	[[0, 72, 2], [2, 69, 1], [3, 72, 1]],
	[[0, 79, 1.5], [1.5, 77, 0.5], [2, 76, 1], [3, 74, 1]],
	[[0, 74, 3], [3, 71, 1]],
	[[0, 72, 1], [1, 76, 1], [2, 81, 1.5], [3.5, 79, 0.5]],
	[[0, 77, 2], [2, 74, 1], [3, 77, 1]],
	[[0, 76, 1.5], [1.5, 74, 0.5], [2, 71, 1], [3, 68, 1]],
	[[0, 69, 4]],
	[[0, 81, 1.5], [1.5, 79, 0.5], [2, 77, 1], [3, 76, 1]],
	[[0, 74, 1.5], [1.5, 76, 0.5], [2, 79, 2]],
	[[0, 76, 1], [1, 79, 1], [2, 83, 1.5], [3.5, 81, 0.5]],
	[[0, 81, 3], [3, 76, 1]],
	[[0, 77, 1.5], [1.5, 76, 0.5], [2, 74, 1], [3, 77, 1]],
	[[0, 76, 1.5], [1.5, 72, 0.5], [2, 69, 2]],
	[[0, 71, 1], [1, 74, 1], [2, 76, 1], [3, 80, 1]],
	[[0, 81, 4]],
]
## Left-hand broken chord in eighths, as offsets from the root (third filled in per chord).
const ARPEGGIO: Array[int] = [0, 7, 12, -1, 19, -1, 12, 7]

var volume: float = 0.5: ## 0..1; 0 mutes
	set(value):
		volume = clampf(value, 0.0, 1.0)
		if _player != null:
			_player.volume_db = linear_to_db(maxf(volume, 0.0001))
			_player.stream_paused = volume <= 0.0

var _player: AudioStreamPlayer
var _thread: Thread


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	add_child(_player)
	volume = volume
	_thread = Thread.new()
	_thread.start(func() -> void: _on_rendered.call_deferred(render(score())))


func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


## Every note of the piece as [start seconds, MIDI note, length seconds, velocity].
static func score() -> Array[Array]:
	var beat: float = 60.0 / BPM
	var notes: Array[Array] = []
	for bar: int in CHORDS.size():
		var t0: float = bar * BEATS_PER_BAR * beat
		var root: int = CHORDS[bar][0]
		var third: int = CHORDS[bar][1]
		for i: int in ARPEGGIO.size():
			var offset: int = ARPEGGIO[i] if ARPEGGIO[i] >= 0 else 12 + third
			notes.append([t0 + i * beat * 0.5, root + offset, beat * 0.5, 0.22 if i > 0 else 0.3])
		for n: Array in MELODY[bar]:
			notes.append([t0 + (n[0] as float) * beat, n[1], (n[2] as float) * beat, 0.42])
	return notes


static func length_seconds() -> float:
	return CHORDS.size() * BEATS_PER_BAR * 60.0 / BPM


## Mixes `notes` into one loop; tails ringing past the end wrap round to the start.
static func render(notes: Array[Array]) -> AudioStreamWAV:
	var total: int = int(length_seconds() * RATE)
	var mix: PackedFloat32Array = PackedFloat32Array()
	mix.resize(total)
	var cache: Dictionary[int, PackedFloat32Array] = {}
	for n: Array in notes:
		var midi: int = n[1]
		if not cache.has(midi):
			cache[midi] = piano_tone(midi)
		var tone: PackedFloat32Array = cache[midi]
		var start: int = int((n[0] as float) * RATE)
		var held: int = int((n[2] as float) * RATE)
		var fade: int = int(RELEASE * RATE)
		var vel: float = n[3]
		for i: int in mini(tone.size(), held + fade):
			var env: float = 1.0 if i < held else 1.0 - float(i - held) / fade
			var at: int = (start + i) % total
			mix[at] += tone[i] * env * vel
	var peak: float = 0.0001
	for v: float in mix:
		peak = maxf(peak, absf(v))
	var data: PackedByteArray = PackedByteArray()
	data.resize(total * 2)
	var gain: float = 0.9 / peak
	for i: int in total:
		data.encode_s16(i * 2, int(mix[i] * gain * 32767.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	return wav


## A struck-string tone: slightly stretched harmonics, each decaying faster than the last.
static func piano_tone(midi: int) -> PackedFloat32Array:
	var f0: float = 440.0 * pow(2.0, (midi - 69) / 12.0)
	var count: int = int(TAIL * RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var base_decay: float = 1.1 + f0 / 500.0
	for k: int in range(1, 7):
		var fk: float = f0 * k * sqrt(1.0 + 0.0004 * k * k)
		if fk > RATE * 0.45:
			break
		var amp: float = 1.0 / pow(k, 1.3)
		var decay: float = base_decay * (1.0 + 0.55 * (k - 1))
		var step: float = TAU * fk / RATE
		var env: float = amp
		var per_sample: float = exp(-decay / RATE)
		for i: int in count:
			out[i] += env * sin(step * i)
			env *= per_sample
	for i: int in mini(count, 110): # 5 ms hammer attack
		out[i] *= float(i) / 110.0
	return out


func _on_rendered(wav: AudioStreamWAV) -> void:
	_thread.wait_to_finish()
	_thread = null
	if not is_inside_tree():
		return
	_player.stream = wav
	_player.play()
	_player.stream_paused = volume <= 0.0
