## Seeds and what grows from them: one seed for each of the 39 sound lessons, in five families, and
## each sound has a plant of its own, whose name has the sound in it. Prices, plants and words are in
## data/farm.json; what is planted is in the save, on its plot (see Inventory).
class_name Farm
extends RefCounted

const FILE := "res://data/farm.json"
const SEED := "seed_"
const PLOTS := {"plot": 0.085, "raised_bed": 0.27}  # what can be planted, and how high its soil is
const MODELS := "res://assets/farm/crops.glb"

static var _data := {}
static var _models: Node


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func seed_of(sound: String) -> String:
	return SEED + sound


static func is_seed(id: String) -> bool:
	return id.begins_with(SEED) and not SoundRun.sound_of(id.trim_prefix(SEED)).is_empty()


static func sound_in(seed_id: String) -> String:
	return seed_id.trim_prefix(SEED)


## A sound's plant, such as "thistle", or "thistles" for any number but one.
static func plant_name(sound: String, count := 2) -> String:
	return data().plants[sound][0 if count == 1 else 1]


## The item a sound's plant is harvested as, such as "treasure_flower".
static func harvest_of(sound: String) -> String:
	return plant_name(sound, 1).replace(" ", "_")


## The sound a harvested item grew from, or "" for what is not one.
static func grown_from(id: String) -> String:
	for sound: String in data().plants:
		if harvest_of(sound) == id:
			return sound
	return ""


static func is_harvest(id: String) -> bool:
	return grown_from(id) != ""


## The harvests, as items the bag can hold.
static func harvests() -> Dictionary:
	var out := {}
	for lesson: Dictionary in SoundRun.data().sounds:
		var name := plant_name(lesson.id, 1)
		out[harvest_of(lesson.id)] = {"name": name[0].to_upper() + name.substr(1), "kind": "farm",
			"about": "Grown from the %s." % seed_name(lesson.id)}
	return out


## A sound as a learner would write it, "th" for θ, or the sound itself between slashes.
static func written(phone: String) -> String:
	for lesson: Dictionary in SoundRun.data().sounds:
		if Articulation.clean(lesson.phone) == Articulation.clean(phone):
			return spelling(lesson.id).trim_suffix(" (this)")
	return "/%s/" % phone


## "3 thistles", "1 pumpkin".
static func amount(id: String, count: int) -> String:
	return "%d %s" % [count, plant_name(grown_from(id), count)]


## What a harvested item sells for, or 0 for what cannot be sold.
static func material_price(id: String) -> int:
	return int(data().material_price) if is_harvest(id) else 0


## How the sound is written for a learner: “th”, “ee”.
static func spelling(sound: String) -> String:
	return data().spelling.get(sound, sound)


static func seed_name(sound: String) -> String:
	var written := spelling(sound)
	if written.ends_with(" (this)"):
		return "“th” (this) seed"
	return "“%s” seed" % written


static func crop_title(sound: String) -> String:
	return "%s %s" % [seed_name(sound).trim_suffix(" seed"), plant_name(sound)]


## "/θ/ as in think"
static func as_in(sound: String) -> String:
	var lesson := SoundRun.sound_of(sound)
	return "/%s/ as in %s" % [lesson.ipa, lesson.example]


static func tip(phone: String) -> String:
	return data().tips.get(Articulation.clean(phone), "")


## The seeds, as items the bag can hold.
static func seeds() -> Dictionary:
	var out := {}
	for lesson: Dictionary in SoundRun.data().sounds:
		out[seed_of(lesson.id)] = {"name": seed_name(lesson.id), "kind": "farm",
			"about": "For the sound in “%s”. It grows %s." % [lesson.example, plant_name(lesson.id)]}
	return out


static func can_hold(piece_id: String) -> bool:
	return PLOTS.has(piece_id)


static func is_crop(saved: Variant) -> bool:
	return saved is Dictionary and saved.get("sound") is String and not SoundRun.sound_of(saved.sound).is_empty() \
		and saved.get("run") is Dictionary


## What a crop looks like at growth 1 to 5: a sign, a sprout and a young plant, the same for all, then
## the sound's own plant.
static func _stage(sound: String, growth: int) -> String:
	return ["sign", "sprout", "young"][growth - 1] if growth <= 3 else "%s_%d" % [sound, growth]


## The picture of a crop at growth 1 to 5.
static func crop_picture(sound: String, growth: int) -> String:
	return "res://assets/ui/farm/%s.png" % _stage(sound, maxi(growth, 1))


## A new node of the plant on a plot at growth 1 to 5, standing on soil at the origin.
static func crop_model(sound: String, growth: int) -> Node3D:
	if _models == null:
		_models = (load(MODELS) as PackedScene).instantiate()
	var plant := _models.get_node(_stage(sound, maxi(growth, 1))).duplicate() as Node3D
	plant.transform = Transform3D.IDENTITY
	return plant


## The crop a plot piece holds, as a node to hang on the plot's own, or null.
static func on_plot(piece: Dictionary) -> Node3D:
	if not piece.has("crop"):
		return null
	var run := SoundRun.from_dict(piece.crop.sound, piece.crop.run)
	var plant := crop_model(piece.crop.sound, run.growth())
	plant.position.y = PLOTS[piece.id]
	plant.name = "crop"
	return plant
