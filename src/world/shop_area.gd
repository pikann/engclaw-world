## A shop off the town square. Its model and its layout (collision shapes, seats, lamps and where
## people stand) were made together. The coffee shop has its own area, as Mia works there.
class_name ShopArea
extends Area

const FOLDER := "res://assets/shops/"
const EVENING := CafeArea.EVENING
## Who works where, in the order of the layout's staff places.
const STAFF := {"barber": ["theo"], "clothing": ["lulu"], "restaurant": ["rosa", "marco"], "furniture": ["juno"],
	"estate": ["penny"], "seeds": ["barnaby"], "library": ["quill"]}
const STAND_IN := Character.PLAYER  # for any place without a townsperson of its own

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
	var names: Array = STAFF.get(shop, [])
	for i in layout.staff.size():
		var worker: Array = layout.staff[i]  # [x, z, facing, tint of a stand-in, what they stand on]
		var staff := Character.named(names[i]) if i < names.size() else Character.make(STAND_IN, Color(worker[3]))
		add_character(staff, Vector3(worker[0], worker[4], worker[1]), worker[2])
		var file := "res://data/npcs/%s.json" % names[i] if i < names.size() else ""
		if file != "" and FileAccess.file_exists(file):  # those with something to say
			people.append({"at": Vector2(worker[0], worker[1]), "name": str(names[i]).capitalize(), "file": file})
	# a few guests, so the room does not feel empty
	for i: int in layout.guests:
		var guest := Character.make(Character.PLAYER, Color.from_hsv(fmod(i * 0.17, 1.0), 0.3, 1.0))
		add_child(guest)
		guest.sit_on(seats[i])
		taken[i] = true
