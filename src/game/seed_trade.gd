## Buying seeds and selling the harvest, at Barnaby's. The game fixes the prices and asks the player
## before anything changes hands, whether they clicked or a character was asked.
class_name SeedTrade
extends RefCounted


## A seed costs nothing when the player could not start again otherwise: no seed, nothing growing and
## too few acorns.
static func price(inventory: Inventory) -> int:
	var full := int(Farm.data().seed_price)
	if inventory.acorns >= full or inventory.ids("farm").any(Farm.is_seed):
		return full
	for room: String in inventory.rooms:
		if inventory.rooms[room].any(func(piece: Dictionary) -> bool: return piece.has("crop")):
			return full
	return 0


## The lesson a character means by "th", "θ", "the think seed" or "fleece", or "".
static func find_sound(said: String) -> String:
	var wanted := said.to_lower().strip_edges().trim_prefix("a ").trim_prefix("an ").trim_prefix("the ")
	for mark: String in ["“", "”", "\"", "'", "/"]:
		wanted = wanted.replace(mark, "")
	wanted = wanted.trim_suffix(" seeds").trim_suffix(" seed").trim_suffix(" sound").strip_edges()
	if wanted == "":
		return ""
	var sounds: Array = SoundRun.data().sounds
	var tries: Array[Callable] = [
		func(s: Dictionary) -> String: return s.id,
		func(s: Dictionary) -> String: return s.phone,
		func(s: Dictionary) -> String: return s.ipa,
		func(s: Dictionary) -> String: return Farm.spelling(s.id),
		func(s: Dictionary) -> String: return s.example,
		func(s: Dictionary) -> String: return Farm.plant_name(s.id, 1),
		func(s: Dictionary) -> String: return Farm.plant_name(s.id),
	]
	for written: Callable in tries:  # an id before an example: "sh" is not "shoe"
		for lesson: Dictionary in sounds:
			if str(written.call(lesson)).to_lower() == wanted:
				return lesson.id
	return ""


## The family a player means by "hiss", or {}.
static func find_family(said: String) -> Dictionary:
	var wanted := said.to_lower().strip_edges().trim_prefix("the ")
	for family: Dictionary in Farm.data().families:
		if wanted in [family.id, str(family.name).to_lower()]:
			return family
	return {}


## The sound whose harvest a player means by "thistles", "my th thistles" or "th", or "".
static func find_harvest(said: String) -> String:
	var wanted := said.to_lower().strip_edges().trim_prefix("my ").trim_prefix("the ")
	for lesson: Dictionary in SoundRun.data().sounds:
		for count: int in [1, 2]:
			var name := Farm.plant_name(lesson.id, count)
			if wanted == name or (" " + wanted).ends_with(" " + name):  # "watermelon" is no "melon"
				return lesson.id
	return find_sound(wanted)


## The `list_seeds` tool: one family's sounds, or what the families are.
static func list(inventory: Inventory, family := "") -> Dictionary:
	var wanted := find_family(family)
	var lessons := func(id: String) -> Array:
		return SoundRun.data().sounds.filter(func(s: Dictionary) -> bool: return s.family == id)
	var out := {"price": price(inventory), "acorns": inventory.acorns,
		"seeds_in_bag": inventory.ids("farm").filter(Farm.is_seed).map(
			func(id: String) -> String: return Inventory.catalogue()[id].name)}
	if wanted.is_empty():
		out["families"] = Farm.data().families.map(func(f: Dictionary) -> Dictionary:
			return {"family": f.name, "seeds": lessons.call(f.id).size()})
	else:
		out["seeds"] = lessons.call(wanted.id).map(func(s: Dictionary) -> Dictionary:
			return {"sound": Farm.spelling(s.id), "as_in": s.example, "grows": Farm.plant_name(s.id)})
	return out


## The `sell_seed` tool. `confirm` is a Callable(id, price) -> bool that asks the player.
static func sell_seed(said: String, inventory: Inventory, confirm: Callable) -> Dictionary:
	var sound := find_sound(said)
	if sound == "":
		return {"sold": false, "reason": "there is no seed for that sound"}
	var id := Farm.seed_of(sound)
	var item: String = Inventory.catalogue()[id].name
	var cost := price(inventory)
	if inventory.acorns < cost:
		return {"sold": false, "reason": "the player does not have enough acorns", "item": item, "price": cost,
			"acorns": inventory.acorns}
	if not await confirm.call(id, cost):
		return {"sold": false, "reason": "the player decided not to buy it", "item": item}
	if not inventory.buy(id, cost):
		return {"sold": false, "reason": "the player does not have enough acorns", "item": item}
	return {"sold": true, "item": item, "price": cost, "acorns_left": inventory.acorns,
		"next": "They plant it in a plot in the yard outside their house."}


## The `buy_harvest` tool: the player sells `count` of one harvest, named by its plant or its sound.
## `confirm` is a Callable(item, count, price) -> bool that asks them.
static func buy_harvest(said: String, count: int, inventory: Inventory, confirm: Callable) -> Dictionary:
	var sound := find_harvest(said)
	var item := "" if sound == "" else Farm.harvest_of(sound)
	var all := 0 if item == "" else inventory.how_many(item)
	if all == 0:
		var held: Array = inventory.ids("farm").filter(Farm.is_harvest).map(
			func(id: String) -> String: return Farm.amount(id, inventory.how_many(id)))
		if held.is_empty():
			return {"bought": false, "reason": "the player has nothing to sell"}
		return {"bought": false, "reason": "the player has none of that, so ask which they mean", "player_has": held}
	count = clampi(count if count > 0 else all, 1, all)
	var total := Farm.material_price(item) * count
	if not await confirm.call(item, count, total):
		return {"bought": false, "reason": "the player decided not to sell"}
	if not inventory.sell(item, count):
		return {"bought": false, "reason": "the player has none of that"}
	return {"bought": true, "plant": Farm.plant_name(sound, count), "count": count, "paid": total,
		"acorns_now": inventory.acorns}
