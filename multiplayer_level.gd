extends Node3D

const PLAYER_SCENE := preload("res://Scenes/Objects/player.tscn")
const PlayerController := preload("res://player.gd")
const CarryableEgg := preload("res://carryable_egg.gd")
const GameSettings := preload("res://Data/Resources/GameManager.tres")
const EggSpawnPoint := preload("res://Scenes/Objects/egg_spawn.gd")
const StoredEggItem := preload("res://Data/Resources/Classes/InventoryLogic/InventoryItems/EggInventoryItem.gd")
const MENU_SCENE := "res://Scenes/Menus/StartMenuTest.tscn"
const HOST_ID := 1
const GUEST_SPAWNS := [Vector3(1.5, 0, 0), Vector3(3.0, 0, 0)]
const DEDICATED_SPAWNS := [Vector3.ZERO, Vector3(1.5, 0, 0), Vector3(3.0, 0, 0)]
const UPDATE_INTERVAL := 0.05
const SECOND_WORLD_OFFSET := Vector3(10000.0, 0.0, 0.0)
const ScenePortal := preload("res://Scenes/Objects/change_scene.gd")
const PlotPlacer := preload("res://Scenes/Objects/Housing/Plot/plot_placer.gd")

@export_file("*.tscn") var linked_world_path := ""

var players: Dictionary[int, PlayerController] = {}
var guest_spawns: Dictionary[int, Vector3] = {}
var time_until_update := 0.0
var online := false
var eggs: Dictionary[NodePath, CarryableEgg] = {}
var _spawned_egg_scenes: Dictionary[NodePath, String] = {}

var _next_egg_number := 0
var _last_egg_spawn_log := ""
var stored_egg_ids: Array[NodePath] = []
var _world_spawns: Dictionary[String, Vector3] = {}
var _portals: Array[ScenePortal] = []
var _portal_locked: Dictionary[int, bool] = {}
var _player_plots: Dictionary[int, PlotPlacer] = {}
var _next_breeding_egg_id := 0

@onready var save_zone := get_node_or_null("SaveZone") as Area3D

@onready var spawn_origin := to_local($MultiplayerSpawner/Spawnpoint.global_position)


static func is_dedicated_server() -> bool:
	return OS.get_cmdline_user_args().has("--dedicated-server")


##Sobald Level "bereit / geladen ist" wird _ready aufgerufen
func _ready() -> void:
	var peer := PlayerProfile.pending_peer ## holt die Netz verbindung Local
	PlayerProfile.pending_peer = null ## Setzt das in playerprofile gespeicherte value null (gleiche verbindung kann nicht nochmal übernommen werden)
	if peer == null: ## wenn peer null ist sind wir alleine 
		_prepare_eggs(true)
		_spawn_player(HOST_ID, PlayerProfile.player_name, spawn_origin)
		if not PlayerProfile.offline_plot_path.is_empty():
			_place_player_plot(HOST_ID, PlayerProfile.offline_plot_path)
			for saved in PlayerProfile.offline_breeding_eggs:
				var egg_id: int = saved["egg_id"]
				_next_breeding_egg_id = maxi(_next_breeding_egg_id, egg_id)
				var egg := _spawn_breeding_egg(HOST_ID, egg_id, saved["scene_path"], saved["position"],
					saved["size_cm"], saved["ready_at"], -1)
				if egg != null:
					egg.set_meta("inventory_item", saved["item"])
		return

	online = true
	_prepare_linked_world()
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_return_to_menu.bind("Verbindung fehlgeschlagen.")) ## Bind gibt die passende fehlermeldung mit
	multiplayer.server_disconnected.connect(_return_to_menu.bind("Der Host hat die Verbindung beendet."))
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.multiplayer_peer = peer
	_prepare_eggs(multiplayer.is_server())
	if multiplayer.is_server():
		if is_dedicated_server():
			print("Dedicated playtest server ready")
		else:
			_spawn_player(HOST_ID, PlayerProfile.player_name, spawn_origin)
	else:
		$ConnectionStatus.show()
		


func _prepare_linked_world() -> void:
	_world_spawns[scene_file_path] = spawn_origin
	if linked_world_path.is_empty():
		return

	var scene := load(linked_world_path) as PackedScene
	if scene == null:
		push_error("Verlinkte Multiplayer-Welt konnte nicht geladen werden: " + linked_world_path)
		return

	var world := scene.instantiate() as Node3D
	world.set_script(null)
	for node_name in ["WorldEnvironment", "DirectionalLight3D", "OverworldGameHandler", "ConnectionStatus"]:
		var node := world.get_node_or_null(node_name)
		if node != null:
			node.free()

	world.position = SECOND_WORLD_OFFSET
	add_child(world)
	var spawn: Node3D = world.get_node("MultiplayerSpawner/Spawnpoint")
	# The spawn marker sits below a non-spatial MultiplayerSpawner.
	_world_spawns[world.scene_file_path] = world.transform * spawn.position
	for node in get_tree().get_nodes_in_group("scene_portals"):
		var portal := node as ScenePortal
		if portal != null and is_ancestor_of(portal):
			_portals.append(portal)


func _prepare_eggs(authoritative: bool) -> void:
	for node in get_tree().get_nodes_in_group("eggs"):
		var egg := node as CarryableEgg
		if egg == null or not is_ancestor_of(egg):
			continue
		eggs[get_path_to(egg)] = egg
		if authoritative:
			_initialize_egg_spawn(egg)
		else:
			egg.hide()

	if authoritative:
		$OverworldGameHandler.sunrise.connect(_spawn_daily_eggs)
		_spawn_daily_eggs("Levelstart:")


func _spawn_daily_eggs(heading: String = "Tagbeginn:") -> void:
	var markers: Array[EggSpawnPoint] = []
	for node in get_tree().get_nodes_in_group("egg_spawn_points"):
		var marker := node as EggSpawnPoint
		if marker != null and is_ancestor_of(marker):
			markers.append(marker)

	if markers.is_empty():
		return

	_clear_world_eggs()
	var entries_by_section: Dictionary[String, PackedStringArray] = {}
	for marker in markers:
		var scene := marker.roll_egg_scene()
		if scene == null:
			push_warning("Kein Ei für Spawnpunkt %s (%s) ausgewählt." % [marker.name, marker.section_name])
			continue

		var marker_path := get_path_to(marker)
		_next_egg_number += 1
		var node_name := "SpawnedEgg_%d" % _next_egg_number
		var egg_id := NodePath("%s/%s" % [marker_path, node_name])
		_spawn_egg(marker_path, scene.resource_path, node_name)
		var egg := eggs.get(egg_id) as CarryableEgg
		if egg == null:
			continue

		_initialize_egg_spawn(egg)
		for guest_id in guest_spawns:
			_spawn_egg.rpc_id(guest_id, marker_path, scene.resource_path, node_name)
			_apply_egg_state.rpc_id(guest_id, egg_id, 0, egg.ground_position, egg.size_cm,
				egg.spawn_modification_indices)

		var entries: PackedStringArray = entries_by_section.get(marker.section_name, PackedStringArray())
		var item := _make_egg_item(egg, egg.size_cm, egg.weight_kg, egg.breeding_duration_sec)
		var egg_name := item.get_display_name().replace("\r", "").replace("\n", " ")
		var income := 0.0
		if item.egg != null:
			income = item.egg.get_income_for_size(egg.size_cm, item.rolled_spawn_modifications)
		entries.append("%s | Einkommen: %.2f Münzen/s | Größe: %d cm | Gewicht: %.2f kg" % [
			egg_name, income, egg.size_cm, egg.weight_kg
		])
		entries_by_section[marker.section_name] = entries

	var output := PackedStringArray(["----------------------------", heading])
	for section_name in entries_by_section:
		output.append("")
		output.append(section_name + ":")
		output.append("\n".join(entries_by_section[section_name]))
	output.append("----------------------------")
	_last_egg_spawn_log = "\n".join(output)
	_print_egg_spawn_log(_last_egg_spawn_log)
	for guest_id in guest_spawns:
		_print_egg_spawn_log.rpc_id(guest_id, _last_egg_spawn_log)


@rpc("authority", "call_remote", "reliable")
func _print_egg_spawn_log(message: String) -> void:
	print(message)


func _initialize_egg_spawn(egg: CarryableEgg) -> void:
	egg.roll_spawn_size()
	if egg.egg_base_data != null:
		egg.spawn_modification_indices = egg.egg_base_data.roll_spawn_modification_indices(
			GameSettings.spawn_modifications
		)


func _clear_world_eggs() -> void:
	for egg_id: NodePath in eggs.keys():
		if not _spawned_egg_scenes.has(egg_id):
			stored_egg_ids.append(egg_id)
		_store_egg(egg_id, 0, 0, 0.0, 0)
		for guest_id in guest_spawns:
			_store_egg.rpc_id(guest_id, egg_id, 0, 0, 0.0, 0)


@rpc("authority", "call_remote", "reliable")
func _spawn_egg(marker_path: NodePath, scene_path: String, node_name: String) -> void:
	var marker := get_node_or_null(marker_path) as EggSpawnPoint
	var scene := load(scene_path) as PackedScene
	if marker == null or scene == null:
		return

	var instance := scene.instantiate()
	var egg := instance as CarryableEgg
	if egg == null:
		instance.free()
		push_warning("Ei-Spawn benötigt eine Szene mit carryable_egg.gd: " + scene_path)
		return

	egg.name = node_name
	marker.add_child(egg)
	var egg_id := get_path_to(egg)
	eggs[egg_id] = egg
	_spawned_egg_scenes[egg_id] = scene_path
	if online and not multiplayer.is_server():
		egg.hide()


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
			_spawn_player.rpc_id(peer_id, existing_id, existing_player.display_name,
				existing_player.position, existing_player.world_path, existing_player.world_revision)
			if not existing_player.held_scene_path.is_empty():
				_sync_hand.rpc_id(peer_id, existing_id, existing_player.held_scene_path, existing_player.held_size_cm)
		_spawn_player(peer_id, display_name, spawn_position)
		for guest_id in guest_spawns:
			_spawn_player.rpc_id(guest_id, peer_id, display_name, spawn_position, scene_file_path, 0)
		for egg_id in eggs:
			var egg := eggs[egg_id]
			if _spawned_egg_scenes.has(egg_id):
				var marker_path := NodePath(String(egg_id).get_base_dir())
				_spawn_egg.rpc_id(peer_id, marker_path, _spawned_egg_scenes[egg_id], String(egg_id).get_file())
			_apply_egg_state.rpc_id(peer_id, egg_id, egg.carrier_id, egg.ground_position, egg.size_cm,
				egg.spawn_modification_indices)
		for egg_id in stored_egg_ids:
			_store_egg.rpc_id(peer_id, egg_id, 0, 0, 0.0, 0)
		print("[Multiplayer] Beigetreten: %s (Peer-ID %d)" % [JSON.stringify(display_name), peer_id])
		if not _last_egg_spawn_log.is_empty():
			_print_egg_spawn_log.rpc_id(peer_id, _last_egg_spawn_log)
		$OverworldGameHandler.send_clock_to(peer_id)
		for owner_id in _player_plots:
			var placer := _player_plots[owner_id]
			_place_player_plot.rpc_id(peer_id, owner_id, get_path_to(placer))
			for child in placer.placed_plot.get_children():
				var breeding_egg := child as CarryableEgg
				if breeding_egg != null and not breeding_egg.is_queued_for_deletion():
					_spawn_breeding_egg.rpc_id(peer_id, owner_id, breeding_egg.get_meta("breeding_egg_id"),
						breeding_egg.scene_file_path, breeding_egg.ground_position, breeding_egg.size_cm,
						breeding_egg.breeding_ready_at, -1)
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
func _spawn_player(
	peer_id: int, display_name: String, spawn_position: Vector3, world_path: String = "", world_revision: int = 0
) -> void:
	var player := PLAYER_SCENE.instantiate() as PlayerController
	player.name = "Player_%s" % peer_id
	player.position = spawn_position
	player.display_name = display_name
	player.world_path = scene_file_path if world_path.is_empty() else world_path
	player.world_revision = world_revision
	player.set_multiplayer_authority(peer_id)
	players[peer_id] = player
	add_child(player)
	if player.is_multiplayer_authority():
		player.hand_selection_changed.connect(_on_hand_selection_changed)
		player.egg_interaction_requested.connect(_on_egg_interaction_requested)
		player.breeding_placement_requested.connect(_on_breeding_placement_requested)
		$ConnectionStatus.hide()
	_refresh_player_visibility()
	_print_active_players()


func _on_hand_selection_changed(index: int, revision: int) -> void:
	if not online:
		return
	if multiplayer.is_server():
		_broadcast_hand(HOST_ID)
	else:
		_request_hand.rpc_id(HOST_ID, index, revision)


@rpc("any_peer", "call_remote", "reliable")
func _request_hand(index: int, revision: int) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var player := players.get(peer_id) as PlayerController
	if player == null or player.inventory.item_revision != revision:
		return
	var items := player.inventory.get_items()
	var item := items[index] as StoredEggItem if index >= 0 and index < items.size() else null
	player.show_hand_item(item)
	_broadcast_hand(peer_id)


func _broadcast_hand(peer_id: int) -> void:
	var player := players[peer_id]
	for guest_id in guest_spawns:
		if guest_id != peer_id:
			_sync_hand.rpc_id(guest_id, peer_id, player.held_scene_path, player.held_size_cm)


@rpc("authority", "call_remote", "reliable")
func _sync_hand(peer_id: int, path: String, size_cm: int) -> void:
	var player := players.get(peer_id) as PlayerController
	if player != null and not player.is_multiplayer_authority():
		player.set_hand_model(path, size_cm)


func _physics_process(delta: float) -> void:
	if save_zone != null and (not online or multiplayer.is_server()):
		_deposit_eggs_in_save_zone()
	if not online:
		return
	if multiplayer.is_server():
		_check_player_portals()
	time_until_update -= delta
	if time_until_update > 0.0:
		return
	time_until_update = UPDATE_INTERVAL
	var player := players.get(multiplayer.get_unique_id()) as PlayerController
	if player != null and not multiplayer.get_peers().is_empty():
		_update_position.rpc(player.position, player.get_faceing_way_rotation(), player.world_revision)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _update_position(new_position: Vector3, new_yaw: float, world_revision: int) -> void:
	var player := players.get(multiplayer.get_remote_sender_id()) as PlayerController
	if player != null and player.world_revision == world_revision and new_position.is_finite() and is_finite(new_yaw):
		player.remote_position = new_position
		player.remote_yaw = new_yaw


func _check_player_portals() -> void:
	for peer_id in players:
		var player := players[peer_id]
		var portal_in_range: ScenePortal
		for portal in _portals:
			if portal.contains_position(player.global_position - Vector3.UP * 0.5):
				portal_in_range = portal
				break

		if portal_in_range == null:
			_portal_locked.erase(peer_id)
			continue
		if _portal_locked.has(peer_id):
			continue

		var target := portal_in_range.target_scene_path
		if target.begins_with("uid://"):
			target = ResourceUID.get_id_path(ResourceUID.text_to_id(target))
		if target == player.world_path or not _world_spawns.has(target):
			continue
		_portal_locked[peer_id] = true
		var spawn_position := _world_spawns[target]
		var revision := player.world_revision + 1
		_switch_player_world(peer_id, target, spawn_position, revision)
		for guest_id in guest_spawns:
			_switch_player_world.rpc_id(guest_id, peer_id, target, spawn_position, revision)


@rpc("authority", "call_remote", "reliable")
func _switch_player_world(peer_id: int, world_path: String, spawn_position: Vector3, revision: int) -> void:
	var player := players[peer_id]
	player.world_path = world_path
	player.world_revision = revision
	player.position = spawn_position
	player.remote_position = spawn_position
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	_refresh_player_visibility()


func _refresh_player_visibility() -> void:
	var local_player := players.get(multiplayer.get_unique_id()) as PlayerController
	if local_player == null:
		return
	for player in players.values():
		player.visible = player.world_path == local_player.world_path


func _on_peer_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server() or not guest_spawns.erase(peer_id):
		return
	for egg_id in eggs:
		var egg := eggs[egg_id]
		if egg.carrier_id == peer_id:
			_publish_egg_state(egg_id, 0, egg.ground_position)
	print("[Multiplayer] Verlassen: %s (Peer-ID %d)" % [JSON.stringify(players[peer_id].display_name), peer_id])
	if _player_plots.has(peer_id):
		_remove_player_plot(peer_id)
		for guest_id in guest_spawns:
			_remove_player_plot.rpc_id(guest_id, peer_id)
	_remove_player(peer_id)
	for guest_id in guest_spawns:
		_remove_player.rpc_id(guest_id, peer_id)


@rpc("authority", "call_remote", "reliable")
func _remove_player(peer_id: int) -> void:
	players[peer_id].queue_free()
	players.erase(peer_id)
	_portal_locked.erase(peer_id)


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
		_handle_interaction(HOST_ID)
	else:
		_request_egg_interaction.rpc_id(HOST_ID)


@rpc("any_peer", "call_remote", "reliable")
func _request_egg_interaction() -> void:
	if multiplayer.is_server():
		_handle_interaction(multiplayer.get_remote_sender_id())


func _handle_interaction(peer_id: int) -> void:
	if _try_open_breeding_egg(peer_id):
		return
	if not _try_claim_plot(peer_id):
		_handle_egg_interaction(peer_id)


func _try_claim_plot(peer_id: int) -> bool:
	var player := players.get(peer_id) as PlayerController
	if player == null or _player_plots.has(peer_id) or (not online and not PlayerProfile.offline_plot_path.is_empty()):
		return false

	var closest: PlotPlacer
	var best_distance := INF
	var player_position := player.global_position
	if not player.is_multiplayer_authority():
		player_position = to_global(player.remote_position)

	for node in get_tree().get_nodes_in_group("plot_placers"):
		var placer := node as PlotPlacer
		if placer == null or not is_ancestor_of(placer) or not placer.can_place_at(player_position):
			continue
		var distance := player_position.distance_squared_to(placer.global_position)
		if distance < best_distance:
			closest = placer
			best_distance = distance

	if closest == null:
		return false

	var plot_path := get_path_to(closest)
	_place_player_plot(peer_id, plot_path)
	if not _player_plots.has(peer_id):
		return false
	if not online:
		PlayerProfile.offline_plot_path = plot_path
	for guest_id in guest_spawns:
		_place_player_plot.rpc_id(guest_id, peer_id, plot_path)
	return true


@rpc("authority", "call_remote", "reliable")
func _place_player_plot(owner_id: int, plot_path: NodePath) -> void:
	var placer := get_node_or_null(plot_path) as PlotPlacer
	if not _player_plots.has(owner_id) and placer != null and placer.place_plot():
		_player_plots[owner_id] = placer


@rpc("authority", "call_remote", "reliable")
func _remove_player_plot(owner_id: int) -> void:
	var placer := _player_plots.get(owner_id) as PlotPlacer
	if placer != null:
		placer.clear_plot()
		_player_plots.erase(owner_id)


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
	var egg := eggs[egg_id]
	var size_cm := egg.size_cm
	var spawn_indices := egg.spawn_modification_indices
	_apply_egg_state(egg_id, carrier_id, ground_position, size_cm, spawn_indices)
	for guest_id in guest_spawns:
		_apply_egg_state.rpc_id(guest_id, egg_id, carrier_id, ground_position, size_cm, spawn_indices)


@rpc("authority", "call_remote", "reliable")
func _apply_egg_state(
	egg_id: NodePath, carrier_id: int, ground_position: Vector3, size_cm: int, spawn_indices: PackedInt32Array
) -> void:
	var egg := eggs.get(egg_id) as CarryableEgg
	if egg == null:
		return

	egg.apply_spawn_size(size_cm)
	egg.spawn_modification_indices = spawn_indices
	egg.show()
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
		egg.rotation = Vector3.ZERO


func _deposit_eggs_in_save_zone() -> void:
	for egg_id: NodePath in eggs.keys():
		var egg := eggs[egg_id]
		if egg.carrier_id == 0 or not save_zone.overlaps_area(egg):
			continue

		var carrier_id := egg.carrier_id
		var size_cm := egg.size_cm
		var weight_kg := egg.weight_kg
		var breeding_duration_sec := egg.breeding_duration_sec
		if not _spawned_egg_scenes.has(egg_id):
			stored_egg_ids.append(egg_id)
		_store_egg(egg_id, carrier_id, size_cm, weight_kg, breeding_duration_sec)
		for guest_id in guest_spawns:
			_store_egg.rpc_id(guest_id, egg_id, carrier_id, size_cm, weight_kg, breeding_duration_sec)


@rpc("authority", "call_remote", "reliable")
func _store_egg(
	egg_id: NodePath, carrier_id: int, size_cm: int, weight_kg: float, breeding_duration_sec: int
) -> void:
	var egg := eggs.get(egg_id) as CarryableEgg
	if egg == null:
		return

	var player := players.get(carrier_id) as PlayerController
	if player != null and (multiplayer.is_server() or player.is_multiplayer_authority()):
		player.inventory.add_item(_make_egg_item(egg, size_cm, weight_kg, breeding_duration_sec))

	eggs.erase(egg_id)
	_spawned_egg_scenes.erase(egg_id)
	egg.hide()
	egg.queue_free()


func _make_egg_item(
	egg: CarryableEgg, size_cm: int, weight_kg: float, breeding_duration_sec: int
) -> StoredEggItem:
	var item := StoredEggItem.new()
	item.egg = egg.egg_base_data
	item.source_scene_path = egg.scene_file_path
	item.size_cm = size_cm
	item.weight_kg = weight_kg
	item.breeding_duration_sec = breeding_duration_sec
	if item.egg != null:
		item.rolled_spawn_modifications = item.egg.get_rolled_spawn_modifications(
			egg.spawn_modification_indices, GameSettings.spawn_modifications
		)
	return item


func _on_breeding_placement_requested(item_index: int, revision: int, ground_position: Vector3) -> void:
	if not online or multiplayer.is_server():
		_place_selected_egg(HOST_ID, item_index, revision, ground_position)
	else:
		_request_breeding_placement.rpc_id(HOST_ID, item_index, revision, ground_position)


@rpc("any_peer", "call_remote", "reliable")
func _request_breeding_placement(item_index: int, revision: int, ground_position: Vector3) -> void:
	if multiplayer.is_server():
		_place_selected_egg(multiplayer.get_remote_sender_id(), item_index, revision, ground_position)


func _place_selected_egg(owner_id: int, item_index: int, revision: int, ground_position: Vector3) -> void:
	var player := players.get(owner_id) as PlayerController
	var placer := _player_plots.get(owner_id) as PlotPlacer
	if player == null or placer == null or not ground_position.is_finite():
		return

	var items := player.inventory.get_items()
	if revision != player.inventory.item_revision or item_index < 0 or item_index >= items.size():
		return

	var item := items[item_index] as StoredEggItem
	if item == null or item.egg == null:
		return

	var area_shape := placer.placed_plot.get_node_or_null("BreedingPlacement/CollisionShape3D") as CollisionShape3D
	if area_shape == null:
		return

	var box := area_shape.shape as BoxShape3D
	var bounds := AABB(-box.size * 0.5, box.size)
	var player_position := player.global_position
	if not player.is_multiplayer_authority():
		player_position = to_global(player.remote_position)
	if not bounds.has_point(area_shape.to_local(player_position)) or not bounds.has_point(area_shape.to_local(ground_position)):
		return

	var ray := PhysicsRayQueryParameters3D.create(ground_position + Vector3.UP * 0.35,
		ground_position + Vector3.DOWN * 0.35)
	ray.exclude = [player.get_rid()]
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if floor_hit.is_empty() or floor_hit["normal"].y < 0.7:
		return

	var position_on_floor: Vector3 = floor_hit["position"]
	if not bounds.has_point(area_shape.to_local(position_on_floor)):
		return
	for child in placer.placed_plot.get_children():
		var other_egg := child as CarryableEgg
		if other_egg != null and other_egg.ground_position.distance_to(position_on_floor) < 0.75:
			return

	var scene_path := item.egg.placement_scene_path if item.source_scene_path.is_empty() else item.source_scene_path
	if scene_path.is_empty():
		return
	var size_cm := item.size_cm if item.size_cm > 0 else item.egg.baseSizeInCm
	var duration := item.breeding_duration_sec if item.size_cm > 0 else item.egg.baseBreedingDurationInSec
	var ready_at: float = $OverworldGameHandler.get_breeding_timestamp() + maxi(0, duration)
	_next_breeding_egg_id += 1
	var egg_id := _next_breeding_egg_id
	var egg := _spawn_breeding_egg(owner_id, egg_id, scene_path, position_on_floor, size_cm, ready_at, -1)
	if egg == null:
		return

	egg.set_meta("inventory_item", item)
	player.inventory.remove_item(item)
	if online and not player.is_multiplayer_authority() and not player.held_scene_path.is_empty():
		player.show_hand_item(null)
		_broadcast_hand(owner_id)
	if not online:
		PlayerProfile.offline_breeding_eggs.append({
			"egg_id": egg_id, "scene_path": scene_path, "position": position_on_floor,
			"size_cm": size_cm, "ready_at": ready_at, "item": item
		})
	for guest_id in guest_spawns:
		_spawn_breeding_egg.rpc_id(guest_id, owner_id, egg_id, scene_path,
			position_on_floor, size_cm, ready_at, item_index)


@rpc("authority", "call_remote", "reliable")
func _spawn_breeding_egg(
	owner_id: int, egg_id: int, scene_path: String, ground_position: Vector3,
	size_cm: int, ready_at: float, inventory_index: int
) -> CarryableEgg:
	var placer := _player_plots.get(owner_id) as PlotPlacer
	var scene := load(scene_path) as PackedScene
	if placer == null or scene == null:
		return null

	var instance := scene.instantiate()
	var egg := instance as CarryableEgg
	if egg == null:
		instance.free()
		return null

	egg.name = "BreedingEgg_%d" % egg_id
	egg.set_meta("breeding_egg_id", egg_id)
	egg.top_level = true
	egg.monitorable = false
	placer.placed_plot.add_child(egg, true)
	egg.remove_from_group("eggs")
	egg.apply_spawn_size(size_cm)
	egg.global_position = ground_position + Vector3.UP * egg.floor_offset
	egg.ground_position = ground_position
	egg.start_breeding(ready_at,
		$OverworldGameHandler.get_breeding_timestamp,
		$OverworldGameHandler.is_night_breeding_boost_active)

	var player := players.get(owner_id) as PlayerController
	if inventory_index >= 0 and player != null and player.is_multiplayer_authority():
		var items := player.inventory.get_items()
		if inventory_index < items.size():
			player.inventory.remove_item(items[inventory_index])
	return egg


func _try_open_breeding_egg(owner_id: int) -> bool:
	var player := players.get(owner_id) as PlayerController
	var placer := _player_plots.get(owner_id) as PlotPlacer
	if player == null or placer == null:
		return false

	var player_position := player.global_position
	if not player.is_multiplayer_authority():
		player_position = to_global(player.remote_position)

	var now: float = $OverworldGameHandler.get_breeding_timestamp()
	var closest: CarryableEgg
	var best_distance := 2.2 * 2.2
	for child in placer.placed_plot.get_children():
		var egg := child as CarryableEgg
		if egg == null or egg.is_queued_for_deletion() or now < egg.breeding_ready_at:
			continue

		var distance := player_position.distance_squared_to(egg.global_position)
		if distance <= best_distance:
			closest = egg
			best_distance = distance

	if closest == null:
		return false

	var egg_id: int = closest.get_meta("breeding_egg_id")
	_remove_breeding_egg(owner_id, egg_id)
	if not online:
		for index in PlayerProfile.offline_breeding_eggs.size():
			if PlayerProfile.offline_breeding_eggs[index]["egg_id"] == egg_id:
				PlayerProfile.offline_breeding_eggs.remove_at(index)
				break
	for guest_id in guest_spawns:
		_remove_breeding_egg.rpc_id(guest_id, owner_id, egg_id)
	return true


@rpc("authority", "call_remote", "reliable")
func _remove_breeding_egg(owner_id: int, egg_id: int) -> void:
	var placer := _player_plots.get(owner_id) as PlotPlacer
	if placer == null:
		return
	var egg := placer.placed_plot.get_node_or_null("BreedingEgg_%d" % egg_id) as CarryableEgg
	if egg != null:
		egg.hide()
		egg.queue_free()
