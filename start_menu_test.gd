extends Control

const LEVEL_SCENE := "res://Scenes/MainScenes/main_overworld.tscn"
const MultiplayerLevel := preload("res://multiplayer_level.gd")
const LOCAL_ADDRESS := "127.0.0.1"
const PORT := 7000


func _ready() -> void:
	$NameText.text = PlayerProfile.player_name
	$ServerAddress.text = PlayerProfile.server_address
	$Status.text = PlayerProfile.connection_message
	PlayerProfile.connection_message = ""
	if MultiplayerLevel.is_dedicated_server():
		_start_dedicated_server.call_deferred()


func _start_dedicated_server() -> void:
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(PORT, MultiplayerLevel.DEDICATED_SPAWNS.size())
	if result == OK:
		PlayerProfile.pending_peer = peer
		result = get_tree().change_scene_to_file(LEVEL_SCENE)
		if result == OK:
			return
		PlayerProfile.pending_peer = null
		peer.close()
	push_error("Dedicated server startup failed: %s" % error_string(result))
	get_tree().quit(1)


func _on_save_name_button_pressed() -> void:
	PlayerProfile.player_name = $NameText.text.strip_edges()


func _on_start_game_button_pressed() -> void:
	PlayerProfile.offline_plot_path = NodePath()
	PlayerProfile.offline_breeding_eggs.clear()
	get_tree().change_scene_to_file(LEVEL_SCENE)


func _on_host_button_pressed() -> void:
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(LOCAL_ADDRESS)
	_open_multiplayer_level(peer, peer.create_server(PORT, MultiplayerLevel.GUEST_SPAWNS.size()))


func _on_join_button_pressed() -> void:
	var peer := ENetMultiplayerPeer.new()
	PlayerProfile.server_address = $ServerAddress.text.strip_edges()
	var address := PlayerProfile.server_address
	if address.is_empty():
		address = LOCAL_ADDRESS
	print("[Multiplayer] Verbindungsversuch: %s (UDP %d)" % [address, PORT])
	_open_multiplayer_level(peer, peer.create_client(address, PORT))


func _open_multiplayer_level(peer: ENetMultiplayerPeer, result: Error) -> void:
	if result == OK:
		PlayerProfile.player_name = $NameText.text.strip_edges()
		PlayerProfile.pending_peer = peer
		result = get_tree().change_scene_to_file(LEVEL_SCENE)
		if result == OK:
			return
		PlayerProfile.pending_peer = null
		peer.close()
	$Status.text = "Multiplayer konnte nicht gestartet werden (%s)." % error_string(result)
