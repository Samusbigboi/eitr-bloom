extends CanvasLayer

@onready var player: CharacterBody3D = $".."

@onready var hp: Label = $Control/HP
@onready var mp: Label = $Control/MP
@onready var pStamina: TextureProgressBar = $Control/staminaBar
@onready var mStamina: TextureProgressBar = $Control/manaBar

# physical stamina
var can_regen1 = false
# mana stamina
var can_regen2 = false
var time_to_wait = 1.5
var s_timer = 0
# physical
var can_start_stimer1 = true
# mana
var can_start_stimer2 = true

func _ready():
	#pStamina.value = player.pStamina
	#mStamina.value = player.mStamina
	pass

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	hp.text = "H P  " + str(player.current_hp)
	mp.text = "M P  " + str(player.current_mp)
	pStamina.value = player.pStamina
	mStamina.value = player.mStamina
	
	# PHYSICAL STAMINA
	if can_regen1 == false && pStamina.value != 100 or pStamina.value == 0:
		can_start_stimer1 = true
		if can_start_stimer1:
			s_timer += delta
			if s_timer >= time_to_wait:
				can_regen1 = true
				can_start_stimer1 = false
				s_timer = 0
	if pStamina.value == 100:
		can_regen1 = false
	if can_regen1 == true:
		player.pStamina += 1.0
		can_start_stimer1 = false
		s_timer = 0
	# MANA STAMINA
	if can_regen2 == false && mStamina.value != 100 or mStamina.value == 0:
		can_start_stimer2 = true
		if can_start_stimer2:
			s_timer += delta
			if s_timer >= time_to_wait:
				can_regen2 = true
				can_start_stimer2 = false
				s_timer = 0
	if mStamina.value == 100:
		can_regen2 = false
	if can_regen2 == true:
		player.mStamina += 2.0
		can_start_stimer2 = false
		s_timer = 0
