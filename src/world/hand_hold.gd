## What is in the player's right hand. While something is, the arm is held out to the side whatever
## the animation does with it, so the thing stays upright and clear of the head.
class_name HandHold
extends SkeletonModifier3D

const BONE := "Arm-1"
const GRIP := Vector3(-55, 70, 5)  # the hand as modelled, in the model's units
const HELD := Vector3(-74, 98, 22)  # and where it is held

var thing := MeshInstance3D.new()  # its grip is at its origin


func _init() -> void:
	name = "hand"
	add_child(thing)


func _process_modification() -> void:
	var skeleton := get_skeleton()
	var arm := skeleton.find_bone(BONE)
	var rest := skeleton.get_bone_global_rest(arm)
	var shoulder := skeleton.get_bone_global_pose(arm).origin
	var raise := Quaternion((GRIP - rest.origin).normalized(), (HELD - rest.origin).normalized())
	skeleton.set_bone_global_pose(arm, Transform3D(Basis(raise) * rest.basis, shoulder))
	thing.position = shoulder + raise * (GRIP - rest.origin)
