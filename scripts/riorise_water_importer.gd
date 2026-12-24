extends RefCounted
class_name RioRiseWaterImporter

# Importa a geometria derivada das 59 superfícies legíveis de FTUE_water.dat.
# Coordenadas GTA SA (X,Y,Z) -> Godot (X,Z,-Y).
# Os polígonos são dados de água, não substituem terreno nem modelos 3D.
# O arquivo GeoJSON deve ser copiado para res://data/riorise/water_surfaces.geojson.

static func import_surfaces(
	parent: Node3D,
	json_path: String = "res://data/riorise/water_surfaces.geojson",
	world_offset: Vector3 = Vector3.ZERO,
	world_scale: float = 1.0,
	water_color: Color = Color(0.08, 0.36, 0.55, 0.58)
) -> Dictionary:
	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "Arquivo GeoJSON não encontrado: " + json_path}

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "GeoJSON inválido."}
	if not parsed.has("features") or typeof(parsed.features) != TYPE_ARRAY:
		return {"ok": false, "error": "GeoJSON sem coleção de features."}

	var material := StandardMaterial3D.new()
	material.albedo_color = water_color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.18
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var imported := 0
	var skipped := 0
	var bounds_min := Vector3(INF, INF, INF)
	var bounds_max := Vector3(-INF, -INF, -INF)

	for feature in parsed.features:
		if typeof(feature) != TYPE_DICTIONARY:
			skipped += 1
			continue
		var geometry: Dictionary = feature.get("geometry", {})
		if geometry.get("type", "") != "Polygon":
			skipped += 1
			continue
		var rings: Array = geometry.get("coordinates", [])
		if rings.is_empty() or typeof(rings[0]) != TYPE_ARRAY:
			skipped += 1
			continue
		var ring: Array = rings[0]
		if ring.size() < 4:
			skipped += 1
			continue

		var properties: Dictionary = feature.get("properties", {})
		var heights: Array = properties.get("z_values", [])
		var vertices := PackedVector3Array()
		for i in range(4):
			var point: Array = ring[i]
			if point.size() < 2:
				break
			var gta_x := float(point[0])
			var gta_y := float(point[1])
			var gta_z := float(heights[i]) if i < heights.size() else 0.0
			var godot_position := Vector3(gta_x, gta_z, -gta_y) * world_scale + world_offset
			vertices.append(godot_position)
			bounds_min.x = minf(bounds_min.x, godot_position.x)
			bounds_min.y = minf(bounds_min.y, godot_position.y)
			bounds_min.z = minf(bounds_min.z, godot_position.z)
			bounds_max.x = maxf(bounds_max.x, godot_position.x)
			bounds_max.y = maxf(bounds_max.y, godot_position.y)
			bounds_max.z = maxf(bounds_max.z, godot_position.z)

		if vertices.size() != 4:
			skipped += 1
			continue

		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([
			Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP
		])
		# A ordem 0-1-3 / 0-3-2 respeita os quads do arquivo de origem.
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 3, 0, 3, 2])

		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)

		var water := MeshInstance3D.new()
		water.name = "RioRise_Water_%03d" % imported
		water.mesh = mesh
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.set_meta("source_line", int(properties.get("source_line", -1)))
		water.set_meta("source_flag", int(properties.get("flag", 0)))
		parent.add_child(water)
		imported += 1

	var bounds := {}
	if imported > 0:
		bounds = {
			"min_godot": [bounds_min.x, bounds_min.y, bounds_min.z],
			"max_godot": [bounds_max.x, bounds_max.y, bounds_max.z]
		}

	return {
		"ok": true,
		"imported_surfaces": imported,
		"skipped_surfaces": skipped,
		"coordinate_conversion": "GTA_XYZ_TO_GODOT_X_Z_NEG_Y",
		"world_scale": world_scale,
		"world_offset": [world_offset.x, world_offset.y, world_offset.z],
		"bounds": bounds,
		"warning": "A geometria está em coordenadas mundiais GTA SA. Só alinhar à cena após importar o mapa correspondente; não é um mapa completo."
	}
