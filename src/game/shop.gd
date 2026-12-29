## What is for sale and for how much (data/shop.json). The game fixes every price: a character can
## only name an item.
class_name Shop
extends RefCounted

const FILE := "res://data/shop.json"

var prices := {}  # item id -> acorns


static func data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE))


static func open(place: String) -> Shop:
	var shop := Shop.new()
	var listed: Dictionary = data()[place]
	for id: String in listed:
		shop.prices[id] = int(listed[id])
	return shop


func menu() -> Dictionary:
	return {"items": prices.keys().map(func(id: String) -> Dictionary:
		return {"name": Inventory.catalogue()[id].name.to_lower(), "price": prices[id]})}


## The item a character named, such as "a Matcha latte", or "" when it is not sold here.
func find(said: String) -> String:
	var wanted := said.to_lower().strip_edges().trim_prefix("a ").trim_prefix("an ").trim_prefix("one ")
	for id: String in prices:
		if wanted == id or wanted == Inventory.catalogue()[id].name.to_lower():
			return id
	return ""


## The `sell_item` tool. `confirm` is a Callable(id, price) -> bool that asks the player; acorns
## are only taken when they say yes.
func sell(said: String, inventory: Inventory, confirm: Callable) -> Dictionary:
	var id := find(said)
	if id == "":
		return {"sold": false, "reason": "that is not on the menu", "menu": menu().items}
	var price: int = prices[id]
	var item: String = Inventory.catalogue()[id].name.to_lower()
	if inventory.acorns < price:
		return {"sold": false, "reason": "the player does not have enough acorns", "item": item,
			"price": price, "acorns": inventory.acorns}
	if not await confirm.call(id, price):
		return {"sold": false, "reason": "the player decided not to buy it", "item": item}
	if not inventory.buy(id, price):
		return {"sold": false, "reason": "the player does not have enough acorns", "item": item}
	return {"sold": true, "item": item, "price": price, "acorns_left": inventory.acorns}
