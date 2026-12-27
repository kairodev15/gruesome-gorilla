class_name SoundBank
extends RefCounted

# Pure GDScript procedural AudioStreamWAV synthesizer (16-bit PCM mono, zero external audio assets).

const RATE: int = 22050

var thump_monkey: AudioStreamWAV
var thump_deer: AudioStreamWAV
var deer_roar: AudioStreamWAV
var antler_click: AudioStreamWAV
var tag_boom: AudioStreamWAV
var scream: AudioStreamWAV
var heartbeat: AudioStreamWAV
var wind_loop: AudioStreamWAV
var campfire_loop: AudioStreamWAV
var cricket: AudioStreamWAV
var tick: AudioStreamWAV
var round_start: AudioStreamWAV
var win_survivors: AudioStreamWAV
var win_deer: AudioStreamWAV
var ui_click: AudioStreamWAV

func _init() -> void:
	build_all()

func build_all() -> void:
	thump_monkey = _make_thump(150.0, 62.0, 0.085, 0.42, 0.25)
	thump_deer = _make_thump(95.0, 34.0, 0.16, 0.72, 0.18)
	deer_roar = _make_deer_roar()
	antler_click = _make_antler_click()
	tag_boom = _make_tag_boom()
	scream = _make_scream()
	heartbeat = _make_heartbeat()
	wind_loop = _make_wind_loop(3.0)
	campfire_loop = _make_campfire_loop(2.5)
	cricket = _make_cricket()
	tick = _make_tone_seq([[1200.0, 1180.0, 0.055, 0.18, 0.0, 0]], 0.07)
	ui_click = _make_tone_seq([[780.0, 1060.0, 0.045, 0.22, 0.0, 1]], 0.06)
	round_start = _make_tone_seq([
		[110.0, 108.0, 0.9, 0.36, 0.0, 2],
		[164.8, 162.0, 0.95, 0.28, 0.05, 2],
		[220.0, 216.0, 0.85, 0.20, 0.1, 1]
	], 1.1)
	win_survivors = _make_tone_seq([
		[392.0, 392.0, 0.22, 0.22, 0.0, 1],
		[493.88, 493.88, 0.22, 0.22, 0.15, 1],
		[587.33, 587.33, 0.28, 0.24, 0.30, 1],
		[783.99, 783.99, 0.55, 0.26, 0.45, 1]
	], 1.1)
	win_deer = _make_tone_seq([
		[146.83, 130.81, 0.65, 0.32, 0.0, 2],
		[110.0, 92.5, 0.85, 0.34, 0.25, 2],
		[73.42, 65.41, 1.1, 0.36, 0.5, 2]
	], 1.7)

func _pack_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n: int = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var s: float = clampf(samples[i], -0.98, 0.98)
		var v: int = int(roundf(s * 32767.0))
		if v < 0:
			v += 65536
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav

func _make_thump(f0: float, f1: float, dur: float, vol: float, noise_mix: float) -> AudioStreamWAV:
	var n: int = int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(n):
		var t: float = float(i) / float(n)
		var f: float = lerpf(f0, f1, t)
		phase += TAU * f / float(RATE)
		var env: float = exp(-t * 6.5) * sin(minf(t * 25.0, 1.0) * PI * 0.5)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.14)
		out[i] = (sin(phase) * (1.0 - noise_mix) + lp * noise_mix * 1.4) * env * vol
	return _pack_wav(out)

func _make_deer_roar() -> AudioStreamWAV:
	# Multi-layered cryptid ominous deer bellow: guttural low growl + eerie descending elk bugle + breath hiss.
	var dur: float = 1.48
	var n: int = int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var p_low: float = 0.0
	var p_sub: float = 0.0
	var p_bugle: float = 0.0
	var p_mod: float = 0.0
	var lp: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in range(n):
		var sec: float = float(i) / float(RATE)
		var u: float = sec / dur
		var attack: float = clampf(sec / 0.11, 0.0, 1.0)
		var decay: float = pow(clampf(1.0 - maxf(0.0, sec - 0.18) / (dur - 0.18), 0.0, 1.0), 1.35)
		var env: float = attack * decay
		p_mod += TAU * (19.0 + 9.0 * sin(sec * 5.0)) / float(RATE)
		var growl_vib: float = 1.0 + 0.09 * sin(p_mod)
		var f_low: float = lerpf(108.0, 48.0, pow(u, 0.72)) * growl_vib
		var f_sub: float = lerpf(62.0, 31.0, u)
		# Eerie elk-like high scream harmonic sweeping up then cracking down
		var bugle_env: float = clampf((sec - 0.04) / 0.16, 0.0, 1.0) * pow(clampf(1.0 - maxf(0.0, sec - 0.25) / 0.95, 0.0, 1.0), 1.5)
		var f_bugle: float = (620.0 + 420.0 * sin(clampf(u * 2.2, 0.0, 1.0) * PI * 0.65)) * lerpf(1.0, 0.42, pow(u, 1.1))
		p_low += TAU * f_low / float(RATE)
		p_sub += TAU * f_sub / float(RATE)
		p_bugle += TAU * f_bugle / float(RATE)
		var saw: float = 2.0 * (fposmod(p_low / TAU, 1.0)) - 1.0
		var sub: float = sin(p_sub)
		var bugle: float = sin(p_bugle) * 0.55 + (2.0 * fposmod(p_bugle * 1.015 / TAU, 1.0) - 1.0) * 0.25
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.11)
		var grit: float = lp * (0.45 + 0.35 * sin(p_mod))
		var mix: float = (saw * 0.32 + sub * 0.36 + grit * 0.38) * env + bugle * bugle_env * 0.24
		out[i] = tanh(mix * 1.45) * 0.85
	return _pack_wav(out)

func _make_antler_click() -> AudioStreamWAV:
	var dur: float = 0.09
	var n: int = int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 313
	for i in range(n):
		var t: float = float(i) / float(n)
		var env: float = exp(-t * 28.0)
		var click: float = sin(TAU * 1450.0 * float(i) / float(RATE)) * 0.5 + sin(TAU * 2380.0 * float(i) / float(RATE)) * 0.3
		out[i] = (click + rng.randf_range(-0.4, 0.4)) * env * 0.38
	return _pack_wav(out)

func _make_tag_boom() -> AudioStreamWAV:
	var dur: float = 0.55
	var n: int = int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var p: float = 0.0
	for i in range(n):
		var sec: float = float(i) / float(RATE)
		var t: float = float(i) / float(n)
		p += TAU * lerpf(185.0, 44.0, pow(t, 0.55)) / float(RATE)
		var sub: float = sin(p) * exp(-t * 4.5) * 0.65
		var bell: float = (sin(TAU * 523.25 * sec) + sin(TAU * 622.25 * sec) * 0.7) * exp(-t * 5.2) * 0.24
		out[i] = tanh((sub + bell) * 1.2) * 0.82
	return _pack_wav(out)

func _make_scream() -> AudioStreamWAV:
	var dur: float = 0.38
	var n: int = int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var p: float = 0.0
	for i in range(n):
		var sec: float = float(i) / float(RATE)
		var f: float = 780.0 + 760.0 * clampf(sec / 0.14, 0.0, 1.0)
		if sec > 0.16:
			f = 950.0 + 900.0 * clampf((sec - 0.16) / 0.18, 0.0, 1.0)
		p += TAU * f / float(RATE)
		var env: float = sin(clampf(sec / dur, 0.0, 1.0) * PI) * 0.32
		out[i] = (sin(p) * 0.75 + sin(p * 2.0) * 0.25) * env
	return _pack_wav(out)

func _make_heartbeat() -> AudioStreamWAV:
	# Classic double lub-dub muffled thump.
	var dur: float = 0.62
	var n: int = int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var sec: float = float(i) / float(RATE)
		var v: float = 0.0
		if sec < 0.16:
			var t: float = sec / 0.16
			v += sin(TAU * lerpf(72.0, 38.0, t) * sec) * sin(t * PI) * exp(-t * 3.0) * 0.8
		if sec >= 0.19 and sec < 0.34:
			var s2: float = sec - 0.19
			var t2: float = s2 / 0.15
			v += sin(TAU * lerpf(58.0, 34.0, t2) * s2) * sin(t2 * PI) * exp(-t2 * 3.6) * 0.55
		out[i] = v * 0.72
	return _pack_wav(out)

func _make_wind_loop(dur: float) -> AudioStreamWAV:
	var n: int = int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in range(n):
		var u: float = float(i) / float(n)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.025)
		var swell: float = 0.75 + 0.25 * sin(u * TAU * 2.0)
		out[i] = lp * swell * 0.26
	# Crossfade tail into head for seamless looping
	var fade: int = mini(2048, n / 8)
	for i in range(fade):
		var k: float = float(i) / float(fade)
		out[i] = lerpf(out[n - fade + i], out[i], k)
	return _pack_wav(out, true)

func _make_campfire_loop(dur: float) -> AudioStreamWAV:
	var n: int = int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 515
	for i in range(n):
		var raw: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.08)
		var pop: float = 0.0
		if rng.randf() < 0.0028:
			pop = rng.randf_range(0.25, 0.7) * (1.0 if rng.randf() > 0.5 else -1.0)
		out[i] = lp * 0.16 + pop * 0.35
	return _pack_wav(out, true)

func _make_cricket() -> AudioStreamWAV:
	var dur: float = 0.22
	var n: int = int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var sec: float = float(i) / float(RATE)
		var burst: float = fposmod(sec, 0.07)
		var env: float = sin(clampf(burst / 0.035, 0.0, 1.0) * PI) if burst < 0.035 else 0.0
		out[i] = sin(TAU * 4250.0 * sec) * env * 0.07
	return _pack_wav(out)

func _make_tone_seq(notes: Array, dur: float) -> AudioStreamWAV:
	# Each note: [f0, f1, len_s, vol, delay_s, wave_type (0=sq, 1=tri, 2=saw)]
	var n: int = int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for note in notes:
		var f0: float = note[0]
		var f1: float = note[1]
		var ndur: float = note[2]
		var vol: float = note[3]
		var delay: float = note[4]
		var wtype: int = note[5]
		var i0: int = int(delay * RATE)
		var count: int = int(ndur * RATE)
		var p: float = 0.0
		for k in range(count):
			var idx: int = i0 + k
			if idx >= n:
				break
			var u: float = float(k) / float(maxi(1, count))
			var f: float = lerpf(f0, f1, u)
			p += TAU * f / float(RATE)
			var w: float = 0.0
			match wtype:
				0:
					w = 1.0 if sin(p) >= 0.0 else -1.0
				1:
					w = 2.0 * absf(2.0 * fposmod(p / TAU, 1.0) - 1.0) - 1.0
				_:
					w = 2.0 * fposmod(p / TAU, 1.0) - 1.0
			var env: float = clampf(u * 14.0, 0.0, 1.0) * pow(1.0 - u, 1.2)
			out[idx] += w * env * vol
	return _pack_wav(out)

static func play_2d(parent: Node, stream: AudioStream, vol_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer:
	if stream == null or parent == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = vol_db
	p.pitch_scale = pitch
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p

static func play_3d(parent: Node, stream: AudioStream, world_pos: Vector3, vol_db: float = 0.0, pitch: float = 1.0, max_dist: float = 34.0) -> AudioStreamPlayer3D:
	if stream == null or parent == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.unit_size = 4.5
	p.max_distance = max_dist
	parent.add_child(p)
	p.global_position = world_pos
	p.finished.connect(p.queue_free)
	p.play()
	return p
