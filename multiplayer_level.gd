extends Node3D

const PLAYER_SCENE := preload("res://Scenes/Objects/player.tscn")
const PlayerController := preload("res://player.gd")
const CarryableEgg := preload("res://carryable_egg.gd")
const MENU_SCENE := "res://Scenes/Menus/StartMenuTest.tscn"
const HOST_ID := 1
const GUEST_SPAWNS := [Vector3(1.5, 0, 0), Vector3(3.0, 0, 0)]
const DEDICATED_SPAWNS := [Vector3.ZERO, Vector3(1.5, 0, 0), Vector3(3.0, 0, 0)]
const UPDATE_INTERVAL := 0.05

var players: Dictionary[int, PlayerController] = {}
var guest_spawns: Dictionary[int, Vector3] = {}
var time_until_update := 0.0
var online := false
var eggs: Dictionary[NodePath, CarryableEgg] = {}

@onready var spawn_origin := to_local($MultiplayerSpawner/Spawnpoint.global_position)


static func is_dedicated_server() -> bool:
	return OS.get_cmdline_user_args().has("--dedicated-server")


##Sobald Level "bereit / geladen ist" wird _ready aufgerufen
func _ready() -> void:
	for node in get_tree().get_nodes_in_group("eggs"):
		if node is CarryableEgg and is_ancestor_of(node):
			eggs[get_path_to(node)] = node
	var peer := PlayerProfile.pending_peer ## holt die Netz verbindung Local
	PlayerProfile.pending_peer = null ## Setzt das in playerprofile gespeicherte value null (gleiche verbindung kann nicht nochmal übernommen werden)
	if peer == null: ## wenn peer null ist sind wir alleine 
		_spawn_player(HOST_ID, PlayerProfile.player_name, spawn_origin)
		return

	online = true
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_return_to_menu.bind("Verbindung fehlgeschlagen.")) ## Bind gibt die passende fehlermeldung mit
	multiplayer.server_disconnected.connect(_return_to_menu.bind("Der Host hat die Verbindung beendet."))
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.multiplayer_peer = peer
	if multiplayer.is_server():
		if is_dedicated_server():
			print("Dedicated playtest server ready")
		else:
			_spawn_player(HOST_ID, PlayerProfile.player_name, spawn_origin)
	else:
		$ConnectionStatus.show()
		


func _on_connected() -> void:
	_register_guest.rpc_id(HOST_ID, PlayerProfile.player_name) ##Meldet Gast beim Host an 
	

@rpc("any_peer", "call_remote", "reliable")
func _register_guest(display_name: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if players.has(peer_id):
		return
	

	var occupied_spawns := guest_spawns.values()
	var spawn_points := DEDICATED_SPAWNS if is_dedicated_server() else GUEST_SPAWNS
	for spawn_offset: Vector3 in spawn_points:
		var spawn_position := spawn_origin + spawn_offset
		if spawn_position in occupied_spawns:
			continue
		guest_spawns[peer_id] = spawn_position
		for existing_id in players:
			var existing_player := players[existing_id]
			_spawn_player.rpc_id(peer_id, existing_id, existing_player.display_name, existing_player.position)
		_spawn_player(peer_id, display_name, spawn_position)
		for guest_id in guest_spawns:
			_spawn_player.rpc_id(guest_id, peer_id, display_name, spawn_position)
		for egg_id in eggs:
			var egg := eggs[egg_id]
			_apply_egg_state.rpc_id(peer_id, egg_id, egg.carrier_id, egg.ground_position)
		print("[Multiplayer] Beigetreten: %s (Peer-ID %d)" % [JSON.stringify(display_name), peer_id])
		_log_joined_server.rpc_id(peer_id, is_dedicated_server())
		return


@rpc("authority", "call_remote", "reliable")
func _log_joined_server(dedicated: bool) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var server := peer.get_peer(HOST_ID)
	var server_type := "Dedizierter Server" if dedicated else "Spiel-Host"
	print("[Multiplayer] Beigetreten: %s (UDP %d) | %s" % [
		server.get_remote_address(), server.get_remote_port(), server_type
	])


@rpc("authority", "call_remote", "reliable")
func _spawn_player(peer_id: int, display_name: String, spawn_position: Vector3) -> void:
	var player := PLAYER_SCENE.instantiate() as PlayerController
	player.name = "Player_%s" % peer_id
	player.position = spawn_position
	player.display_name = display_name
	player.set_multiplayer_authority(peer_id)
	players[peer_id] = player
	add_child(player)
	if player.is_multiplayer_authority():
		player.egg_interaction_requested.connect(_on_egg_interaction_requested)
		$ConnectionStatus.hide()
	_print_active_players()


func _physics_process(delta: float) -> void:
	if not online:
		return
	time_until_update -= delta
	if time_until_update > 0.0:
		return
	time_until_update = UPDATE_INTERVAL
	var player := players.get(multiplayer.get_unique_id()) as PlayerController
	if player != null and not multiplayer.get_peers().is_empty():
		_update_position.rpc(player.position, player.get_faceing_way_rotation())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _update_position(new_position: Vector3, new_yaw: float) -> void:
	var player := players.get(multiplayer.get_remote_sender_id()) as PlayerController
	if player != null and new_position.is_finite() and is_finite(new_yaw):
		player.remote_position = new_position
		player.remote_yaw = new_yaw


func _on_peer_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server() or not guest_spawns.erase(peer_id):
		return
	for egg_id in eggs:
		var egg := eggs[egg_id]
		if egg.carrier_id == peer_id:
			_publish_egg_state(egg_id, 0, egg.ground_position)
	print("[Multiplayer] Verlassen: %s (Peer-ID %d)" % [JSON.stringify(players[peer_id].display_name), peer_id])
	_remove_player(peer_id)
	for guest_id in guest_spawns:
		_remove_player.rpc_id(guest_id, peer_id)


@rpc("authority", "call_remote", "reliable")
func _remove_player(peer_id: int) -> void:
	players[peer_id].queue_free()
	players.erase(peer_id)


func _unhandled_key_input(event: InputEvent) -> void:
	if online and event.is_action_pressed("ui_cancel"):
		_return_to_menu("")


func _return_to_menu(message: String) -> void:
	PlayerProfile.connection_message = message
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	get_tree().change_scene_to_file(MENU_SCENE)
	
	
func _print_active_players() -> void:
	print("-----------------------------------------------")
	for peer_id in players:
		var player := players[peer_id]
		print("Peer-ID: ", peer_id, " | Name: ", player.display_name)
	print("-----------------------------------------------")

func _on_egg_interaction_requested() -> void:
	if not online or multiplayer.is_server():
		_handle_egg_interaction(HOST_ID)
	else:
		_request_egg_interaction.rpc_id(HOST_ID)


@rpc("any_peer", "call_remote", "reliable")
func _request_egg_interaction() -> void:
	if multiplayer.is_server():
		_handle_egg_interaction(multiplayer.get_remote_sender_id())


func _handle_egg_interaction(peer_id: int) -> void:
	var player := players.get(peer_id) as PlayerController
	if player == null:
		return

	var closest_egg_id := NodePath()
	var closest_distance := INF
	for egg_id in eggs:
		var egg := eggs[egg_id]
		if egg.carrier_id == peer_id:
			var drop_position := player.get_egg_drop_position(egg.floor_offset)
			if drop_position.is_finite():
				_publish_egg_state(egg_id, 0, drop_position)
			return
		if egg.carrier_id != 0 or not player.pickup_range.overlaps_area(egg):
			continue
		var distance := player.pickup_range.global_position.distance_squared_to(egg.global_position)
		if distance < closest_distance:
			closest_egg_id = egg_id
			closest_distance = distance

	if not closest_egg_id.is_empty():
		_publish_egg_state(closest_egg_id, peer_id, eggs[closest_egg_id].ground_position)


func _publish_egg_state(egg_id: NodePath, carrier_id: int, ground_position: Vector3) -> void:
	_apply_egg_state(egg_id, carrier_id, ground_position)
	for guest_id in guest_spawns:
		_apply_egg_state.rpc_id(guest_id, egg_id, carrier_id, ground_position)


@rpc("authority", "call_remote", "reliable")
func _apply_egg_state(egg_id: NodePath, carrier_id: int, ground_position: Vector3) -> void:
	var egg := eggs[egg_id]
	egg.carrier_id = carrier_id
	egg.ground_position = ground_position

	if carrier_id == 0:
		if egg.get_parent() != self:
			egg.reparent(self)
		egg.global_position = ground_position
	else:
		var carry_point := players[carrier_id].carry_point
		if egg.get_parent() != carry_point:
			egg.reparent(carry_point, false)
		egg.position = Vector3.ZERO
