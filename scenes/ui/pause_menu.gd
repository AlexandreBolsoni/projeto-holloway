class_name PauseMenu
extends Control
## Menu do jogo, aberto pelas três linhas do topo do mapa. O mapa continua aparecendo atrás.

signal resumed()
signal next_turn_requested()
signal advisor_requested()
signal how_to_play_requested()
signal settings_requested()
signal save_and_exit_requested()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const EraKitScript = preload("res://scenes/ui/kit/era_kit.gd")

var _shade: TextureRect
var _margin: MarginContainer
var _box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_shade = TextureRect.new()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_theme_constant_override("margin_left", Kit.px(20.0))
	_margin.add_theme_constant_override("margin_right", Kit.px(20.0))
	add_child(_margin)
	_box = VBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_END
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 0)
	_margin.add_child(_box)


## where: linha com país, data e semana; numbers: três pares [valor, legenda].
func open_menu(era: int, where: String, numbers: Array, can_skip_turn: bool, audio_mgr: RefCounted = null) -> void:
	var kit: RefCounted = EraKitScript.new(era, audio_mgr)
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.52, 1.0])
	g.colors = PackedColorArray([Color(kit.base, 0.5), Color(kit.base, 0.62), kit.base, kit.base])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = g
	tex.width = 4
	tex.height = 256
	tex.fill_to = Vector2(0.0, 1.0)
	_shade.texture = tex
	var vh: float = HollowayThemeScript.get_viewport_height_for(self)
	_margin.add_theme_constant_override("margin_bottom", Kit.px(28.0) + int(HollowayThemeScript.get_safe_area_bottom_inset(vh)))

	EraKitScript.clear(_box)
	_box.add_child(kit.body(where))
	var title: Label = kit.head("Jogo pausado", 52.0)
	title.name = "PauseTitle"
	_box.add_child(title)
	_box.add_child(kit.gap(12.0))
	_box.add_child(kit.stats(numbers, 28.0))
	_box.add_child(kit.gap(22.0))
	_box.add_child(kit.main_btn("PauseContinueButton", "Continuar", func() -> void: close_menu(true), 24.0, 60.0))
	_box.add_child(kit.gap(26.0))

	var shelf: HBoxContainer = kit.hbox()
	_box.add_child(shelf)
	for it: Array in [
		["PauseAdvisorButton", "conselheiro", "Conselheiro", "Pedir ajuda", func() -> void: _leave(advisor_requested)],
		["PauseHowToButton", "livro", "Como jogar", "Regras rápidas", func() -> void: _leave(how_to_play_requested)],
		["PauseSettingsButton", "ajustes", "Ajustes", "Som e imagem", func() -> void: settings_requested.emit()]
	]:
		var b: Button = Kit.tap_area(str(it[0]), "%s, %s" % [it[2], it[3]])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, float(Kit.px(104.0)))
		b.pressed.connect(it[4] as Callable)
		shelf.add_child(b)
		var v: VBoxContainer = kit.vbox()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.add_child(v)
		var ic: TextureRect = Kit.icon(str(it[1]), 34.0, kit.ink)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		v.add_child(kit.gap(10.0))
		v.add_child(Kit.rule(kit.accent, 2.0))
		v.add_child(kit.gap(6.0))
		var t: Label = kit.head(str(it[2]), 18.0)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		var d: Label = Kit.label(str(it[3]), 13.0, kit.muted)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(d)
	_box.add_child(kit.gap(14.0))
	var links: HBoxContainer = kit.hbox(20.0)
	links.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_child(links)
	if can_skip_turn:
		links.add_child(kit.link("PauseNextTurnButton", "Passar o turno", func() -> void: _leave(next_turn_requested)))
	links.add_child(kit.link("PauseSaveExitButton", "Salvar e sair", func() -> void: _leave(save_and_exit_requested)))
	visible = true


func _leave(what: Signal) -> void:
	visible = false
	what.emit()


func close_menu(resume: bool) -> void:
	visible = false
	if resume:
		resumed.emit()
