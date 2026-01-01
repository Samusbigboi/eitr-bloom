extends CharacterBody3D

# --- Movement parameters ---
@export var forward_speed: float = 2.0
@export var strafe_speed: float = 1.0   # Slower than forward
@export var acceleration: float = 9.0   # Ease in/out
@export var look_sensitivity: float = 40.0 # Degrees per second
@export var max_pitch: float = 30.0     # Limited looking up/down

# Stats
@export var max_hp = 100
@export var current_hp = max_hp
@export var max_mp = 50
@export var current_mp = max_mp
@export var dmg = 25
@export var magic_dmg = 50
@export var pStamina = 100
@export var mStamina = 100

# --- Spell Casting ---
@export var fireball_scene: PackedScene

# --- State ---
var yaw: float = 0.0
var pitch: float = 0.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var spell_spawn_point: Marker3D = $Head/SpellSpawn

# head bob
const bob_freq = 2.0
const bob_amp = 0.05
var t_bob = 0.0

func _process(delta: float) -> void:
	# Camera turning
	var turn_input = 0.0
	var pitch_input = 0.0
	
	if Input.is_action_just_pressed("attack"):
		pStamina -= 25
	if Input.is_action_just_pressed("cast_spell"):
		_cast_fireball()
	
	if Input.is_action_pressed("turn_right"):
		turn_input += 1
	if Input.is_action_pressed("turn_left"):
		turn_input -= 1
	if Input.is_action_pressed("look_up"):
		pitch_input += 1
	if Input.is_action_pressed("look_down"):
		pitch_input -= 1

	# Apply yaw (body rotation) & pitch (head tilt)
	yaw -= turn_input * look_sensitivity * delta
	pitch = clamp(pitch - pitch_input * look_sensitivity * delta, -max_pitch, max_pitch)

	rotation_degrees.y = yaw
	head.rotation_degrees.x = pitch


func _physics_process(delta: float) -> void:
	# interaction
	if %SeeCast.is_colliding():
		var target = %SeeCast.get_collider()
		if target != null and target.has_method("interact"):
			if Input.is_action_just_pressed("interact"):
				target.interact()
	if %SeeCast2.is_colliding():
		var target = %SeeCast2.get_collider()
		if target != null and target.has_method("interact"):
			if Input.is_action_just_pressed("interact"):
				target.interact()
	
	
	# Basic movement (tank-style)
	var input_vec = Input.get_vector("strafe_left", "strafe_right", "move_forward", "move_backward")

	# Scale forward vs strafe speeds
	var local_dir = Vector3(input_vec.x * strafe_speed, 0, input_vec.y * forward_speed)
	var target_vel = (transform.basis * local_dir).normalized() * forward_speed

	# Smooth acceleration / deceleration
	velocity.x = move_toward(velocity.x, target_vel.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, acceleration * delta)

	# Gravity if needed (can disable for flat maps)
	if not is_on_floor():
		velocity += get_gravity() * delta
		
	# head bob
	t_bob += delta * velocity.length() * float(is_on_floor())
	camera.transform.origin = _headbob(t_bob)

	move_and_slide()

func _headbob(time) -> Vector3:
	var pos = Vector3.ZERO
	pos.y = sin(time * bob_freq) * bob_amp
	#pos.x = cos(time * bob_freq / 2) * bob_amp
	return pos

# --- SPELLS ---
func _cast_fireball():
	# Check for mana and stamina conditions
	if current_mp < 15 or mStamina < 100:
		return # Not enough resources, do nothing.
		
	# Check if the scene is loaded
	if not fireball_scene:
		print_debug("Fireball scene not set on player script.")
		return

	# Consume resources
	mStamina -= 100
	current_mp -= 15

	# Instantiate the fireball
	var fireball = fireball_scene.instantiate()
	
	# Set its starting position and orientation
	fireball.global_transform = spell_spawn_point.global_transform
	
	# Set its velocity direction
	# The forward direction of the camera is its basis's -Z vector
	fireball.velocity = -camera.global_transform.basis.z * fireball.speed
	
	# Add the fireball to the main scene tree
	get_tree().root.add_child(fireball)
