## The furniture there is (data/furniture.json), for the room and the yard: what Juno sells and for how
## much, what a new player finds at home, and how much floor each piece takes (assets/furniture/
## layout.json and outdoor.json, made with the models). The game fixes every price: a character can only
## name a piece.
class_name Furniture
extends RefCounted

const FILE := "res://data/furniture.json"
const LAYOUTS := ["res://assets/furniture/layout.json", "res://assets/furniture/outdoor.json"]

static var _data := {}
static var _shapes := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


## {"size": [width, depth], "centre": [x, z], "flat": bool, "seats": [[x, z, facing, height]],
## "lamps": [[x, y, z, colour, by day, by evening]], and for a tall one "view": [x0, x1, z0, z1, y0, y1],
## what of it can hide the player}, all as the piece stands unturned, facing +z.
static func shape(id: String) -> Dictionary:
	if _shapes.is_empty():
		for layout: String in LAYOUTS:
			_shapes.merge(JSON.parse_string(FileAccess.get_file_as_string(layout)))
	return _shapes[id]


static func is_piece(id: String) -> bool:
	return Inventory.catalogue().get(id, {}).get("kind") == "furniture"


static func name_of(id: String) -> String:
	return str(Inventory.catalogue()[id].name).to_lower()


## A tile is a square of paving or a plot: it lies on the yard's own grid, one to a square.
static func is_tile(id: String) -> bool:
	return id in data().tiles


## A plot is for planting, so nothing stands on it.
static func is_plot(id: String) -> bool:
	return id in data().plots


static func sold(id: String) -> bool:
	return data().sold.has(id)


static func price_of(id: String) -> int:
	return int(data().sold[id].acorns)


static func materials_of(id: String) -> Dictionary:
	return data().sold[id].materials


## "2 melons and 1 tomato"
static func words(materials: Dictionary) -> String:
	var parts: Array = materials.keys().map(func(id: String) -> String: return Farm.amount(id, int(materials[id])))
	if parts.size() < 2:
		return "".join(parts)
	return ", ".join(parts.slice(0, -1)) + " and " + parts[-1]


## What a piece takes, as pictures to stand beside its price.
static func material_marks(id: String, inventory: Inventory) -> Array[Control]:
	var marks: Array[Control] = []
	var needed := materials_of(id)
	for material: String in needed:
		var mark := Style.material(load(Inventory.picture(material)), inventory.how_many(material), int(needed[material]))
		mark.name = "need_" + material
		mark.title = Inventory.catalogue()[material].name
		mark.about = "Grow it from the %s, sold by Barnaby." % Farm.seed_name(Farm.grown_from(material))
		mark.note = "You have %d. This takes %d." % [inventory.how_many(material), int(needed[material])]
		mark.warn = inventory.how_many(material) < int(needed[material])
		mark.tooltip_text = mark.title  # there is no hover card without one
		marks.append(mark)
	return marks


## The materials still wanted for a piece: {material: how many more}.
static func missing(id: String, inventory: Inventory) -> Dictionary:
	var out := {}
	var needed := materials_of(id)
	for material: String in needed:
		var short := int(needed[material]) - inventory.how_many(material)
		if short > 0:
			out[material] = short
	return out


## The piece a character named, such as "the blue sofa", among `ids`, or "".
static func find(said: String, ids: Array) -> String:
	var wanted := said.to_lower().strip_edges()
	var best := ""
	for id: String in ids:
		var name := name_of(id)
		if wanted == id or wanted == name:
			return id
		if _says(wanted, name):
			if name.length() > (name_of(best).length() if best != "" else 0):
				best = id  # "round rug" rather than "rug"
	if best != "":
		return best
	var groups: Dictionary = data().words  # "the tree", for whichever tree there is
	for word: String in groups:
		if _says(wanted, word):
			for id: String in groups[word]:
				if id in ids:
					return id
	return ""


static func _says(said: String, name: String) -> bool:
	return (" " + said + " ").contains(" " + name + " ") or (" " + said + " ").contains(" " + name + "s ")


static func _listing(id: String, inventory: Inventory) -> Dictionary:
	var needs := words(materials_of(id))
	return {"name": name_of(id), "price": price_of(id), "needs": needs if needs != "" else "no materials",
		"stored_by_the_player": inventory.how_many(id)}


## The `list_furniture` tool: everything, or one kind of it, a tab of the catalogue.
static func list(inventory: Inventory, kind := "") -> Dictionary:
	var materials := {}
	for id: String in inventory.ids("farm").filter(Farm.is_harvest):
		materials[name_of(id)] = inventory.how_many(id)
	var ids: Array = data().sold.keys()
	var of_kind := ids.filter(func(id: String) -> bool: return data().sold[id].tab == kind)
	return {"furniture": (of_kind if not of_kind.is_empty() else ids).map(_listing.bind(inventory)),
		"kinds": data().tabs.map(func(tab: Array) -> String: return tab[0]),
		"player_has": {"acorns": inventory.acorns, "materials": materials}}


## The `request_materials` tool: what a piece takes, and what the player still lacks.
static func request_materials(said: String, inventory: Inventory) -> Dictionary:
	var id := find(said, data().sold.keys())
	if id == "":
		return {"error": "that is not sold here", "sold_here": data().sold.keys().map(name_of)}
	var have := {}
	for material: String in materials_of(id):
		have[name_of(material)] = inventory.how_many(material)
	var short := missing(id, inventory)
	var needs := words(materials_of(id))
	return {"item": name_of(id), "needs": needs if needs != "" else "no materials", "player_has": have,
		"still_missing": words(short) if not short.is_empty() else "nothing",
		"note": "Each material grows from the seed of its own sound: the player buys it from Barnaby, plants it in the yard outside their house and harvests it."}


## The `sell_furniture` tool. `confirm` is a Callable(id) -> bool that asks the player; acorns and
## materials are only taken when they say yes.
static func sell(said: String, inventory: Inventory, confirm: Callable) -> Dictionary:
	var id := find(said, data().sold.keys())
	if id == "":
		return {"sold": false, "reason": "that is not sold here", "sold_here": data().sold.keys().map(name_of)}
	var item := name_of(id)
	var price := price_of(id)
	if inventory.acorns < price:
		return {"sold": false, "reason": "the player does not have enough acorns", "item": item,
			"price": price, "acorns": inventory.acorns}
	var short := missing(id, inventory)
	if not short.is_empty():
		return {"sold": false, "reason": "the player is short of materials", "item": item,
			"still_missing": words(short)}
	if not await confirm.call(id):
		return {"sold": false, "reason": "the player decided not to buy it", "item": item}
	if not inventory.buy_furniture(id):
		return {"sold": false, "reason": "the player no longer has enough", "item": item}
	return {"sold": true, "item": item, "price": price, "acorns_left": inventory.acorns,
		"note": "It is in the player's storage. They put it out at home or in the yard."}
