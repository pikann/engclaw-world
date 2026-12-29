## What the barber and the boutique can do to the player's look. A change is first only on show,
## and is kept when it is paid for. The game fixes every price: a character can only name things.
class_name Wardrobe
extends RefCounted

signal changed  # the look on show changed

var inventory: Inventory
var showing: Dictionary


func _init(with_inventory: Inventory) -> void:
	inventory = with_inventory
	showing = inventory.look.duplicate(true)


## Puts choices on show, such as {"hair": "bob", "eyes": "green"}. What the game does not have is
## left as it is.
func show(wanted: Dictionary) -> void:
	for part: String in wanted:
		showing[part] = wanted[part]
	showing = Looks.known(showing)
	changed.emit()


## Back to the look the player really has.
func revert() -> void:
	showing = inventory.look.duplicate(true)
	changed.emit()


## Puts an outfit or a thing to hold on show, `part` being "outfit" or "hand", with some of its
## parts in other colours, {part: colour}.
func dye(part: String, id: String, colours := {}) -> void:
	var dyes: Dictionary = showing.dyes.duplicate(true)
	if not colours.is_empty():
		dyes[id] = Looks.dyes(showing, id).merged(colours, true)
	show({part: id, "dyes": dyes})


## Whether the outfit or the thing on show differs from the player's, in itself or in any colour.
func differs_in(part: String) -> bool:
	var id: String = showing[part]
	return id != inventory.look[part] or Looks.dyes(showing, id) != Looks.dyes(inventory.look, id)


## Whether any of these parts on show differs from the player's own.
func differs(parts: Array[String]) -> bool:
	return parts.any(func(part: String) -> bool: return showing[part] != inventory.look[part])


## The visit's price, however many things change.
func haircut_price() -> int:
	return 0 if "haircut" in inventory.vouchers else int(Looks.data().haircut_price)


## Keeps the hair, beard and eyes on show and takes the price. "" when done, else why not.
func keep_haircut() -> String:
	if not differs(Looks.BARBER):
		return "nothing is changed yet"
	var price := haircut_price()
	if not inventory.pay(price):
		return "the player does not have enough acorns"
	if price == 0:
		inventory.use_voucher("haircut")
	var look := inventory.look.duplicate(true)
	for part in Looks.BARBER:
		look[part] = showing[part]
	inventory.set_look(look)
	return ""


## The price of an outfit or of a thing to hold: nothing for what the player owns, whatever its
## colours, or for the outfit their voucher is for.
func price_of(part: String, id: String) -> int:
	if inventory.owns(part, id):
		return 0
	if part == "outfit" and "outfit" in inventory.vouchers and id == Looks.data().vouchers.outfit:
		return 0
	return int(Looks.entry(part, id).price)


## Buys the outfit on show, if it is not owned yet, and puts it on in the colours shown. "" when
## done, else why not.
func keep_outfit() -> String:
	if not differs_in("outfit"):
		return "the player is already wearing it"
	var outfit: String = showing.outfit
	var why := _buy("outfit", outfit)
	if why != "":
		return why
	var look := inventory.look.duplicate(true)
	look.outfit = outfit
	look.dyes[outfit] = Looks.dyes(showing, outfit)
	inventory.set_look(look)
	return ""


## Buys the thing on show, if it is not owned yet, and puts it in the player's hand in the colours
## shown; "none" only empties the hand. "" when done, else why not.
func keep_hand() -> String:
	if not differs_in("hand"):
		return "the player is already holding it"
	var why := _buy("hand", showing.hand)
	if why != "":
		return why
	var look := inventory.look.duplicate(true)
	look.hand = showing.hand
	if look.hand != "none":
		look.dyes[look.hand] = Looks.dyes(showing, look.hand)
	inventory.set_look(look)
	return ""


func _buy(part: String, id: String) -> String:
	if inventory.owns(part, id):
		return ""
	var price := price_of(part, id)
	if not inventory.pay(price):
		return "the player does not have enough acorns"
	if part == "outfit":
		if price == 0:
			inventory.use_voucher("outfit")
		inventory.add(Looks.start().outfit)  # what they arrived in goes into the bag, to change back to
	inventory.add(id)
	return ""


## The `preview_hair` tool: {"style", "colour", "beard", "eyes"}, any of them.
func preview_hair(arguments: Dictionary) -> Dictionary:
	var wanted := {}
	var unknown: Array = []
	for name: String in ["style", "colour", "beard", "eyes"]:
		var said := str(arguments.get(name, "")).strip_edges()
		if said == "":
			continue
		var part := "hair" if name == "style" else name
		var id := _find(Looks.data()[Looks.LISTS[part]], said)
		if id == "":
			unknown.append("%s: %s" % [name, said])
		else:
			wanted[part] = id
	if not wanted.is_empty():
		show(wanted)
	var result := {"showing": _described(), "price": haircut_price(), "paid": false}
	if not unknown.is_empty():
		result["not_known"] = unknown
		result["choices"] = {"style": _names("hair"), "colour": _names("colours"), "beard": _names("beards"),
			"eyes": _names("eyes")}
	return result


## The `apply_haircut` tool. `confirm` is a Callable(price) -> bool that asks the player.
func apply_haircut(confirm: Callable) -> Dictionary:
	if not differs(Looks.BARBER):
		return {"done": false, "reason": "nothing is changed yet: show the player a style first"}
	var price := haircut_price()
	if inventory.acorns < price:
		return {"done": false, "reason": "the player does not have enough acorns", "price": price, "acorns": inventory.acorns}
	if not await confirm.call(price):
		return {"done": false, "reason": "the player decided not to"}
	var why := keep_haircut()
	if why != "":
		return {"done": false, "reason": why}
	return {"done": true, "price": price, "acorns_left": inventory.acorns}


## The `list_clothes` tool: the outfits, the things to hold, and the colours their parts come in.
func list_clothes() -> Dictionary:
	var clothes := []
	for outfit: Dictionary in Looks.data().outfits:
		clothes.append({"item": outfit.name, "parts": outfit.parts.map(func(p: Dictionary) -> String: return p.name),
			"price": _asked("outfit", outfit.id), "owned": inventory.owns("outfit", outfit.id)})
	var things := []
	for thing: Dictionary in Looks.data().hands.filter(func(h: Dictionary) -> bool: return h.id != "none"):
		things.append({"item": thing.name, "parts": thing.parts.map(func(p: Dictionary) -> String: return p.name),
			"price": _asked("hand", thing.id), "owned": inventory.owns("hand", thing.id)})
	return {"clothes": clothes, "things_to_hold": things, "colours": _names("palette"), "acorns": inventory.acorns}


## The `try_on` tool: {"item", "part", "colour", "second_colour"}. With no item, what is on show.
func try_on(arguments: Dictionary) -> Dictionary:
	var found := _wanted(arguments)
	if found.has("error"):
		return found
	dye(found.part, found.id, found.colours)
	return {"wearing_to_look": _described_clothes(found.part), "price": price_of(found.part, found.id), "paid": false}


## The `sell_clothes` tool. `confirm` is a Callable(part, price) -> bool that asks the player.
func sell_clothes(arguments: Dictionary, confirm: Callable) -> Dictionary:
	var found := _wanted(arguments)
	if found.has("error"):
		return found.merged({"sold": false})
	dye(found.part, found.id, found.colours)
	var part: String = found.part
	var id: String = found.id
	var item := _described_clothes(part)
	if not differs_in(part):
		return {"sold": false, "reason": "the player already has that on", "item": item}
	var price := price_of(part, id)
	if inventory.acorns < price:
		return {"sold": false, "reason": "the player does not have enough acorns", "item": item, "price": price,
			"acorns": inventory.acorns}
	# What they own already, they simply put on.
	if not inventory.owns(part, id) and not await confirm.call(part, price):
		return {"sold": false, "reason": "the player decided not to buy it", "item": item}
	var why := keep_hand() if part == "hand" else keep_outfit()
	if why != "":
		return {"sold": false, "reason": why, "item": item}
	return {"sold": true, "item": item, "price": price, "acorns_left": inventory.acorns}


## {"part", "id", "colours"} for what a character named, `part` being "outfit" or "hand", or
## {"error"}.
func _wanted(arguments: Dictionary) -> Dictionary:
	var said := str(arguments.get("item", "")).strip_edges()
	var named := str(arguments.get("part", "")).strip_edges()
	var part := "outfit"
	var id := ""
	if said != "":
		id = _find(Looks.data().hands, said)
		if id != "" and id != "none":
			part = "hand"
		else:
			id = _find(Looks.data().outfits, said)
	else:  # the thing being tried, unless the part named is the clothes'
		if not _has_part(showing.outfit, named) and (_has_part(showing.hand, named)
				or showing.hand != "none" and differs_in("hand")):
			part = "hand"
		id = showing[part]
	if id == "":
		return {"error": "the shop does not have that", "clothes": _names("outfits"), "things_to_hold": _names("hands")}
	var parts: Array = Looks.dyeable(id).parts
	var at := 0
	if named != "":
		var found := _find(parts, named)
		if found == "":
			return {"error": "that has no such part", "parts": parts.map(func(p: Dictionary) -> String: return p.name)}
		at = parts.map(func(p: Dictionary) -> String: return p.id).find(found)
	var colours := {}
	var words: Array = [arguments.get("colour", ""), arguments.get("second_colour", "")]
	for i in mini(words.size(), parts.size()):
		var word := str(words[i]).strip_edges()
		if word == "":
			continue
		var colour := _find(Looks.data().palette, word.to_lower().replace("gray", "grey"))
		if colour == "":
			return {"error": "there is no such colour", "colours": _names("palette")}
		colours[parts[(at + i) % parts.size()].id] = colour
	return {"part": part, "id": id, "colours": colours}


static func _has_part(of: String, named: String) -> bool:
	return _find(Looks.dyeable(of).get("parts", []), named) != ""


## What a tool says an item costs.
func _asked(part: String, id: String) -> Variant:
	if not inventory.owns(part, id) and price_of(part, id) == 0:
		return "free with the player's welcome voucher"
	return int(Looks.entry(part, id).price)


## The id of the choice a character named, such as "a short beard" or "blue", or "".
static func _find(choices: Array, said: String) -> String:
	var wanted := said.to_lower().strip_edges()
	for article: String in ["a ", "an ", "the "]:
		wanted = wanted.trim_prefix(article)
	if wanted == "":
		return ""
	if wanted == "none":
		wanted = "no beard"
	for one: Dictionary in choices:
		if wanted == one.id or wanted == str(one.name).to_lower():
			return one.id
	for one: Dictionary in choices:  # "blue" for sky blue, "short" for short beard
		if wanted in str(one.name).to_lower() or str(one.id) in wanted:
			return one.id
	return ""


static func _names(list: String) -> Array:
	return Looks.data()[list].map(func(one: Dictionary) -> String: return one.name)


func _described() -> Dictionary:
	return {"style": Looks.entry("hair", showing.hair).name, "colour": Looks.entry("colour", showing.colour).name,
		"beard": Looks.entry("beard", showing.beard).name, "eyes": Looks.entry("eyes", showing.eyes).name}


## "purple hoodie, yellow shorts", "red balloon" or "teddy bear: brown fur, red ribbon".
func _described_clothes(part: String) -> String:
	var id: String = showing[part]
	var item: Dictionary = Looks.entry(part, id)
	var colours := Looks.dyes(showing, id)
	var name_of := func(colour: String) -> String:
		return "mixed" if colour == "" else str(Looks.tone(colour).name).to_lower()
	var parts: Array = item.get("parts", [])
	if part == "hand" and parts.size() < 2:
		return " ".join(parts.map(func(p: Dictionary) -> String: return name_of.call(colours[p.id]))
			+ [str(item.name).to_lower()])
	var words := ", ".join(parts.map(func(p: Dictionary) -> String:
		return "%s %s" % [name_of.call(colours[p.id]), str(p.name).to_lower()]))
	return words if part == "outfit" else "%s: %s" % [str(item.name).to_lower(), words]
