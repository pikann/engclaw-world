## A character drawn from their model: the face beside their words, or a choice in a shop's book.
class_name Portrait
extends PanelContainer

var character: Character


func _init(of: Character, size_ := Vector2(112, 112), eye := Vector3(0, 0.5, 1.45), frame := Color("f2c96f")) -> void:
	character = of
	add_theme_stylebox_override("panel", Style.box(frame, 20, Vector3.ZERO) if frame.a > 0.0 else StyleBoxEmpty.new())
	custom_minimum_size = size_
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(viewport)
	viewport.add_child(character)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.7, 0.45, 0)
	light.light_color = Color("fff0d6")
	viewport.add_child(light)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("cfc6e6")
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 1.4
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	var camera := Camera3D.new()
	camera.fov = 30
	camera.position = eye
	viewport.add_child(camera)
