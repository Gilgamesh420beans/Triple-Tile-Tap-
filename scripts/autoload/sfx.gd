extends Node
## Sound effects and background music, synthesised at startup so the
## prototype needs no audio files. Swap in real .ogg/.wav files later by
## assigning them to _streams / _music.stream.

const RATE := 22050

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer


func _ready() -> void:
	_streams["tap"] = _render([[740.0, 0.0, 0.12]], "triangle", 0.35)
	_streams["match"] = _render([[659.0, 0.0, 0.25], [784.0, 0.07, 0.25], [1047.0, 0.14, 0.25]], "triangle", 0.3)
	_streams["win"] = _render([[523.0, 0.0, 0.4], [659.0, 0.1, 0.4], [784.0, 0.2, 0.4], [1047.0, 0.3, 0.4], [1319.0, 0.4, 0.5]], "triangle", 0.3)
	_streams["lose"] = _render([[392.0, 0.0, 0.35], [330.0, 0.14, 0.35], [262.0, 0.28, 0.45]], "sine", 0.35)
	_streams["boost"] = _render([[988.0, 0.0, 0.2], [1319.0, 0.08, 0.2]], "sine", 0.3)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_music.stream = _render_music()
	Settings.changed.connect(apply)
	apply()


func _exit_tree() -> void:
	_music.stop()
	_music.stream = null
	for p in _players:
		p.stop()
		p.stream = null
	_streams.clear()


func apply() -> void:
	if Settings.music_on and Settings.music_vol > 0.0:
		_music.volume_db = linear_to_db(Settings.music_vol * 0.6)
		if not _music.playing:
			_music.play()
	else:
		_music.stop()


func play(sound: String) -> void:
	if not Settings.sfx_on or Settings.sfx_vol <= 0.0 or not _streams.has(sound):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[sound]
			p.volume_db = linear_to_db(Settings.sfx_vol)
			p.play()
			return


## notes: [[frequency, start seconds, duration seconds], ...]
func _render(notes: Array, wave: String, vol: float, length: float = -1.0, loop: bool = false) -> AudioStreamWAV:
	if length < 0.0:
		for nt in notes:
			length = maxf(length, nt[1] + nt[2])
		length += 0.05
	var count := int(length * RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for nt in notes:
		var f: float = nt[0]
		var start := int(nt[1] * RATE)
		var dur: float = nt[2]
		var len := int(dur * RATE)
		var w: String = nt[3] if nt.size() > 3 else wave
		var v: float = nt[4] if nt.size() > 4 else vol
		for s in len:
			var idx := start + s
			if idx >= count:
				break
			var t := float(s) / RATE
			var env := t / 0.015 if t < 0.015 else exp(-6.9 * (t - 0.015) / maxf(dur - 0.015, 0.01))
			var ph := TAU * f * t
			var x := sin(ph) if w == "sine" else (2.0 / PI) * asin(sin(ph))
			buf[idx] += x * env * v
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.stereo = false
	st.data = data
	if loop:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = count
	return st


func _render_music() -> AudioStreamWAV:
	var mel := [523, 587, 659, 784, 659, 587, 523, 440, 392, 440, 523, 587, 659, 587, 523, 0]
	var bass := [131, 165, 175, 147]
	var step := 0.38
	var notes: Array = []
	for s in mel.size():
		if mel[s] > 0:
			notes.append([float(mel[s]), s * step, step, "triangle", 0.22])
		if s % 4 == 0:
			notes.append([float(bass[s / 4]), s * step, 1.4, "sine", 0.3])
	return _render(notes, "triangle", 0.25, mel.size() * step, true)
