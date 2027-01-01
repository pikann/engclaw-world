## What the barber, the boutique and the forge can do to the player's look. A change is first only on
## show, and is kept when it is paid for. The game fixes every price: a character can only name things.
class_name Wardrobe
extends RefCounted

signal changed  # the look on show changed

## What `preview_hair` calls each part of a look.
const ASKED := {"skin": "skin", "style": "hair", "colour": "colour", "beard": "beard", "eyes": "eyes", "eye_shape": "eye_shape",
	"eyebrows": "brows", "mouth": "mouth"}

var inventory: Inventory
var showing: Dictionary
var picked := ""  # the part of the look chosen last
var stall := ""   # whose things to hold these are: "forge" for the weapons, else the boutique's


func _init(with_inventory: Inventory, at_stall := "") -> void:
	inventory = with_inventory
	stall = at_stall
	showing = inventory.look.duplicate(true)


## The things to hold that are sold here, and empty hands.
func hands() -> Array:
	var here := "forge" if stall == "forge" else "clothing"
	return Looks.offered("hands").filter(func(one: Dictionary) -> bool:
		return one.id == "none" or one.get("shop", "clothing") == here)


## Puts choices on show, such as {"hair": "bob", "eyes": "green"}. What the game does not have is
## left as it is.
func show(wanted: Dictionary) -> void:
	for part: String in wanted:
		showing[part] = wanted[part]
		if part != "dyes":
			picked = part
	showing = Looks.known(showing)
	changed.emit()


## Back to the look the player really has.
func revert() -> void:
	showing = inventory.look.duplicate(true)
	picked = ""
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


## Keeps the hair and face on show and takes the price. "" when done, else why not.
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


## Buys the thing to hold or for the face on show, `part` being "hand" or "accessory", if it is not
## owned yet, and puts it on in the colours shown; "none" only takes off what was there. "" when done,
## else why not.
func keep_thing(part: String) -> String:
	if not differs_in(part):
		return "the player already has it on"
	var id: String = showing[part]
	var why := _buy(part, id)
	if why != "":
		return why
	var look := inventory.look.duplicate(true)
	look[part] = id
	if not Looks.dyeable(id).is_empty():
		look.dyes[id] = Looks.dyes(showing, id)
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


## The `preview_hair` tool: {"skin", "style", "colour", "beard", "eyes", "eye_shape", "eyebrows", "mouth"}, any
## of them. "eyes" is their colour.
func preview_hair(arguments: Dictionary) -> Dictionary:
	var wanted := {}
	var unknown: Array = []
	for name: String in ASKED:
		var said := str(arguments.get(name, "")).strip_edges()
		if said == "":
			continue
		var part: String = ASKED[name]
		var id := _find(Looks.offered(Looks.LISTS[part]), said)
		if id == "":
			unknown.append("%s: %s" % [name, said])
		else:
			wanted[part] = id
	if not wanted.is_empty():
		show(wanted)
	var result := {"showing": _described(), "price": haircut_price(), "paid": false}
	if not unknown.is_empty():
		result["not_known"] = unknown
		var choices := {}
		for name: String in ASKED:
			choices[name] = _names(Looks.LISTS[ASKED[name]])
		result["choices"] = choices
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
	for outfit: Dictionary in Looks.offered("outfits"):
		clothes.append({"item": outfit.name, "parts": outfit.parts.map(func(p: Dictionary) -> String: return p.name),
			"price": _asked("outfit", outfit.id), "owned": inventory.owns("outfit", outfit.id)})
	var things := []
	for thing: Dictionary in hands().filter(func(h: Dictionary) -> bool: return h.id != "none"):
		things.append({"item": thing.name, "parts": thing.parts.map(func(p: Dictionary) -> String: return p.name),
			"price": _asked("hand", thing.id), "owned": inventory.owns("hand", thing.id)})
	var face := []
	for one: Dictionary in Looks.offered("accessories").filter(func(a: Dictionary) -> bool: return a.id != "none"):
		face.append({"item": one.name, "price": _asked("accessory", one.id),
			"owned": inventory.owns("accessory", one.id)})
	if stall == "forge":
		return {"weapons": things, "glow_colours": _glow_names(), "acorns": inventory.acorns}
	return {"clothes": clothes, "things_to_hold": things, "for_the_face": face, "colours": _names("palette"),
		"acorns": inventory.acorns}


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
	var why := keep_outfit() if part == "outfit" else keep_thing(part)
	if why != "":
		return {"sold": false, "reason": why, "item": item}
	return {"sold": true, "item": item, "price": price, "acorns_left": inventory.acorns}


## {"part", "id", "colours"} for what a character named, `part` being "outfit", "hand" or "accessory",
## or {"error"}.
func _wanted(arguments: Dictionary) -> Dictionary:
	var said := str(arguments.get("item", "")).strip_edges()
	var named := str(arguments.get("part", "")).strip_edges()
	var part := "outfit"
	var id := ""
	if said != "":
		for listed: String in ["hand"] if stall == "forge" else ["hand", "accessory", "outfit"]:
			id = _find(hands() if listed == "hand" else Looks.offered(Looks.LISTS[listed]), said)
			if id != "" and id != "none":
				part = listed
				break
			id = ""
	elif stall == "forge":
		part = "hand"
		id = showing.hand
	else:  # the thing being tried, unless the part named is the clothes'
		if not _has_part(showing.outfit, named) and (_has_part(showing.hand, named)
				or showing.hand != "none" and differs_in("hand")):
			part = "hand"
		elif named == "" and picked == "accessory" and differs_in("accessory"):
			part = "accessory"
		id = showing[part]
	if stall == "forge" and id in ["", "none"]:
		return {"error": "the forge does not have that", "weapons": _hand_names()}
	if id == "":
		return {"error": "the shop does not have that", "clothes": _names("outfits"), "things_to_hold": [Looks.entry("hand", "none").name] + _hand_names(),
			"for_the_face": _names("accessories")}
	var parts: Array = Looks.dyeable(id).get("parts", [])
	var at := 0
	if named != "":
		var found := _find(parts, named)
		if found == "":
			return {"error": "that has no such part", "parts": parts.map(func(p: Dictionary) -> String: return p.name)}
		at = parts.map(func(p: Dictionary) -> String: return p.id).find(found)
	var colours := {}
	var words: Array = [arguments.get("colour", ""), arguments.get("second_colour", "")]
	# "make it blue": a weapon's runes and crystal both, when neither is named
	if stall == "forge" and named == "" and str(words[1]).strip_edges() == "":
		words = parts.map(func(_one: Dictionary) -> Variant: return words[0])
	for i in mini(words.size(), parts.size()):
		var word := str(words[i]).strip_edges()
		if word == "":
			continue
		var here: Dictionary = parts[(at + i) % parts.size()]
		var offered := Looks.colours(here)
		var colour := _find(offered, word.to_lower().replace("gray", "grey"))
		if colour == "":
			return {"error": "there is no such colour", "colours": offered.map(func(c: Dictionary) -> String: return c.name)}
		colours[here.id] = colour
	return {"part": part, "id": id, "colours": colours}


static func _glow_names() -> Array:
	return Looks.colours({"glows": true}).map(func(one: Dictionary) -> String: return str(one.name).to_lower())


func _hand_names() -> Array:
	return hands().slice(1).map(func(one: Dictionary) -> String: return one.name)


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
	for one: Dictionary in choices:
		if wanted == one.id or wanted == str(one.name).to_lower():
			return one.id
	for one: Dictionary in choices:  # "blue" for sky blue, "short" for short beard
		if wanted in str(one.name).to_lower() or str(one.id) in wanted:
			return one.id
	return ""


static func _names(list: String) -> Array:
	return Looks.offered(list).map(func(one: Dictionary) -> String: return one.name)


func _described() -> Dictionary:
	var out := {}
	for name: String in ASKED:
		out[name] = Looks.entry(ASKED[name], showing[ASKED[name]]).name
	return out


## What the barber or the stylist can see, so that they can advise: what the player has, what they
## are trying and the page of the book that is open ("" while it is shut). It goes to the AI with their
## role, so they need not ask.
func scene(clothes: bool, page: String) -> String:
	var lines := ["What you can see now, told by the game and not by the customer. It is true now, whatever was said earlier:",
		"Their book is %s. They have %d acorns." % ["open" if page != "" else "shut", inventory.acorns]]
	if stall == "forge":
		_forge_scene(lines)
	elif clothes:
		_clothes_scene(lines)
	else:
		_barber_scene(lines)
	lines.append("Advise from this: say what you think of what they try, or suggest one choice by name and say why.")
	return "\n".join(lines)


func _clothes_scene(lines: Array) -> void:
	# what is on them, tried or their own: a character who is told of the old clothes first talks of those
	var on := {}
	for part: String in ["hand", "accessory"]:
		on[part] = "nothing" if showing[part] == "none" else _described_clothes(part)
	lines.append("Right now they are wearing: %s (%s). In their hand: %s. On their face: %s." % [
		Looks.entry("outfit", showing.outfit).name, _described_clothes("outfit"), on.hand, on.accessory])
	var trying := false
	for part: String in ["outfit", "hand", "accessory"]:
		if not differs_in(part):
			continue
		trying = true
		var id: String = showing[part]
		var own: String = inventory.look[part]
		var before := "nothing" if own == "none" else "%s (%s)" % [Looks.entry(part, own).name,
			_described_clothes(part, inventory.look)]
		if id == "none":
			lines.append("They put away their %s to see how that looks." % before)
			continue
		var cost := "theirs already" if inventory.owns(part, id) \
			else "free with their welcome voucher" if price_of(part, id) == 0 else "%d acorns" % price_of(part, id)
		var instead := "" if own in ["none", id] else " Before it they had %s, which is not on them now." % before
		lines.append("The %s is only being tried on, not kept yet (%s).%s" % [Looks.entry(part, id).name, cost, instead])
	if not trying:
		lines.append("These are their own: they are not trying anything yet.")
	if picked in ["outfit", "hand", "accessory"] and showing[picked] != "none":
		lines.append("The last thing they picked: %s." % Looks.entry(picked, showing[picked]).name)
	lines.append("The shop has these clothes: %s. To hold: %s. For the face: %s. Colours: %s." % [
		", ".join(_names("outfits")), ", ".join(_hand_names()), ", ".join(_names("accessories").slice(1)),
		", ".join(_names("palette"))])


func _forge_scene(lines: Array) -> void:
	var id: String = showing.hand
	var holding := "nothing" if id == "none" else str(Looks.entry("hand", id).name)
	lines.append("Right now they hold: %s." % holding)
	if id != "none":
		lines.append("It is a %s." % _described_clothes("hand"))
	if differs_in("hand") and id != "none":
		lines.append("This is only being tried, not kept yet: it is theirs and costs nothing." if inventory.owns("hand", id)
			else "The %s is only being tried, not bought yet (%d acorns)." % [holding, price_of("hand", id)])
	lines.append("Runes and crystals can glow %s; changing it is free on a weapon they own." % ", ".join(_glow_names()))
	lines.append("The forge sells: %s." % ", ".join(hands().slice(1).map(func(one: Dictionary) -> String:
		return "%s for %d acorns%s" % [one.name, int(one.price), " (theirs)" if inventory.owns("hand", one.id) else ""])))


func _barber_scene(lines: Array) -> void:
	const CALLED := {"skin": "skin", "hair": "hairstyle", "colour": "hair colour", "beard": "beard",
		"eyes": "eye colour", "eye_shape": "eyes", "brows": "eyebrows", "mouth": "mouth"}
	var name_in := func(look: Dictionary, part: String) -> String:
		return "%s %s" % [CALLED[part], Looks.entry(part, look[part]).name]
	lines.append("Right now they look like this: %s." % ", ".join(Looks.BARBER.map(
		func(part: String) -> String: return name_in.call(showing, part))))
	var trying := Looks.BARBER.filter(func(part: String) -> bool: return showing[part] != inventory.look[part])
	lines.append("Only being tried, not kept yet: %s. The visit costs %d acorns." % [", ".join(trying.map(
		func(part: String) -> String: return "%s (before: %s)" % [name_in.call(showing, part),
			Looks.entry(part, inventory.look[part]).name])), haircut_price()]
		if not trying.is_empty() else "They are not trying anything yet.")
	if picked in Looks.BARBER:
		lines.append("The last thing they picked: %s." % name_in.call(showing, picked))
	lines.append("Choices: %s." % "; ".join(["hair", "colour", "beard", "eyes"].map(
		func(part: String) -> String: return "%s: %s" % [CALLED[part], ", ".join(_names(Looks.LISTS[part]))])))


## "purple hoodie, yellow shorts", "red balloon", "teddy bear: brown fur, red ribbon" or "sunglasses",
## of `look`, or else of what is on show.
func _described_clothes(part: String, look := {}) -> String:
	if look.is_empty():
		look = showing
	var id: String = look[part]
	var item: Dictionary = Looks.entry(part, id)
	var colours := Looks.dyes(look, id)
	var name_of := func(colour: String) -> String:
		return "mixed" if colour == "" else str(Looks.tone(colour).name).to_lower()
	var parts: Array = item.get("parts", [])
	if parts.is_empty():
		return str(item.name).to_lower()
	if parts[0].get("glows", false):  # a weapon
		return "%s with %s" % [str(item.name).to_lower(), " and ".join(parts.map(func(p: Dictionary) -> String:
			return "%s %s" % [name_of.call(colours[p.id]), str(p.name).to_lower()]))]
	if part == "hand" and parts.size() < 2:
		return " ".join(parts.map(func(p: Dictionary) -> String: return name_of.call(colours[p.id]))
			+ [str(item.name).to_lower()])
	var words := ", ".join(parts.map(func(p: Dictionary) -> String:
		return "%s %s" % [name_of.call(colours[p.id]), str(p.name).to_lower()]))
	return words if part == "outfit" else "%s: %s" % [str(item.name).to_lower(), words]
