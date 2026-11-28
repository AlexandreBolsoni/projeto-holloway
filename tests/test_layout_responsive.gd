class_name TestLayoutResponsive
extends RefCounted

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const CandidacySystemScript = preload("res://core/candidacy_system.gd")
const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const GradientProgressBarScript = preload("res://scenes/ui/components/gradient_progress_bar.gd")
const MainScene = preload("res://scenes/main.tscn")


static func run(t: RefCounted, tree: SceneTree) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()

	# 0. Verify 3-Era Palettes, Clean Rounded StyleBoxFlat Surfaces (Zero L-Border Leak), Fonts & Click SFX
	var pal1: Dictionary = HollowayThemeScript.get_era_palette(1)
	var pal2: Dictionary = HollowayThemeScript.get_era_palette(2)
	var pal3: Dictionary = HollowayThemeScript.get_era_palette(3)
	t.assert_contains(str(pal1.get("era_name", "")), "Aço & Pólvora", "Era I deve chamar-se 'Era I · Aço & Pólvora'")
	t.assert_contains(str(pal2.get("era_name", "")), "Cortina & Átomo", "Era II deve chamar-se 'Era II · Cortina & Átomo'")
	t.assert_contains(str(pal3.get("era_name", "")), "Malha & Órbita", "Era III deve chamar-se 'Era III · Malha & Órbita'")
	t.assert_eq((pal1["accent"] as Color).to_html(false).to_upper(), "C9A24D", "Acento da Era I deve ser #C9A24D")
	t.assert_eq((pal2["accent"] as Color).to_html(false).to_upper(), "E08238", "Acento da Era II deve ser #E08238")
	t.assert_eq((pal3["accent"] as Color).to_html(false).to_upper(), "3CCEE8", "Acento da Era III deve ser #3CCEE8")

	for era_i: int in [1, 2, 3]:
		var plate_sb: StyleBox = HollowayThemeScript.make_tactical_plate(era_i, false, 18)
		t.assert_true(plate_sb is StyleBoxFlat, "Superfície da Era %d deve usar StyleBoxFlat moderno arredondado" % era_i)
		if plate_sb is StyleBoxFlat:
			var flat_p: StyleBoxFlat = plate_sb as StyleBoxFlat
			t.assert_true(flat_p.corner_radius_top_left >= 14, "Superfície da Era %d deve ter cantos suaves (>= 14px)" % era_i)
			t.assert_true(flat_p.border_width_left == flat_p.border_width_bottom and flat_p.border_width_bottom <= 1, "Superfície da Era %d não pode vazar borda em 'L' colorida na base" % era_i)
			t.assert_true(flat_p.shadow_size > 0, "Superfície da Era %d deve usar sombra real escura" % era_i)
		var btn_sb: StyleBox = HollowayThemeScript.make_primary_button(era_i)
		t.assert_true(btn_sb is StyleBoxFlat, "Botão Primário da Era %d deve usar StyleBoxFlat arredondado" % era_i)
		t.assert_true(HollowayThemeScript.get_font_display(era_i) != null, "Fonte de exibição da Era %d deve carregar offline" % era_i)
	t.assert_true(HollowayThemeScript.get_font_mono() != null, "Fonte tabular/mono deve carregar offline")

	var state: RefCounted = GameStateScript.create_new("bra", catalog, 193901)
	state.active_warnings.append({
		"crisis_id": "cri_epidemic_outbreak",
		"turns_remaining": 2,
		"triggered_on_turn": 1,
		"title": "Alerta Epidemiológico",
		"message": "Teste de alerta antecipado de 2 turnos."
	})
	BlocAIScript.open_front(state, catalog, "deu")

	var main: Control = MainScene.instantiate() as Control
	tree.root.add_child(main)
	await tree.process_frame

	var title_screen: Control = main.get_node("TitleScreen") as Control
	var ns: Control = main.get_node("NationSelect") as Control
	var candidacy_screen: Control = main.get_node("CandidacyScreen") as Control
	var advisor_overlay: Control = main.get_node("AdvisorLayer/AdvisorOverlay") as Control

	# 1. TitleScreen Fullscreen & Thumb-Zone Check across 9:16 (1080x1920) and 19.5:9 (1080x2340)
	var resolutions: Array = [
		{"label": "9:16 (1080x1920)", "size": Vector2(1080.0, 1920.0), "min_touch_h": 400.0},
		{"label": "19.5:9 (1080x2340)", "size": Vector2(1080.0, 2340.0), "min_touch_h": 720.0}
	]

	for cfg_var: Variant in resolutions:
		var cfg: Dictionary = cfg_var as Dictionary
		var res_lbl: String = str(cfg["label"])
		var vp_sz: Vector2 = cfg["size"] as Vector2
		main.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		main.position = Vector2.ZERO
		main.size = vp_sz
		main.call("_on_viewport_resized")
		await tree.process_frame
		await tree.process_frame

		var new_btn: Button = title_screen.find_child("NewCareerButton", true, false) as Button
		t.assert_true(new_btn != null, "[%s] Botão Nova Carreira deve existir na TitleScreen" % res_lbl)
		if new_btn != null:
			var r_new: Rect2 = new_btn.get_global_rect()
			t.assert_true(r_new.size.y >= 120.0, "[%s] Botão principal da TitleScreen deve ter >= 120px de altura (obtido %.0fpx)" % [res_lbl, r_new.size.y])
			t.assert_true(r_new.get_center().y >= vp_sz.y * 0.56, "[%s] Botões da TitleScreen devem ancorar na zona inferior do polegar" % res_lbl)
		t.assert_true(_count_gradient_bars(title_screen) >= 1, "[%s] TitleScreen deve usar GradientProgressBar contínua das 3 Eras" % res_lbl)
		_assert_min_font_size(t, title_screen, 22, "%s · TitleScreen" % res_lbl)

	# 2. NationSelect Accordion + Mini GradientProgressBars + Calibrated Font Sizes
	main.call("_show_nation_select")
	await tree.process_frame
	if advisor_overlay.visible:
		advisor_overlay.call("_close_overlay")
	await tree.process_frame

	var bra_start: Node = ns.find_child("StartPrologue_bra", true, false)
	var deu_start_before: Node = ns.find_child("StartPrologue_deu", true, false)
	t.assert_true(bra_start != null and deu_start_before == null, "NationSelect deve expandir apenas 1 dossiê por vez (acordeão)")
	t.assert_true(_count_gradient_bars(ns) >= 3, "NationSelect expandido deve exibir mini GradientProgressBars contínuas")
	_assert_min_font_size(t, ns, 22, "NationSelect")

	var expand_deu: Button = ns.find_child("ExpandNation_deu", true, false) as Button
	if expand_deu != null:
		expand_deu.pressed.emit()
		await tree.process_frame
		var deu_start_after: Node = ns.find_child("StartPrologue_deu", true, false)
		var bra_start_after: Node = ns.find_child("StartPrologue_bra", true, false)
		t.assert_true(deu_start_after != null and bra_start_after == null, "Tocar em outra nação deve expandir seu dossiê e recolher o anterior")

	# 3. CandidacyScreen Continuous GradientProgressBar + Inauguration Centered Pop-up Modal
	main.call("_on_open_candidacy_prologue", "bra")
	await tree.process_frame
	if advisor_overlay.visible:
		advisor_overlay.call("_close_overlay")
	await tree.process_frame

	t.assert_true(_count_gradient_bars(candidacy_screen) >= 1, "CandidacyScreen deve usar GradientProgressBar contínua na intenção de voto")
	_assert_min_font_size(t, candidacy_screen, 22, "CandidacyScreen · Debate")

	var cand_sess: Dictionary = candidacy_screen.get("_session") as Dictionary
	for _step_i: int in range(5):
		var pick_id: String = CandidacySystemScript.get_choice_id_for_stance(cand_sess, catalog, "promise")
		CandidacySystemScript.answer_debate(cand_sess, catalog, pick_id)
	candidacy_screen.call("_refresh_view", false)
	await tree.process_frame
	await tree.process_frame

	var inaug_backdrop: Control = candidacy_screen.find_child("InaugurationModalBackdrop", true, false) as Control
	var inaug_card: Control = candidacy_screen.find_child("InaugurationModalCard", true, false) as Control
	var start_mandate_btn: Button = candidacy_screen.find_child("StartMandateButton", true, false) as Button
	t.assert_true(inaug_backdrop != null and inaug_backdrop.visible, "Resumo de Posse deve abrir em Pop-up/Modal sobre backdrop escurecido")
	t.assert_true(inaug_card != null, "InaugurationModalCard centralizado deve existir no resumo de posse")
	t.assert_true(start_mandate_btn != null and start_mandate_btn.custom_minimum_size.y >= 120.0, "Botão Assumir Governo no modal deve ter >= 120px")
	if inaug_card != null:
		var r_icard: Rect2 = inaug_card.get_global_rect()
		t.assert_true(r_icard.get_center().y >= main.size.y * 0.35 and r_icard.get_center().y <= main.size.y * 0.68, "Modal de Posse deve ficar centralizado verticalmente (sem deixar metade inferior morta)")
	_assert_min_font_size(t, candidacy_screen, 22, "CandidacyScreen · Modal de Posse")

	# 4. Enter Campaign & Verify Era Audio Routing
	main.enter_campaign(state)
	await tree.process_frame
	if advisor_overlay.visible:
		advisor_overlay.call("_close_overlay")
	await tree.process_frame

	var aud_mgr: RefCounted = main.get("_audio_mgr") as RefCounted
	aud_mgr.call("set_era_music", 1, 0.0)
	t.assert_eq(str(aud_mgr.call("get_click_sfx_key")), "click_era1", "Era I deve acionar som tátil click_era1")
	aud_mgr.call("set_era_music", 2, 0.0)
	t.assert_eq(str(aud_mgr.call("get_click_sfx_key")), "click_era2", "Era II deve acionar relé metálico click_era2")
	aud_mgr.call("set_era_music", 3, 0.0)
	t.assert_eq(str(aud_mgr.call("get_click_sfx_key")), "click_era3", "Era III deve acionar pulso limpo click_era3")
	aud_mgr.call("set_era_music", 1, 0.0)

	# 5. Validate Edge-to-Edge Map (100% Viewport, Zero Squashing, Zero Empty Bands), Floating HUD & All Tabs in 9:16 and 19.5:9
	for cfg_var2: Variant in resolutions:
		var cfg2: Dictionary = cfg_var2 as Dictionary
		var label: String = str(cfg2["label"])
		var vp_size: Vector2 = cfg2["size"] as Vector2
		var min_touch_h: float = float(cfg2["min_touch_h"])

		main.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		main.position = Vector2.ZERO
		main.size = vp_size
		main.call("_on_viewport_resized")
		await tree.process_frame
		await tree.process_frame

		var map_vp_cont: SubViewportContainer = main.get_node("GameShell/MapViewportContainer") as SubViewportContainer
		var world_map: Node2D = map_vp_cont.get_child(0).get_child(0) as Node2D
		var top_hud: Control = main.get_node("GameShell/TopHud") as Control
		var stage: Control = main.get_node("GameShell/Stage") as Control
		var bottom_nav: Control = main.get_node("GameShell/BottomNav") as Control

		var r_map_vp: Rect2 = map_vp_cont.get_global_rect()
		var r_top: Rect2 = top_hud.get_global_rect()
		var r_stage: Rect2 = stage.get_global_rect()
		var r_nav: Rect2 = bottom_nav.get_global_rect()

		# 5A. MapViewportContainer spans 100% Edge-to-Edge of the screen
		t.assert_near(r_map_vp.position.x, 0.0, 1.0, "[%s] Mapa Edge-to-Edge deve começar em X=0" % label)
		t.assert_near(r_map_vp.position.y, 0.0, 1.0, "[%s] Mapa Edge-to-Edge deve começar no topo absoluto Y=0" % label)
		t.assert_near(r_map_vp.size.x, vp_size.x, 1.0, "[%s] Mapa Edge-to-Edge deve cobrir 100%% da largura" % label)
		t.assert_near(r_map_vp.size.y, vp_size.y, 1.0, "[%s] Mapa Edge-to-Edge deve cobrir 100%% da altura (até a base)" % label)

		# 5B. Zoom all the way out and verify uniform 1:1 camera zoom (no squashing) & unlocked vertical pan bounds
		for _zi: int in range(12):
			world_map.call("zoom_camera", 2.5)
		var cam2d: Camera2D = world_map.get("_camera_2d") as Camera2D
		cam2d.call("enforce_bounds_immediate")
		var cam_zoom: Vector2 = world_map.call("get_camera_zoom") as Vector2
		var pan_y_bounds: Vector2 = cam2d.call("get_vertical_pan_bounds", cam_zoom.x) as Vector2
		t.assert_near(cam_zoom.x, cam_zoom.y, 0.001, "[%s] Zoom do mapa deve ser uniforme X==Y (zero achatamento cartográfico)" % label)
		t.assert_true(pan_y_bounds.y > pan_y_bounds.x + 80.0, "[%s] Arrasto vertical do mapa deve estar livre mesmo no zoom mínimo (bounds=%.1f..%.1f)" % [label, pan_y_bounds.x, pan_y_bounds.y])

		# 5C. Zero overlap between floating TopHud, Stage, and BottomNav
		t.assert_false(_rects_overlap(r_top, r_stage), "[%s] TopHud e Stage não podem se sobrepor" % label)
		t.assert_false(_rects_overlap(r_stage, r_nav), "[%s] Stage e BottomNav não podem se sobrepor" % label)
		t.assert_false(_rects_overlap(r_top, r_nav), "[%s] TopHud e BottomNav não podem se sobrepor" % label)
		t.assert_true(r_nav.size.y <= 190.0, "[%s] BottomNav com Safe Area deve ser compacto (<= 190px, obtido %.0fpx)" % [label, r_nav.size.y])
		t.assert_true(bottom_nav.find_child("NextTurnSealButton", true, false) != null, "[%s] Botão de Avançar Turno deve existir à direita" % label)
		var speed_btn: Button = top_hud.find_child("TimeSpeedButton", true, false) as Button
		var week_lbl: Label = top_hud.find_child("WeekReadoutLabel", true, false) as Label
		t.assert_true(speed_btn != null and week_lbl != null, "[%s] TopHud deve exibir botão de tempo (⏸/1x/5x/10x) e contador semanal" % label)
		if speed_btn != null:
			t.assert_true(speed_btn.get_global_rect().position.x >= vp_size.x * 0.55, "[%s] Botão de velocidade deve ficar no canto superior direito" % label)
		t.assert_true(r_top.position.y >= -0.5, "[%s] TopHud dentro do topo da viewport" % label)
		t.assert_true(r_nav.end.y <= vp_size.y + 1.0, "[%s] BottomNav dentro do limite inferior da viewport" % label)
		t.assert_true(r_nav.end.x <= vp_size.x + 1.0, "[%s] BottomNav dentro da largura da viewport" % label)

		# 5D. Map overlay containers: zero overlap & MOUSE_FILTER_IGNORE for touch pass-through
		var overlay_vbox: Control = stage.get_node("MapOverlayVBox") as Control
		var res_margin: Control = overlay_vbox.get_node("ResourceStripMargin") as Control
		var res_panel: Control = res_margin.find_child("ResourceStripPanel", true, false) as Control
		var touch_spacer: Control = overlay_vbox.get_node("MapTouchSpacer") as Control
		var card_margin: Control = overlay_vbox.get_node("MapCardMargin") as Control
		var map_tab: Control = card_margin.get_node("MapTab") as Control

		t.assert_eq(overlay_vbox.mouse_filter, Control.MOUSE_FILTER_IGNORE, "[%s] MapOverlayVBox deve ignorar eventos de toque" % label)
		t.assert_eq(res_margin.mouse_filter, Control.MOUSE_FILTER_IGNORE, "[%s] ResourceStripMargin deve ignorar eventos de toque" % label)
		t.assert_eq(touch_spacer.mouse_filter, Control.MOUSE_FILTER_IGNORE, "[%s] MapTouchSpacer deve ignorar eventos de toque" % label)
		t.assert_eq(card_margin.mouse_filter, Control.MOUSE_FILTER_IGNORE, "[%s] MapCardMargin deve ignorar eventos de toque" % label)
		t.assert_eq(map_tab.mouse_filter, Control.MOUSE_FILTER_STOP, "[%s] MapTab interativo deve capturar toque próprio" % label)

		var r_res: Rect2 = res_panel.get_global_rect()
		var r_spacer: Rect2 = touch_spacer.get_global_rect()
		var r_map_card: Rect2 = map_tab.get_global_rect()

		t.assert_false(_rects_overlap(r_res, r_map_card), "[%s] Faixa de recursos e MapTab não podem se sobrepor" % label)
		t.assert_false(_rects_overlap(r_top, r_res), "[%s] TopHud e faixa de recursos não podem se sobrepor" % label)
		t.assert_false(_rects_overlap(r_map_card, r_nav), "[%s] MapTab e BottomNav não podem se sobrepor" % label)
		t.assert_true(r_spacer.size.y >= min_touch_h, "[%s] Área livre de toque do mapa deve ser >= %.0fpx (obtido %.0fpx)" % [label, min_touch_h, r_spacer.size.y])

		# 5D-bis. Validate 4 Right-Edge Force Sidebar buttons NEVER overlap Zoom (+ / - / ◎) or expanded MapTab!
		var rec_btn: Control = map_tab.find_child("MapRecenterButton", true, false) as Control
		var zin_btn: Control = map_tab.find_child("MapZoomInButton", true, false) as Control
		var zout_btn: Control = map_tab.find_child("MapZoomOutButton", true, false) as Control
		t.assert_true(rec_btn != null and zin_btn != null and zout_btn != null, "[%s] Controles de zoom (+ / - / ◎) devem existir no MapTab" % label)
		var r_rec: Rect2 = rec_btn.get_global_rect() if rec_btn != null else Rect2()
		var r_zin: Rect2 = zin_btn.get_global_rect() if zin_btn != null else Rect2()
		var r_zout: Rect2 = zout_btn.get_global_rect() if zout_btn != null else Rect2()
		for sb_cat: String in ["tank", "aircraft", "ship", "troops"]:
			var sb_btn: Control = touch_spacer.find_child("ForceSidebarBtn_%s" % sb_cat, true, false) as Control
			t.assert_true(sb_btn != null and sb_btn.visible, "[%s] Botão lateral '%s' deve estar visível no mapa" % [label, sb_cat])
			if sb_btn != null:
				var r_sb: Rect2 = sb_btn.get_global_rect()
				t.assert_false(_rects_overlap(r_sb, r_top), "[%s] Botão lateral '%s' não pode sobrepor TopHud" % [label, sb_cat])
				t.assert_false(_rects_overlap(r_sb, r_res), "[%s] Botão lateral '%s' não pode sobrepor ResourceStrip" % [label, sb_cat])
				t.assert_false(_rects_overlap(r_sb, r_map_card), "[%s] Botão lateral '%s' não pode sobrepor MapTab expandido" % [label, sb_cat])
				t.assert_false(_rects_overlap(r_sb, r_nav), "[%s] Botão lateral '%s' não pode sobrepor BottomNav" % [label, sb_cat])
				t.assert_false(_rects_overlap(r_sb, r_rec), "[%s] Botão lateral '%s' não pode sobrepor botão ◎" % [label, sb_cat])
				t.assert_false(_rects_overlap(r_sb, r_zin), "[%s] Botão lateral '%s' não pode sobrepor botão +" % [label, sb_cat])
				t.assert_false(_rects_overlap(r_sb, r_zout), "[%s] Botão lateral '%s' não pode sobrepor botão -" % [label, sb_cat])
				t.assert_true(r_sb.end.x <= vp_size.x + 1.0 and r_sb.position.x >= 0.0, "[%s] Botão lateral '%s' dentro dos limites horizontais da tela" % [label, sb_cat])

		_assert_min_font_size(t, top_hud, 22, "%s · TopHud" % label)
		_assert_min_font_size(t, bottom_nav, 22, "%s · BottomNav" % label)
		_assert_min_font_size(t, map_tab, 22, "%s · MapTab" % label)
		_assert_min_font_size(t, touch_spacer, 22, "%s · ForceSidebar" % label)

		# 5E. Cabinet, Country & Workshop tabs use 100% GradientProgressBar, zero SegmentedBar, and >= 22px fonts
		main.call("_on_tab_selected", "cabinet")
		await tree.process_frame
		if advisor_overlay.visible:
			advisor_overlay.call("_close_overlay")
		var cab: Control = stage.get_node("CabinetTab") as Control
		t.assert_true(_count_gradient_bars(cab) >= 12, "[%s] CabinetTab deve renderizar GradientProgressBars contínuas nos 4 ministros" % label)
		_assert_min_font_size(t, cab, 22, "%s · CabinetTab" % label)

		main.call("_on_tab_selected", "country")
		await tree.process_frame
		if advisor_overlay.visible:
			advisor_overlay.call("_close_overlay")
		var ctab: Control = stage.get_node("CountryTab") as Control
		t.assert_true(_count_gradient_bars(ctab) >= 8, "[%s] CountryTab deve renderizar GradientProgressBars contínuas nos pilares e orçamento" % label)
		_assert_min_font_size(t, ctab, 22, "%s · CountryTab" % label)

		main.call("_on_tab_selected", "workshop")
		await tree.process_frame
		if advisor_overlay.visible:
			advisor_overlay.call("_close_overlay")
		var workshop: Control = stage.get_node("WorkshopTab") as Control
		var r_ws: Rect2 = workshop.get_global_rect()
		t.assert_false(_rects_overlap(r_top, r_ws), "[%s] TopHud e WorkshopTab não podem se sobrepor" % label)
		t.assert_false(_rects_overlap(r_ws, r_nav), "[%s] WorkshopTab e BottomNav não podem se sobrepor" % label)
		var bars_card: Node = workshop.find_child("ComparativeBarsCard", true, false)
		t.assert_true(bars_card != null, "[%s] ComparativeBarsCard deve estar presente na Oficina" % label)
		t.assert_true(_count_gradient_bars(workshop) >= 4, "[%s] WorkshopTab deve renderizar GradientProgressBars contínuas na telemetria" % label)
		_assert_min_font_size(t, workshop, 22, "%s · WorkshopTab" % label)

		# 5F. Crisis modal fits strictly inside viewport with >= 22px fonts
		var crisis_modal: Control = main.get_node("CrisisModal") as Control
		crisis_modal.call("show_crisis", catalog.get_crisis("cri_epidemic_outbreak"), 1, 1)
		await tree.process_frame
		var r_modal: Rect2 = crisis_modal.get_global_rect()
		t.assert_true(r_modal.size.x <= vp_size.x + 1.0 and r_modal.size.y <= vp_size.y + 1.0, "[%s] CrisisModal deve caber integralmente na viewport" % label)
		_assert_min_font_size(t, crisis_modal, 22, "%s · CrisisModal" % label)
		crisis_modal.visible = false

		t.assert_eq(_count_legacy_segmented_nodes(main), 0, "[%s] ZERO instâncias legadas de SegmentedBar permitidas na árvore" % label)

		main.call("_on_tab_selected", "map")
		await tree.process_frame

	for cleanup_p: String in ["user://settings.json"]:
		if FileAccess.file_exists(cleanup_p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(cleanup_p))

	main.queue_free()
	await tree.process_frame


static func _count_gradient_bars(node: Node) -> int:
	var count: int = 1 if node.get_script() == GradientProgressBarScript else 0
	for ch: Node in node.get_children():
		count += _count_gradient_bars(ch)
	return count


static func _count_legacy_segmented_nodes(node: Node) -> int:
	var scr: Script = node.get_script() as Script
	var is_seg: bool = false
	if scr != null and scr.resource_path.find("segmented_bar") != -1:
		is_seg = true
	var count: int = 1 if is_seg else 0
	for ch: Node in node.get_children():
		count += _count_legacy_segmented_nodes(ch)
	return count


static func _assert_min_font_size(t: RefCounted, root: Node, min_px: int, context_label: String) -> void:
	var info: Dictionary = _scan_min_font(root)
	var min_found: int = int(info["min_size"])
	var offender: String = str(info["offender"])
	t.assert_true(
		min_found >= min_px,
		"[%s] Nenhuma fonte visível pode ser < %dpx (menor encontrada: %dpx em %s)" % [context_label, min_px, min_found, offender]
	)


static func _scan_min_font(node: Node) -> Dictionary:
	var best_min: int = 9999
	var offender: String = ""
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return {"min_size": best_min, "offender": offender}

	var cls: String = node.get_class()
	if cls == "Label" or cls == "Button":
		var txt: String = ""
		if cls == "Label":
			txt = (node as Label).text.strip_edges()
		else:
			txt = (node as Button).text.strip_edges()
		if not txt.is_empty():
			var fsz: int = (node as Control).get_theme_font_size("font_size")
			if fsz > 0 and fsz < best_min:
				best_min = fsz
				offender = "%s('%s')" % [node.name, txt.left(28)]

	for ch: Node in node.get_children():
		var sub: Dictionary = _scan_min_font(ch)
		var sub_min: int = int(sub["min_size"])
		if sub_min < best_min:
			best_min = sub_min
			offender = str(sub["offender"])

	return {"min_size": best_min, "offender": offender}


static func _rects_overlap(a: Rect2, b: Rect2) -> bool:
	var shrunk_a: Rect2 = a.grow(-1.0)
	var shrunk_b: Rect2 = b.grow(-1.0)
	if shrunk_a.size.x <= 0.0 or shrunk_a.size.y <= 0.0 or shrunk_b.size.x <= 0.0 or shrunk_b.size.y <= 0.0:
		return false
	return shrunk_a.intersects(shrunk_b)
