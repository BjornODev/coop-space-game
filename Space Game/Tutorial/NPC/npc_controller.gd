## A virtual controller for one crew member. It makes its own input actions and holds a PlayerInput that names them,
## so stations read a crew member's stick and buttons exactly like a player's. Buttons are pressed with
## Input.action_press(), which also makes Input.is_action_just_pressed() work for them.
class_name NpcController extends RefCounted

## The actions this controller presses, in the same format CoopInput gives players.
var input: PlayerInput = null

var _actions: Array[String] = []

## Makes the actions for a controller named id. Ids must be unique among crew members.
func _init(id: String) -> void:
	input = PlayerInput.new()
	input.UP = _make_action(id, "up")
	input.DOWN = _make_action(id, "down")
	input.LEFT = _make_action(id, "left")
	input.RIGHT = _make_action(id, "right")
	input.A = _make_action(id, "a")
	input.B = _make_action(id, "b")
	input.X = _make_action(id, "x")
	input.Y = _make_action(id, "y")
	input.START = _make_action(id, "start")
	input.SELECT = _make_action(id, "select")

## Holds the stick at stick. Each axis goes from -1 to 1.
func set_stick(stick: Vector2) -> void:
	_set_axis(input.LEFT, input.RIGHT, stick.x)
	_set_axis(input.UP, input.DOWN, stick.y)

func press(action: String) -> void:
	if not Input.is_action_pressed(action):
		Input.action_press(action)

func release(action: String) -> void:
	if Input.is_action_pressed(action):
		Input.action_release(action)

func is_pressed(action: String) -> bool:
	return Input.is_action_pressed(action)

## Lets go of every button and centers the stick.
func release_all() -> void:
	for action: String in _actions:
		release(action)

## Lets go of everything and frees the PlayerInput. Call when the crew member leaves the game.
func dispose() -> void:
	release_all()
	if is_instance_valid(input):
		input.free()
	input = null

func _set_axis(negative: String, positive: String, value: float) -> void:
	value = clampf(value, -1.0, 1.0)
	if value < 0.0:
		Input.action_press(negative, -value)
		release(positive)
	elif value > 0.0:
		Input.action_press(positive, value)
		release(negative)
	else:
		release(negative)
		release(positive)

func _make_action(id: String, button: String) -> String:
	var action: String = "tutorial_crew_%s_%s" % [id, button]
	if not InputMap.has_action(action):
		# no deadzone, so small stick values still count
		InputMap.add_action(action, 0.0)
	_actions.append(action)
	return action
