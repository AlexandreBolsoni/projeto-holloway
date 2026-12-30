class_name FacilityBatch3D
extends RefCounted
## Desenha centenas de bases com poucas chamadas: bases do mesmo tipo, dono e faixa de tamanho, na mesma
## faixa do mapa, viram um só MultiMesh por camada. As faixas mantêm o descarte do que está fora da tela.
## Cada grupo tem MacroCore / RegionalLayer / TacticalLayer, como as bases avulsas, para o controlador de zoom.

const TacticalMiniatureMeshes3DScript = preload("res://scenes/map/tactical_miniature_meshes_3d.gd")

enum Side { PLAYER, FOREIGN }

const REGION_WORLD_W: float = 5.12
const SIZE_STEP: float = 1.6
const LAYERS: Array = [["MacroCore", "_core"], ["RegionalLayer", "_regional"], ["TacticalLayer", "_tactical"]]

var _groups: Dictionary = {}


func add(site: Dictionary, position: Vector3, side: int) -> void:
	var kind: String = str(site["kind"])
	var reach: float = TacticalMiniatureMeshes3DScript.get_facility_reach(site)
	var size_step: int = roundi(log(reach) / log(SIZE_STEP))
	var key: String = "%s|%d|%d|%d" % [kind, side, size_step, floori(position.x / REGION_WORLD_W)]
	if not _groups.has(key):
		_groups[key] = {"kind": kind, "side": side, "reach": reach, "transforms": []}
	var group: Dictionary = _groups[key] as Dictionary
	group["reach"] = maxf(float(group["reach"]), reach)
	var basis: Basis = Basis(Vector3.UP, float(site["angle_rad"])).scaled(Vector3.ONE * float(site["scale"]))
	(group["transforms"] as Array).append(Transform3D(basis, position))


## Cria os nós sob `parent` e registra cada grupo no controlador de zoom.
func build(parent: Node3D, detail_high: bool, zoom_ctrl: RefCounted) -> void:
	var meshes: Dictionary = TacticalMiniatureMeshes3DScript.ensure_meshes(detail_high)
	for key: String in _groups.keys():
		var group: Dictionary = _groups[key] as Dictionary
		var side: int = int(group["side"])
		var root: Node3D = Node3D.new()
		root.name = "Bases_" + key.replace("|", "_")
		for layer: Array in LAYERS:
			var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mmi.name = str(layer[0])
			mmi.multimesh = _build_multimesh(meshes[str(group["kind"]) + str(layer[1])] as Mesh, group["transforms"] as Array)
			mmi.material_override = TacticalMiniatureMeshes3DScript.get_side_material(side)
			root.add_child(mmi)
		parent.add_child(root)
		if zoom_ctrl != null:
			zoom_ctrl.call("register_facility", root, float(group["reach"]), side == Side.PLAYER)
	_groups.clear()


static func _build_multimesh(mesh: Mesh, transforms: Array) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i] as Transform3D)
	return mm
