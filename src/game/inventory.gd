## What the player owns: items by id and count, acorns, unused welcome vouchers, how they look, and
## where their furniture stands. Furniture that is out is not counted: the count is what is stored.
## Kept in a file on this computer, written after every change.
## The items themselves are described in data/items.json.
class_name Inventory
extends RefCounted

signal changed

const FILE := "res://data/items.json"
const SAVE := "user://save.json"

var acorns := 0
var is_new := true  # there was no save to read
var look := Looks.start()  # see Looks
var vouchers: Array = Looks.data().vouchers.keys()  # "haircut", "outfit": each good once
## Where furniture stands: "home" and "yard" -> [{"id", "x", "z", "turn": degrees}]. A planted plot has
## "crop" as well: {"sound": a lesson's id, "run": the lesson so far, see SoundRun.to_dict}.
var rooms := {}
var house := Houses.FIRST  # which house is theirs, see Houses
var island := 0          # how many times their home island has been widened, see Estate
var mastered := {}       # lesson id -> the most stars it has been harvested with
var fish_book := {}      # fish id -> {"count": how many caught, "stars": the best}; kept when the fish is gone
## The registered idiom spells, oldest first: {"idiom", "meaning", "type", "stat", "animation"}.
var spells: Array[Dictionary] = []
var knows_transform := false  # whether the Transform spell has been learned
var show_mouth := true   # the mouth and tongue are shown until the player hides them
var hp: int = int(Battle.data().player_hp)  # health, kept from one fight to the next
var boosted := false     # a drink has been had: the next fight's spells are stronger
var _path := ""  # where to save; "" keeps everything in memory
var _counts := {}  # id -> how many, in the order they were first got
static var _catalogue := {}


static func catalogue() -> Dictionary:
	if _catalogue.is_empty():
		_catalogue = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		_catalogue.merge(Farm.seeds())  # one seed a lesson
		_catalogue.merge(Farm.harvests())  # and what each one grows
		_catalogue.merge(FishRun.items())
	return _catalogue


## The picture of an item: every seed has the same packet, and each harvest shows its plant.
static func picture(id: String) -> String:
	if Farm.is_harvest(id):
		return "res://assets/ui/harvest/%s.png" % id
	if not FishRun.fish_of(id).is_empty():
		return "res://assets/ui/fish/%s.png" % id
	return "res://assets/ui/bag/%s.png" % ("seed" if Farm.is_seed(id) else id)


## What a save that holds materials from before each sound had its own plant gets instead.
static func _renamed(id: String) -> String:
	var parts := id.split("_", true, 1)
	var sound: String = {"gourd": "p", "cotton": "m", "reeds": "s", "flower": "kit"}.get(id, "")
	if parts.size() == 2 and parts[0] in ["gourd", "cotton", "reeds", "flower", "silk"]:
		sound = parts[1]  # "flower_bed" is a piece of furniture, and "bed" is no sound
	return Farm.harvest_of(sound) if not SoundRun.sound_of(sound).is_empty() else id


## The saved belongings at `path`, or a new player's. A save that cannot be read is set aside as
## `<path>.damaged` and the player starts again.
static func open(path := SAVE) -> Inventory:
	var inventory := Inventory.new()
	inventory.acorns = int(Shop.data().starting_acorns)
	if not FileAccess.file_exists(path):
		inventory._furnish()
		inventory._path = path
		return inventory
	inventory.is_new = false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) == OK and _is_save(json.data):
		inventory.acorns = maxi(0, int(json.data.acorns))
		inventory.look = Looks.known(json.data.get("look"))
		var unused: Variant = json.data.get("vouchers")
		if unused is Array:  # a save from before there were vouchers keeps both
			inventory.vouchers = inventory.vouchers.filter(func(v: String) -> bool: return v in unused)
		for id: String in json.data.items:
			inventory.add(_renamed(id), int(json.data.items[id]))
		inventory.show_mouth = json.data.get("show_mouth") != false
		inventory.boosted = json.data.get("boosted") == true
		if json.data.get("hp") is float:
			inventory.hp = clampi(int(json.data.hp), 1, max_hp())
		inventory.knows_transform = json.data.get("knows_transform") == true
		if Houses.data().has(json.data.get("house", "")):
			inventory.house = json.data.house
		if json.data.get("island") is float:
			inventory.island = clampi(int(json.data.island), 0, Estate.data().islands.size())
		if json.data.get("mastered") is Dictionary:
			for id: String in json.data.mastered:
				if not SoundRun.sound_of(id).is_empty() and json.data.mastered[id] is float:
					inventory.mastered[id] = clampi(int(json.data.mastered[id]), 1, 3)
		if json.data.get("fish_book") is Dictionary:
			for id: String in json.data.fish_book:
				var entry: Variant = json.data.fish_book[id]
				if not FishRun.fish_of(id).is_empty() and entry is Dictionary and entry.get("count") is float \
						and entry.get("stars") is float:
					inventory.fish_book[id] = {"count": maxi(1, int(entry.count)), "stars": clampi(int(entry.stars), 1, 3)}
		if json.data.get("spells") is Array:
			for entry: Variant in json.data.spells:
				inventory._learn(entry)
		if json.data.get("rooms") is Dictionary:
			inventory.rooms = _known_rooms(json.data.rooms)
			if int(json.data.get("version", 1)) < 2:  # its trees and paths were then part of the yard
				inventory.rooms.yard.append_array(_starter("yard").filter(
					func(piece: Dictionary) -> bool: return piece.id != "park_bench"))
		else:  # a save from before there was furniture
			inventory._furnish()
	else:
		inventory.is_new = true
		push_warning("The save could not be read; it was kept as %s.damaged" % path)
		DirAccess.rename_absolute(path, path + ".damaged")
		inventory._furnish()
	inventory._path = path  # only now, so loading never writes a half-read save
	return inventory


static func _is_save(data: Variant) -> bool:
	if not (data is Dictionary and data.get("acorns") is float and data.get("items") is Dictionary):
		return false
	return data.items.values().all(func(count: Variant) -> bool: return count is float)


## What a player finds in their home and yard, and the materials they are given until there is a
## farm to grow them. Once: the save keeps the rooms from then on.
func _furnish() -> void:
	var data := Furniture.data()
	rooms = {}
	for room: String in data.rooms:
		rooms[room] = _starter(room)
	for id: String in data.starting_materials:
		add(id, int(data.starting_materials[id]))


static func _starter(room: String) -> Array:
	return Furniture.data().rooms[room].map(func(p: Array) -> Dictionary: return _piece(p[0], p[1], p[2], p[3]))


## `level` is which floor it stands on, above the ground one.
static func _piece(id: String, x: float, z: float, turn: float, level := 0) -> Dictionary:
	var piece := {"id": id, "x": snappedf(x, 0.01), "z": snappedf(z, 0.01), "turn": posmod(roundi(turn), 360)}
	if level > 0:
		piece["floor"] = level
	return piece


## Moves the player to another house. What stood indoors goes into storage, to be put out again there.
func move_into(id: String) -> void:
	if id == house or not (id == Houses.FIRST or Houses.data().has(id)):
		return
	for i in range(rooms.get("home", []).size() - 1, -1, -1):
		put_away("home", i)
	house = id
	_save()
	changed.emit()


## The saved rooms, without what the catalogue no longer describes.
static func _known_rooms(saved: Dictionary) -> Dictionary:
	var out := {}
	for room: String in Furniture.data().rooms:
		var list: Variant = saved.get(room)
		out[room] = []
		if not list is Array:
			continue
		for p: Variant in list:
			if p is Dictionary and p.get("id") is String and Furniture.is_piece(p.id) and p.get("x") is float \
					and p.get("z") is float and p.get("turn") is float:
				var level: Variant = p.get("floor", 0)
				var piece := _piece(p.id, p.x, p.z, p.turn, maxi(0, int(level)) if level is float or level is int else 0)
				if Farm.can_hold(p.id) and Farm.is_crop(p.get("crop")):
					piece["crop"] = p.crop
				out[room].append(piece)
	return out


## Puts one stored piece down in a room. False, changing nothing, when none is stored.
func place(room: String, id: String, x: float, z: float, turn: float, level := 0) -> bool:
	if not rooms.has(room) or not Furniture.is_piece(id) or how_many(id) == 0:
		return false
	rooms[room].append(_piece(id, x, z, turn, level))
	take(id)  # saves, with the piece out
	return true


func move(room: String, index: int, x: float, z: float, turn: float) -> void:
	var old: Dictionary = rooms[room][index]
	rooms[room][index] = _piece(old.id, x, z, turn, int(old.get("floor", 0)))
	if old.has("crop"):  # what is planted goes with its plot
		rooms[room][index]["crop"] = old.crop
	_save()
	changed.emit()


## Takes a piece out of a room and keeps it. False, changing nothing, for a plot with a plant in it.
func put_away(room: String, index: int) -> bool:
	if rooms[room][index].has("crop"):
		return false
	var id: String = rooms[room][index].id
	rooms[room].remove_at(index)
	add(id)  # saves, with the piece stored
	return true


## Puts a seed from the bag into an empty plot. False, changing nothing, when it cannot.
func plant(room: String, index: int, seed_id: String) -> bool:
	var piece: Dictionary = rooms[room][index]
	if not Farm.can_hold(piece.id) or piece.has("crop") or not Farm.is_seed(seed_id) or how_many(seed_id) == 0:
		return false
	var sound := Farm.sound_in(seed_id)
	piece["crop"] = {"sound": sound, "run": SoundRun.new(sound, RandomNumberGenerator.new(), mastered.has(sound)).to_dict()}
	take(seed_id)  # saves, with the seed in the ground
	return true


## Keeps how far a plant's lesson has got.
func tend(room: String, index: int, run: SoundRun) -> void:
	rooms[room][index].crop.run = run.to_dict()
	_save()
	changed.emit()


## Cuts a plant whose lesson is done: that sound's material goes in the bag, the sound counts as mastered and
## the plot is empty again. {"sound", "material", "count", "stars", "avg_score"}, or {} when it is not ready.
func harvest(room: String, index: int) -> Dictionary:
	var piece: Dictionary = rooms[room][index]
	if not piece.has("crop"):
		return {}
	var run := SoundRun.from_dict(piece.crop.sound, piece.crop.run)
	var earned := run.result()
	if earned.is_empty():
		return {}
	var sound: String = piece.crop.sound
	var material := Farm.harvest_of(sound)
	var count := int(Farm.data().yield[int(earned.stars) - 1])
	piece.erase("crop")
	mastered[sound] = maxi(int(mastered.get(sound, 0)), int(earned.stars))
	add(material, count)  # saves
	return earned.merged({"sound": sound, "material": material, "count": count})


## A landed fish goes in the bag and into the fish book. {"fish", "stars", "avg_score", "first"}, or {}
## when it is still on the line.
func catch_fish(run: FishRun) -> Dictionary:
	if not run.landed():
		return {}
	var id: String = run.fish.id
	var first := not fish_book.has(id)
	var entry: Dictionary = fish_book.get(id, {"count": 0, "stars": 0})
	fish_book[id] = {"count": int(entry.count) + 1, "stars": maxi(int(entry.stars), run.stars())}
	add(id)  # saves
	return {"fish": id, "stars": run.stars(), "avg_score": run.average(), "first": first}


## The registered spell with this key (see Idioms.key_of), or {}.
func spell(key: String) -> Dictionary:
	for one in spells:
		if Idioms.key_of(one.idiom) == key:
			return one
	return {}


## Keeps a new spell. False, changing nothing, for an idiom already registered: a spell is never
## rolled again.
func add_spell(entry: Dictionary) -> bool:
	if not _learn(entry):
		return false
	_save()
	changed.emit()
	return true


## Takes a spell as the save or a registration gives it, when it is whole and new.
func _learn(entry: Variant) -> bool:
	if not (entry is Dictionary and entry.get("idiom") is String and entry.get("meaning") is String
			and entry.get("type") is String and entry.get("animation") is String
			and typeof(entry.get("stat")) in [TYPE_INT, TYPE_FLOAT]):
		return false
	var kind := Idioms.type_of(entry.type)
	var key := Idioms.key_of(entry.idiom)
	if kind.is_empty() or key == "" or not spell(key).is_empty():
		return false
	spells.append({"idiom": entry.idiom, "meaning": entry.meaning, "type": entry.type,
		"stat": clampi(int(entry.stat), int(kind.min), int(kind.max)),
		"animation": Idioms.animation(entry.type, entry.animation, key)})
	return true


## The loot for a Mumble beaten: its acorns, and a magic crystal of its size. Returns the acorns.
func win_battle(kind: String) -> int:
	var loot := int(Battle.data().mumbles[kind].acorns)
	acorns += loot
	add(Battle.data().mumbles[kind].crystal)  # saves
	return loot


## Takes the acorns and crystals a house costs and moves in. False, changing nothing, when either falls
## short.
func buy_house(id: String) -> bool:
	if id == house or not Estate.sold(id) or not _spend(Estate.data().houses[id]):
		return false
	move_into(id)
	return true


## Takes what a wider island costs. False, changing nothing, when anything falls short or there is no
## wider one.
func expand_island() -> bool:
	var next := Estate.wider(island)
	if next.is_empty() or not _spend(next):
		return false
	island += 1
	_save()
	changed.emit()
	return true


## Pays for one of Penny's entries (data/estate.json), all of its price or, returning false, none.
func _spend(entry: Dictionary) -> bool:
	if not Estate.affords(entry, self):
		return false
	var price := Estate.price_of(entry)
	acorns -= Estate.acorns_of(entry)
	for id: String in price:
		_counts[id] -= int(price[id])
		if _counts[id] == 0:
			_counts.erase(id)
	return true


static func max_hp() -> int:
	return int(Battle.data().player_hp)


## Keeps the health a fight has left. Whoever has none left comes round with some.
func set_hp(value: int) -> void:
	hp = int(Battle.data().lose_hp) if value <= 0 else mini(value, max_hp())
	_save()
	changed.emit()


## What an item does for health or in a fight, or "" for one that does nothing.
static func effect_of(id: String) -> String:
	var item: Dictionary = catalogue().get(id, {})
	if item.has("heal"):
		return "Heals %d HP." % item.heal
	if item.has("boost"):
		return "Spells +%d%% in your next fight." % Battle.data().drink_boost
	if item.has("weapon"):
		return "While you hold it, Strike spells +%d%%." % Battle.data().weapon_boost
	return ""


## Whether eating or drinking this would do nothing now: a dish at full health, or a second drink.
func wasted(id: String) -> bool:
	var item: Dictionary = catalogue()[id]
	return (item.has("heal") and hp >= max_hp()) or (item.has("boost") and boosted)


## Eats or drinks one: a dish heals, a drink strengthens the next fight's spells. False, changing
## nothing, when there is none or it would be wasted.
func consume(id: String) -> bool:
	if how_many(id) == 0 or wasted(id):
		return false
	var item: Dictionary = catalogue()[id]
	hp = mini(max_hp(), hp + int(item.get("heal", 0)))
	boosted = boosted or item.has("boost")
	return take(id)  # saves


## The drink's strength has gone into a fight.
func use_boost() -> void:
	if boosted:
		boosted = false
		_save()
		changed.emit()


## Whether what is in the player's hand is a weapon of theirs.
func armed() -> bool:
	var held: String = look.hand
	return catalogue().get(held, {}).has("weapon") and owns("hand", held)


## Takes materials away for acorns. False, changing nothing, when there are not that many.
func sell(material: String, count := 1) -> bool:
	if Farm.material_price(material) == 0 or count < 1 or how_many(material) < count:
		return false
	acorns += Farm.material_price(material) * count
	_counts[material] -= count
	if _counts[material] == 0:
		_counts.erase(material)
	_save()
	changed.emit()
	return true


func set_show_mouth(shown: bool) -> void:
	show_mouth = shown
	_save()


## Takes the price in acorns and materials and stores the piece. False, changing nothing, when
## either falls short.
func buy_furniture(id: String) -> bool:
	return Furniture.sold(id) and buy(id, Furniture.price_of(id), Furniture.materials_of(id))


## Takes the price, and any materials or fish ({id: count}), and adds the item. False, changing
## nothing, when any of them falls short.
func buy(id: String, price: int, materials := {}) -> bool:
	if price < 0 or acorns < price or not catalogue().has(id):
		return false
	for material: String in materials:
		if how_many(material) < int(materials[material]):
			return false
	for material: String in materials:
		_counts[material] -= int(materials[material])
		if _counts[material] == 0:
			_counts.erase(material)
	acorns -= price
	add(id)
	return true


## Takes acorns for something that is not an item. False, changing nothing, when there are not
## enough.
func pay(price: int) -> bool:
	if price < 0 or acorns < price:
		return false
	acorns -= price
	_save()
	changed.emit()
	return true


func set_look(next: Dictionary) -> void:
	look = Looks.known(next)
	_save()
	changed.emit()


func use_voucher(voucher: String) -> void:
	vouchers.erase(voucher)
	_save()
	changed.emit()


## Whether the player may wear this outfit, or hold this thing. What they arrived in, and empty
## hands, are always theirs.
func owns(part: String, id: String) -> bool:
	return id == Looks.start()[part] or how_many(id) > 0


## Written beside the save and moved over it, so a crash leaves the old one whole.
func _save() -> void:
	if _path == "":
		return
	var file := FileAccess.open(_path + ".new", FileAccess.WRITE)
	if file == null:
		push_warning("Could not save to %s" % _path)
		return
	file.store_string(JSON.stringify({"version": 2, "acorns": acorns, "items": _counts, "look": look, "vouchers": vouchers,
		"rooms": rooms, "mastered": mastered, "fish_book": fish_book, "spells": spells,
		"show_mouth": show_mouth, "hp": hp, "boosted": boosted,
		"knows_transform": knows_transform, "house": house, "island": island}, "\t", false))
	file.close()
	DirAccess.rename_absolute(_path + ".new", _path)


## Ignores an item the catalogue does not describe. An outfit is had once.
func add(id: String, count := 1) -> void:
	if count < 1 or not catalogue().has(id):
		return
	_counts[id] = 1 if catalogue()[id].kind in ["outfit", "thing"] else how_many(id) + count
	_save()
	changed.emit()


## Uses one up. False when there is none.
func take(id: String) -> bool:
	if how_many(id) == 0:
		return false
	_counts[id] -= 1
	if _counts[id] == 0:
		_counts.erase(id)
	_save()
	changed.emit()
	return true


func how_many(id: String) -> int:
	return _counts.get(id, 0)


## The ids held, of one kind or ("") of every kind.
func ids(kind := "") -> Array:
	return _counts.keys().filter(func(id: String) -> bool: return kind == "" or catalogue()[id].kind == kind)


## A few of everything and many acorns, to try the screens with: `godot --path . -- --sample-bag`.
func fill_with_samples() -> void:
	acorns = 5000  # enough to try the furniture shop
	knows_transform = true
	add(Farm.seed_of("th"), 2)
	add(Farm.seed_of("p"))
	var counts := [2, 3, 1, 1, 4, 12, 7, 5, 9, 2]
	var all := catalogue().keys()
	for i in all.size():
		add(all[i], counts[i % counts.size()])
	for size: String in ["small", "medium", "large"]:
		add("crystal_" + size, 12)  # enough to try the estate agent
