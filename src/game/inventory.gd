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
## Where furniture stands: "home" and "yard" -> [{"id", "x", "z", "turn": degrees}].
var rooms := {}
var _path := ""  # where to save; "" keeps everything in memory
var _counts := {}  # id -> how many, in the order they were first got
static var _catalogue := {}


static func catalogue() -> Dictionary:
	if _catalogue.is_empty():
		_catalogue = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _catalogue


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
			inventory.add(id, int(json.data.items[id]))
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


static func _piece(id: String, x: float, z: float, turn: float) -> Dictionary:
	return {"id": id, "x": snappedf(x, 0.01), "z": snappedf(z, 0.01), "turn": posmod(roundi(turn), 360)}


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
				out[room].append(_piece(p.id, p.x, p.z, p.turn))
	return out


## Puts one stored piece down in a room. False, changing nothing, when none is stored.
func place(room: String, id: String, x: float, z: float, turn: float) -> bool:
	if not rooms.has(room) or not Furniture.is_piece(id) or how_many(id) == 0:
		return false
	rooms[room].append(_piece(id, x, z, turn))
	take(id)  # saves, with the piece out
	return true


func move(room: String, index: int, x: float, z: float, turn: float) -> void:
	rooms[room][index] = _piece(rooms[room][index].id, x, z, turn)
	_save()
	changed.emit()


## Takes a piece out of a room and keeps it.
func put_away(room: String, index: int) -> void:
	var id: String = rooms[room][index].id
	rooms[room].remove_at(index)
	add(id)  # saves, with the piece stored


## Takes the price in acorns and materials and stores the piece. False, changing nothing, when
## either falls short.
func buy_furniture(id: String) -> bool:
	if not Furniture.sold(id) or acorns < Furniture.price_of(id) or not Furniture.missing(id, self).is_empty():
		return false
	var materials := Furniture.materials_of(id)
	for material: String in materials:
		_counts[material] -= int(materials[material])
		if _counts[material] == 0:
			_counts.erase(material)
	return buy(id, Furniture.price_of(id))


## Takes the price and adds the item. False, changing nothing, when there are not enough acorns.
func buy(id: String, price: int) -> bool:
	if price < 0 or acorns < price or not catalogue().has(id):
		return false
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
		"rooms": rooms}, "\t", false))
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
	var counts := [2, 3, 1, 1, 4, 12, 7, 5, 9, 2]
	var all := catalogue().keys()
	for i in all.size():
		add(all[i], counts[i % counts.size()])
