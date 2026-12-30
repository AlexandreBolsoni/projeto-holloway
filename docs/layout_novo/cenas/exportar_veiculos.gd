extends SceneTree
const H = preload("res://scenes/workshop/vehicle_hangar_3d.gd")
const PM = preload("res://core/performance_manager.gd")
const SETS := [
	["tank", 1, {"chassis": "ch_medium_welded", "engine": "eng_v12_diesel", "armor": "arm_rolled_homogeneous", "armament": "wpn_75mm_field"}],
	["tank", 2, {"chassis": "ch_mbt_composite", "engine": "eng_gas_turbine", "armor": "arm_era_reactive", "armament": "wpn_120mm_smoothbore"}],
	["tank", 3, {"chassis": "ch_e3_modular_stealth", "engine": "eng_e3_electro_turbine", "armor": "arm_e3_metamaterial_stealth", "armament": "wpn_e3_tactical_railgun"}],
	["aircraft", 1, {"airframe": "af_aluminum_fighter", "engine": "aeng_piston_prop", "avionics": "aav_optical_sight", "payload": "apay_autocannon_20mm"}],
	["aircraft", 2, {"airframe": "af_swept_wing_jet", "engine": "aeng_afterburner_jet", "avionics": "aav_doppler_ew", "payload": "apay_ir_missiles"}],
	["aircraft", 3, {"airframe": "af_e3_stealth_5gen", "engine": "aeng_vector_turbofan", "avionics": "aav_stealth_aesa", "payload": "apay_e3_internal_stealth_bay"}],
	["ship", 1, {"hull": "sh_e1_battleship_hull", "propulsion": "sprop_e1_quad_turbine", "armor": "sarm_citadel_heavy", "weapons": "swpn_e1_quad_380mm"}],
	["ship", 2, {"hull": "sh_destroyer_missile", "propulsion": "sprop_e2_cogag_turbine", "armor": "sarm_ciws_shield", "weapons": "swpn_cruise_vls"}],
	["ship", 3, {"hull": "sh_stealth_trimaran", "propulsion": "sprop_hybrid_electric", "armor": "sarm_cyber_aegis", "weapons": "swpn_railgun_guided"}],
]
func _init() -> void: call_deferred("run")
func w(n: int) -> void:
	for i in range(n): await process_frame
func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var yaw := {"tank": 0.65 + PI, "aircraft": 0.6 + PI, "ship": 0.85 + PI}
	var cat = preload("res://core/catalog_loader.gd").new(); cat.load_all()
	var vp := SubViewport.new(); vp.size = Vector2i(2200, 900); vp.own_world_3d = true; vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	var h: Node3D = H.new(); vp.add_child(h); await w(5)
	PM.apply_shadow_quality("ultra"); h.call("apply_pacote_b_specs", PM.get_tier_specs("ultra")); vp.msaa_3d = Viewport.MSAA_8X
	for k in range(SETS.size()):
		var s: Array = SETS[k]
		h.set_process(true)
		h.call("update_vehicle", s[0], s[2], cat, s[1], true, false, "bra"); await w(6)
		var vr: Node3D = h.get("_vehicle_root")
		(h.get("_turntable") as Node3D).rotation.y = 0.0
		h.set_process(false); await w(2)
		var verts := 0; var f := FileAccess.open("%s/%s%d.json" % [out, s[0], s[1]], FileAccess.WRITE); var parts: Array = []
		var inv: Transform3D = (h.get("_turntable") as Node3D).global_transform.affine_inverse()
		for c in vr.find_children("*", "GeometryInstance3D", true, false):
			if not (c as Node3D).is_visible_in_tree(): continue
			var mesh: Mesh = null; var xfs: Array = []
			if c is MeshInstance3D: mesh = c.mesh; xfs = [Transform3D.IDENTITY]
			elif c is MultiMeshInstance3D and c.multimesh != null:
				mesh = c.multimesh.mesh
				for i in c.multimesh.instance_count: xfs.append(c.multimesh.get_instance_transform(i))
			if mesh == null: print("sem malha ", c.name, " ", c.get_class()); continue
			for si in mesh.get_surface_count():
				var arr := mesh.surface_get_arrays(si); var mt = c.material_override if c.material_override != null else mesh.surface_get_material(si)
				var info := ""; var painted := true; var tint := [1, 1, 1]
				if mt is ShaderMaterial:
					info = mt.shader.resource_path.get_file(); var vpv = mt.get_shader_parameter("vertex_painted"); painted = vpv == null or vpv
					var tc = mt.get_shader_parameter("tint_color"); if tc != null: tint = [tc.r, tc.g, tc.b]
				elif mt is StandardMaterial3D: info = "std"; painted = mt.vertex_color_use_as_albedo; tint = [mt.albedo_color.r, mt.albedo_color.g, mt.albedo_color.b]
				var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var C = arr[Mesh.ARRAY_COLOR]; var U = arr[Mesh.ARRAY_TEX_UV]; var IX = arr[Mesh.ARRAY_INDEX]
				var ord: Array = Array(IX) if IX != null and IX.size() > 0 else range(V.size())
				for x in xfs:
					var T: Transform3D = inv * c.global_transform * x
					var ov: Array = []; var oc: Array = []
					for i in ord:
						var p: Vector3 = T * V[i]; ov.append_array([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001), snappedf(p.z, 0.0001)])
						if C != null and C.size() > 0 and painted: oc.append_array([snappedf(C[i].r, 0.001), snappedf(C[i].g, 0.001), snappedf(C[i].b, 0.001), snappedf(C[i].a, 0.001), snappedf(U[i].x, 0.01) if U != null and U.size() > 0 else 0.0])
						else: oc.append_array([tint[0], tint[1], tint[2], 0.0, 0.0])
					verts += ord.size(); parts.append({"n": String(c.name), "m": info, "p": painted, "flip": T.basis.determinant() < 0.0, "v": ov, "c": oc})
		var fc = null
		f.store_string(JSON.stringify({"parts": parts})); f.close(); print(s[0], s[1], " partes ", parts.size(), " vertices ", verts, " ", parts.map(func(q): return q["m"]).reduce(func(a, b): return a if a.contains(b) else a + "," + b, ""))
	quit()
