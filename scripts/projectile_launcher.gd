extends Node3D

const FIREBALL = preload("uid://b6hnqr7gd3rqu")
const PLAYER = preload("uid://cg4lgptdth5be")
@onready var player: CharacterBody3D = $"../../.."


func _physics_process(delta: float) -> void:
	if player.mStamina == 100 && player.current_mp >= 15:
		if Input.is_action_just_pressed("cast_spell"):
			var attack = FIREBALL.instantiate()
			add_child(attack)
			attack.global_transform = global_transform
