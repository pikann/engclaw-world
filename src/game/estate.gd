## What Penny Hart sells (data/estate.json): the houses, and a wider island for whichever house the player
## has, each for acorns and the magic crystals the Mumbles drop. The game fixes every price: a character
## can only name a house.
class_name Estate
extends RefCounted

const FILE := "res://data/estate.json"
const LAND := "island"  # what the island is asked for by, among the houses

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func sold(id: String) -> bool:
	return data().houses.has(id)


static func name_of(id: String) -> String:
	return Houses.data()[id].name if Houses.data().has(id) else "cottage"


## The next widening after `level` of them, or {} when there is no more.
static func wider(level: int) -> Dictionary:
	var islands: Array = data().islands
	return islands[level] if level < islands.size() else {}


## {crystal id: how many}, as whole numbers.
static func price_of(entry: Dictionary) -> Dictionary:
	var out := {}
	for id: String in entry.price:
		out[id] = int(entry.price[id])
	return out


static func acorns_of(entry: Dictionary) -> int:
	return int(entry.get("acorns", 0))


## "500 acorns and 5 small magic crystals", or without the acorns when there are none.
static func words(price: Dictionary, acorns := 0) -> String:
	var parts: Array = price.keys().map(func(id: String) -> String:
		return "%d %s%s" % [price[id], Inventory.catalogue()[id].name.to_lower(), "" if price[id] == 1 else "s"])
	if acorns > 0:
		parts.push_front("%d acorns" % acorns)
	if parts.size() < 2:
		return "".join(parts)
	return ", ".join(parts.slice(0, -1)) + " and " + parts[-1]


## The crystals still wanted: {crystal id: how many more}.
static func missing(price: Dictionary, inventory: Inventory) -> Dictionary:
	var out := {}
	for id: String in price:
		if inventory.how_many(id) < price[id]:
			out[id] = price[id] - inventory.how_many(id)
	return out


## Whether the player has both the acorns and the crystals for a house's or a widening's `entry`.
static func affords(entry: Dictionary, inventory: Inventory) -> bool:
	return inventory.acorns >= acorns_of(entry) and missing(price_of(entry), inventory).is_empty()


## The crystals of a price as pictures, each saying how many the player has of how many.
static func marks(price: Dictionary, inventory: Inventory) -> Array[Control]:
	var out: Array[Control] = []
	for id: String in price:
		var mark := Style.material(load(Inventory.picture(id)), inventory.how_many(id), price[id])
		mark.name = "need_" + id
		mark.title = Inventory.catalogue()[id].name
		mark.about = Inventory.catalogue()[id].about
		mark.note = "You have %d. This takes %d." % [inventory.how_many(id), price[id]]
		mark.warn = inventory.how_many(id) < price[id]
		mark.tooltip_text = mark.title  # there is no hover card without one
		out.append(mark)
	return out


## The house a character named, such as "the ship" or "the Japanese one with two floors", or "".
static func find(said: String) -> String:
	var wanted := said.to_lower().strip_edges()
	for id: String in data().houses:
		if wanted == id or wanted.contains(name_of(id).to_lower()):
			return id
	var words := {"japanese_house": ["two-storey", "two storey"], "garden_house": ["garden", "japanese"], "storybook_cottage": ["cottage", "storybook"],
		"stone_tower_house": ["tower", "stone"], "timber_manor": ["manor", "timber"], "ship_house": ["ship", "boat"]}
	for id: String in words:
		if words[id].any(func(word: String) -> bool: return wanted.contains(word)):
			return id
	return ""


static func _held(inventory: Inventory) -> Dictionary:
	var held := {"acorns": inventory.acorns}
	for size: String in ["small", "medium", "large"]:
		held[size + " magic crystals"] = inventory.how_many("crystal_" + size)
	return held


## The `list_houses` tool.
static func list(inventory: Inventory) -> Dictionary:
	var houses: Array = data().houses.keys().map(func(id: String) -> Dictionary:
		var entry: Dictionary = data().houses[id]
		return {"name": name_of(id), "size": entry.size, "about": entry.about, "price": words(price_of(entry), acorns_of(entry)),
			"they_live_there": id == inventory.house})
	var next := wider(inventory.island)
	return {"houses": houses, "they_live_in": name_of(inventory.house),
		"island": {"wider_for": words(price_of(next), acorns_of(next)), "next": next.name} if not next.is_empty()
			else "already as wide as it gets",
		"player_has": _held(inventory),
		"note": "Magic crystals come from defeating Mumbles in the forest: small from a Murmur, medium from a Hush, large from a Grumble."}


static func _refusal(entry: Dictionary, inventory: Inventory) -> Dictionary:
	var price := price_of(entry)
	var short := maxi(0, acorns_of(entry) - inventory.acorns)
	var lacking := "magic crystals" if short == 0 else "acorns" if missing(price, inventory).is_empty() \
		else "acorns or magic crystals"
	return {"sold": false, "reason": "the player does not have enough " + lacking, "price": words(price, acorns_of(entry)),
		"still_missing": words(missing(price, inventory), short), "player_has": _held(inventory)}


## The `buy_house` tool. `confirm` is a Callable(id) -> bool that asks the player; nothing is taken until
## they say yes.
static func buy_house(said: String, inventory: Inventory, confirm: Callable) -> Dictionary:
	var id := find(said)
	if id == "":
		return {"sold": false, "reason": "there is no such house",
			"sold_here": data().houses.keys().map(name_of)}
	if id == inventory.house:
		return {"sold": false, "reason": "they live there already", "house": name_of(id)}
	var entry: Dictionary = data().houses[id]
	if not affords(entry, inventory):
		return _refusal(entry, inventory).merged({"house": name_of(id)})
	if not await confirm.call(id):
		return {"sold": false, "reason": "the player decided not to buy it", "house": name_of(id)}
	if not inventory.buy_house(id):
		return {"sold": false, "reason": "the player no longer has enough", "house": name_of(id)}
	return {"sold": true, "house": name_of(id),
		"note": "It is theirs. All their indoor furniture is in their storage, for them to put out again. The Home button takes them there."}


## The `expand_island` tool, as `buy_house`.
static func expand(inventory: Inventory, confirm: Callable) -> Dictionary:
	var next := wider(inventory.island)
	if next.is_empty():
		return {"sold": false, "reason": "their island is already as wide as it gets"}
	if not affords(next, inventory):
		return _refusal(next, inventory)
	if not await confirm.call(LAND):
		return {"sold": false, "reason": "the player decided not to buy it"}
	if not inventory.expand_island():
		return {"sold": false, "reason": "the player no longer has enough"}
	return {"sold": true, "island": next.name, "note": "Their home island is wider now."}
