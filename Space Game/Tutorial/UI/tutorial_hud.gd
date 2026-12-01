## One player's tutorial overlay: the PA banner across the top, the current step's task list, and an arrow in the
## tutorial color toward the station the crew is being called to. Edge of the screen when the station is off screen,
## hovering over it when on screen, like the guide arrow.
## The tutorial makes one per player. It draws on the window itself, over that player's splitscreen view and clipped
## to it, on a high layer, so its text sits on top of the game and every other HUD.
class_name TutorialHud extends CanvasLayer

## Scene instanced for the arrow. Its root must have the AlertArrow script.
@export var arrow_scene: PackedScene
## Scene instanced for each crew member's speech bubble. Its root must have the SpeechBubble script.
@export var bubble_scene: PackedScene
## Color of the tutorial arrow and its label.
@export var arrow_color: Color = Color(0.35, 1.0, 0.55)
## Distance from the screen edge to the arrow, in pixels.
@export var arrow_edge_margin: float = 56.0
## A target counts as on screen once it is this many pixels inside the screen edge.
@export var on_screen_margin: float = 24.0
## How far above an on-screen target the arrow hovers, in pixels on screen.
@export var hover_height: float = 80.0
## How far the hovering arrow bobs up and down, in pixels.
@export var bob_distance: float = 8.0
## How fast the hovering arrow bobs, in radians per second.
@export var bob_speed: float = 5.0
## Widest the PA banner gets, as a fraction of the screen width.
@export_range(0.3, 1.0) var banner_width_fraction: float = 0.8
## Gap between the top of the screen and the PA banner, in pixels.
@export var banner_top_margin: float = 12.0
## Color of a finished task on the list.
@export var task_done_color: Color = Color(0.35, 1.0, 0.55)
## Color of an unfinished task on the list.
@export var task_todo_color: Color = Color(0.9, 0.9, 0.9)
## Text in front of finished and unfinished tasks.
@export var task_done_mark: String = "[x] "
@export var task_todo_mark: String = "[ ] "

@onready var _root: Control = $Root
@onready var _arrow_layer: Node2D = $Root/Arrows
@onready var _bubble_layer: Node2D = $Root/Bubbles
@onready var _banner: PanelContainer = $Root/Banner
@onready var _speaker_label: Label = $Root/Banner/Content/SpeakerLabel
@onready var _banner_label: Label = $Root/Banner/Content/TextLabel
@onready var _tasks: PanelContainer = $Root/Tasks
@onready var _tasks_title: Label = $Root/Tasks/Content/TitleLabel
@onready var _task_list: VBoxContainer = $Root/Tasks/Content/List

var _player: Player = null
var _player_viewport: Viewport = null
## The splitscreen view showing _player_viewport, or null when the game is drawn straight to the window.
var _view_container: SubViewportContainer = null
var _arrow: AlertArrow = null
var _hud_scale: float = 1.0
var _time: float = 0.0
var _has_target: bool = false
var _target_position: Vector2 = Vector2.ZERO
var _target_text: String = ""
var _bubbles: Dictionary[Node2D, SpeechBubble] = {}

func _ready() -> void:
	_banner.visible = false
	_tasks.visible = false

## Connects the HUD to its player. player_viewport is the splitscreen viewport showing that player's camera.
## Call after adding the HUD to the tree.
func setup(player: Player, player_viewport: Viewport, hud_scale: float = 1.0) -> void:
	_player = player
	_player_viewport = player_viewport
	_view_container = player_viewport.get_parent() as SubViewportContainer
	# the window's own layers (level timer, minimap) cover every splitscreen view, so draw on the window too
	custom_viewport = get_tree().root
	_hud_scale = maxf(hud_scale, 0.1)
	scale = Vector2.ONE * _hud_scale
	_arrow = arrow_scene.instantiate() as AlertArrow
	_arrow_layer.add_child(_arrow)
	_arrow.visible = false

## Shows a PA line on the banner.
func show_pa(speaker: String, text: String) -> void:
	_speaker_label.text = speaker
	_banner_label.text = text
	_banner.visible = true

func hide_pa() -> void:
	_banner.visible = false

func is_pa_visible() -> bool:
	return _banner.visible

## Shows a speech bubble over speaker with speaker_title and text. name_tint colors the name.
func show_bubble(speaker: Node2D, speaker_title: String, text: String, name_tint: Color) -> void:
	var bubble: SpeechBubble = _bubbles.get(speaker)
	if bubble == null:
		bubble = bubble_scene.instantiate() as SpeechBubble
		_bubble_layer.add_child(bubble)
		bubble.follow(speaker, self)
		_bubbles[speaker] = bubble
	bubble.show_line(speaker_title, text, name_tint)

## Size of this player's view in HUD pixels.
func get_hud_size() -> Vector2:
	return _get_view_rect().size / _hud_scale

## Where world_position shows up in this HUD, in HUD pixels from the top left of the player's view.
func world_to_hud(world_position: Vector2) -> Vector2:
	var view_size: Vector2 = _player_viewport.get_visible_rect().size
	var stretch: Vector2 = _get_view_rect().size / view_size if view_size.x > 0.0 and view_size.y > 0.0 else Vector2.ONE
	return (_player_viewport.get_canvas_transform() * world_position) * stretch / _hud_scale

## This player's view on the window, in window pixels.
func _get_view_rect() -> Rect2:
	if is_instance_valid(_view_container):
		return _view_container.get_global_rect()
	return Rect2(Vector2.ZERO, _player_viewport.get_visible_rect().size)

func hide_bubble(speaker: Node2D) -> void:
	var bubble: SpeechBubble = _bubbles.get(speaker)
	if bubble != null:
		bubble.hide_line()

## Points the tutorial arrow at world_position, labeled text.
func set_target(world_position: Vector2, text: String) -> void:
	_has_target = true
	_target_position = world_position
	_target_text = text

func clear_target() -> void:
	_has_target = false
	if _arrow != null:
		_arrow.visible = false

## Shows the task list under title. done has one entry per task.
func show_tasks(title: String, tasks: Array[String], done: Array[bool]) -> void:
	_tasks_title.text = title
	var labels: Array[Node] = _task_list.get_children()
	for i: int in maxi(labels.size(), tasks.size()):
		if i >= tasks.size():
			labels[i].queue_free()
			continue
		var label: Label = labels[i] as Label if i < labels.size() else null
		if label == null:
			label = Label.new()
			label.add_theme_font_size_override("font_size", 16)
			_task_list.add_child(label)
		var finished: bool = i < done.size() and done[i]
		label.text = (task_done_mark if finished else task_todo_mark) + tasks[i]
		label.modulate = task_done_color if finished else task_todo_color
	_tasks.visible = true

func hide_tasks() -> void:
	_tasks.visible = false

func _process(delta: float) -> void:
	if _player_viewport == null or _arrow == null:
		return
	_time += delta
	_remove_lost_bubbles()
	offset = _get_view_rect().position
	var screen_size: Vector2 = get_hud_size()
	_root.size = screen_size
	_layout_banner(screen_size)
	if _has_target:
		_point_at(screen_size)
	else:
		_arrow.visible = false

## Removes bubbles whose crew member has left the game.
func _remove_lost_bubbles() -> void:
	for speaker: Variant in _bubbles.keys():
		var bubble: SpeechBubble = _bubbles[speaker]
		if not bubble.has_speaker():
			bubble.queue_free()
			_bubbles.erase(speaker)

## Centers the banner at the top, and puts the task list on the left just under it.
func _layout_banner(screen_size: Vector2) -> void:
	var tasks_top: float = banner_top_margin
	if _banner.visible:
		var width: float = screen_size.x * banner_width_fraction
		_banner_label.custom_minimum_size.x = width - 32.0
		_banner.reset_size()
		_banner.position = Vector2((screen_size.x - _banner.size.x) * 0.5, banner_top_margin)
		tasks_top = _banner.position.y + _banner.size.y + banner_top_margin
	_tasks.reset_size()
	_tasks.position = Vector2(banner_top_margin, tasks_top)

func _point_at(screen_size: Vector2) -> void:
	var screen_position: Vector2 = world_to_hud(_target_position)
	var screen_rect: Rect2 = Rect2(Vector2.ZERO, screen_size)
	if screen_rect.grow(-on_screen_margin).has_point(screen_position):
		var bob: float = sin(_time * bob_speed) * bob_distance
		_arrow.position = screen_position + Vector2(0.0, -hover_height + bob)
		_arrow.show_alert(PI * 0.5, arrow_color, _target_text)
		return
	var arrow_rect: Rect2 = screen_rect.grow(-arrow_edge_margin)
	if arrow_rect.get_center().is_equal_approx(screen_position):
		_arrow.visible = false
		return
	_arrow.position = AlertArrow.get_edge_position(arrow_rect, screen_position)
	_arrow.show_alert(arrow_rect.get_center().angle_to_point(screen_position), arrow_color, _target_text, true)
