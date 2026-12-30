class_name SavesScreen
extends Control
## Partidas salvas dos dois modos, com a confirmação antes de apagar.

signal continue_story_requested()
signal continue_free_requested()
signal delete_story_requested()
signal delete_free_requested()
signal closed()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const BG: Color = Color("#10211F")
const INK: Color = Color("#EDF1EA")
const MUTED: Color = Color("#A6B8B1")
const ACCENT: Color = Color("#F0924A")
const LINE: Color = Color("#EDF1EA26")

var _margin: MarginContainer
var _list_page: VBoxContainer
var _rows: VBoxContainer
var _confirm_page: VBoxContainer
var _confirm_title: Label
var _confirm_body: Label
var _pending_mode: String = ""
var _story: Dictionary = {}
var _free: Dictionary = {}
var _audio_mgr: RefCounted


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var bg: ColorRect = ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_theme_constant_override("margin_left", Kit.px(20.0))
	_margin.add_theme_constant_override("margin_right", Kit.px(20.0))
	add_child(_margin)
	_build_list_page()
	_build_confirm_page()


func _build_list_page() -> void:
	_list_page = VBoxContainer.new()
	_list_page.add_theme_constant_override("separation", 0)
	_margin.add_child(_list_page)
	var back: Button = Kit.icon_button("SavesBackButton", "voltar", "Voltar", INK)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(close_screen)
	_list_page.add_child(back)
	_list_page.add_child(Kit.label("Partidas salvas", 40.0, INK, Kit.font_menu()))
	_rows = VBoxContainer.new()
	_rows.name = "SavesRows"
	_rows.add_theme_constant_override("separation", 0)
	_list_page.add_child(_rows)
	var note: Label = Kit.label("O jogo salva sozinho no fim de cada turno, só neste aparelho.", 14.0, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list_page.add_child(_space(18.0))
	_list_page.add_child(note)


func _build_confirm_page() -> void:
	_confirm_page = VBoxContainer.new()
	_confirm_page.name = "DeleteSaveConfirm"
	_confirm_page.visible = false
	_confirm_page.alignment = BoxContainer.ALIGNMENT_END
	_confirm_page.add_theme_constant_override("separation", Kit.px(14.0))
	_margin.add_child(_confirm_page)
	_confirm_title = Kit.label("", 40.0, INK, Kit.font_menu())
	_confirm_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_page.add_child(_confirm_title)
	_confirm_body = Kit.label("", 16.0, MUTED)
	_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_page.add_child(_confirm_body)
	_confirm_page.add_child(_space(120.0))
	var keep: Button = Kit.main_button("KeepSaveButton", "Manter a partida", ACCENT, Color("#14201E"), 22.0)
	keep.pressed.connect(_show_list)
	_confirm_page.add_child(keep)
	var del: Button = Kit.text_button("DeleteSaveForeverButton", "Apagar para sempre", ACCENT)
	del.pressed.connect(_on_delete_confirmed)
	_confirm_page.add_child(del)


func _space(units: float) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(0.0, float(Kit.px(units)))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func open_screen(story_summary: Dictionary, free_summary: Dictionary, audio_mgr: RefCounted = null) -> void:
	_audio_mgr = audio_mgr
	_story = story_summary
	_free = free_summary
	var vh: float = HollowayThemeScript.get_viewport_height_for(self)
	_margin.add_theme_constant_override("margin_top", Kit.px(12.0) + int(HollowayThemeScript.get_safe_area_top_inset(vh)))
	_margin.add_theme_constant_override("margin_bottom", Kit.px(20.0) + int(HollowayThemeScript.get_safe_area_bottom_inset(vh)))
	_rebuild_rows()
	_show_list()
	visible = true


func _rebuild_rows() -> void:
	for c: Node in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	if bool(_story.get("exists", false)):
		_add_row("story", _story, "Modo História", "Story")
	if bool(_free.get("exists", false)):
		_add_row("free", _free, "Modo Livre", "Free")
	if _rows.get_child_count() == 0:
		_rows.add_child(_space(24.0))
		_rows.add_child(Kit.label("Nenhuma partida salva ainda.", 16.0, INK))


static func save_title(summary: Dictionary) -> String:
	return "%s, %s" % [str(summary.get("country_name", "")), str(summary.get("date_label", "")).get_slice(" T", 0)]


func _add_row(mode: String, summary: Dictionary, mode_name: String, tag: String) -> void:
	_rows.add_child(_space(18.0))
	_rows.add_child(Kit.rule(LINE))
	_rows.add_child(_space(16.0))
	_rows.add_child(Kit.label(save_title(summary), 26.0, INK, Kit.font_menu()))
	var turns: int = int(summary.get("turn", 1))
	_rows.add_child(Kit.label("%s, turno %d" % [mode_name, turns], 14.0, MUTED))
	var actions: HBoxContainer = HBoxContainer.new()
	actions.add_theme_constant_override("separation", Kit.px(26.0))
	_rows.add_child(actions)
	var go: Button = _link("Continue%sSaveButton" % tag, "Continuar", ACCENT)
	go.pressed.connect(func() -> void:
		visible = false
		if mode == "story": continue_story_requested.emit()
		else: continue_free_requested.emit()
	)
	actions.add_child(go)
	var del: Button = _link("Delete%sSaveButton" % tag, "Apagar", INK)
	del.pressed.connect(func() -> void: _ask_delete(mode))
	actions.add_child(del)


func _link(node_name: String, text: String, color: Color) -> Button:
	var b: Button = Kit.tap_area(node_name)
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0.0, float(Kit.px(48.0)))
	b.add_theme_font_override("font", HollowayThemeScript.get_font_bold())
	b.add_theme_font_size_override("font_size", Kit.px(15.0))
	for c: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, color)
	UIFxScript.bind_button(b, _audio_mgr, "click", false)
	return b


func _ask_delete(mode: String) -> void:
	_pending_mode = mode
	var sum: Dictionary = _story if mode == "story" else _free
	_confirm_title.text = "Apagar %s?" % save_title(sum)
	_confirm_body.text = "Os %d turnos dessa partida somem deste aparelho e não dá para recuperar. %s e a Sala de legado continuam." % [int(sum.get("turn", 1)), "O Modo Livre" if mode == "story" else "O Modo História"]
	_list_page.visible = false
	_confirm_page.visible = true


func _show_list() -> void:
	_pending_mode = ""
	_confirm_page.visible = false
	_list_page.visible = true


func _on_delete_confirmed() -> void:
	var mode: String = _pending_mode
	_show_list()
	if mode == "story":
		_story = {"exists": false}
		delete_story_requested.emit()
	elif mode == "free":
		_free = {"exists": false}
		delete_free_requested.emit()
	_rebuild_rows()


## Volta da confirmação para a lista, e da lista para o menu.
func handle_back() -> void:
	if _confirm_page.visible:
		_show_list()
	else:
		close_screen()


func close_screen() -> void:
	visible = false
	closed.emit()
