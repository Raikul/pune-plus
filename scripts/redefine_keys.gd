extends Control

var actionsToRedefine = []
@onready var keyNumber = 0
@onready var keyToPress = $PanelContainer/HBoxContainer/Key as Label
var currentPlayerId
signal recalculateLabels
const ACTION_NAMES = ["KEY_LEFT_UPPER", "KEY_RIGHT_UPPER", "KEY_PUNCHI_UPPER"] # Translation keys
func _ready():
	set_process_input(false)
	
func redefinePlayer(playerId):
	var stringId = str(playerId)
	set_process_input(true)
	currentPlayerId = playerId
	actionsToRedefine = ["Player"+stringId+"Left", "Player"+stringId+"Right", "Player"+stringId+"Up"]
	$PanelContainer/HBoxContainer/PlayerName.set_text("%s (%s)" % [tr("PLAYER_N") % playerId, tr(Global.ELEMENT_KEYS[playerId] + "_UPPER")])
	keyToPress.set_text(ACTION_NAMES[keyNumber])

## How far a stick has to be pushed to take it for a direction
const STICK_PUSH = 0.6

func _input(event):
	# The keys pressed here are for the snake: they must not also move the menu focus
	get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:
		return
	var bound = event
	if event is InputEventJoypadMotion:
		# A stick (or trigger) pushed far enough, one way: bound as that axis and direction
		if abs(event.axis_value) < STICK_PUSH:
			return
		bound = InputEventJoypadMotion.new()
		bound.device = event.device
		bound.axis = event.axis
		bound.axis_value = sign(event.axis_value)
		# Still held from the previous key: not a new one
		if _taken(bound):
			return
	elif not event.is_pressed() or event.is_echo():
		return
	InputMap.action_erase_events(actionsToRedefine[keyNumber])
	InputMap.action_add_event(actionsToRedefine[keyNumber], bound)
	keyNumber += 1
	if keyNumber == 3:
		_add_stick()
		# Kept for the next time the game opens (Global.keys_to_config)
		Global.save_settings()
		set_process_input(false)
		keyNumber = 0
		emit_signal("recalculateLabels", currentPlayerId)
		hide()
	else:
		keyToPress.set_text(ACTION_NAMES[keyNumber])

# The same stick direction is already one of this player's new keys
func _taken(motion) -> bool:
	for i in keyNumber:
		for other in InputMap.action_get_events(actionsToRedefine[i]):
			if other is InputEventJoypadMotion and other.device == motion.device and other.axis == motion.axis and other.axis_value == motion.axis_value:
				return true
	return false

# Turning with a gamepad's buttons: its left stick turns too (and the other way round)
func _add_stick():
	var left = InputMap.action_get_events(actionsToRedefine[0])
	var right = InputMap.action_get_events(actionsToRedefine[1])
	if left.is_empty() or right.is_empty():
		return
	var pad_left = left[0]
	if not (pad_left is InputEventJoypadButton or pad_left is InputEventJoypadMotion) or not (right[0] is InputEventJoypadButton or right[0] is InputEventJoypadMotion):
		return
	if pad_left is InputEventJoypadMotion:
		return # Already on a stick
	for side in [[actionsToRedefine[0], -1.0], [actionsToRedefine[1], 1.0]]:
		var stick = InputEventJoypadMotion.new()
		stick.device = pad_left.device
		stick.axis = JOY_AXIS_LEFT_X
		stick.axis_value = side[1]
		InputMap.action_add_event(side[0], stick)
