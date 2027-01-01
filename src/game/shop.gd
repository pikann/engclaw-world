## What is for sale and for how much (data/shop.json). The game fixes every price: a character can
## only name an item.
class_name Shop
extends RefCounted

const FILE := "res://data/shop.json"

var prices := {}  # item id -> acorns
var fish := {}    # item id -> {fish id: how many}, for what also takes fish
var order := ""   # the dish ordered and not yet paid for


static func data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE))


static func open(place: String) -> Shop:
	var shop := Shop.new()
	var listed: Dictionary = data()[place]
	for id: String in listed:
		var entry: Variant = listed[id]
		if entry is Dictionary:  # a dish: acorns and fish
			shop.prices[id] = int(entry.acorns)
			shop.fish[id] = entry.fish
		else:
			shop.prices[id] = int(entry)
	return shop


func menu(inventory: Inventory = null) -> Dictionary:
	var out := {"items": prices.keys().map(func(id: String) -> Dictionary:
		var entry := {"name": Inventory.catalogue()[id].name.to_lower(), "price": prices[id]}
		if fish.has(id):
			entry.fish = _named(fish[id])
		return entry)}
	if inventory and not fish.is_empty():
		var held := {}
		for one: String in inventory.ids("fish"):
			held[one] = inventory.how_many(one)
		out.player_has = {"acorns": inventory.acorns, "fish": _named(held)}
	return out


## {fish id: count} by the names a character says.
static func _named(counts: Dictionary) -> Dictionary:
	var out := {}
	for id: String in counts:
		out[Inventory.catalogue()[id].name.to_lower()] = int(counts[id])
	return out


## The fish a dish still wants: {fish id: how many more}.
func missing(id: String, inventory: Inventory) -> Dictionary:
	var out := {}
	var needed: Dictionary = fish.get(id, {})
	for one: String in needed:
		var short := int(needed[one]) - inventory.how_many(one)
		if short > 0:
			out[one] = short
	return out


## Why the player cannot pay for `id`, or {} when they can.
func _short_of(id: String, inventory: Inventory) -> Dictionary:
	var item: String = Inventory.catalogue()[id].name.to_lower()
	var wanting := missing(id, inventory)
	if inventory.acorns >= prices[id] and wanting.is_empty():
		return {}
	var reason := "the player does not have enough acorns" if wanting.is_empty() else \
		"the player does not have enough fish" if inventory.acorns >= prices[id] else \
		"the player does not have enough acorns or fish"
	var out := {"reason": reason, "item": item, "price": prices[id], "acorns": inventory.acorns}
	if not wanting.is_empty():
		out.fish_missing = _named(wanting)
	return out


## The `take_order` tool: notes the dish and takes nothing. A new order replaces the last.
func take_order(said: String, inventory: Inventory) -> Dictionary:
	var id := find(said)
	if id == "":
		return {"ordered": false, "reason": "that is not on the menu", "menu": menu().items}
	var short := _short_of(id, inventory)
	if not short.is_empty():
		short.ordered = false
		return short
	order = id
	return {"ordered": true, "item": Inventory.catalogue()[id].name.to_lower(), "price": prices[id],
		"fish": _named(fish.get(id, {}))}


## The `serve_bill` tool: the player confirms, then pays for the dish ordered and gets it.
func serve_bill(inventory: Inventory, confirm: Callable) -> Dictionary:
	if order == "":
		return {"sold": false, "reason": "nothing has been ordered yet"}
	var answer := await sell(order, inventory, confirm)
	if answer.sold or answer.reason == "the player decided not to buy it":
		order = ""
	return answer


## The item a character named, such as "a Matcha latte", or "" when it is not sold here.
func find(said: String) -> String:
	var wanted := said.to_lower().replace("’", "'").strip_edges().trim_prefix("the ").trim_prefix("a ") \
		.trim_prefix("an ").trim_prefix("one ")
	for id: String in prices:
		if wanted == id or wanted == Inventory.catalogue()[id].name.to_lower():
			return id
	return ""


## The `sell_item` tool. `confirm` is a Callable(id, price) -> bool that asks the player; acorns
## and fish are only taken when they say yes.
func sell(said: String, inventory: Inventory, confirm: Callable) -> Dictionary:
	var id := find(said)
	if id == "":
		return {"sold": false, "reason": "that is not on the menu", "menu": menu().items}
	var short := _short_of(id, inventory)
	if not short.is_empty():
		short.sold = false
		return short
	var price: int = prices[id]
	var item: String = Inventory.catalogue()[id].name.to_lower()
	if not await confirm.call(id, price):
		return {"sold": false, "reason": "the player decided not to buy it", "item": item}
	if not inventory.buy(id, price, fish.get(id, {})):
		return {"sold": false, "reason": "the player no longer has enough to pay", "item": item}
	return {"sold": true, "item": item, "price": price, "acorns_left": inventory.acorns}
