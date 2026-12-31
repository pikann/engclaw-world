## What a character looks like while the Transform spell is on them: the model of a thing on the
## list, standing where their feet are, its middle over theirs.
class_name Form
extends RefCounted

const PAINT := preload("res://src/world/character.gd")


## A new node for `thing` of the list. `room`, above 0, is the most it may measure any way, so that a
## big thing gets indoors.
static func of(thing: Dictionary, room := 0.0) -> Node3D:
	var form := Node3D.new()
	form.name = "form"
	var model := _model(thing)
	form.add_child(model)
	var box := _box(model)
	var fit := 1.0
	var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if room > 0.0 and longest > room:
		fit = room / longest
	model.scale *= fit
	model.position = (model.position - Vector3(box.get_center().x, box.position.y, box.get_center().z)) * fit
	return form


static func _model(thing: Dictionary) -> Node3D:
	if thing.has("piece"):
		return Furnishings.model(thing.piece)
	if thing.has("npc"):
		return Character.of(Npc.load_file(Npc.FOLDER + thing.npc + ".json").look)
	if thing.has("held"):
		return PAINT.thing_to_hold(thing.held)
	if thing.has("crop"):
		var crops: Node = (load("res://assets/farm/crops.glb") as PackedScene).instantiate()
		var crop := crops.get_node(thing.crop + "_5").duplicate() as Node3D
		crops.free()
		crop.transform = Transform3D.IDENTITY
		return crop
	return (load(thing.model) as PackedScene).instantiate()


## The bounds of everything seen of `model`, in the space of its parent.
static func _box(model: Node3D) -> AABB:
	if model is Character:  # its meshes are posed by bones, so their own bounds say little
		var height: float = model.height()
		return AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, height, 0.6))
	var box := AABB()
	var first := true
	var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for mesh: MeshInstance3D in meshes:
		var frame := mesh.transform
		var above := mesh.get_parent()
		while mesh != model and above != model:
			frame = (above as Node3D).transform * frame
			above = above.get_parent()
		if mesh != model:
			frame = model.transform * frame
		var bounds := frame * mesh.get_aabb()
		box = bounds if first else box.merge(bounds)
		first = false
	return box
