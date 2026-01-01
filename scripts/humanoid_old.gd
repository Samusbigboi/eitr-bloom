extends CharacterBody3D


const SPEED = 1

enum State { idle, waiting_to_move, move, hurt, attack}
var state : State = State.idle

var idle_wait_time: float = 3
var idle_timer_count: float = 0

@onready var navAgent: NavigationAgent3D = $NavigationAgent3D
@onready var animPlayer: AnimationPlayer = $AnimationPlayer



# statemachine, nothing fancy here
func _physics_process(delta: float) -> void:
	
	velocity += get_gravity() * delta
	
	match state:
		State.idle:
			_on_idle()
		State.waiting_to_move:
			_on_waiting_to_move(delta)
		State.move:
			_on_move()

	move_and_slide()


# the actual states
func _on_idle():
	animPlayer.play("idle")
	velocity = Vector3.ZERO
	idle_timer_count = idle_wait_time
	state = State.waiting_to_move

func _on_waiting_to_move(delta):
	animPlayer.play("idle")
	idle_timer_count -= delta
	if idle_timer_count <= 0.0:
		var targetLoc = get_new_target_location()
		var nav_map = navAgent.get_navigation_map()
		var safe_target = NavigationServer3D.map_get_closest_point(nav_map, targetLoc)
		navAgent.target_position = safe_target
		state = State.move

func _on_move():
	animPlayer.play("walk")
	var current_position = global_transform.origin
	var next_position = navAgent.get_next_path_position()
	var direction = (next_position - current_position).normalized()
	var new_velocity = direction * SPEED
	navAgent.velocity = new_velocity



# support functions for the actual states
func get_new_target_location():
	var offset_x = randf_range(0.5, 2.0) * (-1 if randf() < 0.5 else 1)
	var offset_z = randf_range(0.5, 2.0) * (-1 if randf() < 0.5 else 1)
	return global_transform.origin + Vector3(offset_x, 0, offset_z)

func _on_navigation_agent_3d_target_reached() -> void:
	state = State.idle

func _on_navigation_agent_3d_velocity_computed(safe_velocity: Vector3) -> void:
	if is_on_floor():
		velocity = velocity.move_toward(safe_velocity, 0.25)
