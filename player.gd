extends CharacterBody3D

signal egg_interaction_requested
signal breeding_placement_requested(item_index: int, revision: int, ground_position: Vector3)

const EggItem := preload("res://Data/Resources/Classes/InventoryLogic/InventoryItems/EggInventoryItem.gd")

const Stats := preload("res://Data/Resources/Classes/PlayerStats.gd")

@export var player_stats: Stats = Stats.new()

@export var speed := 5.0
@export var jump_speed := 5.0
@export var mouse_sensitivity := 0.003

var display_name := ""
@export var money := 0.0:
	set(value):
		money = value
		if is_instance_valid(inventory):
			inventory.set_money(money)
var remote_position := Vector3.ZERO
var remote_yaw := 0.0
var world_path := ""
var world_revision := 0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var player_mesh: MeshInstance3D = $MeshInstance3D
@onready var carry_point: Marker3D = $CarryPoint
@onready var pickup_range: Area3D = $PickupRange
@onready var inventory: Inventory = $Inventory


func _ready() -> void:
	remote_position = position
	var is_local := is_multiplayer_authority()
	player_stats = player_stats.duplicate() as Stats if player_stats != null else Stats.new()
	inventory.set_active(is_local)
	if is_local and not PlayerProfile.pending_player_state.is_empty():
		var state := PlayerProfile.pending_player_state
		player_stats = state.get("stats", player_stats)
		speed = state.get("speed", speed)
		inventory.restore_items(state["items"])
		inventory.restore_creatures(state["creatures"])
		money = state["money"]
		PlayerProfile.pending_player_state = {}
	inventory.set_money(money)
	set_process_unhandled_input(is_local)
	spring_arm.set_physics_process(is_local)
	if not display_name.is_empty():
		$Label3D.text = display_name
	if not is_local:
		collision_layer = 0
		collision_mask = 0
		return
	$CameraPivot/SpringArm3D/Camera3D.make_current()
	spring_arm.add_excluded_object(get_rid())
	inventory.profile_requested.connect(_show_profile)


func _show_profile() -> void:
	var player_tag: String = $Label3D.text
	var online_tag := "Offline"
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		online_tag = "#%d" % multiplayer.get_unique_id()
	inventory.show_player_profile(player_tag, online_tag, speed, player_stats)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotate_y(-event.relative.x * mouse_sensitivity)
		spring_arm.rotation.x = clampf(
			spring_arm.rotation.x - event.relative.y * mouse_sensitivity,
			deg_to_rad(-70.0),
			deg_to_rad(20.0)
		)
	if event.is_action_pressed("interact_e"):
		egg_interaction_requested.emit()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_request_breeding_placement(event.position)


func _request_breeding_placement(screen_position: Vector2) -> void:
	var item_index := inventory.get_selected_item_index()
	if item_index < 0 or not inventory.get_items()[item_index] is EggItem:
		return

	var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + direction * 40.0)
	ray.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		breeding_placement_requested.emit(item_index, inventory.item_revision, hit["position"])


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		var weight := 1.0 - exp(-18.0 * delta)
		position = position.lerp(remote_position, weight)
		_turn_toward_yaw(remote_yaw, weight)
		return

	var move_input := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := camera_pivot.global_basis * Vector3(move_input.x, 0.0, move_input.y)
	_rotate_toward_movement(direction,delta)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

	if not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_speed

	move_and_slide()
	
func _rotate_toward_movement(direction: Vector3, delta: float) -> void:
	if direction.is_zero_approx():
		return;
		
	var target_yaw := atan2(-direction.x, -direction.z)
	var weight := 1.0 - exp(-10.0 * delta)
	_turn_toward_yaw(target_yaw, weight)


func _turn_toward_yaw(target_yaw: float, weight: float) -> void:
	player_mesh.global_rotation.y = lerp_angle(player_mesh.global_rotation.y, target_yaw, weight)
	carry_point.rotation.y = player_mesh.rotation.y
	
func get_faceing_way_rotation() -> float:
	return player_mesh.global_rotation.y
	


func get_egg_drop_position(floor_offset: float) -> Vector3:
	var yaw := get_faceing_way_rotation() if is_multiplayer_authority() else remote_yaw
	var forward := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var drop_point := global_position + forward * 0.8

	var ray := PhysicsRayQueryParameters3D.create(
		drop_point + Vector3.UP,
		drop_point + Vector3.DOWN * 2.0
	)
	ray.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return Vector3.INF

	var ground_position: Vector3 = hit["position"]
	return ground_position + Vector3.UP * floor_offset
	
	
	
	
	
	
	
	
	
	
