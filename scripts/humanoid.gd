extends CharacterBody3D

@export var WalkSpeed: float = 1.0 # Slightly faster walk, but only after turning
@export var AttackReach: float = 2.0 # Increased range
@export var AgroRange: float = 8.0 # Increased range
@export var RotationSpeed: float = 1.5 # Slower, deliberate turning
@export var FieldOfView: float = 90.0 # Narrower FOV

@export var max_hp: int = 100
var current_hp: int

@onready var navAgent: NavigationAgent3D = $NavigationAgent3D
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var player: CharacterBody3D = null

enum State { IDLE, WANDERING, CHASING, ATTACKING, HURT, DEATH }
var state: State = State.IDLE

# State Timers
var idle_wait_time: float = 2.0
var idle_timer_count: float = 0.0
var lost_player_timer: float = 0.0
const TIME_TO_LOSE_PLAYER: float = 5.0

var last_known_player_position: Vector3 = Vector3.ZERO

func _ready() -> void:
	player = get_tree().get_nodes_in_group("player")[0]
	current_hp = max_hp
	
	navAgent.set_avoidance_enabled(true)
	navAgent.set_neighbor_distance(5.0)
	navAgent.path_desired_distance = 1.0 # Stop closer to nodes
	navAgent.target_desired_distance = 1.5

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

# --- Public Methods ---

func take_damage(amount: int):
	if state == State.DEATH:
		return
		
	current_hp -= amount
	if current_hp <= 0:
		_enter_state(State.DEATH)
	else:
		_enter_state(State.HURT)

# --- State Logic ---

func _state_idle(delta: float):
	velocity.x = move_toward(velocity.x, 0, delta)
	velocity.z = move_toward(velocity.z, 0, delta)
	
	if not animation_player.is_playing() or animation_player.current_animation != "idle":
		animation_player.play("idle")
	
	idle_timer_count += delta
	if idle_timer_count >= idle_wait_time:
		_enter_state(State.WANDERING)
		return

	# Check for player - Vision check
	if global_position.distance_to(player.global_position) <= AgroRange:
		if can_see_player(false):
			_enter_state(State.CHASING)

func _state_wandering(delta: float):
	# Check for player - Vision check
	if global_position.distance_to(player.global_position) <= AgroRange:
		if can_see_player(false):
			_enter_state(State.CHASING)
			return
		
	if navAgent.is_navigation_finished():
		_enter_state(State.IDLE)
		return

	var target_pos = navAgent.get_next_path_position()
	_move_kf_style(target_pos, delta)

func _state_chasing(delta: float):
	var distance_to_player = global_position.distance_to(player.global_position)
	var is_visible = can_see_player(false) # Track player 360 degrees once chasing
	
	if distance_to_player <= AgroRange and is_visible:
		last_known_player_position = player.global_position
		lost_player_timer = 0.0
	else:
		lost_player_timer += delta

	if lost_player_timer >= TIME_TO_LOSE_PLAYER:
		_enter_state(State.IDLE)
		return

	# Attack if close and strictly facing
	if distance_to_player <= AttackReach:
		# Strict facing check for attack initiation - Using 2D (XZ) to ignore height diffs
		var dir_to_player_3d = global_position.direction_to(player.global_position)
		var dir_to_player_2d = Vector3(dir_to_player_3d.x, 0, dir_to_player_3d.z).normalized()
		var forward_2d = -global_transform.basis.z
		forward_2d = Vector3(forward_2d.x, 0, forward_2d.z).normalized()
		
		# Relaxed angle: 0.9 is approx 25 degrees. 0.98 was too strict (~11 deg).
		if forward_2d.dot(dir_to_player_2d) > 0.92: 
			_enter_state(State.ATTACKING)
			return
		else:
			# If close but not facing, we need to turn in place
			_rotate_towards(dir_to_player_3d, delta)
			velocity = Vector3.ZERO
			if animation_player.current_animation != "walk":
				animation_player.play("walk")
			return

	navAgent.target_position = last_known_player_position
	# Check if next point is reachable / not blocked by wall? 
	# NavAgent handles pathing, but for "walking through walls" ensuring we rely on physics sliding.
	var next_pos = navAgent.get_next_path_position()
	_move_kf_style(next_pos, delta)


func _state_attacking(delta: float):
	velocity = Vector3.ZERO
	
	# If animation finished, decide next state
	if not animation_player.is_playing():
		_enter_state(State.CHASING)
		return

func _state_hurt(delta: float):
	velocity = Vector3.ZERO
	# Wait for animation to finish
	if not animation_player.is_playing():
		_enter_state(State.CHASING)


func _state_death(delta: float):
	velocity = Vector3.ZERO
	if not animation_player.is_playing():
		set_physics_process(false)
		collision_layer = 0
		collision_mask = 0

# --- Helper Functions ---

func _enter_state(new_state: State):
	state = new_state
	match new_state:
		State.IDLE:
			idle_timer_count = 0.0
			velocity = Vector3.ZERO
			navAgent.set_velocity(Vector3.ZERO)
			animation_player.play("idle")
		State.WANDERING:
			var target = _get_random_point_in_radius(4.0, 10.0)
			navAgent.target_position = target
			animation_player.play("idle") # Will switch to walk when moving
		State.CHASING:
			lost_player_timer = 0.0
		State.ATTACKING:
			velocity = Vector3.ZERO
			navAgent.set_velocity(Vector3.ZERO)
			animation_player.play("attack1")
		State.HURT:
			velocity = Vector3.ZERO
			navAgent.set_velocity(Vector3.ZERO)
			animation_player.stop() # Ensure we reset if needed
			animation_player.play("hurt")
		State.DEATH:
			velocity = Vector3.ZERO
			navAgent.set_velocity(Vector3.ZERO)
			animation_player.play("death")


func _move_kf_style(target_pos: Vector3, delta: float):
	var dir_to_target = global_position.direction_to(target_pos)
	
	if _rotate_towards(dir_to_target, delta):
		# Face check passed.
		# Check for walls in front before moving (Simple Avoidance)
		var space_state = get_world_3d().direct_space_state
		# Raycast 1.0 meter forward
		var forward = -global_transform.basis.z
		var query = PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, 0.5, 0) + forward * 1.5, 1, [self])
		var result = space_state.intersect_ray(query)
		
		# Ignore player in wall check (don't stop if we hit player, let attack logic handle it)
		if result.is_empty() or result.collider == player:
			# Clear path, move
			velocity = -global_transform.basis.z * WalkSpeed
			animation_player.play("walk")
		else:
			# Wall detected! Stop or Slide? 
			# For King's Field "clunky" feel, stopping or sliding along the wall manualy is better.
			# But effectively, if we stop, we might get stuck.
			# Let's try to just not apply forward velocity if blocked, allowing rotation to fix it next frame.
			velocity = Vector3.ZERO
			animation_player.play("idle")
			
	else:
		# Turning in place
		velocity = Vector3.ZERO
		animation_player.play("walk")


func _rotate_towards(direction: Vector3, delta: float) -> bool:
	var flat_dir = Vector3(direction.x, 0, direction.z).normalized()
	if flat_dir.is_zero_approx():
		return true

	var forward = -global_transform.basis.z
	var angle = forward.angle_to(flat_dir)
	
	# Rotate
	var target_basis = Basis.looking_at(flat_dir)
	transform.basis = transform.basis.slerp(target_basis, RotationSpeed * delta)
	
	# Check if we are facing 'enough'
	return angle < deg_to_rad(5.0)


func can_see_player(check_fov: bool = true) -> bool:
	var space_state = get_world_3d().direct_space_state
	var dir_to_player = global_position.direction_to(player.global_position)
	var dist_to_player = global_position.distance_to(player.global_position)
	
	# Proximity Sensing: If very close, we detect them regardless of FOV (hearing/sensing)
	if dist_to_player < 2.5: # 2.5 meters proximity sense
		check_fov = false
	
	if dir_to_player.is_zero_approx():
		return true

	if check_fov:
		var forward = -global_transform.basis.z
		var angle = rad_to_deg(forward.angle_to(dir_to_player))
		if angle > FieldOfView / 2.0:
			return false
		
	var query = PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), player.global_position + Vector3(0, 1.0, 0), 1, [self])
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
		# Check angle again to be fair
		var dir = global_position.direction_to(player.global_position)
		var fwd = -global_transform.basis.z
		if fwd.dot(dir) > 0.5:
			player.take_damage(25)

func _on_navigation_agent_3d_target_reached() -> void:
	if state == State.WANDERING:
		_enter_state(State.IDLE)
