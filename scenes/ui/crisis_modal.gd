class_name CrisisModal
extends ColorRect
## Modal Unificado de Crises Severas, Eventos Aleatórios Orgânicos, Dilemas Diplomáticos,
## Escolha de Doutrina de Ocupação e Boletins Extraordinários de História Alternativa (1938).

signal choice_selected(crisis_id: String, choice_id: String)
signal random_event_choice_selected(event_id: String, choice_id: String)
signal storylet_choice_selected(storylet_id: String, choice_id: String)
signal flashpoint_choice_selected(flashpoint_id: String, choice_id: String)
signal clarification_choice_selected(dispatch_id: String, choice_id: String)
signal inbound_dilemma_choice_selected(dilemma_id: String, choice_id: String)
signal occupation_choice_selected(country_id: String, doctrine: String)
signal diplomatic_secret_pact_requested(country_id: String)
signal bulletin_acknowledged()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const RandomEventSystemScript = preload("res://core/random_event_system.gd")
const StoryletEngineScript = preload("res://core/storylet_engine.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const FLAG_PATHS: Dictionary = {
	"bra": "res://assets/flags/bra.svg",
	"deu": "res://assets/flags/deu.svg",
	"ussr": "res://assets/flags/ussr.svg",
	"usa": "res://assets/flags/usa.svg",
	"gbr": "res://assets/flags/gbr.svg",
	"che": "res://assets/flags/che.svg",
	"bol": "res://assets/flags/bol.svg",
	"irn": "res://assets/flags/irn.svg",
	"jpn": "res://assets/flags/jpn.svg"
}

const CATEGORY_LABELS: Dictionary = {
	"health": "SAÚDE & SANEAMENTO",
	"economy": "ECONOMIA & INDÚSTRIA",
	"loyalty": "LEALDADE DO GABINETE",
	"supply": "LOGÍSTICA & SUPRIMENTOS",
	"diplomacy": "DIPLOMACIA & BLOCOS"
}

const EFFECT_META: Dictionary = {
	"treasury": {"label": "Tesouro", "suffix": "$", "invert": false},
	"approval": {"label": "Aprovação", "suffix": "%", "invert": false},
	"health": {"label": "Saúde", "suffix": "", "invert": false},
	"sanitation": {"label": "Saneamento", "suffix": "", "invert": false},
	"industry": {"label": "Indústria", "suffix": "", "invert": false},
	"research": {"label": "Pesquisa", "suffix": "", "invert": false},
	"research_points": {"label": "Pontos P&D", "suffix": "", "invert": false},
	"divisions": {"label": "Divisões", "suffix": "", "invert": false},
	"ore": {"label": "Minério", "suffix": "", "invert": false},
	"oil": {"label": "Petróleo", "suffix": "", "invert": false},
	"food": {"label": "Alimentos", "suffix": "", "invert": false},
	"cabinet_loyalty": {"label": "Lealdade", "suffix": "", "invert": false},
	"espionage_level": {"label": "Espionagem", "suffix": "", "invert": false},
	"cyber_defense_level": {"label": "Ciberdefesa", "suffix": "", "invert": false},
	"ally_relations": {"label": "Rel. Aliados", "suffix": "", "invert": false},
	"rival_relations": {"label": "Rel. Rivais", "suffix": "", "invert": false},
	"aggressor_rel": {"label": "Rel. Agressor", "suffix": "", "invert": false},
	"partner_rel": {"label": "Rel. Parceiro", "suffix": "", "invert": false},
	"target_rel": {"label": "Rel. Destino", "suffix": "", "invert": false},
	"arms_race_index": {"label": "Corrida Arm.", "suffix": "", "invert": true},
	"global_tension": {"label": "Tensão Global", "suffix": "", "invert": true}
}

var _margin: MarginContainer
var _badge_lbl: Label
var _queue_lbl: Label
var _title_lbl: Label
var _desc_lbl: Label
var _lead_note_lbl: Label
var _choices_box: VBoxContainer
var _card: PanelContainer
var _current_id: String = ""
var _modal_mode: String = "crisis"
var _audio_mgr: RefCounted


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.02, 0.03, 0.05, 0.86)
	visible = false

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 24)
	_margin.add_theme_constant_override("margin_right", 24)
	_margin.add_theme_constant_override("margin_top", 44)
	_margin.add_theme_constant_override("margin_bottom", 44)
	add_child(_margin)

	var vcenter: VBoxContainer = VBoxContainer.new()
	vcenter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vcenter.alignment = BoxContainer.ALIGNMENT_CENTER
	_margin.add_child(vcenter)

	_card = PanelContainer.new()
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vcenter.add_child(_card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	_card.add_child(vbox)

	var top_row: HBoxContainer = HBoxContainer.new()
	vbox.add_child(top_row)

	_badge_lbl = Label.new()
	_badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_badge_lbl.add_theme_font_size_override("font_size", 25)
	top_row.add_child(_badge_lbl)

	_queue_lbl = Label.new()
	_queue_lbl.add_theme_font_size_override("font_size", 23)
	top_row.add_child(_queue_lbl)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 38)
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_title_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.add_theme_font_size_override("font_size", 28)
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_desc_lbl)

	_lead_note_lbl = Label.new()
	_lead_note_lbl.add_theme_font_size_override("font_size", 24)
	_lead_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_lead_note_lbl)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_choices_box = VBoxContainer.new()
	_choices_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_box.add_theme_constant_override("separation", 14)
	scroll.add_child(_choices_box)


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func _apply_safe_insets() -> void:
	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_margin.add_theme_constant_override("margin_top", 40 + top_in)
	_margin.add_theme_constant_override("margin_bottom", 40 + bot_in)


func _clear_choices() -> void:
	for child: Node in _choices_box.get_children():
		_choices_box.remove_child(child)
		child.queue_free()


func show_crisis(crisis: Dictionary, queue_index: int = 1, queue_total: int = 1, era: int = 1) -> void:
	_modal_mode = "crisis"
	_current_id = str(crisis.get("id", ""))
	_apply_safe_insets()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()

	var severity: String = str(crisis.get("severity", "severe"))
	var is_severe: bool = (severity == "severe")
	var sev_col: Color = (pal["danger"] if is_severe else pal["warn"]) as Color
	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 26, 26, 0.90, sev_col))
	HollowayThemeScript.apply_liquid_glass(_card, era, "modal")

	var cat: String = str(crisis.get("category", "diplomacy"))
	var sev_txt: String = "CRISE SEVERA" if is_severe else "EVENTO DE ESTADO"
	_badge_lbl.text = "%s · %s" % [sev_txt, str(CATEGORY_LABELS.get(cat, cat.to_upper()))]
	_badge_lbl.add_theme_color_override("font_color", sev_col)
	if disp_f != null:
		_badge_lbl.add_theme_font_override("font", disp_f)
		_title_lbl.add_theme_font_override("font", disp_f)

	_queue_lbl.text = "DESPACHO %d/%d" % [queue_index, maxi(1, queue_total)]
	_queue_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		_queue_lbl.add_theme_font_override("font", mono_f)

	_title_lbl.text = str(crisis.get("title", "Crise Nacional"))
	_title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_desc_lbl.text = str(crisis.get("description", ""))
	_desc_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)

	var lead_turns: int = int(crisis.get("warning_lead_turns", 2))
	_lead_note_lbl.visible = true
	_lead_note_lbl.text = "Aviso emitido com %d turno(s) de antecedência · Toque na diretriz para executar:" % lead_turns
	_lead_note_lbl.add_theme_color_override("font_color", pal["warn"] as Color)

	_clear_choices()
	for ch_var: Variant in (crisis.get("choices", []) as Array):
		var ch: Dictionary = ch_var as Dictionary
		_choices_box.add_child(_build_decision_plate(ch, era, pal, disp_f, mono_f))

	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "crisis_alert")
	visible = true


func show_random_event(ev: Dictionary, era: int = 1) -> void:
	_modal_mode = "random_event"
	_current_id = str(ev.get("id", ""))
	_apply_safe_insets()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var fam: String = str(ev.get("family", "opportunity"))
	var tint: Color = pal["accent"] as Color
	if fam == "opportunity":
		tint = pal["ok"] as Color
	elif fam == "unexpected":
		tint = pal["warn"] as Color
	elif fam == "diplomatic_dilemma":
		tint = pal["accent_secondary"] as Color

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 26, 26, 0.90, tint))
	HollowayThemeScript.apply_liquid_glass(_card, era, "modal")
	_badge_lbl.text = RandomEventSystemScript.get_family_badge_pt(fam)
	_badge_lbl.add_theme_color_override("font_color", tint)
	if disp_f != null:
		_badge_lbl.add_theme_font_override("font", disp_f)
		_title_lbl.add_theme_font_override("font", disp_f)

	_queue_lbl.text = "MUNDO VIVO"
	_queue_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		_queue_lbl.add_theme_font_override("font", mono_f)

	_title_lbl.text = str(ev.get("title", "Acontecimento Nacional"))
	_title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_desc_lbl.text = str(ev.get("description", ""))
	_desc_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)

	_lead_note_lbl.visible = true
	_lead_note_lbl.text = "Escolha a diretriz oficial do Alto Comando:"
	_lead_note_lbl.add_theme_color_override("font_color", tint)

	_clear_choices()
	for ch_var: Variant in (ev.get("choices", []) as Array):
		var ch: Dictionary = ch_var as Dictionary
		_choices_box.add_child(_build_decision_plate(ch, era, pal, disp_f, mono_f))

	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "turn_advance")
	visible = true


func show_storylet(st: Dictionary, era: int = 1) -> void:
	_modal_mode = "storylet"
	_current_id = str(st.get("id", ""))
	_apply_safe_insets()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var fam: String = str(st.get("family", "opportunity"))
	var tint: Color = pal["accent"] as Color
	var queue_txt: String = "CRÔNICA HISTÓRICA"
	var lead_txt: String = "Defina a posição oficial do Estado:"
	if fam == "faustian_pact":
		tint = pal["danger"] as Color
		queue_txt = "PACTO FAUSTIANO"
		lead_txt = "Solução de emergência com alto preço histórico futuro:"
	elif fam == "intergenerational_scar":
		tint = pal["accent"] as Color
		queue_txt = "MEMÓRIA HISTÓRICA · ECO"
		lead_txt = "Uma decisão de décadas atrás voltou à mesa do Conselho:"
	elif fam == "dramatic_twist":
		tint = pal["warn"] as Color
		queue_txt = "REVIRAVOLTA ESTRATÉGICA"
		lead_txt = "O cenário mundial mudou bruscamente; responda com precisão:"
	elif fam == "opportunity":
		tint = pal["ok"] as Color
	elif fam == "unexpected":
		tint = pal["warn"] as Color

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 26, 26, 0.92, tint))
	HollowayThemeScript.apply_liquid_glass(_card, era, "modal")
	_badge_lbl.text = StoryletEngineScript.get_family_badge_pt(fam)
	_badge_lbl.add_theme_color_override("font_color", tint)
	if disp_f != null:
		_badge_lbl.add_theme_font_override("font", disp_f)
		_title_lbl.add_theme_font_override("font", disp_f)

	_queue_lbl.text = queue_txt
	_queue_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		_queue_lbl.add_theme_font_override("font", mono_f)

	_title_lbl.text = str(st.get("title", "Despacho Estratégico"))
	_title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_desc_lbl.text = str(st.get("description", ""))
	_desc_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)

	_lead_note_lbl.visible = true
	_lead_note_lbl.text = lead_txt
	_lead_note_lbl.add_theme_color_override("font_color", tint)

	_clear_choices()
	for ch_var: Variant in (st.get("choices", []) as Array):
		var ch: Dictionary = ch_var as Dictionary
		_choices_box.add_child(_build_decision_plate(ch, era, pal, disp_f, mono_f))

	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "crisis_alert" if (fam == "faustian_pact" or fam == "dramatic_twist") else "turn_advance")
	visible = true


func show_flashpoint(fp: Dictionary, era: int = 1) -> void:
	_modal_mode = "flashpoint"
	_current_id = str(fp.get("id", ""))
	_apply_safe_insets()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var dng: Color = pal["danger"] as Color

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 26, 26, 0.94, dng))
	HollowayThemeScript.apply_liquid_glass(_card, era, "modal")
	_badge_lbl.text = "INCIDENTE DE NEUTRALIDADE · MAPA AO VIVO"
	_badge_lbl.add_theme_color_override("font_color", dng)
	if disp_f != null:
		_badge_lbl.add_theme_font_override("font", disp_f)
		_title_lbl.add_theme_font_override("font", disp_f)

	_queue_lbl.text = str(fp.get("map_tag", "ALERTA DE GUERRA")).to_upper()
	_queue_lbl.add_theme_color_override("font_color", pal["warn"] as Color)
	if mono_f != null:
		_queue_lbl.add_theme_font_override("font", mono_f)

	_title_lbl.text = str(fp.get("title", "Incidente de Neutralidade"))
	_title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_desc_lbl.text = str(fp.get("description", ""))
	_desc_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)

	_lead_note_lbl.visible = true
	_lead_note_lbl.text = "Relógio pausado automaticamente · Como sua nação responderá a %s?" % str(fp.get("aggressor_name", "a potência agressora"))
	_lead_note_lbl.add_theme_color_override("font_color", pal["warn"] as Color)

	_clear_choices()
	for ch_var: Variant in (fp.get("choices", []) as Array):
		var ch: Dictionary = ch_var as Dictionary
		_choices_box.add_child(_build_decision_plate(ch, era, pal, disp_f, mono_f))

	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "crisis_alert")
	visible = true


func show_clarification_dispatch(disp: Dictionary, era: int = 1) -> void:
	_modal_mode = "clarification"
	_current_id = str(disp.get("id", ""))
	_apply_safe_insets()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var warn: Color = pal["warn"] as Color

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 26, 26, 0.94, warn))
	HollowayThemeScript.apply_liquid_glass(_card, era, "modal")
	_badge_lbl.text = "PEDIDO DE ESCLARECIMENTO · FOGO AMIGO"
	_badge_lbl.add_theme_color_override("font_color", warn)
	if disp_f != null:
		_badge_lbl.add_theme_font_override("font", disp_f)
		_title_lbl.add_theme_font_override("font", disp_f)

	_queue_lbl.text = str(disp.get("target_name", "EMBAIXADA")).to_upper()
	_queue_lbl.add_theme_color_override("font_color", pal["accent_secondary"] as Color)
	if mono_f != null:
		_queue_lbl.add_theme_font_override("font", mono_f)

	_title_lbl.text = str(disp.get("title", "Despacho Diplomático Urgente"))
	_title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_desc_lbl.text = str(disp.get("description", ""))
	_desc_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)

	_lead_note_lbl.visible = true
	_lead_note_lbl.text = "O embaixador de %s aguarda nota oficial da chancelaria:" % str(disp.get("target_name", "país vizinho"))
	_lead_note_lbl.add_theme_color_override("font_color", warn)

	_clear_choices()
	for ch_var: Variant in (disp.get("choices", []) as Array):
		var ch: Dictionary = ch_var as Dictionary
		_choices_box.add_child(_build_decision_plate(ch, era, pal, disp_f, mono_f))

	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "crisis_alert")
	visible = true


func show_inbound_dilemma(dil: Dictionary, era: int = 1) -> void:
	_modal_mode = "inbound_dilemma"
	_current_id = str(dil.get("id", ""))
	_apply_safe_insets()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var sec_col: Color = pal["accent_secondary"] as Color

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 26, 26, 0.94, sec_col))
	HollowayThemeScript.apply_liquid_glass(_card, era, "modal")
	_badge_lbl.text = str(dil.get("sender_badge", "MISSÃO DIPLOMÁTICA ESTRANGEIRA"))
	_badge_lbl.add_theme_color_override("font_color", sec_col)
	if disp_f != null:
		_badge_lbl.add_theme_font_override("font", disp_f)
		_title_lbl.add_theme_font_override("font", disp_f)

	_queue_lbl.text = "EMISSÁRIO EM SOLO"
	_queue_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if mono_f != null:
		_queue_lbl.add_theme_font_override("font", mono_f)

	_title_lbl.text = str(dil.get("title", "Proposta Diplomática Estrangeira"))
	_title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_desc_lbl.text = str(dil.get("description", ""))
	_desc_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)

	_lead_note_lbl.visible = true
	_lead_note_lbl.text = "Aceitar a proposta inclina o favorecimento diplomático ao bloco de %s." % str(dil.get("sender_name", "remetente"))
	_lead_note_lbl.add_theme_color_override("font_color", sec_col)

	_clear_choices()
	for ch_var: Variant in (dil.get("choices", []) as Array):
		var ch: Dictionary = ch_var as Dictionary
		_choices_box.add_child(_build_decision_plate(ch, era, pal, disp_f, mono_f))

	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "turn_advance")
	visible = true


func show_occupation_choice(occ: Dictionary, catalog: RefCounted, era: int = 1) -> void:
	_modal_mode = "occupation"
	var cid: String = str(occ.get("country_id", ""))
	_current_id = cid
	_apply_safe_insets()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var c_name: String = str(catalog.get_country(cid).get("name", cid.to_upper())) if catalog != null else cid.to_upper()

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 26, 26, 0.96, pal["accent"] as Color))
	_badge_lbl.text = "VITÓRIA DE INVASÃO · GOVERNADOR DE OCUPAÇÃO"
	_badge_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if disp_f != null:
		_badge_lbl.add_theme_font_override("font", disp_f)
		_title_lbl.add_theme_font_override("font", disp_f)

	_queue_lbl.text = c_name.to_upper()
	_queue_lbl.add_theme_color_override("font_color", pal["ok"] as Color)
	if mono_f != null:
		_queue_lbl.add_theme_font_override("font", mono_f)

	_title_lbl.text = "Doutrina de Ocupação em %s" % c_name
	_title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_desc_lbl.text = "Nossas forças assumiram o controle de %s. Defina o estatuto administrativo do território ocupado:" % c_name
	_desc_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	_lead_note_lbl.visible = true
	_lead_note_lbl.text = "Você poderá revisar esta doutrina depois na aba País."
	_lead_note_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)

	_clear_choices()
	var coop_ch: Dictionary = {
		"id": "cooperative",
		"label": "Administração Cooperativa (30% + $ 5M/T)",
		"description": "Governo civil moderado: entrega 30% dos recursos e $ 5M/turno sem exigir guarnição militar nem risco de rebelião.",
		"effects": {"treasury": 5.0, "approval": 2.0}
	}
	var ext_ch: Dictionary = {
		"id": "extractive",
		"label": "Extração Militar Forçada (70% + $ 12M/T)",
		"description": "Confisco máximo: entrega 70% dos recursos e $ 12M/turno, mas exige 1 Divisão livre de guarnição (ou gera revolta).",
		"effects": {"treasury": 12.0, "global_tension": 3.0}
	}
	_choices_box.add_child(_build_decision_plate(coop_ch, era, pal, disp_f, mono_f))
	_choices_box.add_child(_build_decision_plate(ext_ch, era, pal, disp_f, mono_f))

	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "turn_advance")
	visible = true


func show_alt_history_bulletins(bulletins: Array, era: int = 1) -> void:
	if bulletins.is_empty():
		return
	_modal_mode = "bulletin"
	_current_id = "alt_bulletin"
	_apply_safe_insets()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var sec_col: Color = pal["accent_secondary"] as Color

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 26, 26, 0.96, sec_col))
	_badge_lbl.text = "LINHA DIVERGENTE · IMPRENSA MUNDIAL 1938"
	_badge_lbl.add_theme_color_override("font_color", sec_col)
	if disp_f != null:
		_badge_lbl.add_theme_font_override("font", disp_f)
		_title_lbl.add_theme_font_override("font", disp_f)

	_queue_lbl.text = "%d VIRADA(S)" % bulletins.size()
	_queue_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if mono_f != null:
		_queue_lbl.add_theme_font_override("font", mono_f)

	var titles: Array[String] = []
	var bodies: Array[String] = []
	for b_var: Variant in bulletins:
		var b: Dictionary = b_var as Dictionary
		titles.append(str(b.get("title", "")))
		bodies.append("• %s\n%s" % [str(b.get("headline", "")), str(b.get("body", ""))])

	_title_lbl.text = " / ".join(PackedStringArray(titles))
	_title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_desc_lbl.text = "\n\n".join(PackedStringArray(bodies))
	_desc_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)

	_lead_note_lbl.visible = true
	_lead_note_lbl.text = "Os blocos geopolíticos, alianças e debates reagiram a esta nova ordem mundial."
	_lead_note_lbl.add_theme_color_override("font_color", pal["accent"] as Color)

	_clear_choices()
	var ack_btn: Button = Button.new()
	ack_btn.name = "AcknowledgeBulletinBtn"
	ack_btn.text = "ASSUMIR COMANDO NA NOVA ORDEM  ▸"
	ack_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ack_btn.custom_minimum_size = Vector2(0, 124)
	ack_btn.add_theme_font_size_override("font_size", 28)
	if disp_f != null:
		ack_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(ack_btn, era, pal["accent"] as Color, true, 22, 16, 16)
	ack_btn.pressed.connect(func() -> void:
		visible = false
		bulletin_acknowledged.emit()
	)
	UIFxScript.bind_button(ack_btn, _audio_mgr, "click")
	_choices_box.add_child(ack_btn)

	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "turn_advance")
	visible = true


func show_diplomatic_outcome(outcome: Dictionary, era: int = 1) -> void:
	if outcome.is_empty():
		return
	_modal_mode = "diplomatic_outcome"
	var tid: String = str(outcome.get("target_country_id", ""))
	var t_name: String = str(outcome.get("target_name", tid.to_upper()))
	var o_type: String = str(outcome.get("outcome_type", "treaty_signed"))
	var rounds: int = int(outcome.get("rounds_completed", 2))
	_current_id = tid
	_apply_safe_insets()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var ok_col: Color = pal["ok"] as Color
	var warn_col: Color = pal["warn"] as Color
	var acc_col: Color = pal["accent"] as Color
	var sec_col: Color = pal["accent_secondary"] as Color

	var tint: Color = ok_col
	var title_txt: String = "Tratado Bilateral Assinado com %s" % t_name
	var badge_txt: String = "MISSÃO DIPLOMÁTICA CONCLUÍDA · TRATADO"
	if o_type == "counterproposal":
		tint = sec_col
		title_txt = "Contraproposta Comercial Aceita com %s" % t_name
		badge_txt = "MISSÃO DIPLOMÁTICA CONCLUÍDA · COMÉRCIO"
	elif o_type == "refused_open_alliance":
		tint = warn_col
		title_txt = "%s Recusou Aliança Pública" % t_name
		badge_txt = "MISSÃO DIPLOMÁTICA · CANAL SECRETO ABERTO"

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 26, 26, 0.94, tint))
	HollowayThemeScript.apply_liquid_glass(_card, era, "modal")

	_badge_lbl.text = badge_txt
	_badge_lbl.add_theme_color_override("font_color", tint)
	if disp_f != null:
		_badge_lbl.add_theme_font_override("font", disp_f)
		_title_lbl.add_theme_font_override("font", disp_f)

	_queue_lbl.text = "%d RODADA(S)" % rounds
	_queue_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		_queue_lbl.add_theme_font_override("font", mono_f)

	_title_lbl.text = title_txt
	_title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_desc_lbl.text = str(outcome.get("message", ""))
	_desc_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)

	_lead_note_lbl.visible = true
	_lead_note_lbl.text = "Resumo oficial dos resultados obtidos pela comitiva diplomática:"
	_lead_note_lbl.add_theme_color_override("font_color", tint)

	_clear_choices()

	# Country header + Structured KPI result card
	var res_panel: PanelContainer = PanelContainer.new()
	res_panel.name = "DiplomaticOutcomeSummaryCard"
	res_panel.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 16, tint, 16))
	_choices_box.add_child(res_panel)

	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	res_panel.add_child(rv)

	var flag_row: HBoxContainer = HBoxContainer.new()
	flag_row.add_theme_constant_override("separation", 12)
	rv.add_child(flag_row)

	var ftex: Texture2D = ResourceCacheScript.get_texture(str(FLAG_PATHS.get(tid, "")))
	if ftex != null:
		var fr: TextureRect = TextureRect.new()
		fr.texture = ftex
		fr.custom_minimum_size = Vector2(54, 36)
		fr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		flag_row.add_child(fr)

	var stance_pt: String = _stance_label_pt(str(outcome.get("new_stance", "neutral")))
	var rel_delta: float = float(outcome.get("relation_delta", 0.0))
	var new_rel: float = float(outcome.get("new_relation", 0.0))
	var country_stat: Label = Label.new()
	country_stat.text = "%s  ·  Relação Atual: %+.0f (%s)" % [t_name.to_upper(), new_rel, stance_pt]
	country_stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	country_stat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	country_stat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	country_stat.add_theme_font_size_override("font_size", 25)
	country_stat.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if mono_f != null:
		country_stat.add_theme_font_override("font", mono_f)
	flag_row.add_child(country_stat)

	if rel_delta != 0.0:
		rv.add_child(IconRegistryScript.make_icon_label_row(
			"handshake",
			"Relação Bilateral: %+.0f pontos (%s)" % [rel_delta, stance_pt],
			ok_col if rel_delta > 0.0 else warn_col,
			pal["text_primary"] as Color,
			25,
			22
		))

	var tr_delta: float = float(outcome.get("treasury_delta", 0.0))
	if tr_delta != 0.0:
		rv.add_child(IconRegistryScript.make_icon_label_row(
			"treasury",
			"Dividendos Comerciais no Tesouro: +%s" % CurrencyFormatterScript.fmt(tr_delta),
			acc_col,
			pal["text_primary"] as Color,
			25,
			22
		))

	var res_amt: float = float(outcome.get("resource_amount", 0.0))
	var res_lbl: String = str(outcome.get("resource_label", ""))
	if res_amt > 0.0 and not res_lbl.is_empty():
		var res_icon: String = str(outcome.get("resource_key", "ore"))
		rv.add_child(IconRegistryScript.make_icon_label_row(
			res_icon,
			"Lote Estratégico Recebido: +%.0f %s" % [res_amt, res_lbl],
			ok_col,
			pal["text_primary"] as Color,
			25,
			22
		))

	var tens_delta: float = float(outcome.get("tension_delta", 0.0))
	if tens_delta != 0.0:
		rv.add_child(IconRegistryScript.make_icon_label_row(
			"globe",
			"Impacto na Tensão Global: %+.1f pontos" % tens_delta,
			ok_col if tens_delta < 0.0 else warn_col,
			pal["text_primary"] as Color,
			25,
			22
		))

	if bool(outcome.get("secret_pact_suggested", false)):
		rv.add_child(IconRegistryScript.make_icon_label_row(
			"spy",
			"Canal confidencial aberto: Acordo Comercial Secreto disponível ($ 14M).",
			warn_col,
			warn_col,
			24,
			22
		))

		var secret_btn: Button = Button.new()
		secret_btn.name = "DiplomaticOutcomeSecretPactBtn"
		secret_btn.text = "FIRMAR ACORDO SECRETO COM %s ($ 14M)" % t_name.to_upper()
		secret_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		secret_btn.custom_minimum_size = Vector2(0, 108)
		secret_btn.add_theme_font_size_override("font_size", 25)
		if disp_f != null:
			secret_btn.add_theme_font_override("font", disp_f)
		UIFxScript.style_secondary(secret_btn, era, warn_col)
		IconRegistryScript.apply_button_icon(secret_btn, "spy", warn_col)
		secret_btn.pressed.connect(func() -> void:
			visible = false
			diplomatic_secret_pact_requested.emit(tid)
		)
		UIFxScript.bind_button(secret_btn, _audio_mgr, "click")
		_choices_box.add_child(secret_btn)

	var ok_btn: Button = Button.new()
	ok_btn.name = "AcknowledgeDiplomaticOutcomeBtn"
	ok_btn.text = "CONFIRMAR RESULTADO DA MISSÃO"
	ok_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok_btn.custom_minimum_size = Vector2(0, 116)
	ok_btn.add_theme_font_size_override("font_size", 27)
	if disp_f != null:
		ok_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(ok_btn, era, tint, true, 20, 14, 16)
	IconRegistryScript.apply_button_icon(ok_btn, "check", Color("#0D1014"))
	ok_btn.pressed.connect(func() -> void:
		visible = false
		bulletin_acknowledged.emit()
	)
	UIFxScript.bind_button(ok_btn, _audio_mgr, "click")
	_choices_box.add_child(ok_btn)

	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "turn_advance")
	visible = true


static func _stance_label_pt(stance: String) -> String:
	match stance:
		"allied":
			return "Aliado"
		"friendly":
			return "Amigável"
		"tense":
			return "Tenso"
		"hostile":
			return "Hostil"
		_:
			return "Neutro"


func _build_decision_plate(choice: Dictionary, era: int, pal: Dictionary, disp_f: Font, mono_f: Font) -> PanelContainer:
	var ch_id: String = str(choice.get("id", ""))
	var effects: Dictionary = choice.get("effects", {}) as Dictionary

	var wrapper: PanelContainer = PanelContainer.new()
	wrapper.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	var act_btn: Button = Button.new()
	act_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_btn.custom_minimum_size = Vector2(0, 128)
	UIFxScript.style_secondary(act_btn, era, pal["accent"] as Color, pal["text_primary"] as Color, 0, 0, 16)
	act_btn.pressed.connect(func() -> void:
		visible = false
		if _modal_mode == "random_event":
			random_event_choice_selected.emit(_current_id, ch_id)
		elif _modal_mode == "storylet":
			storylet_choice_selected.emit(_current_id, ch_id)
		elif _modal_mode == "flashpoint":
			flashpoint_choice_selected.emit(_current_id, ch_id)
		elif _modal_mode == "clarification":
			clarification_choice_selected.emit(_current_id, ch_id)
		elif _modal_mode == "inbound_dilemma":
			inbound_dilemma_choice_selected.emit(_current_id, ch_id)
		elif _modal_mode == "occupation":
			occupation_choice_selected.emit(_current_id, ch_id)
		else:
			choice_selected.emit(_current_id, ch_id)
	)
	UIFxScript.bind_button(act_btn, _audio_mgr, "click")
	wrapper.add_child(act_btn)

	var cm: MarginContainer = MarginContainer.new()
	cm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cm.add_theme_constant_override("margin_left", 22)
	cm.add_theme_constant_override("margin_right", 22)
	cm.add_theme_constant_override("margin_top", 18)
	cm.add_theme_constant_override("margin_bottom", 18)
	wrapper.add_child(cm)

	var cv: VBoxContainer = VBoxContainer.new()
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_theme_constant_override("separation", 8)
	cm.add_child(cv)

	var top_r: HBoxContainer = HBoxContainer.new()
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(top_r)

	var title_lbl: Label = Label.new()
	title_lbl.text = str(choice.get("label", "Decisão")).to_upper()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.add_theme_font_size_override("font_size", 30)
	title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	top_r.add_child(title_lbl)

	var arrow_lbl: Label = Label.new()
	arrow_lbl.text = "EXECUTAR ▸"
	arrow_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_lbl.add_theme_font_size_override("font_size", 24)
	arrow_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if disp_f != null:
		arrow_lbl.add_theme_font_override("font", disp_f)
	top_r.add_child(arrow_lbl)

	var desc_lbl: Label = Label.new()
	desc_lbl.text = str(choice.get("description", ""))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.add_theme_font_size_override("font_size", 25)
	desc_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	cv.add_child(desc_lbl)

	var has_scar: bool = bool(choice.get("adds_permanent_scar", false)) or not (choice.get("memory_tags_add", []) as Array).is_empty()
	if has_scar:
		var scar_row: HBoxContainer = IconRegistryScript.make_icon_label_row(
			"scroll",
			"Grava Memória Histórica permanente (ecoará nas próximas Eras)",
			pal["warn"] as Color,
			pal["warn"] as Color,
			23,
			22
		)
		scar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(scar_row)

	if bool(choice.get("tilts_favor_to_sender", false)):
		var fav_row: HBoxContainer = IconRegistryScript.make_icon_label_row(
			"handshake",
			"Inclina favorecimento diplomático ao bloco remetente",
			pal["accent_secondary"] as Color,
			pal["accent_secondary"] as Color,
			23,
			22
		)
		fav_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(fav_row)

	var flow: HFlowContainer = HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 8)
	cv.add_child(flow)

	for eff_key: String in effects.keys():
		if eff_key == "unlock_random_part":
			_add_special_chip(flow, "Patente +1 Peça", pal["ok"] as Color, mono_f)
			continue
		if eff_key == "schedule_loan_repayment":
			_add_special_chip(flow, "Retorno +$ 36M em 4T", pal["ok"] as Color, mono_f)
			continue
		if eff_key == "accelerate_queue":
			_add_special_chip(flow, "Fila Fábrica -1T", pal["ok"] as Color, mono_f)
			continue
		if eff_key == "betray_bloc":
			_add_special_chip(flow, "Paz Separada (Neutro)", pal["warn"] as Color, mono_f)
			continue
		if eff_key == "open_hostile_war":
			_add_special_chip(flow, "Abre Frente Militar", pal["danger"] as Color, mono_f)
			continue
		if eff_key == "open_war_aggressor":
			_add_special_chip(flow, "Guerra contra Agressor", pal["danger"] as Color, mono_f)
			continue
		if eff_key == "impose_aggressor_embargo":
			_add_special_chip(flow, "Embargo Comercial", pal["warn"] as Color, mono_f)
			continue
		if eff_key == "escort_patrol_bonus":
			_add_special_chip(flow, "Escolta Naval Ativa", pal["ok"] as Color, mono_f)
			continue

		var val: float = float(effects[eff_key])
		if is_zero_approx(val):
			continue
		var meta: Dictionary = EFFECT_META.get(eff_key, {"label": eff_key, "suffix": "", "invert": false}) as Dictionary
		var is_positive_outcome: bool = (val < 0.0) if bool(meta["invert"]) else (val > 0.0)
		var chip_col: Color = (pal["ok"] if is_positive_outcome else pal["danger"]) as Color

		var chip_txt: String = ""
		if eff_key == "treasury":
			chip_txt = "%s %s" % [str(meta["label"]), CurrencyFormatterScript.fmt(val, true)]
		else:
			chip_txt = "%s %+.0f%s" % [str(meta["label"]), val, str(meta["suffix"])]
		_add_special_chip(flow, chip_txt, chip_col, mono_f)

	return wrapper


func _add_special_chip(flow: HFlowContainer, text_str: String, col: Color, mono_f: Font) -> void:
	var chip_lbl: Label = Label.new()
	chip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_lbl.text = text_str
	chip_lbl.add_theme_font_size_override("font_size", 24)
	chip_lbl.add_theme_color_override("font_color", col)
	if mono_f != null:
		chip_lbl.add_theme_font_override("font", mono_f)
	flow.add_child(chip_lbl)
