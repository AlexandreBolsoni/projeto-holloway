class_name TestLiveInvasion
extends RefCounted
## Invasão em tempo real no Modo Livre: avanço semanal com o relógio em curso, equivalência com o
## salto de turno, conquista no meio do trimestre, saves e deslizamento visual da frente.

const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")
const FreeModeTurnEngineScript = preload("res://core/free_mode/free_mode_turn_engine.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")
const FrontProgressAnimatorScript = preload("res://scenes/map/front_progress_animator.gd")
const LivingMapScript = preload("res://scenes/map/free_mode_living_map_3d.gd")
const BattlefrontScript = preload("res://scenes/map/battlefront_3d.gd")
const GeometryScript = preload("res://scenes/map/battlefront_geometry.gd")


static func run(t: RefCounted, tree: SceneTree) -> void:
	# 1. Onze semanas assistidas + fechamento equivalem a pular o trimestre (diferença só do sorteio de ±6%)
	var skipped: RefCounted = _war_state(4)
	TerritoryControlSystemScript.resolve_all_wars_turn(skipped, SeededRngScript.new(5))
	var skip_prog: float = _progress(skipped)
	var watched: RefCounted = _war_state(4)
	var rng_before: int = int(watched.rng_state)
	var monotonic: bool = true
	var last: float = _progress(watched)
	for wk: int in range(2, 13):
		watched.current_week = wk
		TerritoryControlSystemScript.advance_wars_one_week(watched)
		monotonic = monotonic and absf(_progress(watched) - last) > 0.0 and absf(_progress(watched) - last) < 12.0
		last = _progress(watched)
	t.assert_true(monotonic, "Frente anda em todas as semanas, em passos pequenos")
	t.assert_eq(int(watched.rng_state), rng_before, "Combate semanal não altera a sequência do trimestre")
	t.assert_eq(int((watched.active_wars[0] as Dictionary)["weeks_resolved"]), 11, "Onze semanas combatidas antes do fechamento")
	TerritoryControlSystemScript.resolve_all_wars_turn(watched, SeededRngScript.new(5))
	t.assert_true(absf(_progress(watched) - skip_prog) <= 5.0, "Assistir e pular o turno dão o mesmo avanço (%.1f x %.1f)" % [_progress(watched), skip_prog])
	t.assert_eq(int((watched.active_wars[0] as Dictionary)["weeks_resolved"]), 0, "Contagem semanal zera no novo trimestre")

	# 2. Mesma semente, mesmo resultado
	var twin_a: RefCounted = _war_state(4)
	var twin_b: RefCounted = _war_state(4)
	for wk: int in range(2, 9):
		for tw: RefCounted in [twin_a, twin_b]:
			tw.current_week = wk
			TerritoryControlSystemScript.advance_wars_one_week(tw)
	t.assert_eq(_progress(twin_a), _progress(twin_b), "Avanço semanal é determinístico")

	# 3. Save no meio do trimestre continua do mesmo ponto
	var restored: RefCounted = FreeModeStateScript.from_dict(JSON.parse_string(JSON.stringify(twin_a.to_dict())) as Dictionary)
	for tw: RefCounted in [twin_a, restored]:
		tw.current_week = 9
		TerritoryControlSystemScript.advance_wars_one_week(tw)
	t.assert_true(absf(_progress(twin_a) - _progress(restored)) < 0.001, "Save restaura a frente no meio do trimestre")

	# 4. A ofensiva paga continua valendo até o fim do trimestre
	var boosted: RefCounted = _war_state(4)
	(boosted.active_wars[0] as Dictionary)["offensive_boost"] = true
	(boosted.active_wars[0] as Dictionary)["offensive_actor"] = "bra"
	TerritoryControlSystemScript.advance_wars_one_week(boosted)
	t.assert_true(bool((boosted.active_wars[0] as Dictionary)["offensive_boost"]), "Bônus de ofensiva não some na primeira semana")
	TerritoryControlSystemScript.resolve_all_wars_turn(boosted, SeededRngScript.new(5))
	t.assert_false(bool((boosted.active_wars[0] as Dictionary)["offensive_boost"]), "Bônus de ofensiva termina com o trimestre")

	# 5. Conquista no meio do trimestre troca o dono na hora e aparece uma única vez no relatório
	var fast: RefCounted = _war_state(4)
	(fast.active_wars[0] as Dictionary)["progress"] = 99.0
	(fast.territories["bol"] as Dictionary)["garrison_divisions"] = 0
	var outcome: Array = TerritoryControlSystemScript.advance_wars_one_week(fast)
	t.assert_eq(outcome.size(), 1, "Conquista semanal gera um desfecho")
	t.assert_eq(str((fast.territories["bol"] as Dictionary)["owner_id"]), "bra", "Território muda de dono sem esperar o turno")
	fast = FreeModeStateScript.from_dict(fast.to_dict())
	var turn_res: Dictionary = FreeModeTurnEngineScript.advance_turn(fast, false)
	var seen: int = 0
	for r_v: Variant in (turn_res["war_reports"] as Array):
		if str((r_v as Dictionary).get("territory_id", "")) == "bol":
			seen += 1
	t.assert_eq(seen, 1, "Relatório do trimestre lista a conquista uma vez")
	t.assert_true(fast.pending_war_reports.is_empty(), "Desfechos pendentes são consumidos")

	# 6. A frente desliza no mapa, sem saltar e sem passar do ponto
	var anim: RefCounted = FrontProgressAnimatorScript.new()
	anim.call("sync_targets", {"w": 0.0})
	anim.call("sync_targets", {"w": 0.4})
	t.assert_eq(float(anim.call("get_shown", "w")), 0.0, "Novo alvo não salta na tela")
	var smooth: bool = true
	var prev: float = 0.0
	for i: int in range(600):
		anim.call("advance", 1.0 / 60.0)
		var now: float = float(anim.call("get_shown", "w"))
		smooth = smooth and now >= prev and now - prev < 0.01 and now <= 0.4
		prev = now
	t.assert_true(smooth, "Frente desliza quadro a quadro até o alvo")
	t.assert_eq(prev, 0.4, "Frente termina exatamente no valor real")
	t.assert_false(bool(anim.call("advance", 0.1)), "Frente parada não gera trabalho")

	# 7. Mapa vivo move a frente existente sem reconstruir a cena
	var living: Node3D = LivingMapScript.new() as Node3D
	tree.root.add_child(living)
	await tree.process_frame
	living.call("set_anchors", (JSON.parse_string(FileAccess.get_file_as_string("res://assets/map/free_mode_anchors.json")) as Dictionary).get("countries", {}))
	var lm: RefCounted = _war_state(4)
	var wid: String = str((lm.active_wars[0] as Dictionary)["id"])
	living.call("rebuild_from_state", lm)
	var before: Vector3 = (living.call("get_front_ground_positions") as Dictionary)[wid] as Vector3
	var sig: String = str(living.get("_last_signature"))
	living.call("set_front_progress", {wid: 0.6})
	var after: Vector3 = (living.call("get_front_ground_positions") as Dictionary)[wid] as Vector3
	t.assert_true(before.distance_to(after) > 0.01, "Linha de frente avança no mapa")
	(lm.active_wars[0] as Dictionary)["progress"] = 60.0
	living.call("rebuild_from_state", lm)
	t.assert_eq(str(living.get("_last_signature")), sig, "Avanço semanal não reconstrói o mapa")
	tree.root.remove_child(living)
	living.queue_free()

	_test_geometry(t)
	_test_battlefront(t, tree)


static func _test_geometry(t: RefCounted) -> void:
	# 8. Ritmo da frente: guarda o último movimento real; valor repetido não apaga a direção
	var anim: RefCounted = FrontProgressAnimatorScript.new()
	anim.call("sync_targets", {"w": 0.2})
	t.assert_eq(float(anim.call("get_trend", "w")), 0.0, "Frente nova começa sem direção")
	anim.call("sync_targets", {"w": 0.23})
	anim.call("sync_targets", {"w": 0.23})
	t.assert_true(float(anim.call("get_trend", "w")) > 0.0, "Avanço continua indicado entre dois combates")
	anim.call("sync_targets", {"w": 0.1})
	t.assert_true(float(anim.call("get_trend", "w")) < 0.0, "Recuo inverte a direção indicada")
	t.assert_true(GeometryScript.is_stalemate(0.5) and not GeometryScript.is_stalemate(8.0) and not GeometryScript.is_stalemate(-8.0), "Só ritmo quase nulo conta como frente parada")

	# 9. A linha fica dentro do país em disputa nos 40 países, nos dois sentidos
	var grid: PackedByteArray = FileAccess.get_file_as_bytes("res://assets/map/free_mode_hitgrid.bin")
	var anchors: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://assets/map/free_mode_anchors.json")) as Dictionary).get("countries", {}) as Dictionary
	var st: RefCounted = FreeModeStateScript.create_new("bra", 77)
	var hulls: Dictionary = GeometryScript.build_hulls(grid, 40)
	var outside: Array[String] = []
	for id_v: Variant in anchors.keys():
		var id: String = str(id_v)
		var other: String = "usa" if id != "usa" else "bra"
		var idx: int = int((st.territories[id] as Dictionary)["map_index"])
		var other_idx: int = int((st.territories[other] as Dictionary)["map_index"])
		for attacking: bool in [true, false]:
			var a: String = id if attacking else other
			var b: String = other if attacking else id
			var war: Dictionary = GeometryScript.make_war(
				id, idx if attacking else other_idx, other_idx if attacking else idx, GeometryScript.anchor_px(anchors, a), GeometryScript.anchor_px(anchors, a),
				GeometryScript.anchor_px(anchors, b), hulls, 0.0, 0.0, Color.RED, Color.BLUE, true, 0
			)
			if not bool(GeometryScript.front_run(war, -0.5 if attacking else 0.5, grid)["inside"]):
				outside.append("%s/%s" % [id, "contra" if attacking else "a favor"])
	t.assert_eq(",".join(PackedStringArray(outside)), "", "Linha no meio do caminho cai dentro do país em disputa")


static func _test_battlefront(t: RefCounted, tree: SceneTree) -> void:
	# 10. Tropas: cada lado do seu lado da linha, dentro do mapa, e com limites no modo leve
	var grid: PackedByteArray = FileAccess.get_file_as_bytes("res://assets/map/free_mode_hitgrid.bin")
	var anchors: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://assets/map/free_mode_anchors.json")) as Dictionary).get("countries", {}) as Dictionary
	var hulls: Dictionary = GeometryScript.build_hulls(grid, 40)
	var st: RefCounted = _war_state(4)
	var raw: Dictionary = st.active_wars[0] as Dictionary
	var wid: String = str(raw["id"])
	raw["progress"] = 40.0
	raw["last_delta"] = 24.0
	var bf: Node3D = BattlefrontScript.new() as Node3D
	tree.root.add_child(bf)
	var sync: Callable = func(high: bool) -> void:
		bf.call("sync_wars", GeometryScript.collect_free_mode_wars(st, anchors, hulls), grid, 3, high, GeometryScript.collect_free_mode_outcomes(st, anchors))
	sync.call(true)
	for i: int in range(120):
		bf.call("advance", 1.0 / 30.0)
	var v: Dictionary = bf.call("get_debug_view", wid) as Dictionary
	var sides_ok: bool = true
	for p_v: Variant in (v["attackers"] as Array):
		for d_v: Variant in (v["defenders"] as Array):
			sides_ok = sides_ok and (p_v as Vector3).z > (d_v as Vector3).z
	t.assert_true(sides_ok and not (v["attackers"] as Array).is_empty(), "Atacantes e defensores ficam em lados opostos da linha")
	t.assert_true(bool(v["arrows_visible"]) and not bool(v["arrows_reversed"]), "Avanço mostra setas na direção do defensor")
	var line: Vector3 = v["position"] as Vector3
	t.assert_eq(GeometryScript.owner_at(grid, Vector2(line.x, line.z) * 100.0), int((st.territories["bol"] as Dictionary)["map_index"]), "Frente positiva é desenhada dentro da Bolívia")
	var node_before: Object = ((bf.get("_views") as Dictionary)[wid] as Dictionary)["root"] as Object

	raw["last_delta"] = -24.0
	sync.call(true)
	v = bf.call("get_debug_view", wid) as Dictionary
	t.assert_true(bool(v["arrows_visible"]) and bool(v["arrows_reversed"]), "Recuo inverte as setas")
	raw["last_delta"] = 0.4
	sync.call(true)
	v = bf.call("get_debug_view", wid) as Dictionary
	t.assert_false(bool(v["arrows_visible"]), "Frente parada não mostra setas")
	t.assert_true(((bf.get("_views") as Dictionary)[wid] as Dictionary)["root"] == node_before, "Mudar o ritmo não recria a frente")

	bf.call("set_progress", {wid: -0.3})
	line = (bf.call("get_front_positions") as Dictionary)[wid] as Vector3
	t.assert_eq(GeometryScript.owner_at(grid, Vector2(line.x, line.z) * 100.0), int((st.territories["bra"] as Dictionary)["map_index"]), "Contra-ataque leva a frente para dentro do Brasil")

	var high_count: int = (v["attackers"] as Array).size()
	sync.call(false)
	v = bf.call("get_debug_view", wid) as Dictionary
	t.assert_true((v["attackers"] as Array).size() <= mini(3, high_count), "Modo leve usa menos unidades")

	# 11. Fim da guerra: a frente some e a onda do vencedor toca uma vez
	raw["status"] = "attacker_won"
	sync.call(false)
	t.assert_eq(int(bf.call("get_war_count")), 0, "Guerra encerrada sai do mapa")
	t.assert_eq(int(bf.call("get_active_outcome_count")), 1, "Conquista dispara a onda do vencedor")
	sync.call(false)
	t.assert_eq(int(bf.call("get_active_outcome_count")), 1, "A onda não se repete a cada atualização")
	for i: int in range(90):
		bf.call("advance", 1.0 / 30.0)
	t.assert_eq(int(bf.call("get_active_outcome_count")), 0, "A onda termina sozinha")
	tree.root.remove_child(bf)
	bf.free()


static func _war_state(divisions: int) -> RefCounted:
	var st: RefCounted = FreeModeStateScript.create_new("bra", 9090)
	(st.nations["bra"] as Dictionary)["divisions"] = 16
	TerritoryControlSystemScript.declare_territorial_war(st, "bra", "bol")
	var w: Dictionary = st.active_wars[0] as Dictionary
	w["attacker_divisions"] = divisions
	st.active_wars[0] = w
	return st


static func _progress(st: RefCounted) -> float:
	return float((st.active_wars[0] as Dictionary)["progress"])
