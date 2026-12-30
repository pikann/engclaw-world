## What Grandpa Moss knows of the player's own garden. He teaches; the planting is done at home.
class_name Lessons
extends RefCounted


## The `explain_plot` tool.
static func explain_plot(inventory: Inventory) -> Dictionary:
	return {"steps": [
		"Buy a seed from Barnaby at the seed shop. Each seed is for one English sound.",
		"At home, walk to a plot in the yard and press E to plant the seed.",
		"Listen: hear a word and choose which one it was, five times.",
		"Say each word, then the sentence. The plant grows as you go.",
		"Harvest it, and sell what you grow to Barnaby or keep it for furniture.",
		"Plants never die and never make you wait."],
		"seeds_in_bag": inventory.ids("farm").filter(Farm.is_seed).map(
			func(id: String) -> String: return Inventory.catalogue()[id].name),
		"empty_plots": _plots(inventory).filter(func(p: Dictionary) -> bool: return not p.has("crop")).size()}


## The `check_crop` tool.
static func check_crop(inventory: Inventory) -> Dictionary:
	var crops: Array = []
	for piece: Dictionary in _plots(inventory):
		if piece.has("crop"):
			var run := SoundRun.from_dict(piece.crop.sound, piece.crop.run)
			crops.append({"plant": Farm.crop_title(piece.crop.sound), "needs": "the player to " + run.next_step()})
	return {"crops": crops, "empty_plots": _plots(inventory).size() - crops.size()}


static func _plots(inventory: Inventory) -> Array:
	return inventory.rooms.get("yard", []).filter(func(p: Dictionary) -> bool: return Farm.can_hold(p.id))
