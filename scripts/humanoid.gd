extends CharacterBody3D

@export var WalkSpeed: float = 0.3
@export var AttackReach: float = 2.5
@export var AgroRange: float = 5.0
@export var RotationSpeed: float = 2.0 # Increased for more responsive turning
@export var FieldOfView: float = 120.0 # Degrees for enemy's vision

@onready var navAgent: NavigationAgent3D = $NavigationAgent3D
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var player: CharacterBody3D = null

enum State { IDLE, WANDERING, CHASING, ATTACKING, HURT, DEATH }
var state: State = State.IDLE

# State Timers
var idle_wait_time: float = 5.0
var idle_timer_count: float = 0.0
var lost_player_timer: float = 0.0
const TIME_TO_LOSE_PLAYER: float = 3.0

var last_known_player_position: Vector3 = Vector3.ZERO

func _ready() -> void:
	player = get_tree().get_nodes_in_group("player")[0]
	navAgent.set_avoidance_enabled(true)
	navAgent.set_neighbor_distance(5.0)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += get_gravity().y * delta

	match state:
		State.IDLE:
			_state_idle(delta)
		State.WANDERING:
			_state_wandering(delta)
		State.CHASING:
			_state_chasing(delta)
		State.ATTACKING:
			_state_attacking(delta)
		State.HURT:
			_state_hurt(delta)
		State.DEATH:
			_state_death(delta)
			
	move_and_slide()

# --- State Logic ---

func _state_idle(delta: float):
	velocity = Vector3.ZERO
	if not animation_player.is_playing() or animation_player.current_animation != "idle":
		animation_player.play("idle")
	
	idle_timer_count += delta
	if idle_timer_count >= idle_wait_time:
		_enter_state(State.WANDERING)
		return

	# Check for player in 360 degrees (line-of-sight only)
	if global_position.distance_to(player.global_position) <= AgroRange:
		if can_see_player(false):
			_enter_state(State.CHASING)

func _state_wandering(delta: float):
	# Check for player in 360 degrees (line-of-sight only)
	if global_position.distance_to(player.global_position) <= AgroRange:
		if can_see_player(false):
			_enter_state(State.CHASING)
			return
		
	if navAgent.is_navigation_finished():
		_enter_state(State.IDLE)
		return

	var target_pos = navAgent.get_next_path_position()
	var direction = global_position.direction_to(target_pos)

	if _rotate_towards(direction, delta):
		animation_player.play("walk")
		var desired_velocity = direction * WalkSpeed
		navAgent.set_velocity(desired_velocity)
		velocity = navAgent.get_velocity()
	else:
		animation_player.play("idle")
		velocity = Vector3.ZERO

func _state_chasing(delta: float):
	var distance_to_player = global_position.distance_to(player.global_position)
	
	# Perception is 360 degrees, but requires line-of-sight and being within AgroRange
	var is_player_perceived = distance_to_player <= AgroRange and can_see_player(false)

	if is_player_perceived:
		last_known_player_position = player.global_position
		lost_player_timer = 0.0
	else:
		lost_player_timer += delta

	if lost_player_timer >= TIME_TO_LOSE_PLAYER:
		_enter_state(State.IDLE)
		return

	# To attack, we must be close AND have them in our sights (FOV check enabled).
	if distance_to_player <= AttackReach and can_see_player(true):
		_enter_state(State.ATTACKING)
		return

	navAgent.target_position = last_known_player_position
	var direction_to_target = global_position.direction_to(last_known_player_position)

	if _rotate_towards(direction_to_target, delta):
		animation_player.play("walk")
		var next_nav_point = navAgent.get_next_path_position()
		var desired_velocity = global_position.direction_to(next_nav_point) * WalkSpeed
		navAgent.set_velocity(desired_velocity)
		velocity = navAgent.get_velocity()
	else:
		animation_player.play("idle")
		velocity = Vector3.ZERO


func _state_attacking(delta: float):
	velocity = Vector3.ZERO
	var distance_to_player = global_position.distance_to(player.global_position)

	# Exit condition: If player is out of range AND we are not in the middle of an attack, go back to chasing.
	if distance_to_player > AttackReach:
		if not (animation_player.is_playing() and animation_player.current_animation == "attack1"):
			_enter_state(State.CHASING)
			return

	# If an attack is already happening, do nothing else (this locks rotation and logic).
	if animation_player.is_playing() and animation_player.current_animation == "attack1":
		return

	# If we are here, no attack is playing. We should prepare for one.
	# First, rotate towards the player.
	var direction_to_player = global_position.direction_to(player.global_position)
	if _rotate_towards(direction_to_player, delta):
		# Once facing the player, start the attack.
		animation_player.play("attack1")


func _state_hurt(delta: float):
	velocity = Vector3.ZERO
	animation_player.play("hurt")
	await animation_player.animation_finished
	_enter_state(State.IDLE)

func _state_death(delta: float):
	velocity = Vector3.ZERO
	animation_player.play("die")
	await animation_player.animation_finished
	queue_free()

# --- Helper Functions ---

func _enter_state(new_state: State):
	state = new_state
	match new_state:
		State.IDLE:
			idle_timer_count = 0.0
			velocity = Vector3.ZERO
			navAgent.set_velocity(Vector3.ZERO)
		State.WANDERING:
			var target = _get_random_point_in_radius(3.0, 8.0)
			navAgent.target_position = target
		State.CHASING:
			lost_player_timer = 0.0
		State.ATTACKING:
			velocity = Vector3.ZERO
			navAgent.set_velocity(Vector3.ZERO)
		State.HURT:
			pass
		State.DEATH:
			set_physics_process(false)


func _rotate_towards(direction: Vector3, delta: float) -> bool:
	var flat_direction = Vector3(direction.x, 0, direction.z).normalized()
	if flat_direction.is_zero_approx():
		return true

	var target_basis = Basis.looking_at(flat_direction)
	var new_basis = transform.basis.slerp(target_basis, RotationSpeed * delta)
	transform.basis = new_basis

	var new_forward = -new_basis.z
	var dot_product = new_forward.dot(flat_direction)
	
	# Widen the angle to about 18 degrees to prevent choppy stops
	return dot_product > 0.95


func can_see_player(check_fov: bool = true) -> bool:
	var space_state = get_world_3d().direct_space_state
	var direction_to_player = (player.global_position - global_position).normalized()
	
	if direction_to_player.is_zero_approx():
		return true

	if check_fov:
		var forward_vector = -transform.basis.z
		var angle_to_player = rad_to_deg(forward_vector.angle_to(direction_to_player))
		if abs(angle_to_player) > FieldOfView / 2:
			return false
		
	var query = PhysicsRayQueryParameters3D.create(global_position, player.global_position, 1, [self])
	var result = space_state.intersect_ray(query)
	
	return result.is_empty() or result.collider == player


func _get_random_point_in_radius(min_radius: float, max_radius: float) -> Vector3:
	var rand_dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var rand_dist = randf_range(min_radius, max_radius)
	var point = global_position + rand_dir * rand_dist
	
	var nav_map = navAgent.get_navigation_map()
	return NavigationServer3D.map_get_closest_point(nav_map, point)

func deal_damage_to_player():
	if global_position.distance_to(player.global_position) <= AttackReach + 0.5:
		player.take_damage(25)

# --- Signal Connections ---

func _on_navigation_agent_3d_target_reached() -> void:
	if state == State.WANDERING:
		_enter_state(State.IDLE)
