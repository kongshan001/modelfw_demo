class_name TDAudio
extends Node

# 运行时合成短音效（22050Hz / 16-bit / 单声道），无外部音频文件。
# headless 下不创建播放器，避免 CI 噪声；结构参考 godot-slot-defense 的合成音效做法。

var available := false
var muted := false
var streams: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var _rng := RandomNumberGenerator.new()


func setup() -> void:
	available = DisplayServer.get_name() != "headless"
	_rng.seed = 20261130
	if not available:
		return
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		players.append(p)
	_build()


func _build() -> void:
	streams["arrow"] = _tone(960.0, 620.0, 0.055, 0.16, "sine", 0.05, 1.3)
	streams["arrow_hit"] = _tone(430.0, 260.0, 0.06, 0.14, "sine", 0.18, 1.6)
	streams["cannon"] = _tone(130.0, 48.0, 0.22, 0.32, "noise", 0.75, 2.0)
	streams["storm"] = _tone(1500.0, 420.0, 0.16, 0.16, "saw", 0.18, 1.1)
	streams["storm_fire"] = _tone(1100.0, 720.0, 0.08, 0.11, "saw", 0.1, 1.6)
	streams["frost"] = _tone(1350.0, 1750.0, 0.14, 0.12, "sine", 0.02, 1.2)
	streams["frost_fire"] = _tone(1500.0, 1950.0, 0.08, 0.08, "sine", 0.0, 1.6)
	streams["build"] = _tone(250.0, 120.0, 0.2, 0.2, "square", 0.1, 1.6)
	streams["upgrade"] = _tone(520.0, 790.0, 0.18, 0.18, "sine", 0.0, 1.2)
	streams["sell"] = _tone(620.0, 300.0, 0.14, 0.16, "sine", 0.02, 1.4)
	streams["kill"] = _tone(880.0, 1320.0, 0.07, 0.1, "sine", 0.0, 1.8)
	streams["leak"] = _tone(185.0, 82.0, 0.38, 0.26, "square", 0.15, 1.5)
	streams["wave"] = _tone(660.0, 880.0, 0.36, 0.16, "sine", 0.0, 1.0)
	streams["clear"] = _tone(700.0, 1060.0, 0.28, 0.17, "sine", 0.0, 1.0)
	streams["boss_enrage"] = _tone(120.0, 320.0, 0.42, 0.26, "saw", 0.2, 1.3)
	streams["boss_down"] = _tone(95.0, 38.0, 0.55, 0.34, "noise", 0.8, 1.6)
	streams["win"] = _arp([523.25, 659.25, 783.99, 1046.5], 0.14, 0.17)
	streams["lose"] = _arp([293.66, 246.94, 196.0, 146.83], 0.2, 0.17)


func _tone(f0: float, f1: float, dur: float, vol: float, wave: String, noise: float, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(rate)
		var k := t / maxf(0.001, dur)
		var f := lerpf(f0, f1, k)
		phase += TAU * f / float(rate)
		var s := 0.0
		match wave:
			"sine":
				s = sin(phase)
			"square":
				s = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw":
				s = 2.0 * (phase / TAU - floorf(phase / TAU + 0.5))
			"noise":
				s = 0.0
		s = s * (1.0 - noise) + _rng.randf_range(-1.0, 1.0) * noise
		var env := pow(maxf(0.0, 1.0 - k), decay) * minf(1.0, t * 120.0)
		var v := int(clampf(s * vol * env, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	return wav


func _arp(freqs: Array, step: float, vol: float) -> AudioStreamWAV:
	var rate := 22050
	var total := int(rate * step * float(freqs.size()))
	var data := PackedByteArray()
	data.resize(total * 2)
	var phase := 0.0
	for i in range(total):
		var t := float(i) / float(rate)
		var idx := mini(freqs.size() - 1, int(t / step))
		var local := t - step * float(idx)
		var f: float = freqs[idx]
		phase += TAU * f / float(rate)
		var env := pow(maxf(0.0, 1.0 - local / step), 1.4) * minf(1.0, local * 180.0)
		var s := sin(phase) * 0.8 + sin(phase * 2.0) * 0.2
		var v := int(clampf(s * vol * env, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	return wav


func play(name: String) -> void:
	if not available or muted:
		return
	if not streams.has(name):
		return
	for p in players:
		if not p.playing:
			p.stream = streams[name]
			p.pitch_scale = _rng.randf_range(0.97, 1.04)
			p.volume_db = -4.0
			p.play()
			return
	var fallback := players[0]
	fallback.stream = streams[name]
	fallback.play()


func set_muted(v: bool) -> void:
	muted = v
	if available:
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), v)
