extends Marker3D

@export var plot_scene: PackedScene
@export_range(0.5, 10.0, 0.1, "suffix:m") var placement_range := 2.0

var placed_plot: Node3D


func can_place_at(player_position: Vector3) -> bool:
	var relative_position := to_local(player_position)
	return placed_plot == null and absf(relative_position.y) <= 2.5 \
		and Vector2(relative_position.x, relative_position.z).length() <= placement_range


func place_plot() -> bool:
	if placed_plot != null or plot_scene == null:
		return false

	var instance := plot_scene.instantiate()
	var plot := instance as Node3D
	if plot == null:
		instance.free()
		push_warning("Die Plot-Szene braucht einen Node3D als Root.")
		return false

	placed_plot = plot
	add_child(plot)
	$Footprint.hide()
	return true


func clear_plot() -> void:
	if placed_plot == null:
		return

	placed_plot.hide()
	placed_plot.queue_free()
	placed_plot = null
	$Footprint.show()
