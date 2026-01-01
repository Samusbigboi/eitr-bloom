extends Area3D

# The speed of the fireball in meters per second.
@export var speed: float = 10.0
# The amount of damage the fireball will deal on impact.
@export var damage: int = 25

var velocity: Vector3 = Vector3.ZERO

@onready var lifetime_timer: Timer = $Timer

func _ready() -> void:
	# The timer will automatically free the fireball after 5 seconds
	# to prevent it from flying forever if it doesn't hit anything.
	lifetime_timer.wait_time = 5.0
	lifetime_timer.one_shot = true
	lifetime_timer.timeout.connect(queue_free)
	lifetime_timer.start()

func _physics_process(delta: float) -> void:
	# Move the fireball forward based on its velocity.
	global_position += velocity * delta

func _on_body_entered(body: Node3D) -> void:
	# Check if the body we hit is an enemy and has a 'take_damage' function.
	if body.is_in_group("enemy") and body.has_method("_state_hurt"):
		body.take_damage(damage)
		queue_free() # Destroy the fireball on impact.
	
	# Check if the body we hit is part of the environment.
	if body.is_in_group("environment"):
		queue_free() # Destroy the fireball on impact.
