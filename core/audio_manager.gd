class_name AudioManager
extends RefCounted

const BUS_MASTER: String = "Master"
const BUS_MUSIC: String = "Music"
const BUS_SFX: String = "SFX"
const BUS_VOICES: String = "Voices"

const SFX_PATHS: Dictionary = {
	"click": "res://assets/sfx/click.wav",
	"click_era1": "res://assets/sfx/click_era1.wav",
	"click_era2": "res://assets/sfx/click_era2.wav",
	"click_era3": "res://assets/sfx/click_era3.wav",
	"part_swap": "res://assets/sfx/part_swap.wav",
	"turn_advance": "res://assets/sfx/turn_advance.wav",
	"crisis_alert": "res://assets/sfx/crisis_alert.wav"
}
const VOICE_BLIP_PATH: String = "res://assets/sfx/voice_blip.wav"
const LEGACY_AMBIENT_PATH: String = "res://assets/sfx/ambient_theme.wav"

const ERA_MUSIC_WAV_PATHS: Dictionary = {
	1: "res://assets/music/era_1.wav",
	2: "res://assets/music/era_2.wav",
	3: "res://assets/music/era_3.wav"
}

var is_muted: bool = false
var _background_paused: bool = false
var music_volume: float = 0.65
var sfx_volume: float = 0.85
var voice_volume: float = 0.90
var current_era: int = 0
var current_track_path: String = ""

var _host_node: Object = null
var _streams: Dictionary = {}
var _era_streams: Dictionary = {}
var _voice_stream: Variant = null
var _players: Array = []
var _voice_player: Object = null
var _music_players: Array = []
var _active_music_slot: int = 0
var _crossfade_tween: Tween = null
var _cursor: int = 0
var _last_voice_msec: int = 0


static func ensure_audio_buses() -> void:
	var required: Array[String] = [BUS_MUSIC, BUS_SFX, BUS_VOICES]
	for bus_name: String in required:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, BUS_MASTER)


func attach(host_node: Object, pool_size: int = 4) -> void:
	ensure_audio_buses()
	_host_node = host_node
	if host_node == null:
		_sync_volumes()
		return

	for key: String in SFX_PATHS.keys():
		var path: String = str(SFX_PATHS[key])
		if ResourceLoader.exists(path):
			_streams[key] = load(path)
	if ResourceLoader.exists(VOICE_BLIP_PATH):
		_voice_stream = load(VOICE_BLIP_PATH)

	_players.clear()
	for i: int in range(pool_size):
		var player: Object = ClassDB.instantiate("AudioStreamPlayer")
		if player != null:
			player.set("name", "SfxPlayer_%d" % i)
			player.set("bus", BUS_SFX)
			host_node.call("add_child", player)
			_players.append(player)

	_voice_player = ClassDB.instantiate("AudioStreamPlayer")
	if _voice_player != null:
		_voice_player.set("name", "VoiceBlipPlayer")
		_voice_player.set("bus", BUS_VOICES)
		host_node.call("add_child", _voice_player)

	_music_players.clear()
	for slot: int in range(2):
		var mp: Object = ClassDB.instantiate("AudioStreamPlayer")
		if mp != null:
			mp.set("name", "EraMusicPlayer_%d" % slot)
			mp.set("bus", BUS_MUSIC)
			host_node.call("add_child", mp)
			if mp.has_signal("finished"):
				var bound_slot: int = slot
				mp.connect("finished", func() -> void:
					if bound_slot == _active_music_slot and not is_muted and not _background_paused and music_volume > 0.01 and is_instance_valid(mp):
						mp.call("play")
				)
			_music_players.append(mp)

	_sync_volumes()
	set_era_music(1, 0.0)


func apply_settings(settings: RefCounted) -> void:
	if settings == null:
		return
	is_muted = bool(settings.get("master_muted"))
	music_volume = clampf(float(settings.get("music_volume")), 0.0, 1.0)
	sfx_volume = clampf(float(settings.get("sfx_volume")), 0.0, 1.0)
	voice_volume = clampf(float(settings.get("voice_volume")), 0.0, 1.0)
	_sync_volumes()


func set_muted(muted: bool) -> void:
	is_muted = muted
	_sync_volumes()


func toggle_mute() -> bool:
	is_muted = not is_muted
	_sync_volumes()
	return is_muted


func set_era_music(era: int, crossfade_sec: float = 1.8) -> bool:
	ensure_audio_buses()
	var target_era: int = clampi(era, 1, 3)
	var loaded: Dictionary = _resolve_era_stream(target_era)
	var target_stream: AudioStream = loaded.get("stream", null) as AudioStream
	var resolved_path: String = str(loaded.get("path", ""))
	if target_stream == null:
		return false

	var active_p: Object = _get_music_player(_active_music_slot)
	if current_era == target_era and current_track_path == resolved_path:
		if active_p != null and not is_muted and music_volume > 0.01 and DisplayServer.get_name() != "headless":
			if not bool(active_p.get("playing")):
				active_p.call("play")
		return true

	current_era = target_era
	current_track_path = resolved_path

	if _music_players.size() < 2:
		return true

	var prev_slot: int = _active_music_slot
	var next_slot: int = 1 - prev_slot
	var out_p: Object = _get_music_player(prev_slot)
	var in_p: Object = _get_music_player(next_slot)
	_active_music_slot = next_slot

	if _crossfade_tween != null and _crossfade_tween.is_valid():
		_crossfade_tween.kill()
	_crossfade_tween = null

	if in_p == null:
		return true

	in_p.set("stream", target_stream)

	var can_crossfade: bool = (
		DisplayServer.get_name() != "headless"
		and crossfade_sec > 0.05
		and _host_node != null
		and is_instance_valid(_host_node)
		and (_host_node is Node)
		and (_host_node as Node).is_inside_tree()
		and out_p != null
		and bool(out_p.get("playing"))
		and not is_muted
		and not _background_paused
		and music_volume > 0.01
	)

	if can_crossfade:
		in_p.set("volume_db", -42.0)
		in_p.call("play")
		var host_n: Node = _host_node as Node
		_crossfade_tween = host_n.create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_crossfade_tween.tween_property(in_p, "volume_db", 0.0, crossfade_sec)
		_crossfade_tween.tween_property(out_p, "volume_db", -48.0, crossfade_sec)
		_crossfade_tween.chain().tween_callback(func() -> void:
			if is_instance_valid(out_p):
				out_p.call("stop")
				out_p.set("stream", null)
				out_p.set("volume_db", 0.0)
			_unload_inactive_era_streams(target_era)
		)
	else:
		if out_p != null:
			out_p.call("stop")
			out_p.set("stream", null)
			out_p.set("volume_db", 0.0)
		_unload_inactive_era_streams(target_era)
		in_p.set("volume_db", 0.0)
		if not is_muted and not _background_paused and music_volume > 0.01 and DisplayServer.get_name() != "headless":
			in_p.call("play")

	return true


func _unload_inactive_era_streams(keep_era: int) -> void:
	var to_erase: Array = []
	for k: Variant in _era_streams.keys():
		if int(k) != keep_era:
			to_erase.append(k)
	for k2: Variant in to_erase:
		_era_streams.erase(k2)


func get_loaded_era_music_count() -> int:
	return _era_streams.size()


func _resolve_era_stream(era: int) -> Dictionary:
	if _era_streams.has(era):
		return _era_streams[era] as Dictionary

	var wav_path: String = str(ERA_MUSIC_WAV_PATHS.get(era, "res://assets/music/era_1.wav"))
	var ogg_path: String = wav_path.trim_suffix(".wav") + ".ogg"

	var stream: AudioStream = null
	var chosen_path: String = ""

	if ResourceLoader.exists(ogg_path):
		stream = load(ogg_path) as AudioStream
		chosen_path = ogg_path
	else:
		var abs_ogg: String = ProjectSettings.globalize_path(ogg_path)
		if FileAccess.file_exists(ogg_path) or FileAccess.file_exists(abs_ogg):
			var load_p: String = abs_ogg if FileAccess.file_exists(abs_ogg) else ogg_path
			stream = AudioStreamOggVorbis.load_from_file(load_p)
			chosen_path = ogg_path

	if stream == null and ResourceLoader.exists(wav_path):
		stream = load(wav_path) as AudioStream
		chosen_path = wav_path

	if stream == null and ResourceLoader.exists(LEGACY_AMBIENT_PATH):
		stream = load(LEGACY_AMBIENT_PATH) as AudioStream
		chosen_path = LEGACY_AMBIENT_PATH

	if stream != null:
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		elif stream is AudioStreamWAV:
			var wav: AudioStreamWAV = stream as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			var bytes_per_sample: int = 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
			var channels: int = 2 if wav.stereo else 1
			var total_samples: int = wav.data.size() / maxi(1, bytes_per_sample * channels)
			if total_samples > 0:
				wav.loop_end = total_samples

	var result: Dictionary = {"stream": stream, "path": chosen_path}
	if stream != null:
		_era_streams[era] = result
	return result


func _get_music_player(slot: int) -> Object:
	if slot < 0 or slot >= _music_players.size():
		return null
	var p: Object = _music_players[slot]
	return p if is_instance_valid(p) else null


func set_background_paused(paused: bool) -> void:
	if _background_paused == paused:
		return
	_background_paused = paused
	_sync_volumes()


func is_background_paused() -> bool:
	return _background_paused


func _sync_volumes() -> void:
	ensure_audio_buses()
	var eff_muted: bool = is_muted or _background_paused

	var master_idx: int = AudioServer.get_bus_index(BUS_MASTER)
	if master_idx != -1:
		AudioServer.set_bus_mute(master_idx, eff_muted)

	var music_idx: int = AudioServer.get_bus_index(BUS_MUSIC)
	var music_silent: bool = eff_muted or music_volume <= 0.01
	if music_idx != -1:
		AudioServer.set_bus_mute(music_idx, music_silent)
		AudioServer.set_bus_volume_db(music_idx, -80.0 if music_silent else linear_to_db(music_volume) - 10.0)

	var sfx_idx: int = AudioServer.get_bus_index(BUS_SFX)
	var sfx_silent: bool = eff_muted or sfx_volume <= 0.01
	if sfx_idx != -1:
		AudioServer.set_bus_mute(sfx_idx, sfx_silent)
		AudioServer.set_bus_volume_db(sfx_idx, -80.0 if sfx_silent else linear_to_db(sfx_volume) - 4.0)

	var voices_idx: int = AudioServer.get_bus_index(BUS_VOICES)
	var voices_silent: bool = eff_muted or voice_volume <= 0.01
	if voices_idx != -1:
		AudioServer.set_bus_mute(voices_idx, voices_silent)
		AudioServer.set_bus_volume_db(voices_idx, -80.0 if voices_silent else linear_to_db(voice_volume) - 2.0)

	if DisplayServer.get_name() == "headless":
		return

	var active_mp: Object = _get_music_player(_active_music_slot)
	if active_mp != null:
		var playing: bool = bool(active_mp.get("playing"))
		if music_silent and playing:
			active_mp.call("stop")
		elif not music_silent and not playing and active_mp.get("stream") != null:
			active_mp.call("play")


func get_click_sfx_key() -> String:
	var era_clamped: int = clampi(current_era if current_era > 0 else 1, 1, 3)
	var candidate: String = "click_era%d" % era_clamped
	if _streams.has(candidate) or ResourceLoader.exists(str(SFX_PATHS.get(candidate, ""))):
		return candidate
	return "click"


func play_sfx(sfx_name: String) -> void:
	if is_muted or _background_paused or sfx_volume <= 0.01 or DisplayServer.get_name() == "headless":
		return
	var resolved_key: String = get_click_sfx_key() if sfx_name == "click" else sfx_name
	if not _streams.has(resolved_key) and SFX_PATHS.has(resolved_key):
		var p_load: String = str(SFX_PATHS[resolved_key])
		if ResourceLoader.exists(p_load):
			_streams[resolved_key] = load(p_load)
	if _players.is_empty() or not _streams.has(resolved_key):
		return
	var p: Object = _players[_cursor % _players.size()]
	_cursor += 1
	if is_instance_valid(p):
		p.set("stream", _streams[resolved_key])
		p.call("play")


func play_voice_blip() -> void:
	if is_muted or _background_paused or voice_volume <= 0.01 or DisplayServer.get_name() == "headless":
		return
	if _voice_player == null or not is_instance_valid(_voice_player) or _voice_stream == null:
		return
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_voice_msec < 65:
		return
	_last_voice_msec = now_ms
	_voice_player.set("pitch_scale", randf_range(0.94, 1.06))
	_voice_player.set("stream", _voice_stream)
	_voice_player.call("play")
