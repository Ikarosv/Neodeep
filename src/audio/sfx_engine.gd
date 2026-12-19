class_name SfxEngine
extends Node

## Code-first procedural 8-bit WAV SFX synthesizer (zero external audio asset dependencies).

const MIX_RATE: int = 22050
const POOL_SIZE: int = 6

var master_volume: float = 0.8
var streams: Dictionary = {} # sfx_name -> AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0


func setup(p_volume: float = 0.8) -> void:
	master_volume = clampf(p_volume, 0.0, 1.0)
	_build_streams()
	if _players.is_empty():
		for i in range(POOL_SIZE):
			var p: AudioStreamPlayer = AudioStreamPlayer.new()
			p.name = "SfxPlayer_%d" % i
			add_child(p)
			_players.append(p)
	set_volume(master_volume)


func set_volume(vol: float) -> void:
	master_volume = clampf(vol, 0.0, 1.0)
	var db: float = -80.0 if master_volume <= 0.01 else linear_to_db(master_volume * 0.45)
	for p in _players:
		p.volume_db = db


func play(sfx_name: String) -> void:
	if master_volume <= 0.01 or not streams.has(sfx_name):
		return
	if DisplayServer.get_name() == "headless":
		return
	if _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next_player % _players.size()]
	_next_player += 1
	p.stream = streams[sfx_name] as AudioStreamWAV
	p.play()


func _build_streams() -> void:
	streams.clear()
	streams["mine"] = _synth_tone(260.0, 180.0, 0.06, "square")
	streams["break"] = _synth_tone(190.0, 95.0, 0.11, "noise")
	streams["place"] = _synth_tone(320.0, 420.0, 0.05, "sine")
	streams["swing"] = _synth_tone(480.0, 200.0, 0.08, "sine")
	streams["hit"] = _synth_tone(170.0, 75.0, 0.10, "square")
	streams["parry"] = _synth_tone(780.0, 1180.0, 0.14, "sine")
	streams["dodge"] = _synth_tone(340.0, 620.0, 0.09, "sine")
	streams["heal"] = _synth_tone(520.0, 780.0, 0.16, "sine")
	streams["hurt"] = _synth_tone(140.0, 60.0, 0.16, "square")
	streams["boss_roar"] = _synth_tone(110.0, 55.0, 0.30, "square")
	streams["bow"] = _synth_tone(580.0, 290.0, 0.09, "sine")
	streams["magic"] = _synth_tone(640.0, 960.0, 0.14, "sine")
	streams["dagger"] = _synth_tone(720.0, 340.0, 0.06, "square")
	streams["heavy_swing"] = _synth_tone(240.0, 95.0, 0.16, "square")
	streams["potion"] = _synth_tone(460.0, 740.0, 0.18, "sine")
	streams["relic"] = _synth_tone(360.0, 880.0, 0.24, "sine")


func _synth_tone(f0: float, f1: float, dur: float, wave: String) -> AudioStreamWAV:
	var count: int = maxi(64, int(float(MIX_RATE) * dur))
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(f0, f1, t)
		phase += (TAU * freq) / float(MIX_RATE)
		var raw: float = 0.0
		if wave == "sine":
			raw = sin(phase)
		elif wave == "square":
			raw = 1.0 if sin(phase) >= 0.0 else -1.0
		else:
			raw = sin(phase * 1.7) * cos(phase * 0.53)
		var env: float = (1.0 - t)
		var val: int = clampi(int(raw * env * 96.0), -127, 127)
		buf[i] = val & 0xFF
	var st: AudioStreamWAV = AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_8_BITS
	st.mix_rate = MIX_RATE
	st.stereo = false
	st.data = buf
	return st
