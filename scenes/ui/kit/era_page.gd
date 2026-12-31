class_name EraPage
extends Control
## Base das telas de dentro do jogo: título, conteúdo que rola e a ação principal presa no pé.

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const BrandMarkScript = preload("res://scenes/ui/kit/brand_mark.gd")
const EraKitScript = preload("res://scenes/ui/kit/era_kit.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")

const SIDE: float = 20.0

var kit: RefCounted
var body: VBoxContainer
var footer: VBoxContainer
var page: String = ""
var _bg: ColorRect
var _col: VBoxContainer
var _scroll: ScrollContainer
var _foot_margin: MarginContainer
var _message: String = ""
var _audio_mgr: RefCounted
var _drawn_page: String = "?"
## Folga do pé: cabe a bolha do tempo, que sobe um pouco acima da barra de baixo.
var foot_gap: float = 24.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	var col: VBoxContainer = VBoxContainer.new()
	_col = col
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIFxScript.configure_mobile_scroll(_scroll, 14)
	col.add_child(_scroll)
	var m: MarginContainer = MarginContainer.new()
	m.name = "PageMargin"
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", Kit.px(SIDE))
	m.add_theme_constant_override("margin_right", Kit.px(SIDE))
	m.add_theme_constant_override("margin_top", Kit.px(18.0))
	m.add_theme_constant_override("margin_bottom", Kit.px(26.0))
	_scroll.add_child(m)
	body = VBoxContainer.new()
	body.name = "PageBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	m.add_child(body)
	_foot_margin = MarginContainer.new()
	_foot_margin.visible = false
	_foot_margin.add_theme_constant_override("margin_left", Kit.px(SIDE))
	_foot_margin.add_theme_constant_override("margin_right", Kit.px(SIDE))
	_foot_margin.add_theme_constant_override("margin_top", Kit.px(10.0))
	col.add_child(_foot_margin)
	footer = VBoxContainer.new()
	footer.name = "PageFooter"
	footer.add_theme_constant_override("separation", Kit.px(4.0))
	_foot_margin.add_child(footer)
	kit = EraKitScript.new(1)
	_bg.color = kit.base


## Limpa a tela e acerta a identidade da era. Chamar antes de montar.
func begin(era: int, audio_mgr: RefCounted = null) -> void:
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	kit = EraKitScript.new(era, _audio_mgr)
	_bg.color = kit.base
	EraKitScript.clear(body)
	EraKitScript.clear(footer)
	if _drawn_page != page:
		_scroll.scroll_vertical = 0
		_drawn_page = page


## Título da tela; numa tela de dentro, com a seta de voltar em cima.
func header(title: String, side: String = "", on_back: Callable = Callable()) -> void:
	if on_back.is_valid():
		var h: Control = Control.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.custom_minimum_size.y = float(Kit.px(40.0))
		var b: Button = kit.icon_btn("PageBackButton", "voltar", "Voltar", on_back)
		# A seta alinha com o texto, não com a borda da área de toque.
		b.position = Vector2(-12.0, -4.0) * Kit.U
		h.add_child(b)
		body.add_child(h)
	body.add_child(kit.title_row(title, side, 42.0 if on_back.is_valid() else 46.0))
	if not _message.is_empty():
		body.add_child(kit.gap(4.0))
		var l: Label = kit.body(_message, 14.0, kit.accent)
		l.name = "PageMessage"
		body.add_child(l)


## Fecha a montagem: acerta o pé e libera a rolagem por cima dos botões.
func finish() -> void:
	_foot_margin.visible = footer.get_child_count() > 0
	_foot_margin.add_theme_constant_override("margin_bottom", Kit.px(foot_gap))
	UIFxScript.enable_touch_scroll_passthrough(body)


func set_message(msg: String) -> void:
	_message = EraKitScript.pretty(msg)


func help_link(node_name: String, on_press: Callable, hint: String = "") -> void:
	var h: HBoxContainer = kit.hbox(12.0)
	h.add_child(kit.note(hint))
	h.add_child(kit.link(node_name, "Ajuda", on_press, kit.muted))
	body.add_child(kit.gap(8.0))
	body.add_child(h)


func money(v: float) -> String:
	return CurrencyFormatterScript.fmt(v)


func signed_money(v: float) -> String:
	return ("+ " if v >= 0.0 else "− ") + CurrencyFormatterScript.fmt(absf(v))
