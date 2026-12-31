class_name TitleScreenView
extends Control
## Menus de entrada: principal, Modo História e Modo Livre.
## O fundo de cada modo é o país da partida salva, em relevo; o enquadramento se ajusta à altura do aparelho.

signal continue_career_requested()
signal new_career_requested()
signal free_mode_requested()
signal continue_free_mode_requested()
signal weekly_challenge_requested()
signal legacy_hall_requested()
signal saves_requested()
signal settings_requested()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")
const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const BrandMarkScript = preload("res://scenes/ui/kit/brand_mark.gd")
const SceneBackdropScript = preload("res://scenes/ui/kit/scene_backdrop.gd")
const AmbientParticlesScript = preload("res://scenes/ui/kit/ambient_particles.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const LegacyProfileManagerScript = preload("res://core/legacy_profile_manager.gd")

const APP_VERSION_LABEL: String = "v1.2.1"
const DEVELOPER_CREDITS: String = "Desenvolvido por Alexandre Hackbardt Bolsoni"

const PAGE_MAIN: String = "main"
const PAGE_STORY: String = "story"
const PAGE_FREE: String = "free"

const BOOT_DIR: String = "res://assets/menu/boot/"
const MINI_DIR: String = "res://assets/menu/mini/"
const MAP_DIR: String = "res://assets/menu/map/"
const DEFAULT_COUNTRY: String = "bra"

const STORY_BG: Color = Color("#140B03")
const STORY_MUTED: Color = Color("#C9C3B0")
const STORY_ACCENT: Color = Color("#DDB04E")
const STORY_INK: Color = Color("#1F1D17")
const FREE_BG: Color = Color("#10211F")
const FREE_TEXT: Color = Color("#EDF1EA")
const FREE_MUTED: Color = Color("#A6B8B1")
const FREE_ACCENT: Color = Color("#F0924A")
const FREE_INK: Color = Color("#14201E")
const EXTRA_BG: Color = Color("#0C1A2B")
const EXTRA_TEXT: Color = Color("#F1F7FB")
const EXTRA_MUTED: Color = Color("#A3B6CC")
const EXTRA_ACCENT: Color = Color("#55D3EA")

## Onde o país aparece dentro da imagem de 390 x 844, vindo do enquadramento automático.
const MAP_BOX_TOP: float = 80.0
const MAP_BOX_BOTTOM: float = 452.0

var page: String = PAGE_MAIN
var _low_power_mode: bool = false
var _audio_mgr: RefCounted
var _story_summary: Dictionary = {}
var _free_summary: Dictionary = {}
var _legacy_counts: Vector2i = Vector2i.ZERO

var _pages: Dictionary = {}
var _story: Dictionary = {}
var _free: Dictionary = {}
var _main_story_bg: TextureRect
var _main_free_bg: TextureRect
var _main_extra_bg: TextureRect
var _main_story_tap: Button
var _main_free_tap: Button
var _main_story_text: Control
var _main_free_text: Control
var _main_title: TextureRect
var _main_shelf: HBoxContainer
var _main_particles: Array[Control] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var base: ColorRect = ColorRect.new()
	base.color = Color("#0B0C0E")
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	_build_main_page()
	_story = _build_mode_page(PAGE_STORY)
	_free = _build_mode_page(PAGE_FREE)
	resized.connect(_layout_pages)
	visibility_changed.connect(_sync_scenes)
	show_page(PAGE_MAIN)
	_layout_pages()


# --- Navegação entre os três menus -------------------------------------------------

func show_page(page_id: String) -> void:
	page = page_id if _pages.has(page_id) else PAGE_MAIN
	for key: String in _pages:
		(_pages[key] as Control).visible = (key == page)
	_sync_scenes()
	sync_music()
	UIFxScript.animate_tab_enter(_pages[page] as Control)


## O menu do Modo Livre já toca a música dele; os outros usam a de 1938.
func sync_music() -> void:
	if _audio_mgr == null or not visible:
		return
	if page == PAGE_FREE:
		_audio_mgr.call("set_free_music")
	else:
		_audio_mgr.call("set_era_music", 1)


## Volta um nível. Devolve false quando já está no menu principal.
func handle_back() -> bool:
	if page == PAGE_MAIN:
		return false
	show_page(PAGE_MAIN)
	return true


func set_low_power_mode(enabled: bool) -> void:
	_low_power_mode = enabled
	_sync_scenes()


## Só a página visível mantém as imagens na memória.
func _sync_scenes() -> void:
	if _main_story_bg == null or _story.is_empty() or _free.is_empty():
		return
	var shown: bool = is_visible_in_tree()
	var on_main: bool = shown and page == PAGE_MAIN
	_set_scene(_main_story_bg, BOOT_DIR + "mtank1.webp", on_main)
	_set_scene(_main_free_bg, BOOT_DIR + "mheli2.webp", on_main)
	_set_scene(_main_extra_bg, BOOT_DIR + "msea3.webp", on_main)
	_set_scene(_story["bg"] as TextureRect, _story_scene_path(), shown and page == PAGE_STORY)
	_set_scene(_free["bg"] as TextureRect, _free_scene_path(), shown and page == PAGE_FREE)
	for p: Control in _main_particles:
		p.visible = not _low_power_mode
	(_story["particles"] as Control).visible = not _low_power_mode
	(_free["particles"] as Control).visible = not _low_power_mode


func _set_scene(bg: TextureRect, path: String, active: bool) -> void:
	if active:
		bg.call("set_image", path)
	else:
		bg.call("release")


func _story_scene_path() -> String:
	var cid: String = str(_story_summary.get("country_id", DEFAULT_COUNTRY))
	var path: String = "%shistoria_%s.webp" % [MAP_DIR, cid]
	return path if ResourceLoader.exists(path) else "%shistoria_%s.webp" % [MAP_DIR, DEFAULT_COUNTRY]


func _free_scene_path() -> String:
	if bool(_free_summary.get("exists", false)):
		var path: String = "%slivre_%s.webp" % [MAP_DIR, str(_free_summary.get("country_id", ""))]
		if ResourceLoader.exists(path):
			return path
	return BOOT_DIR + "heli2.webp"


# --- Construção ---------------------------------------------------------------------

func _new_page(page_id: String, node_name: String) -> Control:
	var c: Control = Control.new()
	c.name = node_name
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	_pages[page_id] = c
	return c


func _add_backdrop(parent: Control, color: Color) -> TextureRect:
	var bg: TextureRect = SceneBackdropScript.new()
	bg.call("param", "base_color", color)
	parent.add_child(bg)
	return bg


func _build_main_page() -> void:
	var root: Control = _new_page(PAGE_MAIN, "MainMenuPage")
	_main_story_bg = _add_backdrop(root, Color("#1A1005"))
	_main_particles.append(_add_particles(root, 0))
	_main_free_bg = _add_backdrop(root, Color("#07201B"))
	_main_particles.append(_add_particles(root, 1))
	_main_extra_bg = _add_backdrop(root, EXTRA_BG)
	_main_particles.append(_add_particles(root, 2))

	_main_title = BrandMarkScript.picture("logo_flat_wide", 142.0)
	_main_title.name = "TitleMainLogo"
	root.add_child(_main_title)

	_main_story_text = _make_door("Modo História", "Um país atravessando três eras", Color("#EFE6CC"), Color("#CFC5A8"), STORY_ACCENT)
	root.add_child(_main_story_text)
	_main_free_text = _make_door("Modo Livre", "40 países, sem data para acabar", FREE_TEXT, Color("#BCCBC5"), FREE_ACCENT)
	root.add_child(_main_free_text)

	_main_story_tap = Kit.tap_area("OpenStoryMenuButton", "Modo História")
	_main_story_tap.pressed.connect(func() -> void: show_page(PAGE_STORY))
	root.add_child(_main_story_tap)
	_main_free_tap = Kit.tap_area("OpenFreeMenuButton", "Modo Livre")
	_main_free_tap.pressed.connect(func() -> void: show_page(PAGE_FREE))
	root.add_child(_main_free_tap)

	_main_shelf = _make_shelf(root, "MainMenuShelf")
	_add_shelf_item(_main_shelf, "WeeklyChallengeButton", "Desafio", "da semana", MINI_DIR + "ship3.webp", EXTRA_TEXT, EXTRA_MUTED, EXTRA_ACCENT, func() -> void: weekly_challenge_requested.emit())
	_add_shelf_item(_main_shelf, "LegacyHallButton", "Sala de legado", "Finais e museu", "legado", EXTRA_TEXT, EXTRA_MUTED, EXTRA_ACCENT, func() -> void: legacy_hall_requested.emit())
	_add_shelf_item(_main_shelf, "OpenSettingsButton", "Configurações", "Som e imagem", "ajustes", EXTRA_TEXT, EXTRA_MUTED, EXTRA_ACCENT, func() -> void: settings_requested.emit())


func _make_door(title: String, detail: String, ink: Color, muted: Color, accent: Color) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", Kit.px(12.0))
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	col.add_child(Kit.label(title, 48.0, ink, Kit.font_menu()))
	col.add_child(Kit.label(detail, 16.0, muted))
	row.add_child(col)
	var ic: TextureRect = Kit.icon("seguir", 32.0, accent)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	return row


func _add_particles(parent: Control, kind: int) -> Control:
	var p: Control = AmbientParticlesScript.new(kind)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(p)
	return p


func _make_shelf(parent: Control, node_name: String) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.name = node_name
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 0)
	parent.add_child(h)
	return h


## Miniatura parada sobre uma linha, com nome e detalhe embaixo.
func _add_shelf_item(shelf: HBoxContainer, node_name: String, title: String, detail: String, picture: String, ink: Color, muted: Color, accent: Color, on_press: Callable) -> Button:
	var b: Button = Kit.tap_area(node_name, "%s, %s" % [title, detail])
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.pressed.connect(on_press)
	shelf.add_child(b)

	var col: VBoxContainer = VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	b.add_child(col)

	var stand: Control = Control.new()
	stand.name = "Stand"
	stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stand.custom_minimum_size = Vector2(0.0, float(Kit.px(68.0)))
	col.add_child(stand)
	if picture.begins_with("res://"):
		var pic: TextureRect = TextureRect.new()
		pic.texture = load(picture) as Texture2D
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.offset_top = float(Kit.px(4.0))
		pic.offset_bottom = float(Kit.px(4.0))
		stand.add_child(pic)
	else:
		var ic: TextureRect = Kit.icon(picture, 46.0, ink)
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.offset_top = float(Kit.px(11.0))
		ic.offset_bottom = -float(Kit.px(11.0))
		stand.add_child(ic)
	col.add_child(Kit.rule(accent, 2.0))
	var t: Label = Kit.label(title, 19.5 if title.length() > 12 else 21.0, ink, Kit.font_menu())
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.custom_minimum_size.y = float(Kit.px(33.0))
	t.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	col.add_child(t)
	var d: Label = Kit.label(detail, 13.0, muted)
	d.name = "Detail"
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(d)
	return b


func _build_mode_page(page_id: String) -> Dictionary:
	var is_story: bool = page_id == PAGE_STORY
	var bg_col: Color = STORY_BG if is_story else FREE_BG
	var ink: Color = Kit.CREAM if is_story else FREE_TEXT
	var muted: Color = STORY_MUTED if is_story else FREE_MUTED
	var accent: Color = STORY_ACCENT if is_story else FREE_ACCENT
	var root: Control = _new_page(page_id, "StoryMenuPage" if is_story else "FreeMenuPage")
	var bg: TextureRect = _add_backdrop(root, bg_col)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var particles: Control = _add_particles(root, 0 if is_story else 1)
	var cover: ColorRect = ColorRect.new()
	cover.color = bg_col
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cover)

	var back: Button = Kit.icon_button("StoryMenuBackButton" if is_story else "FreeMenuBackButton", "voltar", "Voltar ao menu principal", ink)
	back.pressed.connect(func() -> void: show_page(PAGE_MAIN))
	root.add_child(back)
	var head: Label = Kit.label("Modo História" if is_story else "Modo Livre", 24.0, ink, Kit.font_menu())
	head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(head)
	var gear: Button = Kit.icon_button("StoryMenuSettingsButton" if is_story else "FreeMenuSettingsButton", "ajustes", "Configurações", ink)
	gear.pressed.connect(func() -> void: settings_requested.emit())
	root.add_child(gear)

	var col: VBoxContainer = VBoxContainer.new()
	col.name = "StoryMenuContent" if is_story else "FreeMenuContent"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	root.add_child(col)
	var country: Label = Kit.label("", 72.0, ink, Kit.font_menu())
	country.name = "CareerCountryLabel" if is_story else "FreeCountryLabel"
	country.add_theme_constant_override("line_spacing", 0)
	country.clip_text = true
	country.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(country)
	var meta: Label = Kit.label("", 16.0, muted)
	meta.name = "CareerMetaLabel" if is_story else "FreeMetaLabel"
	col.add_child(meta)
	col.add_child(_gap(18.0))
	var go: Button
	if is_story:
		go = Kit.main_button("ContinueCareerButton", "Continuar", Kit.CREAM, STORY_INK)
		go.pressed.connect(func() -> void:
			if bool(_story_summary.get("exists", false)): continue_career_requested.emit()
			else: new_career_requested.emit()
		)
	else:
		go = Kit.main_button("ContinueFreeModeButton", "Continuar", FREE_ACCENT, FREE_INK)
		go.pressed.connect(func() -> void:
			if bool(_free_summary.get("exists", false)): continue_free_mode_requested.emit()
			else: free_mode_requested.emit()
		)
	col.add_child(go)
	col.add_child(_gap(22.0))
	var shelf: HBoxContainer = _make_shelf(col, "StoryMenuShelf" if is_story else "FreeMenuShelf")
	shelf.custom_minimum_size = Vector2(0.0, float(Kit.px(124.0)))
	var out: Dictionary = {"root": root, "bg": bg, "particles": particles, "cover": cover, "back": back, "head": head, "gear": gear, "col": col, "country": country, "meta": meta, "go": go, "color": bg_col}
	if is_story:
		_add_shelf_item(shelf, "NewCareerButton", "Novo jogo", "Escolher país", MINI_DIR + "tank1.webp", ink, muted, accent, func() -> void: new_career_requested.emit())
		_add_shelf_item(shelf, "StoryWeeklyButton", "Desafio", "da semana", MINI_DIR + "ship1.webp", ink, muted, accent, func() -> void: weekly_challenge_requested.emit())
		out["legacy"] = _add_shelf_item(shelf, "StoryLegacyButton", "Legado", "", MINI_DIR + "aircraft1.webp", ink, muted, accent, func() -> void: legacy_hall_requested.emit())
	else:
		_add_shelf_item(shelf, "FreeModeButton", "Novo jogo", "Escolher país", MINI_DIR + "tank2.webp", ink, muted, accent, func() -> void: free_mode_requested.emit())
		out["saves"] = _add_shelf_item(shelf, "FreeSavesButton", "Partidas", "", MINI_DIR + "ship2.webp", ink, muted, accent, func() -> void: saves_requested.emit())
		out["legacy"] = _add_shelf_item(shelf, "FreeLegacyButton", "Legado", "", MINI_DIR + "aircraft2.webp", ink, muted, accent, func() -> void: legacy_hall_requested.emit())
	return out


func _gap(units: float) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(0.0, float(Kit.px(units)))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


# --- Medidas --------------------------------------------------------------------------

func _layout_pages() -> void:
	if _pages.is_empty() or _free.is_empty() or size.y < 100.0:
		return
	var h: float = size.y / Kit.U
	var w: float = size.x / Kit.U
	var top: float = HollowayThemeScript.get_safe_area_top_inset(size.y) / Kit.U
	var bottom: float = HollowayThemeScript.get_safe_area_bottom_inset(size.y) / Kit.U
	_layout_main(w, h, top, bottom)
	_layout_mode(_story, w, h, top, bottom)
	_layout_mode(_free, w, h, top, bottom)


func _layout_main(w: float, h: float, top: float, bottom: float) -> void:
	const SLOPE: float = 52.0
	var extra_h: float = 208.0 + bottom
	var share: float = h + 92.0 - extra_h
	var story_h: float = share * 374.0 / 720.0
	var free_top: float = story_h - 46.0
	var free_h: float = share - story_h
	var extra_top: float = h - extra_h

	Kit.place(_main_story_bg, 0.0, 0.0, w, story_h)
	var s1: float = _cover_scale(story_h / 374.0)
	_main_story_bg.call("place_image", Rect2((w - 390.0 * s1) * 0.5, minf(0.0, story_h - 374.0 * s1) + top * 0.5, 390.0 * s1, 374.0 * s1), 0.0 if s1 >= 0.999 else 0.14)
	_main_story_bg.call("glow", AmbientParticlesScript.COLORS[0], Rect2(60.0, 0.0, 280.0, story_h * 0.8), 0.0)
	_main_story_bg.call("fades", Color("#1A1005"), 30.0 + top, 128.0 + top, story_h - 178.0, story_h - 82.0, 0.9, 0.96)

	Kit.place(_main_free_bg, 0.0, free_top, w, free_h)
	var s2: float = _cover_scale(free_h / 346.0)
	_main_free_bg.call("place_image", Rect2((w - 390.0 * s2) * 0.5, -6.0, 390.0 * s2, 358.0 * s2), 0.0 if s2 >= 0.999 else 0.14)
	_main_free_bg.call("glow", AmbientParticlesScript.COLORS[1], Rect2(40.0, 10.0, 300.0, free_h * 0.75), 2.0)
	_main_free_bg.call("fades", Color("#07201B"), -2.0, -1.0, free_h - 176.0, free_h - 80.0, 0.9)
	_main_free_bg.call("param", "cut_top", SLOPE * Kit.U)

	Kit.place(_main_extra_bg, 0.0, extra_top, w, extra_h)
	_main_extra_bg.call("place_image", Rect2(0.0, 0.0, w, extra_h))
	_main_extra_bg.call("param", "veil_color", Color("#0A1626B8"))
	_main_extra_bg.call("param", "cut_top", SLOPE * Kit.U)

	Kit.place(_main_title, 18.0, 13.0 + top, 142.0, 38.0)
	Kit.place(_main_story_text, 20.0, story_h - 116.0, w - 34.0, 76.0)
	Kit.place(_main_free_text, 20.0, extra_top - 70.0, w - 34.0, 76.0)
	Kit.place(_main_story_tap, 0.0, 0.0, w, free_top + 26.0)
	Kit.place(_main_free_tap, 0.0, free_top + 26.0, w, extra_top - free_top)
	Kit.place(_main_shelf, 20.0, extra_top + 60.0, w - 40.0, 128.0)
	var full: Rect2 = Rect2(0.0, 0.0, size.x, 0.0)
	full.size.y = story_h * Kit.U
	_main_particles[0].call("set_area", full)
	_main_particles[1].call("set_area", Rect2(0.0, (free_top + SLOPE) * Kit.U, size.x, (free_h - 180.0) * Kit.U))
	_main_particles[2].call("set_area", Rect2(0.0, (extra_top + 70.0) * Kit.U, size.x, (extra_h - 80.0) * Kit.U))


## Em telas altas a cena cobre a faixa toda; só encolhe, com as bordas esfumadas, quando falta altura.
static func _cover_scale(ratio: float) -> float:
	return maxf(1.0, ratio) if ratio >= 0.86 else maxf(ratio, 0.72)


func _layout_mode(p: Dictionary, w: float, h: float, top: float, bottom: float) -> void:
	var compact: bool = h < 760.0
	var country: Label = p["country"] as Label
	_fit_country_name(country, 56.0 if compact else 72.0, w - 40.0)
	var col: VBoxContainer = p["col"] as VBoxContainer
	var need: float = col.get_combined_minimum_size().y / Kit.U
	var content_top: float = h - bottom - need - (14.0 if compact else 30.0)
	Kit.place(col, 20.0, content_top, w - 40.0, need)

	var head_y: float = 12.0 + top
	Kit.place(p["back"] as Control, 2.0, head_y, 48.0, 48.0)
	Kit.place(p["head"] as Control, 44.0, head_y, 240.0, 48.0)
	Kit.place(p["gear"] as Control, w - 58.0, head_y, 48.0, 48.0)

	# O país inteiro cabe entre o cabeçalho e o nome, em qualquer altura de tela.
	var room_top: float = head_y + 50.0
	var room_bottom: float = content_top - 6.0
	var fit: float = clampf((room_bottom - room_top) / (MAP_BOX_BOTTOM - MAP_BOX_TOP), 0.5, 1.0)
	var img_y: float = room_bottom - MAP_BOX_BOTTOM * fit
	var bg: TextureRect = p["bg"] as TextureRect
	bg.call("place_image", Rect2((w - 390.0 * fit) * 0.5, img_y, 390.0 * fit, 844.0 * fit), 0.0 if fit >= 0.999 else 0.16)
	bg.call("fades", p["color"] as Color, head_y + 22.0, head_y + 96.0, content_top - 84.0, content_top + 40.0)
	bg.call("glow", AmbientParticlesScript.COLORS[0 if p == _story else 1], Rect2(30.0, room_top - 20.0, 330.0, 420.0 * fit), 1.0)
	Kit.place(p["cover"] as Control, 0.0, content_top + 60.0, w, h - content_top)
	(p["particles"] as Control).call("set_area", Rect2(0.0, room_top * Kit.U, size.x, (room_bottom - room_top) * Kit.U))


## Nomes longos, como União Soviética, diminuem até caber em uma linha.
func _fit_country_name(l: Label, wanted_units: float, width_units: float) -> void:
	var units: float = wanted_units
	var f: Font = Kit.font_menu()
	while units > 34.0 and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.px(units)).x > width_units * Kit.U:
		units -= 2.0
	l.add_theme_font_size_override("font_size", Kit.px(units))


# --- Dados das partidas ----------------------------------------------------------------

func refresh_save_state(save_summary: Dictionary, audio_mgr: RefCounted = null, free_mode_summary: Variant = null) -> void:
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	for b: Node in find_children("*", "Button", true, false):
		UIFxScript.bind_button(b as Button, _audio_mgr, "click", false)
	_story_summary = save_summary
	_free_summary = free_mode_summary as Dictionary if typeof(free_mode_summary) == TYPE_DICTIONARY else FreeModeStateScript.peek_save_summary()
	var profile: Dictionary = LegacyProfileManagerScript.load_profile()
	_legacy_counts = Vector2i((profile.get("unlocked_endings", {}) as Dictionary).size(), (profile.get("free_mode_unlocked_endings", {}) as Dictionary).size())

	var has_story: bool = bool(_story_summary.get("exists", false))
	(_story["country"] as Label).text = str(_story_summary.get("country_name", "")) if has_story else "Seu país"
	(_story["meta"] as Label).text = _story_meta_text() if has_story else "Governe de 1938 até depois de 2035"
	(_story["go"] as Button).text = "Continuar" if has_story else "Começar"

	var has_free: bool = bool(_free_summary.get("exists", false))
	(_free["country"] as Label).text = str(_free_summary.get("country_name", "")) if has_free else "Mundo livre"
	(_free["meta"] as Label).text = _free_meta_text() if has_free else "Escolha um entre 40 países, em 2026"
	(_free["go"] as Button).text = "Continuar" if has_free else "Começar"

	_set_detail(_story["legacy"] as Button, "%d de %d finais" % [_legacy_counts.x, LegacyProfileManagerScript.get_all_endings_catalog().size()])
	_set_detail(_free["legacy"] as Button, "%d de %d finais" % [_legacy_counts.y, LegacyProfileManagerScript.get_free_mode_endings_catalog().size()])
	var saves: int = int(has_story) + int(has_free)
	_set_detail(_free["saves"] as Button, "Nenhuma" if saves == 0 else ("1 salva" if saves == 1 else "2 salvas"))
	_layout_pages()
	_sync_scenes()


func _set_detail(item: Button, text: String) -> void:
	(item.find_child("Detail", true, false) as Label).text = text


static func _date_text(date_label: String) -> String:
	var parts: PackedStringArray = date_label.split(" T")
	if parts.size() == 2 and parts[1].is_valid_int():
		return Kit.quarter_text(int(parts[0]), int(parts[1]))
	return date_label


func _story_meta_text() -> String:
	var era: int = clampi(int(_story_summary.get("era", 1)), 1, 3)
	return "%s, %s" % [str(Kit.ERA_TITLES[era]), _date_text(str(_story_summary.get("date_label", "")))]


func _free_meta_text() -> String:
	var owned: int = int(_free_summary.get("territories_owned", 1))
	var lands: String = "1 território" if owned == 1 else "%d territórios" % owned
	return "%s, %s" % [_date_text(str(_free_summary.get("date_label", ""))), lands]
