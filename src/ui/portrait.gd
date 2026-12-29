## The face of the character being talked to, drawn from their model.
class_name Portrait
extends PanelContainer


func _init(look: Array[String]) -> void:
	var frame := Style.box(Color("f2c96f"), 20, Vector3.ZERO)
	add_theme_stylebox_override("panel", frame)
	custom_minimum_size = Vector2(112, 112)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var container := SubViewportContainer.new()
	container.stretch = true
	add_child(container)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(viewport)
	viewport.add_child(Character.make(look))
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
	camera.position = Vector3(0, 0.5, 1.45)
	viewport.add_child(camera)
