class_name TestGeopoliticsAndFrontlinesV14
extends RefCounted
## Suíte 25 — v1.4 IA, Geopolítica, Corredores Militares & Fronteiras Dinâmicas Bidirecionais (GEO-1..GEO-5)
## Cobre todos os 15 cenários obrigatórios da Seção 14 do Estudo Técnico de IA e Geopolítica:
##  1. Fronteira terrestre direta válida (bra -> bol, bra -> ven).
##  2. Sem fronteira direta (bol -> ven) bloqueado sem corredor e liberado com offensive_staging de bra.
##  3. Recusa do país intermediário mantém invasão bloqueada (tratado protetor ou hostilidade).
##  4. Cadeia de 2 intermediários (pol -> deu -> fra -> esp sem mar) exige ambos transit + offensive_staging.
##  5. Revogação antes da guerra invalida rota imediatamente.
##  6. Autorização apenas transit não permite lançar ataque pela fronteira final.
##  7. Tratado vinculante com o alvo prevalece e bloqueia guerra mesmo em fronteira direta.
##  8. Dois países costeiros sem rota marítima operacional (mar bloqueado ou 0 navios) ficam bloqueados.
##  9. Conquista de território intermediário no meio da guerra recalcula logística dinamicamente.
## 10. Save/Load no meio de guerra com corredor restaura autorizações, rota e rng_state.
## 11. Jogador e IA recebem o mesmo bloqueio pelo WarEligibilityService.
## 12. Determinismo completo: mesma seed + mesmas ações = mesmo estado JSON após 4 turnos.
## 13. Invariância à ordem do loop IA via turn_snapshot (ordem normal vs ordem reversa = decisões idênticas).
## 14. Revogação durante guerra (Opção B: 1 turno de graça -12% -> bloqueio -28%) + calibração de paz.
## 15. Fronteiras dinâmicas bidirecionais (GEO-5) no shader sem alterar owner_id antes de +100% + UI corredor.

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const TerritorialAccessSystemScript = preload("res://core/territorial_access_system.gd")
const MilitaryAccessSystemScript = preload("res://core/military_access_system.gd")
const WarEligibilityServiceScript = preload("res://core/war_eligibility_service.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")
const FreeModeAIBrainScript = preload("res://core/free_mode/free_mode_ai_brain.gd")
const FreeModeTurnEngineScript = preload("res://core/free_mode/free_mode_turn_engine.gd")
const FreeModeShellScript = preload("res://scenes/ui/free_mode_shell.gd")


static func _make_fm_state(player_id: String = "bra", seed_val: int = 202604) -> RefCounted:
	return FreeModeStateScript.create_new(player_id, seed_val)


static func _has_war_between(state: RefCounted, a: String, b: String) -> bool:
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		var att: String = str(w.get("attacker_id", ""))
		var def: String = str(w.get("defender_id", ""))
		if (att == a and def == b) or (att == b and def == a):
			return true
	return false


static func run(t: RefCounted, tree: SceneTree) -> void:
	# -------------------------------------------------------------------------
	# CENÁRIO 0: Integridade simétrica do grafo geográfico (40 nações)
	# -------------------------------------------------------------------------
	var st0: RefCounted = _make_fm_state("bra", 14001)
	var sym_ok: bool = true
	var landlocked_count: int = 0
	for cid_v: Variant in st0.nations.keys():
		var cid: String = str(cid_v)
		var lns: Array[String] = TerritorialAccessSystemScript.get_land_neighbors(st0, cid)
		var szs: Array[String] = TerritorialAccessSystemScript.get_sea_zones(st0, cid)
		if szs.is_empty():
			landlocked_count += 1
		for nb: String in lns:
			var rev: Array[String] = TerritorialAccessSystemScript.get_land_neighbors(st0, nb)
			if not rev.has(cid):
				sym_ok = false
	t.assert_true(sym_ok, "GEO-1: land_neighbors é 100% simétrico entre as 40 nações")
	t.assert_eq(landlocked_count, 4, "GEO-1: Exatamente 4 países sem saída para o mar (bol, che, eth, kaz)")
	t.assert_true(TerritorialAccessSystemScript.has_direct_land_border(st0, "bra", "ven"), "GEO-1: Brasil tem fronteira terrestre direta com Venezuela")
	t.assert_false(TerritorialAccessSystemScript.has_direct_land_border(st0, "bol", "ven"), "GEO-1: Bolívia NÃO tem fronteira terrestre direta com Venezuela")

	# -------------------------------------------------------------------------
	# CENÁRIO 1: Fronteira terrestre direta válida (bra -> bol, bra -> ven)
	# -------------------------------------------------------------------------
	var e1: Dictionary = WarEligibilityServiceScript.can_start_war(st0, "bra", "ven")
	t.assert_true(bool(e1.get("allowed", false)), "C1: bra -> ven permitido por fronteira terrestre direta")
	t.assert_eq(str(e1.get("route_type", "")), "direct_land", "C1: route_type == direct_land")
	var w1: Dictionary = TerritoryControlSystemScript.declare_territorial_war(st0, "bra", "ven")
	t.assert_true(bool(w1.get("ok", false)), "C1: declare_territorial_war(bra -> ven) bem-sucedido")
	var w1_entry: Dictionary = w1.get("war", {}) as Dictionary
	t.assert_eq(str(w1_entry.get("route_type", "")), "direct_land", "C1: war_entry persiste route_type == direct_land")

	# -------------------------------------------------------------------------
	# CENÁRIO 2: Sem fronteira direta (bol -> ven) bloqueado e depois liberado via corredor bra
	# -------------------------------------------------------------------------
	var st2: RefCounted = _make_fm_state("bol", 14002)
	var e2_blocked: Dictionary = WarEligibilityServiceScript.can_start_war(st2, "bol", "ven")
	t.assert_false(bool(e2_blocked.get("allowed", true)), "C2: bol -> ven bloqueado sem corredor (Bolívia sem mar e sem fronteira)")
	t.assert_true(bool(e2_blocked.get("blocked_by_geography", false)), "C2: blocked_by_geography == true")
	var missing2: Array = e2_blocked.get("missing_grantors", []) as Array
	t.assert_true(missing2.has("bra"), "C2: missing_grantors identifica Brasil como intermediário")
	var w2_fail: Dictionary = TerritoryControlSystemScript.declare_territorial_war(st2, "bol", "ven")
	t.assert_false(bool(w2_fail.get("ok", true)), "C2: declare_territorial_war(bol -> ven) falha sem passagem")

	# Aproximar Bolívia e Brasil (aliança + baixa tensão) e solicitar offensive_staging (grantor=bra, beneficiary=bol)
	st2.set_tension("bol", "bra", 12.0)
	st2.set_tension("bra", "ven", 72.0)
	TreatySystemScript.sign_treaty(st2, "bol", "bra", TreatySystemScript.TYPE_ALLIANCE, true)
	var acc2: Dictionary = MilitaryAccessSystemScript.request_military_access(
		st2, "bra", "bol", "ven", MilitaryAccessSystemScript.SCOPE_OFFENSIVE_STAGING, 20.0
	)
	t.assert_true(bool(acc2.get("ok", false)), "C2: Brasil aprova offensive_staging para Bolívia contra Venezuela")
	t.assert_false(str(acc2.get("reason_pt", "")).is_empty(), "C2: Resposta diplomática traz justificativa clara em pt-BR")
	var auth2_id: String = str((acc2.get("authorization", {}) as Dictionary).get("id", ""))
	t.assert_false(auth2_id.is_empty(), "C2: Autorização criada com ID válido")
	var tens_bra_ven_after: float = st2.get_tension("bra", "ven")
	t.assert_true(tens_bra_ven_after > 72.0, "C2 (15.2): Conceder staging eleva tensão anfitrião<->alvo sem puxar anfitrião à guerra")
	t.assert_false(_has_war_between(st2, "bra", "ven"), "C2 (15.2): Brasil não entra automaticamente em guerra com Venezuela")

	var e2_ok: Dictionary = WarEligibilityServiceScript.can_start_war(st2, "bol", "ven")
	t.assert_true(bool(e2_ok.get("allowed", false)), "C2: bol -> ven agora é PERMITIDO via corredor terrestre brasileiro")
	t.assert_eq(str(e2_ok.get("route_type", "")), "corridor", "C2: route_type == corridor")
	var w2_ok: Dictionary = TerritoryControlSystemScript.declare_territorial_war(st2, "bol", "ven")
	t.assert_true(bool(w2_ok.get("ok", false)), "C2: Guerra bol -> ven via corredor bra declarada com sucesso")
	var w2_d: Dictionary = w2_ok.get("war", {}) as Dictionary
	t.assert_true((w2_d.get("corridor_grantors", []) as Array).has("bra"), "C2: war registra corridor_grantors=['bra']")

	# -------------------------------------------------------------------------
	# CENÁRIO 3: Recusa do intermediário mantém invasão bloqueada
	# -------------------------------------------------------------------------
	var st3: RefCounted = _make_fm_state("bol", 14003)
	TreatySystemScript.sign_treaty(st3, "bra", "ven", TreatySystemScript.TYPE_ALLIANCE, true)
	var acc3: Dictionary = MilitaryAccessSystemScript.request_military_access(
		st3, "bra", "bol", "ven", MilitaryAccessSystemScript.SCOPE_OFFENSIVE_STAGING, 20.0
	)
	t.assert_false(bool(acc3.get("ok", true)), "C3: Brasil recusa passagem contra aliado Venezuela")
	t.assert_eq(str(acc3.get("decision", "")), "refuse", "C3: decision == refuse")
	var e3: Dictionary = WarEligibilityServiceScript.can_start_war(st3, "bol", "ven")
	t.assert_false(bool(e3.get("allowed", true)), "C3: bol -> ven continua bloqueado após recusa")

	# -------------------------------------------------------------------------
	# CENÁRIO 4: Cadeia de 2 intermediários (pol -> deu -> fra -> esp sem mar)
	# -------------------------------------------------------------------------
	var st4: RefCounted = _make_fm_state("pol", 14004)
	var ctx_no_sea: Dictionary = {"force_no_naval": true}
	var e4_init: Dictionary = WarEligibilityServiceScript.can_start_war(st4, "pol", "esp", ctx_no_sea)
	t.assert_false(bool(e4_init.get("allowed", true)), "C4: pol -> esp sem mar bloqueado sem ambos intermediários")
	# Concede apenas deu (transit) -> ainda falta fra (offensive_staging)
	var a4_deu: Dictionary = MilitaryAccessSystemScript.request_military_access(
		st4, "deu", "pol", "esp", MilitaryAccessSystemScript.SCOPE_TRANSIT, 0.0, 8, 12, true
	)
	t.assert_true(bool(a4_deu.get("ok", false)), "C4: Alemanha concede transit na cadeia de 2 saltos")
	var e4_half: Dictionary = WarEligibilityServiceScript.can_start_war(st4, "pol", "esp", ctx_no_sea)
	t.assert_false(bool(e4_half.get("allowed", true)), "C4: Com apenas 1 de 2 intermediários, rota continua bloqueada")
	var a4_fra: Dictionary = MilitaryAccessSystemScript.request_military_access(
		st4, "fra", "pol", "esp", MilitaryAccessSystemScript.SCOPE_OFFENSIVE_STAGING, 0.0, 8, 12, true
	)
	t.assert_true(bool(a4_fra.get("ok", false)), "C4: França concede offensive_staging na cadeia de 2 saltos")
	var auth4_fra_id: String = str((a4_fra.get("authorization", {}) as Dictionary).get("id", ""))
	var e4_full: Dictionary = WarEligibilityServiceScript.can_start_war(st4, "pol", "esp", ctx_no_sea)
	t.assert_true(bool(e4_full.get("allowed", false)), "C4: Com deu (transit) + fra (offensive_staging), pol -> esp é PERMITIDO")
	t.assert_eq((e4_full.get("grantors", []) as Array).size(), 2, "C4: grantors contém os 2 intermediários")

	# -------------------------------------------------------------------------
	# CENÁRIO 5: Revogação antes da guerra invalida rota imediatamente
	# -------------------------------------------------------------------------
	var rev5: Dictionary = MilitaryAccessSystemScript.revoke_military_access(st4, auth4_fra_id, false)
	t.assert_true(bool(rev5.get("ok", false)), "C5: Revogação fora de guerra concluída com sucesso")
	t.assert_eq(int(rev5.get("grace_turns", -1)), 0, "C5: Fora de guerra ativa não há período de graça (revogação imediata)")
	var e5: Dictionary = WarEligibilityServiceScript.can_start_war(st4, "pol", "esp", ctx_no_sea)
	t.assert_false(bool(e5.get("allowed", true)), "C5: Rota pol -> esp imediatamente invalidada após revogação")

	# -------------------------------------------------------------------------
	# CENÁRIO 6: Autorização apenas transit NÃO permite ataque pela fronteira final
	# -------------------------------------------------------------------------
	var st6: RefCounted = _make_fm_state("bol", 14006)
	var a6: Dictionary = MilitaryAccessSystemScript.request_military_access(
		st6, "bra", "bol", "ven", MilitaryAccessSystemScript.SCOPE_TRANSIT, 0.0, 8, 12, true
	)
	t.assert_true(bool(a6.get("ok", false)), "C6: Brasil concede apenas transit")
	var e6: Dictionary = WarEligibilityServiceScript.can_start_war(st6, "bol", "ven")
	t.assert_false(bool(e6.get("allowed", true)), "C6: Apenas transit NÃO autoriza lançar ofensiva sobre Venezuela")

	# -------------------------------------------------------------------------
	# CENÁRIO 7: Tratado vinculante com o alvo prevalece mesmo em fronteira direta
	# -------------------------------------------------------------------------
	var st7: RefCounted = _make_fm_state("bra", 14007)
	TreatySystemScript.sign_treaty(st7, "bra", "ven", TreatySystemScript.TYPE_NON_AGGRESSION, true)
	var e7: Dictionary = WarEligibilityServiceScript.can_start_war(st7, "bra", "ven")
	t.assert_false(bool(e7.get("allowed", true)), "C7: Tratado vinculante bloqueia invasão mesmo com fronteira direta")
	t.assert_true(bool(e7.get("blocked_by_treaty", false)), "C7: blocked_by_treaty == true")

	# -------------------------------------------------------------------------
	# CENÁRIO 8: Dois países costeiros sem rota marítima operacional ficam bloqueados
	# -------------------------------------------------------------------------
	var st8: RefCounted = _make_fm_state("bra", 14008)
	st8.arsenal["ship"] = 0
	var e8_noship: Dictionary = WarEligibilityServiceScript.can_start_war(st8, "bra", "sen")
	t.assert_false(bool(e8_noship.get("allowed", true)), "C8a: bra -> sen bloqueado quando arsenal['ship'] == 0")
	st8.arsenal["ship"] = 2
	var e8_ok: Dictionary = WarEligibilityServiceScript.can_start_war(st8, "bra", "sen")
	t.assert_true(bool(e8_ok.get("allowed", false)) and str(e8_ok.get("route_type", "")) == "naval", "C8b: bra -> sen permitido por projeção naval com navios")
	var e8_blocked_sea: Dictionary = WarEligibilityServiceScript.can_start_war(
		st8, "bra", "sen", {"blocked_sea_zones": ["atlantic_south"]}
	)
	t.assert_false(bool(e8_blocked_sea.get("allowed", true)), "C8c: bra -> sen bloqueado quando zona marítima atlantic_south está bloqueada")

	# -------------------------------------------------------------------------
	# CENÁRIO 9: Conquista de território intermediário no meio da guerra recalcula logística
	# -------------------------------------------------------------------------
	var sup9_before: Dictionary = MilitaryAccessSystemScript.evaluate_war_corridor_supply(st2, w2_d)
	t.assert_eq(str(sup9_before.get("supply_state", "")), "open", "C9: Antes da queda do intermediário, corredor está aberto")
	(st2.territories["bra"] as Dictionary)["owner_id"] = "arg"
	var sup9_after: Dictionary = MilitaryAccessSystemScript.evaluate_war_corridor_supply(st2, w2_d)
	t.assert_eq(str(sup9_after.get("supply_state", "")), "blocked", "C9: Ocupação do território intermediário muda logística para blocked")
	t.assert_true(float(sup9_after.get("attack_mult", 1.0)) <= 0.75, "C9: Corredor perdido aplica penalidade logística (-28%)")
	(st2.territories["bra"] as Dictionary)["owner_id"] = "bra"

	# -------------------------------------------------------------------------
	# CENÁRIO 10: Save/Load no meio de guerra com corredor restaura tudo
	# -------------------------------------------------------------------------
	var saved_dict: Dictionary = st2.to_dict()
	var st10: RefCounted = FreeModeStateScript.from_dict(saved_dict)
	t.assert_eq(st10.military_access_authorizations.size(), st2.military_access_authorizations.size(), "C10: Save/Load preserva military_access_authorizations")
	t.assert_eq(st10.next_access_seq, st2.next_access_seq, "C10: Save/Load preserva next_access_seq")
	t.assert_eq(st10.rng_state, st2.rng_state, "C10: Save/Load preserva rng_state")
	t.assert_true(st10.active_wars.size() >= 1, "C10: Save/Load preserva guerra ativa com corredor")
	var w10: Dictionary = st10.active_wars[0] as Dictionary
	t.assert_eq(str(w10.get("route_type", "")), "corridor", "C10: Guerra restaurada mantém route_type == corridor")
	t.assert_true((w10.get("corridor_grantors", []) as Array).has("bra"), "C10: Guerra restaurada mantém corridor_grantors")

	# -------------------------------------------------------------------------
	# CENÁRIO 11: Jogador e IA recebem exatamente o mesmo bloqueio do WarEligibilityService
	# -------------------------------------------------------------------------
	var st11_player_che: RefCounted = _make_fm_state("che", 14011)
	var st11_ai_che: RefCounted = _make_fm_state("bra", 14011)
	var p_elig: Dictionary = WarEligibilityServiceScript.can_start_war(st11_player_che, "che", "esp")
	var ai_elig: Dictionary = WarEligibilityServiceScript.can_start_war(st11_ai_che, "che", "esp")
	t.assert_eq(bool(p_elig.get("allowed", true)), bool(ai_elig.get("allowed", false)), "C11: Suíça (jogador vs IA) recebe mesma decisão para che -> esp")
	t.assert_false(bool(p_elig.get("allowed", true)), "C11: che -> esp bloqueado sem corredor francês para ambos")

	var cat: RefCounted = CatalogLoaderScript.new()
	cat.load_all()
	var story_st: RefCounted = GameStateScript.create_new("che", cat, 14011)
	var story_e_ok: Dictionary = WarEligibilityServiceScript.can_start_war(story_st, "che", "deu")
	var story_e_block: Dictionary = WarEligibilityServiceScript.can_start_war(story_st, "che", "jpn")
	t.assert_true(bool(story_e_ok.get("allowed", false)), "C11 (Story): Suíça -> Alemanha permitido por fronteira direta")
	t.assert_false(bool(story_e_block.get("allowed", true)), "C11 (Story): Suíça (sem mar) -> Japão bloqueado por geografia")

	# -------------------------------------------------------------------------
	# CENÁRIO 12: Determinismo completo (replay idêntico com mesma seed por 4 turnos)
	# -------------------------------------------------------------------------
	var det_a: RefCounted = _make_fm_state("bra", 777555)
	var det_b: RefCounted = _make_fm_state("bra", 777555)
	for _turn_i: int in range(4):
		FreeModeTurnEngineScript.advance_turn(det_a, false)
		FreeModeTurnEngineScript.advance_turn(det_b, false)
	var json_a: String = JSON.stringify(det_a.to_dict())
	var json_b: String = JSON.stringify(det_b.to_dict())
	t.assert_eq(json_a, json_b, "C12: Replay determinístico 100% idêntico após 4 turnos completos")

	# -------------------------------------------------------------------------
	# CENÁRIO 13: Invariância à ordem do loop IA via turn_snapshot
	# -------------------------------------------------------------------------
	var ord_a: RefCounted = _make_fm_state("bra", 888999)
	var ord_b: RefCounted = _make_fm_state("bra", 888999)
	var normal_ids: Array[String] = []
	for cid_v: Variant in ord_a.nations.keys():
		normal_ids.append(str(cid_v))
	normal_ids.sort()
	var reversed_ids: Array[String] = normal_ids.duplicate()
	reversed_ids.reverse()
	var rng_a: RefCounted = SeededRngScript.new(ord_a.rng_state)
	var rng_b: RefCounted = SeededRngScript.new(ord_b.rng_state)
	var res_norm: Dictionary = FreeModeAIBrainScript.process_all_ai_turn(ord_a, rng_a, normal_ids)
	var res_rev: Dictionary = FreeModeAIBrainScript.process_all_ai_turn(ord_b, rng_b, reversed_ids)
	var plans_norm: Dictionary = res_norm.get("decision_plans", {}) as Dictionary
	var plans_rev: Dictionary = res_rev.get("decision_plans", {}) as Dictionary
	t.assert_eq(plans_norm.size(), plans_rev.size(), "C13: Mesmo número de decisões IA em ordem normal e reversa")
	var identical_decisions: int = 0
	for cid_k: Variant in plans_norm.keys():
		var c_str: String = str(cid_k)
		if plans_rev.has(c_str) and str(plans_norm[c_str]) == str(plans_rev[c_str]):
			identical_decisions += 1
	t.assert_eq(identical_decisions, plans_norm.size(), "C13: 100% das decisões Utility AI são idênticas independente da ordem do loop")

	# -------------------------------------------------------------------------
	# CENÁRIO 14: Opção B (1 turno de graça na revogação durante guerra) + Calibração de Paz
	# -------------------------------------------------------------------------
	var rev14: Dictionary = MilitaryAccessSystemScript.revoke_military_access(st10, auth2_id, false)
	t.assert_true(bool(rev14.get("ok", false)), "C14: Revogação durante guerra ativa registrada")
	t.assert_eq(int(rev14.get("grace_turns", 0)), 1, "C14: Opção B ativa período de graça de 1 turno (revocation_pending)")
	var sup14_grace: Dictionary = MilitaryAccessSystemScript.evaluate_war_corridor_supply(st10, st10.active_wars[0] as Dictionary)
	t.assert_eq(str(sup14_grace.get("supply_state", "")), "contested", "C14: Durante graça de 1 turno, corredor fica 'contested' (-12%)")
	t.assert_true(absf(float(sup14_grace.get("attack_mult", 1.0)) - 0.88) < 0.01, "C14: Multiplicador de ataque no turno de graça == 0.88")
	MilitaryAccessSystemScript.process_turn_access_updates(st10)
	var sup14_blocked: Dictionary = MilitaryAccessSystemScript.evaluate_war_corridor_supply(st10, st10.active_wars[0] as Dictionary)
	t.assert_eq(str(sup14_blocked.get("supply_state", "")), "blocked", "C14: Após 1 turno, graça encerra e corredor fica 'blocked' (-28%)")
	t.assert_true(absf(float(sup14_blocked.get("attack_mult", 1.0)) - 0.72) < 0.01, "C14: Multiplicador de ataque bloqueado == 0.72")

	var st_peace: RefCounted = _make_fm_state("bra", 14014)
	var wp: Dictionary = TerritoryControlSystemScript.declare_territorial_war(st_peace, "bra", "ven")
	var wp_id: String = str((wp.get("war", {}) as Dictionary).get("id", ""))
	var peace_free: Dictionary = TerritoryControlSystemScript.propose_peace_or_ceasefire(st_peace, "bra", wp_id, false)
	t.assert_false(bool(peace_free.get("accepted", true)), "C14 (Paz): Empate inicial (0%) sem concessão contra rival não-pacifista é recusado (base 36 < 45)")
	var peace_paid: Dictionary = TerritoryControlSystemScript.propose_peace_or_ceasefire(st_peace, "bra", wp_id, true)
	t.assert_true(bool(peace_paid.get("accepted", false)), "C14 (Paz): Paz com concessão diplomática ($25M) é aceita")

	# -------------------------------------------------------------------------
	# CENÁRIO 15: Fronteiras Dinâmicas Bidirecionais (GEO-5) + UI de Passagem Militar
	# -------------------------------------------------------------------------
	var fm_shell: Control = FreeModeShellScript.new()
	tree.root.add_child(fm_shell)
	await tree.process_frame

	var st_ui: RefCounted = _make_fm_state("bol", 14015)
	st_ui.set_tension("bol", "bra", 10.0)
	st_ui.set_tension("bra", "ven", 70.0)
	TreatySystemScript.sign_treaty(st_ui, "bol", "bra", TreatySystemScript.TYPE_ALLIANCE, true)
	fm_shell.enter_free_mode(st_ui, null, cat)
	fm_shell.selected_territory_id = "ven"
	fm_shell.refresh_all()
	await tree.process_frame
	var req_btn: Node = fm_shell.find_child("FreeRequestMilitaryAccessBtn", true, false)
	t.assert_true(req_btn != null, "C15a (UI): Botão 'SOLICITAR PASSAGEM' aparece para bol -> ven sem corredor")

	var st_front: RefCounted = _make_fm_state("bra", 14016)
	var wf_res: Dictionary = TerritoryControlSystemScript.declare_territorial_war(st_front, "bra", "ven")
	var wf: Dictionary = st_front.active_wars[0] as Dictionary
	wf["progress"] = 48.0
	st_front.active_wars[0] = wf
	fm_shell.enter_free_mode(st_front, null, cat)
	fm_shell.selected_territory_id = "ven"
	fm_shell.refresh_all()
	await tree.process_frame
	var u_adv: Dictionary = fm_shell.call("get_active_frontline_uniforms") as Dictionary
	t.assert_eq(int(u_adv.get("active_war_count", 0)), 1, "C15b (GEO-5): active_war_count == 1 para Brasil x Venezuela")
	var meta_adv: Array = u_adv.get("active_war_meta", []) as Array
	var m0_adv: Vector4 = meta_adv[0] as Vector4
	t.assert_true(m0_adv.z > 0.45 and m0_adv.z < 0.50, "C15b (GEO-5): progress_norm positivo (+0.48) avança sobre a Venezuela")
	t.assert_eq(str((st_front.territories["ven"] as Dictionary).get("owner_id", "")), "ven", "C15b (GEO-5): owner_id permanece 'ven' enquanto progress < +100%")

	wf["progress"] = -45.0
	st_front.active_wars[0] = wf
	fm_shell.refresh_all()
	await tree.process_frame
	var u_ret: Dictionary = fm_shell.call("get_active_frontline_uniforms") as Dictionary
	var meta_ret: Array = u_ret.get("active_war_meta", []) as Array
	var m0_ret: Vector4 = meta_ret[0] as Vector4
	t.assert_true(m0_ret.z < -0.40 and m0_ret.z > -0.50, "C15c (GEO-5): progress_norm negativo (-0.45) projeta fronteira venezuelana sobre o Brasil")
	t.assert_eq(str((st_front.territories["bra"] as Dictionary).get("owner_id", "")), "bra", "C15c (GEO-5): owner_id do Brasil permanece intacto durante recuo tático")

	var sup_lbl: Node = fm_shell.find_child("FreeWarSupplyLabel_%s" % str(wf.get("id", "")), true, false)
	t.assert_true(sup_lbl != null, "C15d (UI): Card de guerra exibe status de logística e corredor")

	var small_fonts: int = _count_small_fonts(fm_shell, 22)
	t.assert_eq(small_fonts, 0, "C15e (Mobile): Zero fontes abaixo de 22px nos novos controles de corredor/guerra")

	fm_shell.queue_free()
	await tree.process_frame


static func _count_small_fonts(root: Node, min_px: int) -> int:
	var bad: int = 0
	if root is Control:
		var ctrl: Control = root as Control
		if ctrl.has_theme_font_size_override("font_size"):
			var fs: int = ctrl.get_theme_font_size("font_size")
			if fs > 0 and fs < min_px:
				bad += 1
	for ch: Node in root.get_children():
		bad += _count_small_fonts(ch, min_px)
	return bad
