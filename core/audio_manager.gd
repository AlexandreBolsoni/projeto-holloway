class_name AudioManager
extends RefCounted
## Sons do jogo. Cada época da história e o Modo Livre têm o seu conjunto:
## música, fundo de ambiente, passagens (avião, navio, tanque), cliques e rádio do comandante.
## Só o conjunto em uso fica carregado.

const SettingsManagerScript = preload("res://core/settings_manager.gd")

const BUS_MASTER: String = "Master"
const BUS_MUSIC: String = "Music"
const BUS_SFX: String = "SFX"
const BUS_VOICES: String = "Voices"
const BUS_AMBIENCE: String = "Ambience"

## Ajuste fixo de cada canal, somado ao volume que a pessoa escolhe.
const BUS_TRIM_DB: Dictionary = {"Music": -2.0, "SFX": 1.0, "Voices": -1.0, "Ambience": 2.0}

const FREE_SET: String = "free"
const SETS: Array[String] = ["era1", "era2", "era3", "free"]
const MUSIC_PATHS: Dictionary = {
	"era1": "res://assets/music/era_1.ogg",
	"era2": "res://assets/music/era_2.ogg",
	"era3": "res://assets/music/era_3.ogg",
	"free": "res://assets/music/free.ogg"
}
const PASSES: Dictionary = {
	"era1": ["air", "ship", "tank"],
	"era2": ["air", "ship", "tank"],
	"era3": ["air", "ship", "tank"],
	"free": ["air", "ship", "heli"]
}
const START_PATH: String = "res://assets/music/start_%s.ogg"
const BED_PATH: String = "res://assets/ambience/bed_%s.ogg"
const PASS_PATH: String = "res://assets/ambience/pass_%s_%s.ogg"
const UI_PATH: String = "res://assets/ui_sounds/%s_%s.wav"
const RADIO_PATH: String = "res://assets/ui_sounds/radio_%s.ogg"

const UI_SOUNDS: Array[String] = ["tap_1", "tap_2", "tap_3", "confirm", "back", "denied", "turn", "alert"]
## Nomes usados pelas telas -> som do conjunto.
const SFX_ALIASES: Dictionary = {"click": "tap", "part_swap": "tap", "turn_advance": "turn", "crisis_alert": "alert"}
## Sons de resultado: calam o clique do botão que os causou, para não tocar dois juntos.
const RESULT_SOUNDS: Array[String] = ["denied", "turn", "alert"]
const SAME_TOUCH_MSEC: int = 70

const PASS_VOLUME_DB: float = -5.0
const START_VOLUME_DB: float = 3.0
const PASS_WAIT_MIN: float = 15.0
const PASS_WAIT_MAX: float = 24.0

var is_muted: bool = false
var _background_paused: bool = false
var music_volume: float = 0.65
var ambience_volume: float = 0.60
var sfx_volume: float = 0.85
var voice_volume: float = 0.90
var current_era: int = 0
var current_set: String = ""
var current_track_path: String = ""
## Último som de interface pedido e último som de passagem (para os testes e para não repetir).
var last_sfx: String = ""
var last_pass: String = ""

var _host_node: Object = null
var _music_streams: Dictionary = {}
var _ui_streams: Dictionary = {}
var _ui_set: String = ""
var _players: Array = []
var _cursor: int = 0
var _music_players: Array = []
var _active_music_slot: int = 0
var _crossfade_tween: Tween = null
var _bed_player: Object = null
var _pass_player: Object = null
var _start_player: Object = null
var _radio_player: Object = null
var _pass_timer: Timer = null
var _in_match: bool = false
var _music_held: bool = false
var _duck_db: float = 0.0
var _duck_tween: Tween = null
var _last_tap: int = 0
var _last_touch_msec: int = -1000
var _last_result_msec: int = -1000
var _touch_player: Object = null


static func ensure_audio_buses() -> void:
	for bus_name: String in [BUS_MUSIC, BUS_SFX, BUS_VOICES, BUS_AMBIENCE]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, BUS_MASTER)
	# Vários sons somados não podem estourar no alto-falante do celular.
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, lim)


## Antes de o jogo existir (abertura), deixa os canais no volume que a pessoa escolheu.
static func prepare_buses_from_settings() -> void:
	var saved: RefCounted = SettingsManagerScript.new()
	saved.call("load_settings")
	var tmp: RefCounted = (load("res://core/audio_manager.gd") as GDScript).new()
	tmp.call("apply_settings", saved)


static func _can_play() -> bool:
	return DisplayServer.get_name() != "headless"


func attach(host_node: Object, pool_size: int = 4) -> void:
	ensure_audio_buses()
	_host_node = host_node
	if host_node == null:
		_sync_volumes()
		return

	_players.clear()
	for i: int in range(pool_size):
		_players.append(_make_player("SfxPlayer_%d" % i, BUS_SFX))
	_radio_player = _make_player("RadioPlayer", BUS_VOICES)
	_music_players.clear()
	for slot: int in range(2):
		_music_players.append(_make_player("EraMusicPlayer_%d" % slot, BUS_MUSIC))
	_start_player = _make_player("ModeStartPlayer", BUS_MUSIC)
	_start_player.set("volume_db", START_VOLUME_DB)
	_bed_player = _make_player("AmbienceBedPlayer", BUS_AMBIENCE)
	_pass_player = _make_player("AmbiencePassPlayer", BUS_AMBIENCE)
	_pass_player.set("volume_db", PASS_VOLUME_DB)

	_pass_timer = Timer.new()
	_pass_timer.name = "AmbiencePassTimer"
	_pass_timer.one_shot = true
	_pass_timer.timeout.connect(_on_pass_timer)
	host_node.call("add_child", _pass_timer)

	_sync_volumes()
	set_era_music(1, 0.0)


func _make_player(node_name: String, bus: String) -> Object:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.name = node_name
	p.bus = bus
	_host_node.call("add_child", p)
	return p


func apply_settings(settings: RefCounted) -> void:
	if settings == null:
		return
	is_muted = bool(settings.get("master_muted"))
	music_volume = clampf(float(settings.get("music_volume")), 0.0, 1.0)
	ambience_volume = clampf(float(settings.get("ambience_volume")), 0.0, 1.0)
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


# --- Conjunto de cada época -------------------------------------------------------------

func set_era_music(era: int, crossfade_sec: float = 1.8) -> bool:
	var target: int = clampi(era, 1, 3)
	return _set_sound_set("era%d" % target, target, crossfade_sec)


func set_free_music(crossfade_sec: float = 1.8) -> bool:
	return _set_sound_set(FREE_SET, 3, crossfade_sec)


## Entrou numa partida: toca o sinal do modo e libera as passagens de avião, navio e tanque.
func start_match(era: int, free_mode: bool = false) -> void:
	_in_match = false
	if free_mode:
		set_free_music()
	else:
		set_era_music(era)
	_in_match = true
	_play_start_signal()
	_schedule_pass()


func end_match() -> void:
	_in_match = false
	if _pass_timer != null and is_instance_valid(_pass_timer):
		_pass_timer.stop()
	if _pass_player != null and is_instance_valid(_pass_player):
		_pass_player.call("stop")


func is_in_match() -> bool:
	return _in_match


func _set_sound_set(set_id: String, era: int, crossfade_sec: float) -> bool:
	ensure_audio_buses()
	var stream: AudioStream = _resolve_music(set_id)
	if stream == null:
		return false
	if current_set == set_id:
		_sync_playback()
		return true
	var changed_in_match: bool = _in_match
	current_set = set_id
	current_era = era
	current_track_path = str(MUSIC_PATHS[set_id])
	_load_ui_set(set_id)
	_swap_bed(set_id)
	_swap_music(stream, set_id, crossfade_sec)
	if changed_in_match:
		_play_start_signal()
		_schedule_pass()
	return true


func _resolve_music(set_id: String) -> AudioStream:
	if _music_streams.has(set_id):
		return _music_streams[set_id] as AudioStream
	var stream: AudioStream = _load_loop(str(MUSIC_PATHS.get(set_id, "")))
	if stream != null:
		_music_streams[set_id] = stream
	return stream


static func _load_loop(path: String) -> AudioStream:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	return stream


func _swap_music(stream: AudioStream, set_id: String, crossfade_sec: float) -> void:
	if _music_players.size() < 2:
		_unload_other_music(set_id)
		return
	var out_p: Object = _get_music_player(_active_music_slot)
	_active_music_slot = 1 - _active_music_slot
	var in_p: Object = _get_music_player(_active_music_slot)
	if _crossfade_tween != null and _crossfade_tween.is_valid():
		_crossfade_tween.kill()
	_crossfade_tween = null
	# A volta da música anterior não pode mexer no volume desta troca.
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_db = 0.0
	if in_p == null:
		return
	in_p.set("stream", stream)
	var fade: bool = (
		_can_play() and crossfade_sec > 0.05 and _music_audible() and not _music_held
		and (_host_node is Node) and is_instance_valid(_host_node) and (_host_node as Node).is_inside_tree()
		and out_p != null and bool(out_p.get("playing"))
	)
	if not fade:
		if out_p != null:
			_silence(out_p)
		_unload_other_music(set_id)
		in_p.set("volume_db", 0.0)
		_sync_playback()
		return
	in_p.set("volume_db", -42.0)
	in_p.call("play")
	_crossfade_tween = (_host_node as Node).create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_crossfade_tween.tween_property(in_p, "volume_db", 0.0, crossfade_sec)
	_crossfade_tween.tween_property(out_p, "volume_db", -48.0, crossfade_sec)
	_crossfade_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(out_p):
			_silence(out_p)
		_unload_other_music(set_id)
	)


static func _silence(player: Object) -> void:
	player.call("stop")
	player.set("stream", null)
	player.set("volume_db", 0.0)


func _unload_other_music(keep: String) -> void:
	for k: Variant in _music_streams.keys():
		if str(k) != keep:
			_music_streams.erase(k)


func get_loaded_era_music_count() -> int:
	return _music_streams.size()


func _get_music_player(slot: int) -> Object:
	if slot < 0 or slot >= _music_players.size():
		return null
	var p: Object = _music_players[slot]
	return p if is_instance_valid(p) else null


# --- Abertura e sinal de entrada --------------------------------------------------------

## Enquanto a abertura toca o som dela, a música do menu espera.
func hold_music(held: bool) -> void:
	if _music_held == held:
		return
	_music_held = held
	if not held and _can_play() and (_host_node is Node) and (_host_node as Node).is_inside_tree():
		_run_duck([[-40.0, 0.0], [0.0, 1.6]])
	_sync_playback()


func is_music_held() -> bool:
	return _music_held


## Sinal curto do modo; a música abaixa para ele aparecer e volta devagar.
func _play_start_signal() -> void:
	if not _can_play() or _start_player == null or not _music_audible():
		return
	var path: String = START_PATH % current_set
	if not ResourceLoader.exists(path):
		return
	if _crossfade_tween != null and _crossfade_tween.is_valid():
		_crossfade_tween.kill()
		_silence(_get_music_player(1 - _active_music_slot))
		_unload_other_music(current_set)
	_start_player.set("stream", load(path))
	_start_player.call("play")
	_run_duck([[-50.0, 0.0], [-50.0, 2.8], [0.0, 2.6]])


## Cada passo é [volume em dB, segundos até chegar lá].
func _run_duck(steps: Array) -> void:
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = (_host_node as Node).create_tween()
	var from: float = _duck_db
	for s: Array in steps:
		if float(s[1]) <= 0.0:
			_set_duck(float(s[0]))
		else:
			_duck_tween.tween_method(_set_duck, from, float(s[0]), float(s[1]))
		from = float(s[0])


## O abaixamento vale só para a música em uso, não para o canal: o sinal de entrada usa o mesmo canal.
func _set_duck(db: float) -> void:
	_duck_db = db
	for p: Variant in _music_players:
		if is_instance_valid(p) and (p as AudioStreamPlayer).stream != null:
			(p as AudioStreamPlayer).volume_db = db


# --- Ambiente ---------------------------------------------------------------------------

func _swap_bed(set_id: String) -> void:
	if _bed_player == null or not is_instance_valid(_bed_player):
		return
	_bed_player.call("stop")
	_bed_player.set("stream", _load_loop(BED_PATH % set_id))
	last_pass = ""
	if _can_play():
		_keep_playing(_bed_player, _ambience_audible() and not _music_held)


func _schedule_pass() -> void:
	if _pass_timer == null or not is_instance_valid(_pass_timer) or not _pass_timer.is_inside_tree():
		return
	_pass_timer.start(randf_range(PASS_WAIT_MIN, PASS_WAIT_MAX))


func _on_pass_timer() -> void:
	if not _in_match:
		return
	play_pass(pick_pass())
	_schedule_pass()


## Sorteia sem repetir o último.
func pick_pass() -> String:
	var options: Array = (PASSES.get(current_set, []) as Array).duplicate()
	options.erase(last_pass)
	return str(options[randi() % options.size()]) if not options.is_empty() else ""


func play_pass(kind: String) -> void:
	last_pass = kind
	if kind.is_empty() or not _can_play() or not _ambience_audible() or _pass_player == null or bool(_pass_player.get("playing")):
		return
	var path: String = PASS_PATH % [current_set, kind]
	if ResourceLoader.exists(path):
		_pass_player.set("stream", load(path))
		_pass_player.call("play")


# --- Volume e pausa ---------------------------------------------------------------------

func set_background_paused(paused: bool) -> void:
	if _background_paused == paused:
		return
	_background_paused = paused
	_sync_volumes()


func is_background_paused() -> bool:
	return _background_paused


func _music_audible() -> bool:
	return not is_muted and not _background_paused and music_volume > 0.01


func _ambience_audible() -> bool:
	return not is_muted and not _background_paused and ambience_volume > 0.01


func _sync_volumes() -> void:
	ensure_audio_buses()
	var off: bool = is_muted or _background_paused
	AudioServer.set_bus_mute(AudioServer.get_bus_index(BUS_MASTER), off)
	for it: Array in [[BUS_MUSIC, music_volume], [BUS_AMBIENCE, ambience_volume], [BUS_SFX, sfx_volume], [BUS_VOICES, voice_volume]]:
		var idx: int = AudioServer.get_bus_index(str(it[0]))
		var vol: float = float(it[1])
		var silent: bool = off or vol <= 0.01
		AudioServer.set_bus_mute(idx, silent)
		AudioServer.set_bus_volume_db(idx, -80.0 if silent else linear_to_db(vol) + float(BUS_TRIM_DB[it[0]]))
	_sync_playback()


## Liga ou desliga música e fundo conforme volume, pausa e abertura.
func _sync_playback() -> void:
	if not _can_play():
		return
	_keep_playing(_get_music_player(_active_music_slot), _music_audible() and not _music_held)
	_keep_playing(_bed_player, _ambience_audible() and not _music_held)


static func _keep_playing(player: Object, wanted: bool) -> void:
	if player == null or not is_instance_valid(player) or player.get("stream") == null:
		return
	var p: AudioStreamPlayer = player as AudioStreamPlayer
	if not wanted:
		p.stop()
	elif not p.playing and p.is_inside_tree():
		p.play()


# --- Cliques e avisos -------------------------------------------------------------------

func _load_ui_set(set_id: String) -> void:
	if _ui_set == set_id:
		return
	_ui_set = set_id
	_ui_streams.clear()
	for snd: String in UI_SOUNDS:
		var path: String = UI_PATH % [set_id, snd]
		if ResourceLoader.exists(path):
			_ui_streams[snd] = load(path)


## Arquivo do toque comum que está carregado agora.
func get_click_path() -> String:
	var s: Resource = _ui_streams.get("tap_1", null) as Resource
	return s.resource_path if s != null else ""


## sfx_name: "click" (toque comum), "confirm", "back", "denied", "turn_advance" ou "crisis_alert".
func play_sfx(sfx_name: String) -> void:
	var snd: String = str(SFX_ALIASES.get(sfx_name, sfx_name))
	var now: int = Time.get_ticks_msec()
	var is_result: bool = RESULT_SOUNDS.has(snd)
	if is_result:
		_last_result_msec = now
		if now - _last_touch_msec < SAME_TOUCH_MSEC and _touch_player != null and is_instance_valid(_touch_player):
			_touch_player.call("stop")
	elif now - _last_result_msec < SAME_TOUCH_MSEC or now - _last_touch_msec < SAME_TOUCH_MSEC:
		return
	else:
		_last_touch_msec = now
	last_sfx = snd
	if snd == "tap":
		_last_tap = (_last_tap + 1 + randi() % 2) % 3
		snd = "tap_%d" % (_last_tap + 1)
	if is_muted or _background_paused or sfx_volume <= 0.01 or not _can_play() or _players.is_empty() or not _ui_streams.has(snd):
		return
	var p: Object = _players[_cursor % _players.size()]
	_cursor += 1
	if is_instance_valid(p):
		p.set("stream", _ui_streams[snd])
		p.call("play")
		if not is_result:
			_touch_player = p


# --- Comandante -------------------------------------------------------------------------

## Voz no rádio, sem palavras: toca uma vez quando o comandante começa a falar.
func play_radio_voice() -> void:
	if is_muted or _background_paused or voice_volume <= 0.01 or not _can_play() or _radio_player == null:
		return
	var path: String = RADIO_PATH % current_set
	if ResourceLoader.exists(path):
		_radio_player.set("stream", load(path))
		_radio_player.set("pitch_scale", randf_range(0.97, 1.03))
		_radio_player.call("play")


func stop_radio_voice() -> void:
	if _radio_player != null and is_instance_valid(_radio_player):
		_radio_player.call("stop")
