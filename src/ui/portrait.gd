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
	var camera := Camera3D.new()
	camera.fov = 30
	camera.position = Vector3(0, 0.5, 1.45)
	viewport.add_child(camera)
