## The town square: eight shops in a ring round a fountain, four gardens and the ways out. The model, its
## collision shapes and the places of its lamps were made together.
class_name TownArea
extends Area

const SCENE := preload("res://assets/town/town.glb")
const LAYOUT := "res://assets/town/layout.json"
## The shops in the order the town was built: the area behind the door, what the door says, how far the
## door stands right of the middle of the house, and how deep the house is.
const SHOPS := [
	["cafe", "coffee shop", 1.0, 5.2], ["restaurant", "restaurant", -1.0, 5.2], ["barber", "barber's", -1.3, 4.6],
	["clothing", "clothes shop", 1.3, 4.6], ["library", "library", 0.0, 5.2], ["seeds", "seed shop", -1.3, 4.6],
	["furniture", "furniture shop", -1.3, 4.6], ["estate", "estate agent's", 1.3, 4.6],
]
## Under the four arches, and where the player stands on coming back through each.
const TO_FARM := Vector2(26.4, 0)        # Sproutsong, on the east side
const FROM_FARM := Vector2(25.0, 0)
const TO_ACADEMY := Vector2(0, -21.4)    # Academia, north
const FROM_ACADEMY := Vector2(0, -20.0)
const TO_WATERFALL := Vector2(0, 21.4)   # Waterfall, south
const FROM_WATERFALL := Vector2(0, 20.0)
const TO_BARRACKS := Vector2(-26.4, 0)   # Barracks, west
const FROM_BARRACKS := Vector2(-25.0, 0)


## Where the player stands on leaving a shop, and which way they look: {"at": Vector2, "facing": float}
static func outside(shop: String) -> Dictionary:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var i := SHOPS.map(func(entry: Array) -> String: return entry[0]).find(shop)
	return {"at": _before(layout.buildings[i], SHOPS[i], 2.4), "facing": layout.buildings[i].turn}


## The place on the ground `out` metres in front of a house, in line with its door.
static func _before(house: Dictionary, shop: Array, out: float) -> Vector2:
	var at := Vector3(house.at[0], 0, house.at[1]) + Vector3(shop[2], 0, shop[3] / 2 + out).rotated(Vector3.UP, house.turn)
	return Vector2(at.x, at.z)


func _ready() -> void:
	var town := SCENE.instantiate()
	add_child(town)
	add_floors(town)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	seats = layout.seats
	spawn = Vector2(0, 8.0)  # south of the fountain
	start_view = Vector3(0.37, 0.36, 15.0)  # low and far enough to take in the shops' roofs
	look_height = 2.2
	add_buildings(town, layout.buildings, "shop_%d")
	for i in SHOPS.size():
		var shop: Array = SHOPS[i]
		var house: Dictionary = layout.buildings[i]
		var door := {"at": _before(house, shop, 1.15), "to": shop[0], "label": "enter the " + shop[1], "facing": PI}
		if shop[0] == "cafe":
			door.spawn = Vector2(1.6, 4.0)
		doors.append(door)
	# `facing` is the way the player looks on arriving: on from the arch they went through
	doors.append_array([
		{"at": TO_FARM, "to": "farm", "label": "go to Sproutsong Farm", "facing": PI / 2},
		{"at": TO_ACADEMY, "to": "academy", "label": "go to the Coven Academia", "facing": -PI / 2},
		{"at": TO_WATERFALL, "to": "waterfall", "label": "go to the waterfall", "facing": PI / 2},
		{"at": TO_BARRACKS, "to": "barracks", "label": "go to the barracks", "facing": -PI / 2},
	])
	var daylight := Daylight.new()
	for at: Array in layout.lamps:
		daylight.add_lamp(Vector3(at[0], at[1], at[2]), Color("ffb35c"), 4.5, 0.0, 1.6)
	var fountain := Fountain.new()
	add_child(fountain)
	daylight.turned.connect(fountain.set_dusk)
	add_child(daylight)
	add_townsfolk("town")
