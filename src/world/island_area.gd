## A sky island out of doors, built by a script of ours: its ground, the collision shapes and the places
## of the models that stand on it were made together. The farm, the waterfall and the barracks are three.
class_name IslandArea
extends Area

const WATER := preload("res://src/world/farm_water.gdshader")
const MODELS := "res://assets/sproutsong/models/%s.glb"  # drawn first for the farm, and shared
const PATCH := 12.0      # what is strewn is drawn a patch of ground at a time, so each is lit by its own lamps
const PUFFS := 6         # of smoke from a chimney

var _puffs: Array[MeshInstance3D] = []
var _chimney := Vector3.ZERO
var _time := 0.0


static func _line(points: Array) -> PackedVector2Array:
	return PackedVector2Array(points.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1])))


static func _point(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])


## Sets the streams, the pools and the waterfalls running.
func _pour(model: Node) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var own := mesh.mesh.surface_get_material(i)
			if not own or own.resource_name != "s_water":
				continue
			var water := ShaderMaterial.new()
			water.shader = WATER
			var falling := String(mesh.get_parent().name).contains("fall")
			var low := (mesh.global_transform * mesh.get_aabb()).position.y
			water.set_shader_parameter("falling", falling)
			if falling and low < -2.0:  # the fall off the island ends in the air
				water.set_shader_parameter("ends_at", low)
			mesh.set_surface_override_material(i, water)


## Stands the models that are one of a kind. What is high in a building goes under its "cut_" node, to
## be cleared from the camera's way.
func _stand(island: Node3D, models: Array) -> void:
	for entry: Array in models:  # [name, x, y, z, turn, scale, building or -1]
		var model := _model(entry[0])
		model.position = Vector3(entry[1], entry[2], entry[3])
		model.rotation.y = entry[4]
		model.scale = Vector3.ONE * entry[5]
		island.add_child(model)
		var building := int(entry[6])
		if building < 0:
			continue
		var holder: Node3D = island.find_child("cut_%d" % building, true, false)
		if not holder:
			holder = Node3D.new()
			holder.name = "cut_%d" % building
			island.add_child(holder)
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if not String(mesh.name).begins_with("base"):
				mesh.reparent(holder)


## A model drawn for the farm, or, by "yard:" or "academy:" before its name, one of those sets' own.
static func _model(called: String) -> Node3D:
	if called.begins_with("academy:"):
		return load("res://assets/academy/props/%s.glb" % called.get_slice(":", 1)).instantiate()
	if not called.begins_with("yard:"):
		return load(MODELS % called).instantiate()
	var outdoor: Node = load("res://assets/furniture/outdoor.glb").instantiate()
	var own: Node3D = outdoor.find_child(called.get_slice(":", 1), true, false)
	own.get_parent().remove_child(own)
	outdoor.free()
	own.owner = null
	own.position = Vector3.ZERO
	var model := Node3D.new()  # to be placed and turned without losing its own turn
	model.add_child(own)
	return model


## Puts out what there are many of, all of one kind in one patch of ground drawn together.
func _strew(strewn: Dictionary) -> void:
	for called: String in strewn:
		var patches := {}  # patch -> where they stand
		for at: Array in strewn[called]:  # [x, y, z, turn, scale, stretch along it]
			var turned := Basis(Vector3.UP, at[3]) * Basis.from_scale(Vector3(at[4] * at[5], at[4], at[4]))
			var patch := Vector2i(floori(at[0] / PATCH), floori(at[2] / PATCH))
			patches.get_or_add(patch, []).append(Transform3D(turned, Vector3(at[0], at[1], at[2])))
		var model := _model(called)
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var own := Transform3D.IDENTITY  # where the part is within the model
			var node: Node3D = part
			while node != model:
				own = node.transform * own
				node = node.get_parent()
			for places: Array in patches.values():
				var many := MultiMesh.new()
				many.transform_format = MultiMesh.TRANSFORM_3D
				many.mesh = part.mesh
				many.instance_count = places.size()
				for i in places.size():
					many.set_instance_transform(i, places[i] * own)
				var drawn := MultiMeshInstance3D.new()
				drawn.multimesh = many
				add_child(drawn)
		model.free()


## A model that goes round about its own middle, part of a building and hidden with it.
func _turning(called: String, at: Vector3, building: int) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	add_child(pivot)
	var model := _model(called)
	pivot.add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		buildings[building].meshes.append(mesh)
	return pivot


## Puffs of smoke for the chimney at `at`, hidden with its house.
func _light_the_hearth(at: Vector3, building: int) -> void:
	_chimney = at
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	for i in PUFFS:
		var puff := MeshInstance3D.new()
		var haze := StandardMaterial3D.new()
		haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		haze.albedo_color = Color(0.93, 0.92, 0.9, 0.0)
		puff.mesh = ball
		puff.material_override = haze
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puff)
		_puffs.append(puff)
		buildings[building].meshes.append(puff)


## The smoke rises; call it each frame, after `_time`.
func _smoke() -> void:
	for i in _puffs.size():
		var age := fposmod(_time * 0.22 + float(i) / PUFFS, 1.0)
		_puffs[i].position = _chimney + Vector3(age * age * 0.9 + sin(_time + i) * 0.06, age * 2.2, 0)
		_puffs[i].scale = Vector3.ONE * (0.22 + age * 0.5)
		(_puffs[i].material_override as StandardMaterial3D).albedo_color.a = minf(age * 5.0, 1.0 - age) * 0.6
