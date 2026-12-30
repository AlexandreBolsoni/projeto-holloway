class_name Battlefront3D
extends Node3D
## Frentes de batalha animadas, iguais no Modo História e no Modo Livre.
## Cada guerra é um nó sobre a linha real da frente, com -Z voltado para o defensor. Mover a frente é
## só mover esse nó, sem recriar nada. Quem avança dá lances à frente e atira; quem perde recua, e a
## parte mais castigada dá meia-volta. Somente visual: nunca altera o estado da guerra.

const BattlefrontGeometryScript = preload("res://scenes/map/battlefront_geometry.gd")
const TacticalMiniatureMeshes3DScript = preload("res://scenes/map/tactical_miniature_meshes_3d.gd")
const FX_SHADER: Shader = preload("res://scenes/map/battlefront_fx.gdshader")

const PX_TO_3D: float = 0.01
const ISO_TO_3D: float = 10.24
const GROUND_Y: float = 0.09
const FX_Y: float = 0.012
const AIR_Y: float = 0.24

const FX_BURST: int = 0
const FX_ARROWS: int = 1
const FX_SUPPLY: int = 2
const FX_RING: int = 3
const FX_SHOT: int = 4
const FX_PLATE: int = 5

## Abaixo deste ritmo a frente é tratada como parada: os dois lados só trocam tiros.
const STALEMATE_RATE: float = BattlefrontGeometryScript.STALEMATE_RATE
const ROUT_RATE: float = 0.45
const UNIT_SPACING: float = 0.115
const MAX_UNITS_FOCUS: int = 5
const MAX_UNITS_OTHER: int = 2
const FIRE_MOMENTS: Array[float] = [0.42, 0.58]
const SHOT_SPAN: float = 0.055
## Só refaz a disposição ao longo da linha quando a frente andou isto (o resto é deslocamento simples).
const RELAYOUT_STEP: float = 0.012
const OUTCOME_SECONDS: float = 2.4
const HIDDEN: Transform3D = Transform3D(Vector3(0.0001, 0, 0), Vector3(0, 0.0001, 0), Vector3(0, 0, 0.0001), Vector3.ZERO)

var _views: Dictionary = {}
var _outcomes: Array = []
var _grid: PackedByteArray = PackedByteArray()
var _era: int = 1
var _detail_high: bool = true
var _time: float = 0.0
var _boost: float = 1.0


## wars: lista de BattlefrontGeometry.make_war. Guerras que continuam só recebem os valores novos.
## outcomes: id -> {px, color} das que terminaram com vencedor; a onda de vitória toca uma única vez.
func sync_wars(wars: Array, grid: PackedByteArray, era: int, detail_high: bool, outcomes: Dictionary = {}) -> void:
	_grid = grid
	if era != _era or detail_high != _detail_high:
		_era = era
		_detail_high = detail_high
		_clear_views()
	var alive: Dictionary = {}
	for w_v: Variant in wars:
		var war: Dictionary = w_v as Dictionary
		var id: String = str(war["id"])
		alive[id] = true
		if _views.has(id) and str((_views[id] as Dictionary)["key"]) == _structure_key(war):
			var view: Dictionary = _views[id] as Dictionary
			war["prog"] = (view["war"] as Dictionary)["prog"] # o valor exibido desliza por set_progress
			view["war"] = war
			_apply_rate(view)
		else:
			if _views.has(id):
				_free_view(id)
			_views[id] = _build_view(war)
	for id: String in _views.keys():
		if not alive.has(id):
			if outcomes.has(id):
				_play_outcome((outcomes[id] as Dictionary)["px"] as Vector2, (outcomes[id] as Dictionary)["color"] as Color)
			_free_view(id)


## Progresso exibido de cada guerra, de -1 a +1.
func set_progress(shown: Dictionary) -> void:
	for id_v: Variant in shown.keys():
		if _views.has(id_v):
			var view: Dictionary = _views[id_v] as Dictionary
			(view["war"] as Dictionary)["prog"] = clampf(float(shown[id_v]), -1.0, 1.0)
			_place_front(view, false)


## De longe as miniaturas crescem um pouco, para a guerra continuar visível; de perto, encolhem como as outras unidades.
func set_camera_zoom(zoom: float) -> void:
	var boost: float = clampf(2.6 / maxf(0.1, zoom), 1.0, 1.9) * TacticalMiniatureMeshes3DScript.get_unit_zoom_scale(zoom)
	if absf(boost - _boost) < 0.06:
		return
	_boost = boost
	for id: String in _views.keys():
		_place_front(_views[id] as Dictionary, true)


## Onda na cor do vencedor quando o território cai ou a invasão é repelida.
func _play_outcome(center_px: Vector2, color: Color) -> void:
	var mi: MeshInstance3D = _add_plane(self, FX_RING, Vector2(1.7, 1.7))
	mi.position = _px_to_3d(center_px, GROUND_Y + 0.05)
	(mi.material_override as ShaderMaterial).set_shader_parameter("tint", color.lightened(0.25))
	(mi.material_override as ShaderMaterial).set_shader_parameter("strength", 0.0)
	_outcomes.append({"node": mi, "t": 0.0})


func get_war_count() -> int:
	return _views.size()


func get_active_outcome_count() -> int:
	return _outcomes.size()


## Situação de cada frente para testes e depuração.
func get_debug_view(id: String) -> Dictionary:
	if not _views.has(id):
		return {}
	var v: Dictionary = _views[id] as Dictionary
	return {
		"position": (v["root"] as Node3D).position, "rate": float((v["war"] as Dictionary)["rate"]),
		"attackers": _positions(v["att"] as Array), "defenders": _positions(v["def"] as Array),
		"arrows_visible": (v["arrows"] as Node3D).visible, "arrows_reversed": absf((v["arrows"] as Node3D).rotation.y) > 1.0,
		"length": float(v["length"]), "supply_mesh": (v["supply"] as MeshInstance3D).mesh
	}


func get_front_positions() -> Dictionary:
	var out: Dictionary = {}
	for id: String in _views.keys():
		out[id] = ((_views[id] as Dictionary)["root"] as Node3D).position
	return out


func advance(delta: float) -> void:
	_time += delta
	for id: String in _views.keys():
		_animate(_views[id] as Dictionary, delta)
	for i: int in range(_outcomes.size() - 1, -1, -1):
		var o: Dictionary = _outcomes[i] as Dictionary
		o["t"] = float(o["t"]) + delta / OUTCOME_SECONDS
		if float(o["t"]) >= 1.0:
			(o["node"] as Node).queue_free()
			_outcomes.remove_at(i)
		else:
			((o["node"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("strength", ease(float(o["t"]), 0.5))


# --- construção -------------------------------------------------------------------------------

func _structure_key(war: Dictionary) -> String:
	return "%d|%d|%s|%s|%d" % [war["att_idx"], war["tgt_idx"], war["origin_px"], war["focus"], war["offensive"]]


func _build_view(war: Dictionary) -> Dictionary:
	var focus: bool = bool(war["focus"])
	var root: Node3D = Node3D.new()
	add_child(root)
	var dir: Vector2 = war["dir"] as Vector2
	root.basis = Basis.looking_at(Vector3(dir.x, 0.0, dir.y), Vector3.UP)
	var view: Dictionary = {
		"key": _structure_key(war), "war": war, "root": root, "length": 0.1, "center": 0.0, "laid_prog": 99.0,
		"att": [], "def": [], "column": [], "world": [], "jets": []
	}
	view["arrows"] = _add_plane(root, FX_ARROWS, Vector2.ONE)
	(view["arrows"] as Node3D).position.y = FX_Y

	var burst_count: int = (14 if focus else 7) if _detail_high else (7 if focus else 4)
	view["bursts"] = _add_multi(root, FX_BURST, burst_count)
	var bursts: MultiMesh = (view["bursts"] as MultiMeshInstance3D).multimesh
	for i: int in range(burst_count):
		var big: bool = i % 3 == 0
		bursts.set_instance_transform(i, Transform3D.IDENTITY)
		bursts.set_instance_custom_data(i, Color(fposmod(float(i) * 0.381 + float(war["seed"]), 1.0), 0.42 + 0.09 * float(i % 4), 0.105 if big else 0.062, 1.0 if big else 0.45))

	var max_units: int = MAX_UNITS_FOCUS if focus else MAX_UNITS_OTHER
	if not _detail_high:
		max_units = mini(max_units, 3 if focus else 1)
	for side: String in ["att", "def"]:
		for i: int in range(max_units):
			var tank: Node3D = _add_tank(root, war["%s_color" % side] as Color)
			(view[side] as Array).append({"node": tank, "turret": tank.get_node("TurretPivot"), "x": 0.0, "z": 0.0, "bulge": 0.0, "used": false, "snap": true})
	view["shots"] = _add_multi(root, FX_SHOT, max_units * 4)
	# Peça na cor do país sob cada tanque: de longe é ela que diz de quem é a tropa
	view["plates"] = _add_multi(root, FX_PLATE, max_units * 2)
	(view["plates"] as Node3D).position.y = FX_Y * 0.5

	# Linha de suprimento e coluna de reforço, da base de partida até a frente
	var supply: MeshInstance3D = _add_plane(self, FX_SUPPLY, Vector2.ONE)
	view["supply"] = supply
	(view["world"] as Array).append(supply)
	if focus:
		for i: int in range(3 if int(war["offensive"]) != 0 else 1):
			var marcher: Node3D = _add_tank(self, war["def_color" if int(war["offensive"]) < 0 else "att_color"] as Color)
			(view["column"] as Array).append(marcher)
			(view["world"] as Array).append(marcher)
	var sorties: Array[String] = []
	if focus or _detail_high:
		sorties.append("att")
	if focus and _detail_high:
		sorties.append("def")
	for side: String in sorties:
		var jet: Node3D = TacticalMiniatureMeshes3DScript.create_military_fighter_actor(
			(war["%s_color" % side] as Color).lightened(0.25), _era, _detail_high, TacticalMiniatureMeshes3DScript.SCALE_FIGHTER, true
		)
		add_child(jet)
		(view["jets"] as Array).append({"node": jet, "side": side})
		(view["world"] as Array).append(jet)
	_apply_rate(view)
	_place_front(view, true)
	return view


func _add_tank(parent: Node3D, color: Color) -> Node3D:
	var tank: Node3D = TacticalMiniatureMeshes3DScript.create_tank_actor(color.lightened(0.18), _detail_high, 1.0, _era)
	parent.add_child(tank)
	return tank


func _add_plane(parent: Node3D, kind: int, size: Vector2) -> MeshInstance3D:
	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _make_fx_material(kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_multi(parent: Node3D, kind: int, count: int) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = PlaneMesh.new()
	(mm.mesh as PlaneMesh).size = Vector2.ONE
	mm.instance_count = count
	# O shader espalha as instâncias, então o volume de descarte é definido aqui
	mm.custom_aabb = AABB(Vector3(-1.6, -0.1, -0.5), Vector3(3.2, 0.4, 1.0))
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _make_fx_material(kind)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.position.y = FX_Y + 0.035
	parent.add_child(mmi)
	return mmi


static func _make_fx_material(kind: int) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FX_SHADER
	mat.render_priority = 6 if kind == FX_BURST or kind == FX_SHOT else 4
	mat.set_shader_parameter("fx_kind", kind)
	return mat


func _free_view(id: String) -> void:
	var view: Dictionary = _views[id] as Dictionary
	(view["root"] as Node).queue_free()
	for n_v: Variant in (view["world"] as Array):
		(n_v as Node).queue_free()
	_views.erase(id)


func _clear_views() -> void:
	for id: String in _views.keys():
		_free_view(id)


# --- posição e ritmo --------------------------------------------------------------------------

## Setas na cor de quem empurra, apontando para onde a frente vai. Frente parada não tem seta.
func _apply_rate(view: Dictionary) -> void:
	var war: Dictionary = view["war"] as Dictionary
	var rate: float = float(war["rate"])
	var arrows: MeshInstance3D = view["arrows"] as MeshInstance3D
	arrows.visible = absf(rate) >= STALEMATE_RATE
	arrows.rotation.y = 0.0 if rate >= 0.0 else PI
	var winner: Color = (war["att_color"] if rate >= 0.0 else war["def_color"]) as Color
	var mat: ShaderMaterial = arrows.material_override as ShaderMaterial
	mat.set_shader_parameter("tint", winner.lightened(0.55))
	mat.set_shader_parameter("strength", lerpf(0.55, 0.95, absf(rate)))
	var supply_mat: ShaderMaterial = (view["supply"] as MeshInstance3D).material_override as ShaderMaterial
	supply_mat.set_shader_parameter("tint", (war["att_color"] as Color).lightened(0.45))
	supply_mat.set_shader_parameter("strength", 0.75 if bool(war["focus"]) else 0.45)


func _place_front(view: Dictionary, force_layout: bool) -> void:
	var war: Dictionary = view["war"] as Dictionary
	var prog: float = float(war["prog"])
	if force_layout or absf(prog - float(view["laid_prog"])) >= RELAYOUT_STEP:
		_layout(view, prog)
	var dir: Vector2 = war["dir"] as Vector2
	var iso: Vector2 = dir * BattlefrontGeometryScript.front_along(war, prog) + Vector2(-dir.y, dir.x) * float(view["center"])
	var front: Vector3 = _px_to_3d(iso * BattlefrontGeometryScript.PX_PER_ISO, GROUND_Y)
	(view["root"] as Node3D).position = front

	var supply: MeshInstance3D = view["supply"] as MeshInstance3D
	var origin: Vector3 = _px_to_3d(war["origin_px"] as Vector2, GROUND_Y - 0.004)
	var back: Vector3 = front - Vector3(dir.x, 0.0, dir.y) * _side_gap(view)
	var gap: float = Vector2(back.x - origin.x, back.z - origin.z).length()
	supply.visible = gap > 0.10
	if supply.visible:
		var flat_back: Vector3 = Vector3(back.x, origin.y, back.z)
		supply.transform = Transform3D(Basis.looking_at(flat_back - origin, Vector3.UP).scaled_local(Vector3(0.022 * _boost, 1.0, gap)), (origin + flat_back) * 0.5)
		(supply.material_override as ShaderMaterial).set_shader_parameter("strip_len", gap)


func _side_gap(view: Dictionary) -> float:
	return clampf(float(view["length"]) * 0.30, 0.05, 0.085) * _boost


## Distribui as unidades pelo trecho da linha que está dentro do país.
func _layout(view: Dictionary, prog: float) -> void:
	var war: Dictionary = view["war"] as Dictionary
	var run: Dictionary = BattlefrontGeometryScript.front_run(war, prog, _grid)
	view["laid_prog"] = prog
	view["center"] = float(run["center"])
	view["length"] = float(run["length"]) * ISO_TO_3D
	var length: float = float(view["length"])
	for side: String in ["att", "def"]:
		var units: Array = view[side] as Array
		var used: int = clampi(int(length / (UNIT_SPACING * _boost)), 1, units.size())
		for i: int in range(units.size()):
			var u: Dictionary = units[i] as Dictionary
			u["used"] = i < used
			(u["node"] as Node3D).visible = i < used
			if i >= used:
				u["snap"] = true
				continue
			# Lados intercalados: um tanque não fica exatamente em frente ao outro
			var slot: float = (float(i) + (0.38 if side == "att" else 0.62)) / float(used) - 0.5
			u["goal_x"] = slot * minf(length * 0.86, float(used) * UNIT_SPACING * 1.7 * _boost)
			u["bulge"] = -BattlefrontGeometryScript.bulge(war, prog, float(view["center"]) + float(u["goal_x"]) / ISO_TO_3D) * ISO_TO_3D
	var gap: float = _side_gap(view)
	var burst_mat: ShaderMaterial = (view["bursts"] as MultiMeshInstance3D).material_override as ShaderMaterial
	burst_mat.set_shader_parameter("spread", Vector2(length * 0.88, gap * 2.6))
	burst_mat.set_shader_parameter("size_boost", _boost * clampf(length / 0.22, 0.6, 1.0))
	var arrows: Node3D = view["arrows"] as Node3D
	arrows.scale = Vector3(clampf(length * 0.42, 0.09, 0.20) * _boost, 1.0, clampf(length * 0.95, 0.16, 0.40) * _boost)


# --- animação ---------------------------------------------------------------------------------

func _animate(view: Dictionary, delta: float) -> void:
	var war: Dictionary = view["war"] as Dictionary
	for node_key: String in ["arrows", "bursts", "supply"]:
		((view[node_key] as GeometryInstance3D).material_override as ShaderMaterial).set_shader_parameter("fx_time", _time)
	var rate: float = float(war["rate"])
	var shots: MultiMesh = (view["shots"] as MultiMeshInstance3D).multimesh
	var shot_i: int = 0
	var plates: MultiMesh = (view["plates"] as MultiMeshInstance3D).multimesh
	var plate_i: int = 0
	var gap: float = _side_gap(view)
	for side: String in ["att", "def"]:
		var sign_z: float = 1.0 if side == "att" else -1.0
		var drive: float = rate * sign_z
		var units: Array = view[side] as Array
		var plate_color: Color = (war["%s_color" % side] as Color).lightened(0.12)
		for i: int in range(units.size()):
			var u: Dictionary = units[i] as Dictionary
			if bool(u["used"]):
				_animate_unit(u, i, side, sign_z, drive, gap, float(war["seed"]), delta)
				shot_i = _write_shots(shots, shot_i, u, sign_z, gap)
				var turn: Basis = Basis(Vector3.UP, (u["node"] as Node3D).rotation.y)
				plates.set_instance_transform(plate_i, Transform3D(turn.scaled_local(Vector3(0.082, 1.0, 0.112) * _boost), Vector3(float(u["x"]), 0.0, float(u["z"]))))
				plates.set_instance_custom_data(plate_i, plate_color)
				plate_i += 1
	for i: int in range(shot_i, shots.instance_count):
		shots.set_instance_transform(i, HIDDEN)
	for i: int in range(plate_i, plates.instance_count):
		plates.set_instance_transform(i, HIDDEN)
	_animate_column(view, rate)
	_animate_jets(view)


## Lances curtos: a unidade dispara à frente e a linha a alcança; na derrota, recua do mesmo jeito.
func _animate_unit(u: Dictionary, i: int, side: String, sign_z: float, drive: float, gap: float, seed_v: float, delta: float) -> void:
	var node: Node3D = u["node"] as Node3D
	var cycle: float = fposmod(_time * 0.20 + float(i) * 0.37 + seed_v + (0.0 if side == "att" else 0.21), 1.0)
	var bound: float = smoothstep(0.0, 0.26, cycle) * (1.0 - smoothstep(0.62, 1.0, cycle))
	var reach: float = 0.0
	if absf(drive) >= STALEMATE_RATE:
		reach = signf(drive) * lerpf(0.014, 0.034, minf(1.0, absf(drive))) * bound * _boost
	var fleeing: bool = drive <= -ROUT_RATE and i % 2 == 1
	var since_shot: float = 9.0
	for moment: float in FIRE_MOMENTS:
		if cycle >= moment:
			since_shot = minf(since_shot, cycle - moment)
	u["shot"] = -1.0 if fleeing or since_shot > SHOT_SPAN else since_shot / SHOT_SPAN
	var recoil: float = 0.010 * _boost * (1.0 - float(u["shot"])) if float(u["shot"]) >= 0.0 else 0.0
	var goal_z: float = float(u["bulge"]) + sign_z * (gap - reach + recoil + (gap * 0.55 if fleeing else 0.0))
	var weight: float = 1.0 if bool(u["snap"]) else 1.0 - exp(-delta * 5.0)
	u["snap"] = false
	u["x"] = lerpf(float(u["x"]), float(u["goal_x"]), weight)
	u["z"] = lerpf(float(u["z"]), goal_z, weight)
	node.position = Vector3(float(u["x"]), 0.0, float(u["z"]))
	node.scale = Vector3.ONE * TacticalMiniatureMeshes3DScript.SCALE_TANK * _boost
	var facing: float = 0.0 if (side == "att") != fleeing else PI
	node.rotation.y = lerp_angle(node.rotation.y, facing, weight)
	(u["turret"] as Node3D).rotation.y = sin(_time * 0.7 + float(i) * 2.1 + seed_v * 5.0) * 0.24


## Clarão no cano e projétil até a linha inimiga, sincronizados com o recuo do tanque.
func _write_shots(shots: MultiMesh, at: int, u: Dictionary, sign_z: float, gap: float) -> int:
	var t: float = float(u["shot"])
	if t < 0.0 or at + 1 >= shots.instance_count:
		return at
	var turret: float = (u["turret"] as Node3D).rotation.y
	var aim: Vector3 = Vector3(-sin(turret), 0.0, -cos(turret)) * sign_z
	var muzzle: Vector3 = Vector3(float(u["x"]), 0.0, float(u["z"])) + aim * 0.075 * _boost
	var flash: float = 0.075 * _boost * (1.0 - t * 0.5)
	shots.set_instance_transform(at, Transform3D(Basis.from_scale(Vector3(flash, 1.0, flash)), muzzle))
	shots.set_instance_custom_data(at, Color(1.0, 0.86, 0.45, 1.0 - t))
	var shell: Basis = Basis.looking_at(aim, Vector3.UP).scaled_local(Vector3(0.012 * _boost, 1.0, 0.055 * _boost))
	shots.set_instance_transform(at + 1, Transform3D(shell, muzzle + aim * gap * 1.7 * t))
	shots.set_instance_custom_data(at + 1, Color(1.0, 0.97, 0.80, 1.0 - t * 0.4))
	return at + 2


func _animate_column(view: Dictionary, rate: float) -> void:
	var column: Array = view["column"] as Array
	if column.is_empty():
		return
	var war: Dictionary = view["war"] as Dictionary
	# Quem lançou a ofensiva é quem recebe a coluna; sem ofensiva, são os reforços do atacante
	var from_px: Vector2 = (war["target_px"] if int(war["offensive"]) < 0 else war["origin_px"]) as Vector2
	var start: Vector3 = _px_to_3d(from_px, GROUND_Y)
	var front: Vector3 = (view["root"] as Node3D).position
	var span: Vector3 = front - start
	var travel: float = span.length() - _side_gap(view) * 2.0
	var retreating: bool = int(war["offensive"]) == 0 and rate <= -ROUT_RATE
	for i: int in range(column.size()):
		var tank: Node3D = column[i] as Node3D
		tank.visible = travel > 0.14
		if not tank.visible:
			continue
		var u: float = fposmod(_time * 0.075 / maxf(0.35, travel) + float(i) * minf(0.33, 0.12 * _boost / travel), 1.0)
		if retreating:
			u = 1.0 - u
		var heading: Vector3 = span.normalized() * (-1.0 if retreating else 1.0)
		tank.transform = Transform3D(
			Basis.looking_at(heading, Vector3.UP).scaled_local(Vector3.ONE * TacticalMiniatureMeshes3DScript.SCALE_TANK * _boost * minf(1.0, minf(u, 1.0 - u) * 12.0 + 0.02)),
			start + span.normalized() * travel * u
		)


## Surtidas em circuito fechado: o caça vai até a linha, passa por ela e volta sem dar meia-volta no ar.
func _animate_jets(view: Dictionary) -> void:
	var war: Dictionary = view["war"] as Dictionary
	var dir: Vector2 = war["dir"] as Vector2
	var front: Vector3 = (view["root"] as Node3D).position
	for j_v: Variant in (view["jets"] as Array):
		var j: Dictionary = j_v as Dictionary
		var attacking: bool = str(j["side"]) == "att"
		var fwd: Vector3 = Vector3(dir.x, 0.0, dir.y) * (1.0 if attacking else -1.0)
		var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
		var home: Vector3 = _px_to_3d((war["origin_px"] if attacking else war["target_px"]) as Vector2, 0.0)
		var half: float = clampf(Vector2(home.x - front.x, home.z - front.z).length() * 0.5, 0.16, 0.60)
		var angle: float = _time * 0.42 / maxf(0.35, half) + float(war["seed"]) * TAU + (0.0 if attacking else 2.4)
		var width: float = half * 0.42
		var pos: Vector3 = front + fwd * (cos(angle) * half - half * 0.72) + right * sin(angle) * width
		var heading: Vector3 = fwd * -sin(angle) * half + right * cos(angle) * width
		pos.y = AIR_Y + (0.0 if attacking else 0.03)
		(j["node"] as Node3D).transform = Transform3D(Basis.looking_at(heading.normalized(), Vector3.UP).scaled_local(Vector3.ONE * _boost), pos)


static func _positions(units: Array) -> Array:
	var out: Array = []
	for u_v: Variant in units:
		if bool((u_v as Dictionary)["used"]):
			out.append(((u_v as Dictionary)["node"] as Node3D).position)
	return out


static func _px_to_3d(px: Vector2, y: float) -> Vector3:
	return Vector3(px.x * PX_TO_3D, y, px.y * PX_TO_3D)
