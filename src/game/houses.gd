## The houses the player can have in place of the first one, as data/houses.json says: for each, the
## scenery of its yard and of its inside, and where its doors are. What an area is not told here, it
## does as for the first house.
class_name Houses
extends RefCounted

const FILE := "res://data/houses.json"
const FIRST := "starter"  # the attic room and its cottage, which the areas know for themselves

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


## What is told about a house's "yard" or "home", or nothing for the first house.
static func of(id: String, part: String) -> Dictionary:
	return data().get(id, {}).get(part, {})


## The [x, z] under `key`, or `otherwise`.
static func point(told: Dictionary, key: String, otherwise: Vector2) -> Vector2:
	var at: Array = told.get(key, [otherwise.x, otherwise.y])
	return Vector2(at[0], at[1])
