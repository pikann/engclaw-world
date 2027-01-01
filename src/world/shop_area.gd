## A shop off the town square, or the forge at the barracks. Its model and its layout (collision shapes,
## seats, lamps and where people stand) were made together. The coffee shop has its own area.
class_name ShopArea
extends Area

const FOLDER := "res://assets/shops/"
const EVENING := CafeArea.EVENING
## The forge is a dim room: its fire and torches do the lighting, and they glow.
const FORGE_DAY := {"angle": Vector3(-0.95, 0.55, 0), "sky": Color("1d1820"), "ambient": Color("b7a9c2"),
	"ambient_energy": 0.4, "white": 1.4, "sun": Color("ffe4c2"), "sun_energy": 0.62, "fill": Color.BLACK, "fill_energy": 0.0,
	"glow": 0.4}
const FORGE_EVENING := {"sky": Color("0f0b18"), "ambient": Color("766ba8"), "ambient_energy": 0.28, "white": 1.4,
	"sun": Color("8fa2ff"), "sun_energy": 0.14, "fill": Color.BLACK, "fill_energy": 0.0, "glow": 0.75}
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
	var forge := shop == "forge"
	var outside := BarracksArea.outside_the_forge() if forge else TownArea.outside(shop)
	doors = [{"at": door, "to": "barracks" if forge else "town", "spawn": outside.at, "facing": outside.facing,
		"label": "go outside"}]
	var daylight := Daylight.new(FORGE_DAY if forge else CafeArea.DAY, FORGE_EVENING if forge else EVENING)
	for spot: Array in layout.lamps:  # [x, y, z, colour, by day, by evening]
		daylight.add_lamp(Vector3(spot[0], spot[1], spot[2]), Color(spot[3]), 3.4, spot[4], spot[5])
	darken_windows_at_night(daylight, room_model)
	add_child(daylight)
	add_staff(shop, layout.staff)
	add_guests(layout.guests.map(func(seat: float) -> int: return int(seat)))
