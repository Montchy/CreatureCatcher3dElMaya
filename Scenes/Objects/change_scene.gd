extends Area3D

const PlayerController := preload("res://player.gd")

@export_file("*.tscn") var target_scene_path := ""

var _changing_scene := false


func _ready() -> void:
	add_to_group("scene_portals")
	body_entered.connect(_on_body_entered)


func contains_position(world_position: Vector3) -> bool:
	var collision: CollisionShape3D = $CollisionShape3D
	var box := collision.shape as BoxShape3D
	return AABB(-box.size * 0.5, box.size).has_point(collision.to_local(world_position))


func _on_body_entered(body: Node3D) -> void:
	var player := body as PlayerController
	if player == null or _changing_scene or target_scene_path.is_empty():
		return
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer or not player.is_multiplayer_authority():
		return

	_changing_scene = true
	_change_scene.call_deferred({
		"items": player.inventory.get_items(),
		"creatures": player.inventory.get_creatures(),
		"money": player.money,
		"stats": player.player_stats,
		"speed": player.speed,
	})


func _change_scene(state: Dictionary) -> void:
	PlayerProfile.pending_player_state = state
	var result := get_tree().change_scene_to_file(target_scene_path)
	if result != OK:
		PlayerProfile.pending_player_state = {}
		_changing_scene = false
		push_error("Szenenwechsel nach %s fehlgeschlagen: %s" % [target_scene_path, error_string(result)])
