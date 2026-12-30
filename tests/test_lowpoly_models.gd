class_name TestLowpolyModels
extends RefCounted
## v2.0 Identidade visual low-poly: toda peça da oficina e toda miniatura do mapa tem malha própria,
## os encaixes existem e a troca de peças muda de fato o veículo exibido.

const LowpolyModelLibraryScript = preload("res://scenes/shared/lowpoly_model_library.gd")
const TacticalMiniatureMeshes3DScript = preload("res://scenes/map/tactical_miniature_meshes_3d.gd")
const VehicleHangar3DScript = preload("res://scenes/workshop/vehicle_hangar_3d.gd")
const PerformanceManagerScript = preload("res://core/performance_manager.gd")
const FreeModeShellScript = preload("res://scenes/ui/free_mode_shell.gd")

const PART_FILES: Dictionary = {
	"workshop_tanks": ["tank_parts", "advanced_tank_parts"],
	"workshop_aircraft": ["aircraft_parts"],
	"workshop_helicopters": ["helicopter_parts"],
	"workshop_ships": ["ship_parts"]
}
const VEHICLE_OF_PACK: Dictionary = {"workshop_tanks": "tank", "workshop_aircraft": "aircraft", "workshop_helicopters": "helicopter", "workshop_ships": "ship"}


static func _parts_by_slot(files: Array) -> Dictionary:
	var out: Dictionary = {}
	for f_v: Variant in files:
		var parsed: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % str(f_v))) as Array
		for p_v: Variant in parsed:
			var p: Dictionary = p_v as Dictionary
			var slot: String = str(p["slot"])
			if not out.has(slot):
				out[slot] = []
			(out[slot] as Array).append(str(p["id"]))
	return out


static func _has_mesh_for(pack: Dictionary, part_id: String) -> bool:
	for k: String in pack.keys():
		if k == part_id or k.begins_with(part_id + "__"):
			return true
	return false


static func run(t: RefCounted, tree: SceneTree) -> void:
	# 1. Miniaturas do mapa: todas as chaves nas duas versões
	for high: bool in [true, false]:
		var c: Dictionary = TacticalMiniatureMeshes3DScript.ensure_meshes(high)
		for k: String in TacticalMiniatureMeshes3DScript.MESH_KEYS:
			t.assert_true(c.get(k, null) is Mesh, "Miniatura '%s' existe (detalhe alto=%s)" % [k, str(high)])

	# 2. Oficina: cada peça do catálogo tem modelo, monta e altera o veículo
	var hangar: Node3D = VehicleHangar3DScript.new() as Node3D
	tree.root.add_child(hangar)
	await tree.process_frame
	for pack_name: String in PART_FILES.keys():
		var pack: Dictionary = LowpolyModelLibraryScript.get_pack(pack_name)
		var slots: Dictionary = _parts_by_slot(PART_FILES[pack_name] as Array)
		var base: Dictionary = {}
		for slot: String in slots.keys():
			base[slot] = (slots[slot] as Array)[0]
		for slot: String in slots.keys():
			var signatures: Dictionary = {}
			for id_v: Variant in (slots[slot] as Array):
				var part_id: String = str(id_v)
				t.assert_true(_has_mesh_for(pack, part_id), "Peça '%s' possui modelo 3D" % part_id)
				if slot in ["chassis", "airframe", "fuselage", "hull"]:
					t.assert_false(LowpolyModelLibraryScript.get_mounts(part_id).is_empty(), "'%s' possui pontos de encaixe" % part_id)
				var combo: Dictionary = base.duplicate()
				combo[slot] = part_id
				hangar.call("update_vehicle", str(VEHICLE_OF_PACK[pack_name]), combo, null, 1, true, false, "bra")
				signatures[_vehicle_signature(hangar.get_node("Turntable/VehicleRoot") as Node3D)] = true
			t.assert_eq(signatures.size(), (slots[slot] as Array).size(), "Toda opção de '%s' (%s) muda o veículo exibido" % [slot, pack_name])

	# Avião fica baixo, mas nenhuma arma, hélice ou fuselagem entra no chão
	var air: Dictionary = _parts_by_slot(PART_FILES["workshop_aircraft"] as Array)
	for frame_v: Variant in (air["airframe"] as Array):
		var worst: float = 9.0
		var worst_id: String = ""
		var combos: Array[Dictionary] = []
		for payload_v: Variant in (air["payload"] as Array):
			combos.append({"airframe": frame_v, "engine": "aeng_afterburner_jet", "payload": payload_v})
		for engine_id: String in ["aeng_e1_inline_v12", "aeng_piston_prop", "aeng_twin_radial", "aeng_e2_turboprop_long"]:
			combos.append({"airframe": frame_v, "engine": engine_id, "payload": ""})
		for combo: Dictionary in combos:
			hangar.call("update_vehicle", "aircraft", combo, null, 1, true, false, "bra")
			hangar.call("_process", 0.0) # aplica a pose de repouso
			var low: float = _lowest_point(hangar.get_node("Turntable/VehicleRoot") as Node3D)
			if low < worst:
				worst = low
				worst_id = "%s %s" % [combo["engine"], combo["payload"]]
		t.assert_true(worst > -0.001, "'%s' não encosta nada no chão além das rodas (%.3f, %s)" % [frame_v, worst, worst_id])
		var nose: Array = LowpolyModelLibraryScript.get_mounts(str(frame_v)).get("nose", [0.0, 9.0, 0.0]) as Array
		t.assert_true(float(nose[1]) < 0.36, "'%s' tem trem de pouso curto" % frame_v)
	tree.root.remove_child(hangar)
	hangar.queue_free()

	# 3. Governador: travamento de carregamento não rebaixa a qualidade; lentidão real continua rebaixando
	var pm: RefCounted = PerformanceManagerScript.new()
	pm.configure_from_setting("high")
	pm.begin_loading_grace(2.0)
	t.assert_true((pm.record_frame_delta(1.25) as Dictionary).is_empty(), "Congelamento ao carregar é ignorado")
	t.assert_true((pm.record_frame_delta(1.25) as Dictionary).is_empty() and (pm.record_transition_duration_ms(900.0) as Dictionary).is_empty(), "Transição ao carregar é ignorada")
	for i: int in range(200):
		pm.record_frame_delta(0.016)
	pm.record_frame_delta(1.25)
	t.assert_false((pm.record_frame_delta(1.25) as Dictionary).is_empty(), "Congelamentos fora do carregamento ainda reduzem o nível")

	# 4. Modo Livre respeita a resolução e o nível gráfico escolhidos
	var shell: Control = FreeModeShellScript.new() as Control
	tree.root.add_child(shell)
	await tree.process_frame
	shell.call("apply_performance_specs", 1.0, 1, 32, 1)
	t.assert_eq(int((shell.get("_living_vpc") as SubViewportContainer).stretch_shrink), 1, "Modo Livre usa resolução cheia quando o nível permite")
	shell.call("apply_pacote_b_specs", PerformanceManagerScript.get_tier_specs("ultra_light"))
	var sun: DirectionalLight3D = (shell.get("_living_3d") as Node3D).get("_map_key_light") as DirectionalLight3D
	t.assert_eq(sun.shadow_enabled, TacticalMiniatureMeshes3DScript.tier_uses_sun_shadow("ultra_light"), "Nível gráfico chega à luz do mapa")
	shell.call("apply_pacote_b_specs", PerformanceManagerScript.get_tier_specs("balanced"))
	tree.root.remove_child(shell)
	shell.queue_free()
	await tree.process_frame


## Menor altura do veículo; a hélice conta pelo raio, porque ela gira.
static func _lowest_point(vehicle: Node3D) -> float:
	var low: float = 9.0
	for mi_v: Node in vehicle.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mi_v as MeshInstance3D
		if mi.name.begins_with("BlobShadow"):
			continue
		var xf: Transform3D = mi.transform
		var up: Node = mi.get_parent()
		while up != vehicle and up is Node3D:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		xf = vehicle.transform * xf
		var radius: float = 0.0
		for v: Vector3 in mi.mesh.get_faces():
			low = minf(low, (xf * v).y)
			radius = maxf(radius, Vector2(v.x, v.y).length())
		if mi.get_parent() != vehicle:
			low = minf(low, xf.origin.y - radius * xf.basis.get_scale().x)
	return low


## Resumo da geometria e das cores visíveis, para distinguir peças de mesma contagem de triângulos.
static func _vehicle_signature(root: Node3D) -> String:
	var sig: Array[String] = []
	for mi_v: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi_v as MeshInstance3D).mesh
		for s: int in range(mesh.get_surface_count()):
			var arr: Array = mesh.surface_get_arrays(s)
			sig.append("%d/%d" % [hash(arr[Mesh.ARRAY_VERTEX]), hash(arr[Mesh.ARRAY_COLOR])])
	sig.sort()
	return "|".join(sig)
