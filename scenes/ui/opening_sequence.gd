class_name OpeningSequence
extends Control
## Abertura: tanque, avião e navio atravessam as três eras e terminam juntos na cena final.
## Um toque durante as cenas pula para o menu; na cena final, entra no jogo.
## Quando ela é a primeira coisa na tela, o jogo ainda está sendo lido: o toque leva à cena final,
## que espera com uma barra até dar para entrar.

signal finished()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const BrandMarkScript = preload("res://scenes/ui/kit/brand_mark.gd")
const SceneBackdropScript = preload("res://scenes/ui/kit/scene_backdrop.gd")
const AmbientParticlesScript = preload("res://scenes/ui/kit/ambient_particles.gd")
const AudioManagerScript = preload("res://core/audio_manager.gd")

const DIR: String = "res://assets/menu/boot/"
const SCENES: Array[String] = ["tank1", "tank2", "tank3", "aircraft1", "aircraft2", "aircraft3", "ship1", "ship2", "ship3"]
const FINAL_LAYERS: Array[String] = ["tbg1", "tpl1", "tfl1", "tfg1"]
## O som foi feito no tempo das cenas: cada troca cai em um múltiplo de STEP.
const SOUND: String = "res://assets/music/opening.ogg"
const SOUND_VOLUME_DB: float = 3.0
## Atraso da imagem que ainda dá para recuperar correndo um pouco; acima disso o som é que espera.
const MAX_LAG: float = 0.35
const STEP: float = 1.35
const WIPE: float = 0.5
const DARK: Color = Color("#0B0C0E")
const PAPER: Color = Color("#FFF7E6")
## Ponto de onde o avião vem, medido na cena 3D (unidades do desenho).
const VANISH: Vector2 = Vector2(-368.0, 387.0)
const FLAME_AT: Vector2 = Vector2(124.0, 317.0)
const STREAKS: Array = [[206.0, 150.0, 0.62, 0.0, 0.34], [262.0, 230.0, 0.5, 0.21, 0.22], [318.0, 110.0, 0.56, 0.4, 0.3], [372.0, 190.0, 0.48, 0.12, 0.24], [238.0, 90.0, 0.44, 0.33, 0.4]]

var game_ready: bool = true:
	set(v):
		game_ready = v
		_sync_wait()
var load_ratio: float = 0.0

var _clock: float = 0.0
var _index: int = 0
var _done: bool = false
var _in_final: bool = false
var _requested: Dictionary = {}
var _slots: Array[Dictionary] = []
var _sweep: TextureRect
var _bar_back: ColorRect
var _bar_fill: ColorRect
var _skip: Label
var _final: Control
var _final_image: Dictionary = {}
var _plane: Control
var _flame: TextureRect
var _streak_nodes: Array[TextureRect] = []
var _view: Rect2 = Rect2()
var _sound: AudioStreamPlayer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var base: ColorRect = ColorRect.new()
	base.color = DARK
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	_slots.append(_make_slot())
	_slots.append(_make_slot())
	_build_final()
	_bar_back = Kit.rule(Color(1, 1, 1, 0.22), 3.0)
	add_child(_bar_back)
	_bar_fill = Kit.rule(PAPER, 3.0)
	add_child(_bar_fill)
	_sweep = _gradient_strip(Color("#FFF1CC"))
	add_child(_sweep)
	_skip = Kit.label("Toque para pular", 14.0, Color(1, 1, 1, 0.72))
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_skip)
	resized.connect(_layout)
	_layout()
	_request(SCENES[1])
	_show_in_slot(0, 0)
	_apply_time()
	_start_sound()


func _start_sound() -> void:
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(SOUND):
		return
	AudioManagerScript.prepare_buses_from_settings()
	_sound = AudioStreamPlayer.new()
	_sound.name = "OpeningSound"
	_sound.bus = AudioManagerScript.BUS_MUSIC
	_sound.volume_db = SOUND_VOLUME_DB
	_sound.stream = load(SOUND)
	add_child(_sound)
	_sound.play()


func fade_sound(seconds: float) -> void:
	if _sound != null and _sound.playing:
		create_tween().tween_property(_sound, "volume_db", -50.0, seconds)


## Quanto a imagem deve andar neste quadro para ficar junto do som.
func _paced(delta: float) -> float:
	var step: float = minf(delta, 0.05)
	if _sound == null or not _sound.playing or _in_final:
		return step
	var lag: float = _sound.get_playback_position() + AudioServer.get_time_since_last_mix() - _clock
	if lag > MAX_LAG:
		_sound.seek(_clock)
		return step
	return clampf(lag, step * 0.5, step * 1.6)


func _make_slot() -> Dictionary:
	var root: Control = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.clip_contents = true
	add_child(root)
	var bg: TextureRect = SceneBackdropScript.new()
	bg.call("param", "base_color", DARK)
	root.add_child(bg)
	var title: Label = Kit.label("", 34.0, PAPER, Kit.font_menu())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)
	return {"root": root, "bg": bg, "title": title, "particles": null, "scene": -1}


func _build_final() -> void:
	_final = Control.new()
	_final.name = "FinalScene"
	_final.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_final.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final.clip_contents = true
	_final.visible = false
	add_child(_final)
	_final_image["tbg1"] = _picture(_final)
	for s: Array in STREAKS:
		var st: TextureRect = _gradient_strip(Color("#DCEBFF"))
		st.modulate.a = float(s[4])
		st.rotation = -0.052
		_final.add_child(st)
		_streak_nodes.append(st)
	_plane = Control.new()
	_plane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final.add_child(_plane)
	_final_image["tpl1"] = _picture(_plane)
	_flame = _picture(_plane)
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_flame.material = add_mat
	_final_image["tfl1"] = _flame
	_final_image["tfg1"] = _picture(_final)
	var p: Control = AmbientParticlesScript.new(0)
	p.name = "Particles"
	_final.add_child(p)
	var shade: TextureRect = TextureRect.new()
	shade.name = "Shade"
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	g.colors = PackedColorArray([Color(DARK, 0.0), Color(DARK, 0.9), Color(DARK, 0.95)])
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.width = 4
	gt.height = 256
	gt.fill_to = Vector2(0.0, 1.0)
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final.add_child(shade)
	var t: TextureRect = BrandMarkScript.picture("logo_letter_1", 350.0)
	t.name = "FinalTitle"
	_final.add_child(t)
	var e: Label = Kit.label("Toque para entrar", 23.0, Color("#FFC867"), Kit.font_menu())
	e.name = "FinalEnter"
	e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_final.add_child(e)


func _picture(parent: Control) -> TextureRect:
	var r: TextureRect = TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _gradient_strip(color: Color) -> TextureRect:
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(color, 0.0), color, Color(color, 0.0)])
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.width = 128
	gt.height = 4
	var r: TextureRect = TextureRect.new()
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _layout() -> void:
	if _bar_back == null or size.y < 100.0:
		return
	var h: float = size.y / Kit.U
	var w: float = size.x / Kit.U
	# A cena tem 390 x 844 e sempre cobre a tela; o que sobra é cortado.
	var k: float = maxf(h / 844.0, w / 390.0) if w > 391.0 or h > 844.0 else 1.0
	_view = Rect2((w - 390.0 * k) * 0.5, (h - 844.0 * k) * 0.42, 390.0 * k, 844.0 * k)
	for s: Dictionary in _slots:
		var bg: TextureRect = s["bg"] as TextureRect
		Kit.place(bg, 0.0, 0.0, w, h)
		bg.call("fades", DARK, -2.0, -1.0, h - 260.0, h, 0.85)
		Kit.place(s["title"] as Control, 0.0, h - 132.0, w, 44.0)
	for key: String in _final_image:
		var on_plane: bool = key == "tpl1" or key == "tfl1"
		var at: Vector2 = Vector2.ZERO if on_plane else _view.position
		Kit.place(_final_image[key] as Control, at.x, at.y, _view.size.x, _view.size.y)
	Kit.place(_plane, _view.position.x, _view.position.y, _view.size.x, _view.size.y)
	var k2: float = _view.size.y / 844.0
	_plane.pivot_offset = VANISH * k2 * Kit.U
	_flame.pivot_offset = FLAME_AT * k2 * Kit.U
	(_final.get_node("Particles") as Control).call("set_area", Rect2(Vector2.ZERO, size))
	Kit.place(_final.get_node("Shade") as Control, 0.0, h - 330.0, w, 330.0)
	Kit.place(_final.get_node("FinalTitle") as Control, (w - 350.0) * 0.5, h - 222.0, 350.0, 94.0)
	Kit.place(_final.get_node("FinalEnter") as Control, 0.0, h - 112.0, w, 40.0)
	Kit.place(_bar_back, 60.0, h - 62.0, w - 120.0, 3.0)
	_bar_fill.position = _bar_back.position
	Kit.place(_skip, 0.0, h - 46.0, w, 24.0)


# --- Carga em segundo plano: uma cena à frente, nunca todas na memória -----------------

func _request(scene_name: String) -> void:
	var path: String = DIR + scene_name + ".webp"
	if not _requested.has(path) and ResourceLoader.exists(path):
		ResourceLoader.load_threaded_request(path)
		_requested[path] = true


func _take(scene_name: String) -> Texture2D:
	var path: String = DIR + scene_name + ".webp"
	if not _requested.has(path):
		return load(path) as Texture2D
	_requested.erase(path)
	return ResourceLoader.load_threaded_get(path) as Texture2D


func _show_in_slot(slot: int, scene_index: int) -> void:
	var s: Dictionary = _slots[slot]
	var kind: int = scene_index % 3
	s["scene"] = scene_index
	(s["bg"] as TextureRect).texture = _take(SCENES[scene_index])
	(s["bg"] as TextureRect).call("glow", AmbientParticlesScript.COLORS[kind], Rect2(45.0, 60.0, 300.0, 560.0), float(scene_index) * STEP, 260.0, 0.22)
	(s["title"] as Label).text = str(Kit.ERA_TITLES[kind + 1])
	if s["particles"] != null:
		(s["particles"] as Node).queue_free()
	var p: Control = AmbientParticlesScript.new(kind)
	(s["root"] as Control).add_child(p)
	(s["root"] as Control).move_child(p, 1)
	p.call("set_area", Rect2(Vector2.ZERO, size))
	s["particles"] = p
	(s["root"] as Control).move_to_front()
	for front: Control in [_final, _bar_back, _bar_fill, _sweep, _skip]:
		front.move_to_front()


func _process(delta: float) -> void:
	if _done:
		return
	# Um engasgo de carga não pode comer as cenas.
	advance(_paced(delta))


## Avança o relógio da abertura; separado do _process para os testes.
func advance(delta: float) -> void:
	_clock += delta
	var want: int = mini(int(_clock / STEP), SCENES.size())
	while _index < want:
		_index += 1
		if _index < SCENES.size():
			_show_in_slot(_index % 2, _index)
			if _index + 1 < SCENES.size():
				_request(SCENES[_index + 1])
			else:
				for key: String in FINAL_LAYERS:
					_request(key)
		else:
			_enter_final()
	_apply_time()


func _enter_final() -> void:
	_in_final = true
	for key: String in FINAL_LAYERS:
		(_final_image[key] as TextureRect).texture = _take(key)
	_final.visible = true
	_skip.visible = false
	_sync_wait()


func _sync_wait() -> void:
	if _final == null or not _in_final:
		return
	(_final.get_node("FinalEnter") as Control).visible = game_ready
	_bar_back.visible = not game_ready
	_bar_fill.visible = not game_ready


func show_problem(text: String) -> void:
	if not _in_final:
		_skip_to_final()
	var l: Label = _final.get_node("FinalEnter") as Label
	l.text = text
	l.add_theme_font_size_override("font_size", Kit.px(15.0))
	l.visible = true
	_bar_back.visible = false
	_bar_fill.visible = false


func _skip_to_final() -> void:
	while _index < SCENES.size():
		advance(STEP * 0.5)
	# Pula a troca de cena, mas o avião ainda chega.
	advance(WIPE)
	if _sound != null and _sound.playing:
		_sound.seek(_clock)


func _apply_time() -> void:
	var into: float = _clock - float(_index) * STEP
	var wipe: float = clampf(into / WIPE, 0.0, 1.0) if _index > 0 else 1.0
	var h: float = size.y / Kit.U
	var w: float = size.x / Kit.U
	var zoom: float = 1.0 + 0.07 * clampf(_clock / (float(SCENES.size()) * STEP), 0.0, 1.0)
	for s: Dictionary in _slots:
		var idx: int = int(s["scene"])
		var root: Control = s["root"] as Control
		var active: bool = idx == _index or (idx == _index - 1 and wipe < 1.0)
		root.visible = active
		if not active:
			continue
		var anchor: Vector2 = _view.position + _view.size * Vector2(0.5, 0.4)
		(s["bg"] as TextureRect).call("place_image", Rect2(anchor + (_view.position - anchor) * zoom, _view.size * zoom))
		_clip(root, idx, wipe if idx == _index else 1.0, w, h)
	if _in_final:
		_clip(_final, 9, wipe, w, h)
		if wipe >= 1.0 and (_slots[0]["root"] as Control).visible:
			for s2: Dictionary in _slots:
				(s2["root"] as Control).visible = false
		_animate_final(into)
	var sweeping: bool = wipe < 1.0 and _index % 3 != 0
	_sweep.visible = sweeping
	if sweeping:
		Kit.place(_sweep, wipe * w - 30.0, 0.0, 60.0, h)
	var filled: float = load_ratio if _in_final else clampf(_clock / (float(SCENES.size()) * STEP), 0.0, 1.0)
	_bar_fill.size = Vector2(_bar_back.size.x * filled, _bar_back.size.y)


## Dentro do mesmo veículo a troca corre para o lado; ao mudar de veículo, sobe.
func _clip(root: Control, idx: int, wipe: float, w: float, h: float) -> void:
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	if idx % 3 != 0:
		Kit.place(root, 0.0, 0.0, w * wipe, h)
	else:
		Kit.place(root, 0.0, h * (1.0 - wipe), w, h * wipe)
		var shift: Vector2 = Vector2(0.0, -h * (1.0 - wipe)) * Kit.U
		for c: Node in root.get_children():
			if c is Control:
				if not c.has_meta("home"):
					c.set_meta("home", (c as Control).position)
				(c as Control).position = (c.get_meta("home") as Vector2) + shift
		if wipe >= 1.0:
			for c2: Node in root.get_children():
				if c2.has_meta("home"):
					c2.remove_meta("home")


func _animate_final(into: float) -> void:
	var fly: float = clampf((into - 0.25) / 1.5, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - fly, 3.2)
	var sc: float = lerpf(0.12, 1.0, eased) + clampf(into - 1.75, 0.0, 12.0) * 0.008
	_plane.scale = Vector2.ONE * sc
	_flame.modulate.a = 0.86 + 0.14 * sin(_clock * 37.0)
	_flame.scale = Vector2(1.0 + 0.04 * sin(_clock * 29.0), 1.0)
	for i: int in range(_streak_nodes.size()):
		var s: Array = STREAKS[i]
		var t: float = fmod(_clock + float(s[3]), float(s[2])) / float(s[2])
		var n: TextureRect = _streak_nodes[i]
		n.size = Vector2(float(s[1]), 1.5) * Kit.U
		n.position = (_view.position + Vector2(40.0 + float(i) * 60.0 + lerpf(420.0, -560.0, t), float(s[0]))) * Kit.U


func is_in_final() -> bool:
	return _in_final


func finish() -> void:
	if _done:
		return
	_done = true
	for path: String in _requested:
		ResourceLoader.load_threaded_get(path)
	_requested.clear()
	finished.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if game_ready:
			finish()
		elif not _in_final:
			_skip_to_final()
