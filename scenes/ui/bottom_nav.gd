class_name BottomNav
extends PanelContainer
## Barra de baixo: duas abas de cada lado e o botão do tempo no meio.
## O anel mostra as semanas do trimestre; a bolha troca a velocidade e some quando o tempo para.

signal tab_selected(tab_id: String)
signal next_turn_pressed()
signal pause_toggled()
signal time_speed_toggled()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const WeeklyClockSystemScript = preload("res://core/weekly_clock_system.gd")
const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const EraKitScript = preload("res://scenes/ui/kit/era_kit.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const TABS: Array = [
	{"id": "map", "label": "Mapa", "icon": "mapa"},
	{"id": "country", "label": "País", "icon": "pais"},
	{"id": "cabinet", "label": "Gabinete", "icon": "gabinete"},
	{"id": "workshop", "label": "Oficina", "icon": "oficina"}
]
const BAR_H: float = 76.0
const RING: float = 62.0
const BUBBLE: float = 44.0

var tab_prefix: String = "NavTab_"
var tabs: Array = TABS

var _root: VBoxContainer
var _bar: Control
var _event_box: MarginContainer
var _next_turn_btn: Button
var _pause_btn: Button
var _speed_btn: Button
var _week_lbl: Label
var _buttons: Dictionary = {}
var _icons: Dictionary = {}
var _labels: Dictionary = {}
var _active_tab: String = "map"
var _current_era: int = 1
var _kit: RefCounted
var _audio_mgr: RefCounted
var _is_paused: bool = true
var _active_speed: int = 1
var _ring_target: float = 0.0
var _ring_value: float = 0.0
var _bottom_inset: int = 0
var _held: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_root = VBoxContainer.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_theme_constant_override("separation", 0)
	add_child(_root)

	_event_box = MarginContainer.new()
	_event_box.visible = false
	for side: String in ["margin_left", "margin_right"]:
		_event_box.add_theme_constant_override(side, Kit.px(20.0))
	_event_box.add_theme_constant_override("margin_top", Kit.px(10.0))
	_event_box.add_theme_constant_override("margin_bottom", Kit.px(20.0))
	_root.add_child(_event_box)
	_next_turn_btn = Button.new()
	_next_turn_btn.name = "NextTurnSealButton"
	_next_turn_btn.text = "Passar o turno"
	_next_turn_btn.add_theme_font_size_override("font_size", Kit.px(20.0))
	_event_box.add_child(_next_turn_btn)

	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.custom_minimum_size = Vector2(0.0, BAR_H * Kit.U)
	_root.add_child(_bar)
	_bar.draw.connect(_draw_ring)
	_bar.resized.connect(_layout_bar)

	for t_var: Variant in tabs:
		var t: Dictionary = t_var as Dictionary
		var tid: String = str(t["id"])
		var btn: Button = Kit.tap_area(tab_prefix + tid, str(t["label"]))
		btn.pressed.connect(func() -> void: _select(tid))
		UIFxScript.bind_button(btn, null, "click", false)
		_bar.add_child(btn)
		var col: VBoxContainer = VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", Kit.px(3.0))
		btn.add_child(col)
		var ic: TextureRect = Kit.icon(str(t["icon"]), 24.0, Color.WHITE)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(ic)
		var lbl: Label = Kit.label(str(t["label"]), 13.0, Color.WHITE)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(lbl)
		_buttons[tid] = btn
		_icons[tid] = ic
		_labels[tid] = lbl

	_pause_btn = Kit.tap_area("PauseToggleButton", "Pausar ou continuar o tempo")
	_pause_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_btn.add_theme_constant_override("icon_max_width", Kit.px(22.0))
	_pause_btn.pressed.connect(func() -> void: pause_toggled.emit())
	_bar.add_child(_pause_btn)

	_week_lbl = Kit.label("", 11.0, Color.WHITE)
	_week_lbl.name = "WeekReadoutLabel"
	_week_lbl.visible = false
	_bar.add_child(_week_lbl)

	_speed_btn = Kit.tap_area("TimeSpeedButton", "Trocar a velocidade: 1x, 5x ou 10x")
	_speed_btn.flat = false
	_speed_btn.text = "1x"
	_speed_btn.pressed.connect(func() -> void: time_speed_toggled.emit())
	_bar.add_child(_speed_btn)

	_apply_era(1)
	set_time_state(true, 1, 1, 1)
	apply_safe_area_inset()
	set_active_tab("map")


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr
	for b: Variant in _buttons.values():
		(b as Button).set_meta("_uifx_audio", null)


func apply_safe_area_inset() -> void:
	if _bar == null:
		return
	_bottom_inset = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(HollowayThemeScript.get_viewport_height_for(self))))
	_bar.custom_minimum_size = Vector2(0.0, BAR_H * Kit.U + float(_bottom_inset))
	_layout_bar()


func _layout_bar() -> void:
	var w: float = _bar.size.x
	if w < 100.0:
		return
	var h: float = BAR_H * Kit.U
	var mid: float = (RING + 22.0) * Kit.U
	var side_w: float = (w - mid) * 0.5 / 2.0
	var idx: int = 0
	for t_var: Variant in tabs:
		var b: Button = _buttons[str((t_var as Dictionary)["id"])] as Button
		var x: float = side_w * float(idx) if idx < 2 else (w + mid) * 0.5 + side_w * float(idx - 2)
		b.position = Vector2(x, 0.0)
		b.size = Vector2(side_w, h)
		idx += 1
	var c: Vector2 = _ring_center()
	_pause_btn.size = Vector2.ONE * RING * Kit.U
	_pause_btn.position = c - _pause_btn.size * 0.5
	_speed_btn.size = Vector2.ONE * BUBBLE * Kit.U
	_speed_btn.position = c + Vector2(34.0, -42.0) * Kit.U - _speed_btn.size * 0.5
	_speed_btn.pivot_offset = _speed_btn.size * 0.5
	_bar.queue_redraw()


func _ring_center() -> Vector2:
	return Vector2(_bar.size.x * 0.5, BAR_H * Kit.U * 0.52)


## Com um painel por cima do mapa o tempo espera, então a bolha some até ele fechar.
func set_held(held: bool) -> void:
	_held = held
	_speed_btn.visible = not _is_paused and not _held


func _draw_ring() -> void:
	if _kit == null:
		return
	var c: Vector2 = _ring_center()
	var w: float = 3.0 * Kit.U
	var r: float = (RING * Kit.U - w) * 0.5
	_bar.draw_arc(c, r, 0.0, TAU, 72, _kit.track, w, true)
	if _ring_value > 0.002:
		_bar.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * _ring_value, 72, _kit.accent, w, true)


func _process(delta: float) -> void:
	if absf(_ring_value - _ring_target) < 0.001 or not is_visible_in_tree():
		return
	if _ring_target < _ring_value:
		_ring_value = _ring_target
	else:
		_ring_value = move_toward(_ring_value, _ring_target, delta * maxf(0.08, (_ring_target - _ring_value) * 3.0))
	_bar.queue_redraw()


# --- Tempo ---------------------------------------------------------------------------

func is_clock_paused() -> bool:
	return _is_paused


func set_time_state(is_paused: bool, active_speed: int, week_num: int, era: int = -1) -> void:
	if era >= 1 and era != _current_era:
		_apply_era(era)
	var was_paused: bool = _is_paused
	_is_paused = is_paused
	_active_speed = active_speed if active_speed in [1, 5, 10] else 1
	_ring_target = float(clampi(week_num, 1, 12)) / 12.0
	_pause_btn.icon = Kit.ResourceCacheScript.get_texture(Kit.ICON_DIR + ("correr" if is_paused else "pausa") + ".svg")
	_speed_btn.text = WeeklyClockSystemScript.get_speed_short_label(_active_speed)
	_speed_btn.visible = not is_paused and not _held
	_week_lbl.text = "Semana %d de 12" % clampi(week_num, 1, 12)
	if was_paused and not is_paused and UIFxScript.animations_enabled and DisplayServer.get_name() != "headless":
		_speed_btn.scale = Vector2.ONE * 0.15
		var tw: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_speed_btn, "scale", Vector2.ONE, 0.32)
	if DisplayServer.get_name() == "headless":
		_ring_value = _ring_target
	_bar.queue_redraw()


# --- Abas e avisos do turno -------------------------------------------------------------

func _select(tab_id: String) -> void:
	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "click")
	set_active_tab(tab_id)
	tab_selected.emit(tab_id)


func set_active_tab(tab_id: String) -> void:
	_active_tab = tab_id
	for tid: String in _buttons:
		var col: Color = _kit.accent if tid == _active_tab else _kit.muted
		(_icons[tid] as TextureRect).modulate = col
		(_labels[tid] as Label).add_theme_color_override("font_color", col)
		(_labels[tid] as Label).add_theme_font_override("font", _kit.bold if tid == _active_tab else HollowayThemeScript.get_font_regular())
	_apply_chrome()


func _apply_era(era: int) -> void:
	_current_era = clampi(era, 1, 3)
	_kit = EraKitScript.new(_current_era, _audio_mgr)
	for c: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		_pause_btn.add_theme_color_override(c, _kit.ink)
	var disc: StyleBoxFlat = Kit.flat_box(_kit.accent, 99.0)
	for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
		_speed_btn.add_theme_stylebox_override(st, disc)
	for c2: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_speed_btn.add_theme_color_override(c2, _kit.base)
	_speed_btn.add_theme_font_override("font", _kit.font)
	_speed_btn.add_theme_font_size_override("font_size", Kit.px(17.0))
	_week_lbl.add_theme_color_override("font_color", _kit.muted)
	set_active_tab(_active_tab)


## No mapa a barra continua a gaveta; nas outras telas um fio separa os dois.
func _apply_chrome() -> void:
	var sb: StyleBoxFlat = Kit.flat_box(_kit.base)
	if _active_tab != "map":
		sb.border_width_top = 3
		sb.border_color = _kit.line
	add_theme_stylebox_override("panel", sb)


## Botão largo que só aparece quando o turno pede uma decisão: crise, eleição, nova fase ou final.
func set_turn_button_state(
	era_ready: bool,
	unresolved_crises: int,
	current_era: int = 1,
	victory_completed: bool = false,
	phase_index: int = 1,
	pending_election: bool = false
) -> void:
	_apply_era(current_era)
	apply_safe_area_inset()
	set_active_tab(_active_tab)
	var text: String = ""
	if victory_completed:
		text = "Ver o final"
	elif era_ready:
		text = "Seguir para a próxima fase"
		match phase_index:
			1:
				text = "Começar a paz"
			2:
				text = "Entrar na Guerra Fria"
			3:
				text = "Começar a paz dos chips"
			4:
				text = "Entrar na Guerra Tecnológica"
	elif pending_election:
		text = "Abrir as urnas"
	elif unresolved_crises > 0:
		text = "Resolver a crise" if unresolved_crises == 1 else "Resolver %d crises" % unresolved_crises
	set_event_action(text)


func set_event_action(text: String) -> void:
	_event_box.visible = not text.is_empty()
	var old: Button = _next_turn_btn
	_next_turn_btn = _kit.main_btn("NextTurnSealButton", text if not text.is_empty() else "Passar o turno", func() -> void: next_turn_pressed.emit(), 20.0, 52.0)
	_event_box.remove_child(old)
	old.queue_free()
	_event_box.add_child(_next_turn_btn)
