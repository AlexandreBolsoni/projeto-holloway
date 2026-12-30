class_name IconRegistry
extends RefCounted
## Biblioteca Unificada de Ícones Vetoriais Phosphor (SVG 24x24, 100% offline, MIT):
## - Substitui 100% dos emojis Unicode por ícones geométricos limpos e tingíveis pela paleta da Era.
## - Usa ResourceCache para zero alocação duplicada em memória.

const ResourceCacheScript = preload("res://core/resource_cache.gd")

const ICON_MAP: Dictionary = {
	# Navegação & HUD
	"nav_map": "res://assets/icons/nav_map.svg",
	"nav_cabinet": "res://assets/icons/nav_cabinet.svg",
	"nav_country": "res://assets/icons/nav_country.svg",
	"nav_workshop": "res://assets/icons/nav_workshop.svg",
	"tension": "res://assets/icons/tension.svg",
	"treasury": "res://assets/icons/treasury.svg",
	"approval": "res://assets/icons/approval.svg",
	"loyalty": "res://assets/icons/loyalty.svg",
	"competence": "res://assets/icons/competence.svg",
	"engagement": "res://assets/icons/engagement.svg",
	"defense": "res://assets/icons/defense.svg",
	"economy": "res://assets/icons/economy.svg",
	"health": "res://assets/icons/health.svg",
	"science": "res://assets/icons/science.svg",
	"settings": "res://assets/icons/settings.svg",
	"help": "res://assets/icons/help.svg",
	"sound_on": "res://assets/icons/sound_on.svg",
	"sound_off": "res://assets/icons/sound_off.svg",
	# Recursos & Economia
	"ore": "res://assets/icons/ore.svg",
	"oil": "res://assets/icons/oil.svg",
	"food": "res://assets/icons/food.svg",
	"refinery": "res://assets/icons/refinery.svg",
	"market": "res://assets/icons/market.svg",
	"trend_down": "res://assets/icons/trend_down.svg",
	# Militar & Oficina
	"tank": "res://assets/icons/tank.svg",
	"aircraft": "res://assets/icons/aircraft.svg",
	"helicopter": "res://assets/icons/helicopter.svg",
	"ship": "res://assets/icons/ship.svg",
	"infantry": "res://assets/icons/infantry.svg",
	"sword": "res://assets/icons/sword.svg",
	"offensive": "res://assets/icons/offensive.svg",
	"shield": "res://assets/icons/shield.svg",
	"rocket": "res://assets/icons/rocket.svg",
	"cyber": "res://assets/icons/cyber.svg",
	"archive": "res://assets/icons/archive.svg",
	"retire": "res://assets/icons/retire.svg",
	"export_sell": "res://assets/icons/export_sell.svg",
	"auto_cycle": "res://assets/icons/auto_cycle.svg",
	# Diplomacia, Eventos & Estado
	"diplomacy_plane": "res://assets/icons/diplomacy_plane.svg",
	"handshake": "res://assets/icons/handshake.svg",
	"spy": "res://assets/icons/spy.svg",
	"globe": "res://assets/icons/globe.svg",
	"building": "res://assets/icons/building.svg",
	"document": "res://assets/icons/document.svg",
	"scroll": "res://assets/icons/scroll.svg",
	"megaphone": "res://assets/icons/megaphone.svg",
	"dove": "res://assets/icons/dove.svg",
	"satellite": "res://assets/icons/satellite.svg",
	"trophy": "res://assets/icons/trophy.svg",
	"medal": "res://assets/icons/medal.svg",
	"flag_white": "res://assets/icons/flag_white.svg",
	"crown": "res://assets/icons/crown.svg",
	"users": "res://assets/icons/users.svg",
	# Controles & Status
	"play": "res://assets/icons/play.svg",
	"pause": "res://assets/icons/pause.svg",
	"fast_forward": "res://assets/icons/fast_forward.svg",
	"warning": "res://assets/icons/warning.svg",
	"check": "res://assets/icons/check.svg",
	"close": "res://assets/icons/close.svg",
	"star": "res://assets/icons/star.svg",
	"bolt": "res://assets/icons/bolt.svg",
	"lightbulb": "res://assets/icons/lightbulb.svg",
	"clock": "res://assets/icons/clock.svg",
	"refresh": "res://assets/icons/refresh.svg",
	"trash": "res://assets/icons/trash.svg",
	"arrow_left": "res://assets/icons/arrow_left.svg",
	"chevron_left": "res://assets/icons/chevron_left.svg",
	"chevron_right": "res://assets/icons/chevron_right.svg",
	"lock": "res://assets/icons/lock.svg",
	"lock_open": "res://assets/icons/lock_open.svg"
}


static func get_icon_path(icon_id: String) -> String:
	return str(ICON_MAP.get(icon_id, ""))


static func get_icon(icon_id: String) -> Texture2D:
	var p: String = get_icon_path(icon_id)
	if p.is_empty():
		return null
	return ResourceCacheScript.get_texture(p)


static func make_icon_rect(icon_id: String, icon_size: int = 24, tint: Color = Color.WHITE) -> TextureRect:
	var ir: TextureRect = TextureRect.new()
	ir.custom_minimum_size = Vector2(float(icon_size), float(icon_size))
	ir.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ir.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ir.modulate = tint
	var tex: Texture2D = get_icon(icon_id)
	if tex != null:
		ir.texture = tex
	return ir


static func apply_button_icon(
	btn: Button,
	icon_id: String,
	tint: Color = Color.WHITE,
	center_only: bool = false,
	max_icon_px: int = 0
) -> void:
	if btn == null:
		return
	var tex: Texture2D = get_icon(icon_id)
	if tex == null:
		return
	btn.icon = tex
	# Never enable unbounded expand_icon on text/autowrap buttons (prevents Godot 4 layout feedback explosion!).
	# Native SVGs are 48x48; icon_max_width scales them down crisply while strictly capping max dimensions.
	btn.expand_icon = false
	var eff_max_px: int = max_icon_px
	if eff_max_px <= 0:
		if center_only:
			var min_dim: float = minf(btn.custom_minimum_size.x, btn.custom_minimum_size.y)
			eff_max_px = clampi(int(roundf(min_dim * 0.50)), 26, 40) if min_dim >= 40.0 else 30
		else:
			eff_max_px = 28
	else:
		eff_max_px = clampi(eff_max_px, 18, 48)
	btn.add_theme_constant_override("icon_max_width", eff_max_px)
	btn.add_theme_constant_override("h_separation", 10)
	if center_only:
		btn.text = ""
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_color_override("icon_normal_color", tint)
	btn.add_theme_color_override("icon_hover_color", tint.lightened(0.12))
	btn.add_theme_color_override("icon_pressed_color", tint.darkened(0.08))
	btn.add_theme_color_override("icon_disabled_color", Color(tint.r, tint.g, tint.b, 0.35))


static func make_icon_label_row(
	icon_id: String,
	text_str: String,
	tint: Color,
	text_color: Color,
	font_size: int = 26,
	icon_size: int = 24,
	font_override: Font = null,
	sep: int = 10,
	autowrap: bool = true
) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", sep)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if not icon_id.is_empty():
		row.add_child(make_icon_rect(icon_id, icon_size, tint))

	var lbl: Label = Label.new()
	lbl.text = text_str
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if autowrap:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", text_color)
	if font_override != null:
		lbl.add_theme_font_override("font", font_override)
	row.add_child(lbl)
	return row


static func get_all_icon_ids() -> Array[String]:
	var out: Array[String] = []
	for k: Variant in ICON_MAP.keys():
		out.append(str(k))
	return out
