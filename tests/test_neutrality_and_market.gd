class_name TestNeutralityAndMarket
extends RefCounted
## Suíte 16 (v0.9): Diplomacia Viva & Neutralidade Pressionada —
## 6 Flashpoints Animados no Mapa 3D, Voos Diplomáticos Inbound da IA,
## Pedidos de Esclarecimento (Fogo Amigo), Mercado sob Ultimato de Embargo,
## Doutrina de Ocupação e Ministros Geracionais (Nomes + Biografias 1950/2025).

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const NeutralityFlashpointsScript = preload("res://core/neutrality_flashpoints.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const MarketSystemScript = preload("res://core/market_system.gd")
const WeeklyClockSystemScript = preload("res://core/weekly_clock_system.gd")

const UnitMiniatures3DScript = preload("res://scenes/map/unit_miniatures_3d.gd")
const CrisisModalScript = preload("res://scenes/ui/crisis_modal.gd")
const CabinetTabScript = preload("res://scenes/ui/cabinet_tab.gd")


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	t.assert_true(catalog.load_all(), "Catálogo deve carregar para testes de Neutralidade, Inbound e Mercado")

	var fp_count: int = 0
	var cf_count: int = 0
	for item_v: Variant in catalog.neutrality_flashpoints:
		var it: Dictionary = item_v as Dictionary
		if str(it.get("kind", "")) == "neutrality_flashpoint":
			fp_count += 1
		elif str(it.get("kind", "")) == "clarification_dispatch":
			cf_count += 1
	t.assert_eq(fp_count, 6, "neutrality_flashpoints.json deve conter exatamente 6 Incidentes de Neutralidade")
	t.assert_eq(cf_count, 4, "neutrality_flashpoints.json deve conter exatamente 4 Despachos de Esclarecimento (Fogo Amigo)")

	var anchors_file: FileAccess = FileAccess.open("res://assets/map/map_anchors.json", FileAccess.READ)
	var anchors: Dictionary = (JSON.parse_string(anchors_file.get_as_text()) as Dictionary).get("countries", {}) as Dictionary
	anchors_file.close()

	# 1. Animated Neutrality Flashpoint: Brazilian Merchant Convoy Torpedoed on Route to Switzerland!
	var st_bra: RefCounted = GameStateScript.create_new("bra", catalog, 194012)
	st_bra.global_tension = 66.0
	st_bra.flashpoint_cooldown_turns = 0
	var fp_convoy: Dictionary = NeutralityFlashpointsScript.try_trigger_flashpoint(st_bra, catalog, "fp_convoy_torpedoed")
	t.assert_false(fp_convoy.is_empty(), "Deve disparar o Flashpoint 'fp_convoy_torpedoed' para o Brasil neutro")
	t.assert_eq(str(fp_convoy.get("phase", "")), "animating_on_map", "Flashpoint recém-disparado deve iniciar na fase 'animating_on_map'")
	t.assert_true(str(fp_convoy.get("description", "")).find("{") == -1, "Descrição do Flashpoint não pode ter tokens sem interpolação")

	# Verify 3D Map Actors (Convoy Ship + Submarine + Blast Ring) during animation
	var minis: Node3D = UnitMiniatures3DScript.new()
	minis.call("_ready")
	minis.call("rebuild_miniatures", st_bra, catalog, anchors)
	NeutralityFlashpointsScript.advance_flashpoint_animation(st_bra, 0.8)
	minis.call("_process", 0.05)
	var fp_root: Node3D = minis.get_node("FlashpointRoot") as Node3D
	var convoy_node: Node3D = fp_root.get_node("FlashpointConvoyShip") as Node3D
	var sub_node: Node3D = fp_root.get_node("FlashpointSubmarine") as Node3D
	var blast_ring: MeshInstance3D = fp_root.get_node("FlashpointBlastRing") as MeshInstance3D
	t.assert_true(convoy_node.visible and sub_node.visible, "Durante o incidente de comboio, navio mercante e submarino devem ficar visíveis no mapa 3D")

	# Advance past impact (>= 65% of 2.2s animation -> 1.6s total) -> Blast Ring appears, then completes into awaiting_decision!
	NeutralityFlashpointsScript.advance_flashpoint_animation(st_bra, 0.8)
	minis.call("_process", 0.05)
	t.assert_true(blast_ring.visible, "No momento do impacto do torpedo, anel tático discreto deve aparecer no ponto de interceptação")

	var finish_step: Dictionary = NeutralityFlashpointsScript.advance_flashpoint_animation(st_bra, 1.0)
	t.assert_true(bool(finish_step.get("completed_animation", false)), "Animação do Flashpoint deve concluir em tempo determinístico")
	t.assert_eq(str((st_bra.active_flashpoint as Dictionary).get("phase", "")), "awaiting_decision", "Após animação, Flashpoint deve entrar em 'awaiting_decision'")
	t.assert_true(WeeklyClockSystemScript._is_clock_blocked_by_modal(st_bra), "Flashpoint em 'awaiting_decision' deve pausar/bloquear o relógio semanal")

	# Test Choice 1: Enter War against Aggressor
	var agg_id: String = str((st_bra.active_flashpoint as Dictionary).get("aggressor_id", ""))
	var res_war: Dictionary = NeutralityFlashpointsScript.resolve_flashpoint(st_bra, catalog, "fp_convoy_torpedoed", "enter_war")
	t.assert_true(bool(res_war.get("ok", false)), "Escolha 'enter_war' deve resolver o incidente")
	t.assert_true(st_bra.active_flashpoint == null, "active_flashpoint deve ser limpo após resolução")
	t.assert_true(DiplomacySystemScript.has_active_front_against(st_bra, agg_id), "Responder 'enter_war' deve abrir frente de guerra contra o agressor (%s)" % agg_id)

	# Test Choice 2 & 3 on fresh neutral Brazil: Escort + Absorb Neutrality + Embargo Ultimatum blocking Global Market
	var st_bra2: RefCounted = GameStateScript.create_new("bra", catalog, 194015)
	st_bra2.global_tension = 64.0
	NeutralityFlashpointsScript.try_trigger_flashpoint(st_bra2, catalog, "fp_embargo_ultimatum")
	NeutralityFlashpointsScript.complete_flashpoint_animation_immediately(st_bra2)
	var emb_agg: String = str((st_bra2.active_flashpoint as Dictionary).get("aggressor_id", ""))
	var res_emb: Dictionary = NeutralityFlashpointsScript.resolve_flashpoint(st_bra2, catalog, "fp_embargo_ultimatum", "escort_reparation")
	t.assert_true(bool(res_emb.get("ok", false)), "Ultimato de Embargo com recusa deve resolver")
	t.assert_true(bool(st_bra2.embargoed_by_countries.get(emb_agg, false)), "Desafiar ultimato comercial deve gravar embargo do agressor em embargoed_by_countries")

	# Confirm MarketSystem blocks embargoed nation with explicit 'BLOQUEADO · ULTIMATO DE EMBARGO'
	var found_emb_blocked: bool = false
	for rk: String in ["ore", "oil", "food"]:
		for off_v: Variant in MarketSystemScript.list_offers(st_bra2, catalog, rk):
			var off: Dictionary = off_v as Dictionary
			if str(off.get("country_id", "")) == emb_agg:
				t.assert_true(bool(off.get("blocked", false)), "País em ultimato de embargo deve aparecer BLOQUEADO no Mercado Global")
				t.assert_contains(str(off.get("tier_label", "")), "EMBARGO", "Rótulo do mercado deve indicar bloqueio por embargo")
				found_emb_blocked = true
				break
		if found_emb_blocked:
			break
	t.assert_true(found_emb_blocked, "Ultimato de embargo deve impactar o Mercado Global do país agressor")

	# 2. AI-Initiated Inbound Diplomatic Flight + 3D Inbound Plane + Bloc Favor Tilt
	var st_inb: RefCounted = GameStateScript.create_new("bra", catalog, 194022)
	var inb_start: Dictionary = DiplomacySystemScript.try_start_inbound_ai_mission(st_inb, catalog, "usa", true)
	t.assert_true(bool(inb_start.get("ok", false)), "Potência estrangeira (EUA) deve iniciar voo diplomático inbound")
	t.assert_true(typeof(st_inb.active_inbound_diplomatic_mission) == TYPE_DICTIONARY, "active_inbound_diplomatic_mission deve ficar ativo")

	minis.call("rebuild_miniatures", st_inb, catalog, anchors)
	DiplomacySystemScript.advance_inbound_ai_mission(st_inb, catalog, 1.0)
	minis.call("_process", 0.05)
	var inb_plane: Node3D = minis.get_node("InboundDiplomacyRoot/InboundPlane") as Node3D
	t.assert_true(inb_plane.visible, "Avião diplomático inbound da IA deve estar visível no mapa 3D durante o voo")
	minis.free()

	var inb_land: Dictionary = DiplomacySystemScript.advance_inbound_ai_mission(st_inb, catalog, 2.0)
	t.assert_true(bool(inb_land.get("completed", false)), "Voo inbound da IA deve pousar e abrir dilema bilateral")
	t.assert_true(typeof(st_inb.pending_inbound_dilemma) == TYPE_DICTIONARY, "Pouso de emissário estrangeiro deve preencher pending_inbound_dilemma")
	t.assert_true(WeeklyClockSystemScript._is_clock_blocked_by_modal(st_inb), "pending_inbound_dilemma deve pausar/bloquear o relógio semanal")

	var usa_rel_pre: float = float((st_inb.ai_nations["usa"] as Dictionary)["relation_with_player"])
	var dil_d: Dictionary = st_inb.pending_inbound_dilemma as Dictionary
	# Normalize dilemma to dilem_patent_swap (neutral base effects) so we verify pure inbound bloc-favor shift cleanly
	var clean_dil: Dictionary = catalog.get_random_event("dilem_patent_swap")
	clean_dil["sender_country_id"] = "usa"
	clean_dil["sender_name"] = "Estados Unidos"
	clean_dil["sender_bloc"] = "allies"
	clean_dil["is_inbound_mission"] = true
	(clean_dil["choices"] as Array)[0]["tilts_favor_to_sender"] = true
	st_inb.pending_inbound_dilemma = clean_dil
	var deu_rel_pre: float = float((st_inb.ai_nations["deu"] as Dictionary)["relation_with_player"])
	var accept_ch_id: String = str(((clean_dil.get("choices", []) as Array)[0] as Dictionary).get("id", ""))
	var inb_res: Dictionary = DiplomacySystemScript.resolve_inbound_dilemma(st_inb, catalog, str(clean_dil["id"]), accept_ch_id)
	t.assert_true(bool(inb_res.get("ok", false)) and bool(inb_res.get("favor_tilted", false)), "Aceitar proposta de emissário dos EUA deve inclinar favorecimento")
	t.assert_eq(str(st_inb.bloc_alignment_support.get("target_bloc", "")), "allies", "Aceitar proposta dos EUA sendo neutro deve inclinar bloc_alignment_support para 'allies'")
	t.assert_true(float((st_inb.ai_nations["usa"] as Dictionary)["relation_with_player"]) > usa_rel_pre, "Aceitar proposta inbound deve elevar relação bilateral com os EUA")
	t.assert_true(float((st_inb.ai_nations["deu"] as Dictionary)["relation_with_player"]) < deu_rel_pre, "Aceitar proposta dos Aliados deve irritar o bloco rival (Alemanha)")

	# 3. Accidental Friendly-Fire Clarification Dispatch
	var st_cf: RefCounted = GameStateScript.create_new("gbr", catalog, 194030)
	st_cf.global_tension = 58.0
	st_cf.clarification_cooldown_turns = 0
	var cf_d: Dictionary = NeutralityFlashpointsScript.try_trigger_clarification_dispatch(st_cf, catalog, "cf_naval_fog_strike")
	t.assert_false(cf_d.is_empty(), "Deve disparar despacho de fogo amigo 'cf_naval_fog_strike'")
	t.assert_true(WeeklyClockSystemScript._is_clock_blocked_by_modal(st_cf), "Despacho de esclarecimento pendente deve pausar/bloquear o relógio")
	var cf_target: String = str(cf_d.get("target_id", ""))
	var cf_rel_pre: float = float((st_cf.ai_nations[cf_target] as Dictionary)["relation_with_player"])
	var cf_res: Dictionary = NeutralityFlashpointsScript.resolve_clarification_dispatch(st_cf, catalog, "cf_naval_fog_strike", "indemnify_apologize")
	t.assert_true(bool(cf_res.get("ok", false)) and st_cf.pending_clarification_dispatch == null, "Indenizar e pedir desculpas deve resolver e limpar o despacho")
	t.assert_true(float((st_cf.ai_nations[cf_target] as Dictionary)["relation_with_player"]) > cf_rel_pre, "Pedido oficial de desculpas + indenização deve recuperar relação bilateral")

	# 4. Generational Ministers (ALL 16 renew both name & bio across Era 1 -> Era 2 -> Era 3) + CabinetTab UI
	var renewed_count: int = 0
	for m_v: Variant in catalog.ministers:
		var mid: String = str((m_v as Dictionary).get("id", ""))
		var m1: Dictionary = catalog.get_minister_for_era(mid, 1)
		var m2: Dictionary = catalog.get_minister_for_era(mid, 2)
		var m3: Dictionary = catalog.get_minister_for_era(mid, 3)
		if str(m1["name"]) != str(m2["name"]) and str(m2["name"]) != str(m3["name"]) and str(m1["bio"]) != str(m2["bio"]) and str(m2["bio"]) != str(m3["bio"]):
			renewed_count += 1
	t.assert_eq(renewed_count, catalog.ministers.size(), "Todos os %d ministros devem renovar tanto nome quanto biografia em 1950 (Era II) e 2025 (Era III)" % catalog.ministers.size())

	var cab_ui: Control = CabinetTabScript.new()
	cab_ui.call("_ready")
	st_bra.apply_phase_setup(3)
	cab_ui.call("refresh", st_bra, catalog)
	cab_ui.set("page", "defense")
	cab_ui.call("refresh", st_bra, catalog)
	var def_bio_node: Label = cab_ui.find_child("MinisterBio_defense", true, false) as Label
	t.assert_true(def_bio_node != null and not def_bio_node.text.is_empty(), "CabinetTab deve exibir a biografia geracional diretamente no cartão do ministro")
	t.assert_eq(_count_fonts_below_22(cab_ui), 0, "CabinetTab com biografias geracionais deve manter 100% das fontes >= 22px")
	cab_ui.free()

	# 5. CrisisModal UI Typography >= 22px on Flashpoint, Clarification & Inbound Dilemma modes
	var cm: Control = CrisisModalScript.new()
	cm.call("_ready")
	cm.call("show_flashpoint", fp_convoy, 1)
	t.assert_eq(_count_fonts_below_22(cm), 0, "CrisisModal em modo Flashpoint deve manter 100% das fontes >= 22px")
	cm.call("show_clarification_dispatch", cf_d, 1)
	t.assert_eq(_count_fonts_below_22(cm), 0, "CrisisModal em modo Pedido de Esclarecimento deve manter 100% das fontes >= 22px")
	cm.call("show_inbound_dilemma", dil_d, 1)
	t.assert_eq(_count_fonts_below_22(cm), 0, "CrisisModal em modo Missão Diplomática Inbound deve manter 100% das fontes >= 22px")
	cm.free()


static func _count_fonts_below_22(root: Node) -> int:
	var violations: int = 0
	if root is Label:
		var lbl: Label = root as Label
		if lbl.has_theme_font_size_override("font_size") and lbl.get_theme_font_size("font_size") < 22:
			violations += 1
	elif root is Button:
		var btn: Button = root as Button
		if not btn.text.is_empty() and btn.has_theme_font_size_override("font_size") and btn.get_theme_font_size("font_size") < 22:
			violations += 1
	for ch: Node in root.get_children():
		violations += _count_fonts_below_22(ch)
	return violations
