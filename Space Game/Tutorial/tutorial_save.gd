## Autoload "TutorialSave": remembers between sessions whether the crew has finished the tutorial, and whether
## they want to skip it. Once the tutorial has been finished, it adds a "Skip tutorial" toggle to the
## Framework's player select screen when that screen appears, so the Framework files stay untouched.
extends Node

## Where the tutorial state is saved.
const SAVE_PATH: String = "user://tutorial.cfg"
const SECTION: String = "tutorial"
const SKIP_TOGGLE_SCENE: PackedScene = preload("res://Space Game/Tutorial/UI/skip_tutorial_toggle.tscn")
## Path from the player select screen to the full-screen control its buttons live in.
const PLAYER_SELECT_LAYOUT_PATH: NodePath = ^"CanvasLayer/Control"

## Emitted when skip_requested changes.
signal skip_changed(skip: bool)

## True once the crew has patched the blowout breach at the end of a tutorial.
var completed: bool = false
## True while the "Skip tutorial" toggle is on. Only matters once completed is true.
var skip_requested: bool = false

func _ready() -> void:
	_load()
	get_tree().node_added.connect(_on_node_added)

## True if the next run should play the tutorial: always before the first completion, and afterwards unless skipped.
func should_run_tutorial() -> bool:
	return not completed or not skip_requested

## Saves that the tutorial has been finished.
func mark_completed() -> void:
	if completed:
		return
	completed = true
	_save()

func set_skip_requested(skip: bool) -> void:
	if skip == skip_requested:
		return
	skip_requested = skip
	_save()
	skip_changed.emit(skip)

func _load() -> void:
	var config: ConfigFile = ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	completed = bool(config.get_value(SECTION, "completed", false))
	skip_requested = bool(config.get_value(SECTION, "skip_requested", false))

func _save() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value(SECTION, "completed", completed)
	config.set_value(SECTION, "skip_requested", skip_requested)
	var error: Error = config.save(SAVE_PATH)
	if error != OK:
		push_warning("TutorialSave could not save to %s (error %d)." % [SAVE_PATH, error])

func _on_node_added(node: Node) -> void:
	if node is PlayerSelectScreen:
		node.ready.connect(_add_skip_toggle.bind(node), CONNECT_ONE_SHOT)

func _add_skip_toggle(screen: Node) -> void:
	if not completed or not is_instance_valid(screen):
		return
	var layout: Control = screen.get_node_or_null(PLAYER_SELECT_LAYOUT_PATH) as Control
	if layout == null:
		push_warning("TutorialSave could not find the player select layout to add the skip toggle to.")
		return
	layout.add_child(SKIP_TOGGLE_SCENE.instantiate())
