## A shop off the town square. Its model and its layout (collision shapes, seats, lamps and where
## people stand) were made together. The coffee shop has its own area.
class_name ShopArea
extends Area

const FOLDER := "res://assets/shops/"
const EVENING := CafeArea.EVENING
var shop: String


func _init(name_of_shop := "") -> void:
	shop = name_of_shop


func _ready() -> void:
	var room_model: Node = (load(FOLDER + shop + ".glb") as PackedScene).instantiate()
	add_child(room_model)
	add_floors(room_model)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + shop + ".json"))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	seats = layout.seats
	var door := Vector2(layout.door[0], layout.door[1])
	spawn = door + Vector2(0, -1.2)
	yaw_limits = Vector2(-0.3, 1.3)  # the two walls must stay behind
	var outside := TownArea.outside(shop)
	doors = [{"at": door, "to": "town", "spawn": outside.at, "facing": outside.facing, "label": "go outside"}]
	var daylight := Daylight.new(CafeArea.DAY, EVENING)
	for spot: Array in layout.lamps:  # [x, y, z, colour, by day, by evening]
		daylight.add_lamp(Vector3(spot[0], spot[1], spot[2]), Color(spot[3]), 3.4, spot[4], spot[5])
	darken_windows_at_night(daylight, room_model)
	add_child(daylight)
	add_staff(shop, layout.staff)
	add_guests(layout.guests.map(func(seat: float) -> int: return int(seat)))
