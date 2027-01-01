## What is in the player's hands. While something is, an arm is held out whatever the animation does
## with it, and both for a weapon that takes two hands: each weapon has its own way to be held. An arm
## has one bone, so a hand can only go where the stiff arm reaches from its shoulder.
class_name HandHold
extends SkeletonModifier3D

const ARMS := {"right": "Arm-1", "left": "Arm1"}
const GRIP := Vector3(-55, 70, 5)  # the right hand as modelled, in the model's units; the left mirrors it
const HELD := Vector3(-74, 98, 22)  # where a thing is held that has no way of its own

## How each weapon is held, in the model's units with the player facing +z and their right hand at -x.
## "right" and "left" are where those hands reach, "turn" is how the thing is turned, in degrees: x tips
## its top forward and z out past the right hand. Its grip is in the right hand, in the left with "in",
## or at "at"; "also" is a place on the thing that the left hand takes hold of.
const HOLDS := {
	"wand": {"right": Vector3(-62, 118, 52), "turn": Vector3(38, 0, 24)},  # raised, ready to cast
	"sword": {"right": Vector3(-76, 88, 26), "turn": Vector3(12, 0, 42)},  # drawn, out to the side
	"bow": {"left": Vector3(82, 100, 28), "in": "left", "turn": Vector3(0, -18, -8)},  # in the bow hand
	"spell_book": {"right": Vector3(-36, 86, 42), "left": Vector3(36, 86, 42), "at": Vector3(0, 66, 44),
		"turn": Vector3(-8, 0, 0)},  # before them in both hands
	"staff": {"right": Vector3(-70, 90, 26), "turn": Vector3(0, 0, 3)},  # its foot on the ground
	"crystal_ball": {"right": Vector3(-72, 94, 40)},  # on the palm, held out to look into
	"war_hammer": {"right": Vector3(-55, 122, 40), "turn": Vector3(0, 0, 55), "also": Vector3(0, -62, 0)},
	"blunderbuss": {"right": Vector3(-36, 88, 44), "turn": Vector3(0, 180, -14), "also": Vector3(-64, -4, 0)},
}

var thing := MeshInstance3D.new()  # its grip is at its origin
var id := ""  # of the thing


func _init() -> void:
	name = "hand"
	add_child(thing)


func _process_modification() -> void:
	var hold: Dictionary = HOLDS.get(id, {"right": HELD})
	var hands := {}
	for side: String in ARMS:
		if hold.has(side):
			hands[side] = _reach(side, hold[side])
	var turn: Vector3 = hold.get("turn", Vector3.ZERO)
	var place: Vector3 = hold["at"] if hold.has("at") else hands[hold.get("in", "right")]
	thing.transform = Transform3D(Basis.from_euler(turn * PI / 180.0), place)
	if hold.has("also"):
		_reach("left", thing.transform * (hold.also as Vector3))


## Turns the arm of that side so that its hand goes towards `target`, and says where the hand is.
func _reach(side: String, target: Vector3) -> Vector3:
	var skeleton := get_skeleton()
	var arm := skeleton.find_bone(ARMS[side])
	var rest := skeleton.get_bone_global_rest(arm)
	var shoulder := skeleton.get_bone_global_pose(arm).origin
	var grip := GRIP if side == "right" else Vector3(-GRIP.x, GRIP.y, GRIP.z)
	var raise := Quaternion((grip - rest.origin).normalized(), (target - rest.origin).normalized())
	skeleton.set_bone_global_pose(arm, Transform3D(Basis(raise) * rest.basis, shoulder))
	return shoulder + raise * (grip - rest.origin)
