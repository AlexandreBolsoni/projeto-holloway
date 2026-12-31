class_name NuclearEndingSequence
extends Control
## Fim nuclear do modo História: lançamentos sobre o mapa-múndi, tela branca, silêncio e créditos.
## Tudo é desenhado em 2D sobre a textura do mapa. O clarão é um único esmaecer lento (sem piscar).

signal finished()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const AboutLicensesModalScript = preload("res://scenes/ui/about_licenses_modal.gd")
const BrandMarkScript = preload("res://scenes/ui/kit/brand_mark.gd")
const EraKitScript = preload("res://scenes/ui/kit/era_kit.gd")

const MAP_PATH: String = "res://assets/map/world_base_neutral.png"
const ANCHORS_PATH: String = "res://assets/map/free_mode_anchors.json"
const DEVELOPER_NAME: String = "Alexandre Hackbardt Bolsoni"

const LAUNCH_START: float = 2.6
const LAUNCH_WINDOW: float = 5.2
const FLIGHT_TIME: float = 2.4
const WHITE_START: float = 9.6
const WHITE_FULL: float = 11.4
const BLACK_FULL: float = 13.6
const SILENCE_END: float = 18.0
const CREDITS_SPEED: float = 96.0
const ARC_STEPS: int = 22
const MISSILE_COUNT: int = 64

## O primeiro disparo sai do mar aberto: nenhum país real é apontado como culpado.
const FIRST_LAUNCH_UV: Vector2 = Vector2(0.43, 0.38)
const NIGHT: Color = Color("#07080B")
const EMBER: Color = Color("#FFB45C")
const INK: Color = Color("#F3EFE6")
const MUTED: Color = Color("#A9A79F")

var elapsed: float = 0.0
var _playing: bool = false
var _map_tex: Texture2D
var _points: Array[Vector2] = []
var _missiles: Array[Dictionary] = []
var _caption: Label
var _credits: VBoxContainer
var _credits_y: float = 0.0
var _skip_btn: Button
var _footer: ColorRect
var _menu_btn: Button
var _audio_mgr: RefCounted


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	visible = false
	set_process(false)

	_caption = _make_label("", 44, INK)
	_caption.name = "NuclearCaption"
	add_child(_caption)

	_credits = VBoxContainer.new()
	_credits.name = "CreditsRoll"
	_credits.add_theme_constant_override("separation", 10)
	_credits.visible = false
	add_child(_credits)

	# Rodapé liso para o rolo passar por trás do botão sem encavalar
	_footer = ColorRect.new()
	_footer.color = NIGHT
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.visible = false
	add_child(_footer)

	var kit: RefCounted = EraKitScript.new(1)
	_skip_btn = kit.link("SkipSequenceBtn", "Pular", skip, MUTED)
	add_child(_skip_btn)
	_menu_btn = Button.new()
	add_child(_menu_btn)


func play(record: Dictionary, era: int, audio_mgr: RefCounted = null) -> void:
	_audio_mgr = audio_mgr
	elapsed = 0.0
	_map_tex = ResourceCacheScript.get_texture(MAP_PATH)
	_build_missiles()
	_build_credits(record, era)
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	if disp_f != null:
		_caption.add_theme_font_override("font", disp_f)
	_menu_btn.name = "OldMenuBtn"
	_menu_btn.queue_free()
	_menu_btn = EraKitScript.new(clampi(era, 1, 3)).main_btn("CreditsReturnToMenuBtn", "Voltar ao menu", finish)
	_menu_btn.custom_minimum_size.x = 520.0
	add_child(_menu_btn)
	_credits.visible = false
	_menu_btn.visible = false
	_skip_btn.visible = true
	visible = true
	_playing = true
	set_process(true)
	_layout()
	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "crisis_alert")


## Primeiro toque leva aos créditos; durante os créditos, leva ao fim deles.
func skip() -> void:
	if elapsed < SILENCE_END:
		elapsed = SILENCE_END
	else:
		_credits_y = _credits_end_y()
	_layout()
	queue_redraw()


func finish() -> void:
	if not _playing:
		return
	_playing = false
	set_process(false)
	visible = false
	_map_tex = null
	finished.emit()


func _process(delta: float) -> void:
	elapsed += minf(delta, 0.1)
	if elapsed >= SILENCE_END and _credits.visible:
		_credits_y = maxf(_credits_end_y(), _credits_y - CREDITS_SPEED * minf(delta, 0.1))
	_layout()
	queue_redraw()


func _layout() -> void:
	var in_credits: bool = elapsed >= SILENCE_END
	if in_credits and not _credits.visible:
		_credits.visible = true
		_credits.size = Vector2(size.x - 128.0, 0.0)
		_credits_y = size.y
	if in_credits:
		_credits.position = Vector2(64.0, _credits_y)
		_credits.size = Vector2(size.x - 128.0, _credits.get_combined_minimum_size().y)
		if _credits_y <= _credits_end_y() + 0.5:
			_menu_btn.visible = true
			_skip_btn.visible = false

	_caption.visible = not in_credits
	_caption.text = _caption_text()
	_caption.size = Vector2(size.x - 128.0, 0.0)
	_caption.position = Vector2(64.0, size.y * (0.76 if elapsed < WHITE_START else 0.46))
	_caption.modulate.a = _caption_alpha()

	var bottom: float = size.y - 56.0
	_footer.visible = in_credits
	_footer.size = Vector2(size.x, 260.0)
	_footer.position = Vector2(0.0, size.y - 260.0)
	_skip_btn.position = Vector2((size.x - _skip_btn.size.x) * 0.5, bottom - _skip_btn.size.y)
	_menu_btn.position = Vector2((size.x - _menu_btn.size.x) * 0.5, bottom - _menu_btn.size.y - 40.0)


## Os créditos param com a última linha no meio da tela, acima do botão.
func _credits_end_y() -> float:
	return size.y * 0.58 - _credits.get_combined_minimum_size().y


func _caption_text() -> String:
	if elapsed < LAUNCH_START:
		return "Uma potência lançou."
	if elapsed < WHITE_START:
		return "Todas responderam."
	return "Não sobrou ninguém para contar esta história."


func _caption_alpha() -> float:
	if elapsed < LAUNCH_START:
		return smoothstep(0.3, 1.0, elapsed)
	if elapsed < WHITE_START:
		return smoothstep(LAUNCH_START, LAUNCH_START + 0.8, elapsed)
	return smoothstep(BLACK_FULL, BLACK_FULL + 0.8, elapsed) * (1.0 - smoothstep(SILENCE_END - 0.8, SILENCE_END, elapsed))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	if elapsed < BLACK_FULL and _map_tex != null:
		_draw_world()
	var white: float = smoothstep(WHITE_START, WHITE_FULL, elapsed)
	if white > 0.0:
		var fade: float = smoothstep(WHITE_FULL, BLACK_FULL, elapsed)
		var flash: Color = Color("#FFF4E0").lerp(NIGHT, fade)
		flash.a = white
		draw_rect(Rect2(Vector2.ZERO, size), flash)


func _draw_world() -> void:
	# O mapa deriva devagar para a direita e cobre a altura central da tela
	var map_h: float = size.y * 0.56
	var map_w: float = map_h * 2.0
	var drift: float = smoothstep(0.0, WHITE_START, elapsed)
	var origin: Vector2 = Vector2(lerpf(-map_w * 0.06, -(map_w - size.x) * 0.98, drift), size.y * 0.12)
	draw_texture_rect(_map_tex, Rect2(origin, Vector2(map_w, map_h)), false, Color(0.46, 0.48, 0.54))
	var scale_v: Vector2 = Vector2(map_w, map_h)

	for m: Dictionary in _missiles:
		var t: float = (elapsed - float(m["start"])) / FLIGHT_TIME
		if t <= 0.0:
			continue
		var a: Vector2 = origin + (m["from"] as Vector2) * scale_v
		var b: Vector2 = origin + (m["to"] as Vector2) * scale_v
		var lift: float = a.distance_to(b) * 0.28 + 24.0
		var head: float = clampf(t, 0.0, 1.0)
		var tail: float = clampf(t - 0.55, 0.0, 1.0)
		if tail < head:
			var pts: PackedVector2Array = PackedVector2Array()
			for s: int in range(ARC_STEPS + 1):
				var u: float = lerpf(tail, head, float(s) / float(ARC_STEPS))
				pts.append(a.lerp(b, u) - Vector2(0.0, sin(u * PI) * lift))
			draw_polyline(pts, Color(INK, 0.55), 2.5, true)
			if t < 1.0:
				draw_circle(pts[pts.size() - 1], 5.0, INK)
		if t >= 1.0:
			var age: float = (t - 1.0) * FLIGHT_TIME
			var grow: float = 1.0 - exp(-age * 1.6)
			draw_circle(b, 74.0 * grow, Color(EMBER, 0.16))
			draw_circle(b, 44.0 * grow, Color(EMBER, 0.30))
			draw_circle(b, 17.0 * grow, Color("#FFF0D2"))
			draw_arc(b, 74.0 * grow + age * 16.0, 0.0, TAU, 40, Color(INK, 0.30 * exp(-age * 1.2)), 2.0, true)


func _build_missiles() -> void:
	_points.clear()
	_missiles.clear()
	var f: FileAccess = FileAccess.open(ANCHORS_PATH, FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			var cs: Dictionary = (parsed as Dictionary).get("countries", {}) as Dictionary
			var ids: Array = cs.keys()
			ids.sort()
			for id_v: Variant in ids:
				var uv: Dictionary = (cs[id_v] as Dictionary).get("uv", {}) as Dictionary
				_points.append(Vector2(float(uv.get("x", 0.5)), float(uv.get("y", 0.5))))
	if _points.size() < 2:
		return
	var n: int = _points.size()
	for i: int in range(MISSILE_COUNT):
		var from_i: int = (i * 7 + 1) % n
		# Os primeiros alvos percorrem todos os países: ninguém fica de fora
		var to_i: int = (i * 11 + 5) % n
		if from_i == to_i:
			from_i = (from_i + 3) % n
		# Começa com um lançamento isolado e acelera
		var p: float = float(i) / float(MISSILE_COUNT - 1)
		_missiles.append({
			"from": FIRST_LAUNCH_UV if i == 0 else _points[from_i],
			"to": _points[to_i],
			"start": 1.2 if i == 0 else LAUNCH_START + sqrt(p) * LAUNCH_WINDOW * 0.86
		})


func get_target_count() -> int:
	var seen: Dictionary = {}
	for m: Dictionary in _missiles:
		seen[m["to"]] = true
	return seen.size()


func _build_credits(record: Dictionary, era: int) -> void:
	for ch: Node in _credits.get_children():
		_credits.remove_child(ch)
		ch.queue_free()
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var logo: TextureRect = BrandMarkScript.picture("logo_flat", 220.0)
	logo.name = "CreditsLogo"
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_credits.add_child(logo)
	_add_credit("%s, de 1938 a %s" % [str(record.get("country_name", "")), str(record.get("ended_at_date", ""))], 32, MUTED, null, 40)
	_add_credit("%d turnos no comando" % int(record.get("total_turns", 0)), 32, MUTED, null, 0)

	_add_credit("Criado e desenvolvido por", 28, MUTED, null, 150)
	_add_credit(DEVELOPER_NAME, 50, INK, disp_f, 0)

	_add_credit("Feito com", 28, MUTED, null, 150)
	for lic_v: Variant in AboutLicensesModalScript.OPEN_SOURCE_LICENSES:
		var lic: Dictionary = lic_v as Dictionary
		_add_credit(str(lic.get("name", "")), 38, INK, disp_f, 26)
		_add_credit(str(lic.get("license", "")), 26, MUTED, null, 0)

	_add_credit("Esta é uma obra de ficção. Países, governos e guerras seguem uma história alternativa.", 28, MUTED, null, 150)
	_add_credit("Obrigado por jogar.", 44, INK, disp_f, 150)
	_add_credit("A história pode ser outra.", 32, MUTED, null, 0)


func _add_credit(text: String, font_size: int, col: Color, font: Font, gap_above: int) -> void:
	if gap_above > 0:
		var gap: Control = Control.new()
		gap.custom_minimum_size = Vector2(0, gap_above)
		_credits.add_child(gap)
	var l: Label = _make_label(text, font_size, col)
	if font != null:
		l.add_theme_font_override("font", font)
	_credits.add_child(l)


func _make_label(text: String, font_size: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l
