## The sky and lamps of an area: daylight, then evening with the lamps up, by a clock every player
## shares. `-- --time=19` holds the clock at an hour, to look at it.
class_name Daylight
extends Node3D

## Sent with how far into the evening it now is, for what an area changes by itself.
signal turned(dusk: float)

const DAY_SECONDS := 24.0 * 60.0  # a town day in real time, so an hour of it passes each minute
## The two looks of an open place. An area indoors brings its own.
const DAY := {"angle": Vector3(-0.72, 0.6, 0), "sky": Color("a9e0e6"), "ambient": Color("cfc6e6"), "ambient_energy": 0.45,
	"white": 1.8, "sun": Color("ffeccb"), "sun_energy": 1.0, "fill": Color("ffe3c4"), "fill_energy": 0.35, "glow": 0.0}
const EVENING := {"sky": Color("3b2f72"), "ambient": Color("8d7cc8"), "ambient_energy": 0.66, "white": 1.4,
	"sun": Color("ffa964"), "sun_energy": 1.35, "fill": Color("7f8cff"), "fill_energy": 0.3, "glow": 0.5}

var lamps: Array[OmniLight3D] = []
var _day: Dictionary
var _evening: Dictionary
var _environment := Environment.new()
var _sun := DirectionalLight3D.new()
var _fill := DirectionalLight3D.new()
var _strengths: Array[Vector2] = []  # of each lamp: by day, by evening
var _held := -1.0  # the hour the clock is held at, or -1 while it runs
var _hour := 12.0  # the hour on show


## How far into the evening an hour is: 0 from 7 to 17, 1 from 19 to 5, and between them at dawn and dusk.
static func evening(hour: float) -> float:
	if hour < 12.0:
		return 1.0 - smoothstep(5.0, 7.0, hour)
	return smoothstep(17.0, 19.0, hour)


static func now() -> float:
	return fposmod(Time.get_unix_time_from_system() / DAY_SECONDS, 1.0) * 24.0


func _init(day := DAY, dusk := EVENING) -> void:
	_day = day
	_evening = dusk
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--time="):
			_held = fposmod(arg.trim_prefix("--time=").to_float(), 24.0)
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
	_sun.rotation = _day.angle
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.5
	_sun.directional_shadow_max_distance = 45.0
	add_child(_sun)
	_fill.rotation = Vector3(-0.45, -2.3, 0)  # lights the sides the sun misses
	add_child(_fill)


## The Mobile renderer lights one mesh with 8 lamps at most.
func add_lamp(at: Vector3, color: Color, reach: float, by_day: float, by_evening: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.omni_range = reach
	add_child(lamp)
	lamps.append(lamp)
	_strengths.append(Vector2(by_day, by_evening))


## Takes down the lamps after the first `count`.
func keep_lamps(count: int) -> void:
	while lamps.size() > count:
		var lamp: OmniLight3D = lamps.pop_back()
		_strengths.pop_back()
		remove_child(lamp)
		lamp.queue_free()


## Lights lamps added since the hour was last shown.
func shine() -> void:
	show_hour(_hour)


func _ready() -> void:
	show_hour(_held if _held >= 0.0 else now())


func _process(_delta: float) -> void:
	if _held < 0.0:
		show_hour(now())


func show_hour(hour: float) -> void:
	_hour = hour
	var t := evening(hour)
	_environment.background_color = _day.sky.lerp(_evening.sky, t)
	_environment.ambient_light_color = _day.ambient.lerp(_evening.ambient, t)
	_environment.ambient_light_energy = lerpf(_day.ambient_energy, _evening.ambient_energy, t)
	_environment.tonemap_white = lerpf(_day.white, _evening.white, t)
	var glow := lerpf(_day.glow, _evening.glow, t)
	_environment.glow_enabled = glow > 0.0
	_environment.glow_intensity = glow
	_environment.glow_bloom = 0.1 * glow
	_sun.light_color = _day.sun.lerp(_evening.sun, t)
	_sun.light_energy = lerpf(_day.sun_energy, _evening.sun_energy, t)
	_fill.light_color = _day.fill.lerp(_evening.fill, t)
	_fill.light_energy = lerpf(_day.fill_energy, _evening.fill_energy, t)
	_fill.visible = _fill.light_energy > 0.0
	for i in lamps.size():
		lamps[i].light_energy = lerpf(_strengths[i].x, _strengths[i].y, t)
		lamps[i].visible = lamps[i].light_energy > 0.0
	turned.emit(t)
