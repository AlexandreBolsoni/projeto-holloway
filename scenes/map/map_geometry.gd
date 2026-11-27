class_name MapGeometry
extends RefCounted


static func get_country_footprint(country_id: String) -> PackedVector2Array:
	match country_id:
		"bra":
			return PackedVector2Array([
				Vector2(-0.85, -0.70), Vector2(0.45, -0.80), Vector2(1.05, -0.10),
				Vector2(0.70, 0.85), Vector2(-0.15, 1.05), Vector2(-0.80, 0.40)
			])
		"deu":
			return PackedVector2Array([
				Vector2(-0.55, -0.55), Vector2(0.55, -0.60), Vector2(0.70, 0.15),
				Vector2(0.45, 0.60), Vector2(-0.50, 0.50), Vector2(-0.65, -0.05)
			])
		"ussr":
			return PackedVector2Array([
				Vector2(-1.40, -0.75), Vector2(1.30, -0.85), Vector2(1.65, 0.10),
				Vector2(0.95, 0.70), Vector2(-0.75, 0.65), Vector2(-1.45, 0.15)
			])
		"usa":
			return PackedVector2Array([
				Vector2(-1.35, -0.65), Vector2(1.25, -0.70), Vector2(1.30, 0.35),
				Vector2(0.45, 0.75), Vector2(-0.90, 0.65), Vector2(-1.40, 0.10)
			])
		"gbr":
			return PackedVector2Array([
				Vector2(-0.35, -0.65), Vector2(0.30, -0.55), Vector2(0.45, 0.25),
				Vector2(0.25, 0.60), Vector2(-0.35, 0.50), Vector2(-0.42, -0.10)
			])
		"che":
			return PackedVector2Array([
				Vector2(-0.42, -0.28), Vector2(0.42, -0.30), Vector2(0.48, 0.12),
				Vector2(0.20, 0.36), Vector2(-0.36, 0.32), Vector2(-0.48, -0.04)
			])
		"bol":
			return PackedVector2Array([
				Vector2(-0.48, -0.45), Vector2(0.38, -0.48), Vector2(0.56, 0.15),
				Vector2(0.25, 0.56), Vector2(-0.45, 0.48), Vector2(-0.58, 0.02)
			])
		"irn":
			return PackedVector2Array([
				Vector2(-0.68, -0.50), Vector2(0.58, -0.56), Vector2(0.80, 0.18),
				Vector2(0.35, 0.65), Vector2(-0.52, 0.52), Vector2(-0.75, -0.02)
			])
		_:
			return PackedVector2Array([
				Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)
			])


static func get_decorative_continents() -> Array:
	return [
		{
			"name": "NorthAmericaBase",
			"pos": Vector3(-4.5, 0.0, -1.7),
			"height": 0.10,
			"poly": PackedVector2Array([
				Vector2(-2.2, -1.5), Vector2(1.9, -1.6), Vector2(2.1, 0.9),
				Vector2(0.6, 1.5), Vector2(-1.8, 1.1)
			])
		},
		{
			"name": "SouthAmericaBase",
			"pos": Vector3(-3.7, 0.0, 2.5),
			"height": 0.10,
			"poly": PackedVector2Array([
				Vector2(-1.6, -1.4), Vector2(1.5, -1.3), Vector2(1.7, 0.6),
				Vector2(0.3, 2.2), Vector2(-1.4, 1.2)
			])
		},
		{
			"name": "EuropeAfricaBase",
			"pos": Vector3(0.7, 0.0, 0.6),
			"height": 0.10,
			"poly": PackedVector2Array([
				Vector2(-2.1, -3.5), Vector2(1.9, -3.5), Vector2(2.1, 0.5),
				Vector2(1.2, 2.9), Vector2(-0.6, 3.0), Vector2(-1.7, 0.8)
			])
		},
		{
			"name": "AsiaBase",
			"pos": Vector3(4.1, 0.0, -0.9),
			"height": 0.10,
			"poly": PackedVector2Array([
				Vector2(-2.1, -2.4), Vector2(2.6, -2.3), Vector2(2.9, 1.3),
				Vector2(0.9, 2.3), Vector2(-1.9, 1.9)
			])
		}
	]


static func build_extruded_mesh(polygon: PackedVector2Array, height: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var count: int = polygon.size()
	if count < 3:
		return st.commit()

	# Centroid for reliable convex/star-shaped top cap fan
	var center: Vector2 = Vector2.ZERO
	for p: Vector2 in polygon:
		center += p
	center /= float(count)

	# Top cap (facing +Y)
	for i: int in range(count):
		var p1: Vector2 = polygon[i]
		var p2: Vector2 = polygon[(i + 1) % count]
		st.add_vertex(Vector3(center.x, height, center.y))
		st.add_vertex(Vector3(p1.x, height, p1.y))
		st.add_vertex(Vector3(p2.x, height, p2.y))

	# Side walls
	for i: int in range(count):
		var a: Vector2 = polygon[i]
		var b: Vector2 = polygon[(i + 1) % count]
		var top_a: Vector3 = Vector3(a.x, height, a.y)
		var top_b: Vector3 = Vector3(b.x, height, b.y)
		var bot_a: Vector3 = Vector3(a.x, 0.0, a.y)
		var bot_b: Vector3 = Vector3(b.x, 0.0, b.y)

		st.add_vertex(top_a)
		st.add_vertex(bot_a)
		st.add_vertex(bot_b)

		st.add_vertex(top_a)
		st.add_vertex(bot_b)
		st.add_vertex(top_b)

	st.generate_normals()
	return st.commit()
