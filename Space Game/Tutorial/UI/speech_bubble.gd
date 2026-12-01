## A speech bubble above a crew member, showing their role and name and one line of dialogue.
## It lives in a player's TutorialHud, so it draws on top of the game and every other HUD, and follows the crew
## member's spot on that player's screen.
class_name SpeechBubble extends Node2D

## Where the bottom center of the bubble sits, relative to the crew member, in world pixels.
@export var anchor_offset: Vector2 = Vector2(0.0, -80.0)
## Widest the dialogue text gets before wrapping, in pixels.
@export var max_text_width: float = 420.0
@export var name_font_size: int = 18
@export var text_font_size: int = 22
@export var name_color: Color = Color(1.0, 0.85, 0.3)
@export var text_color: Color = Color(1.0, 1.0, 1.0)
## The bubble hides once its anchor is this many pixels past the screen edge.
@export var off_screen_margin: float = 40.0

@onready var _panel: PanelContainer = $Panel
@onready var _name_label: Label = $Panel/Content/NameLabel
@onready var _text_label: Label = $Panel/Content/TextLabel

var _speaker: Node2D = null
var _hud: TutorialHud = null
var _showing: bool = false

func _ready() -> void:
	_name_label.add_theme_font_size_override("font_size", name_font_size)
	_text_label.add_theme_font_size_override("font_size", text_font_size)
	_name_label.modulate = name_color
	_text_label.modulate = text_color
	visible = false

## Makes the bubble follow speaker on the screen of hud, the HUD the bubble is in.
func follow(speaker: Node2D, hud: TutorialHud) -> void:
	_speaker = speaker
	_hud = hud

## True while speaker still exists.
func has_speaker() -> bool:
	return is_instance_valid(_speaker)

## Shows text under speaker_title, like "Engineer Ines". name_tint colors the name, usually the crew member's suit color.
func show_line(speaker_title: String, text: String, name_tint: Color) -> void:
	_name_label.text = speaker_title
	_name_label.modulate = name_tint
	_text_label.text = text
	_text_label.custom_minimum_size.x = 0.0
	_text_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	# wrap only lines that are wider than max_text_width
	var font: Font = _text_label.get_theme_font("font")
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_font_size).x
	if width > max_text_width:
		_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_text_label.custom_minimum_size.x = max_text_width
	_panel.reset_size()
	_showing = true
	_place()

func hide_line() -> void:
	_showing = false
	visible = false

func _process(_delta: float) -> void:
	if _showing:
		_place()

## Puts the bubble over the speaker's spot on screen, or hides it while the speaker is off screen.
func _place() -> void:
	if not is_instance_valid(_speaker) or _hud == null:
		visible = false
		return
	var screen_position: Vector2 = _hud.world_to_hud(_speaker.global_position + anchor_offset)
	var screen_rect: Rect2 = Rect2(Vector2.ZERO, _hud.get_hud_size())
	visible = screen_rect.grow(off_screen_margin).has_point(screen_position)
	var panel_size: Vector2 = _panel.get_combined_minimum_size()
	_panel.size = panel_size
	position = screen_position
	_panel.position = -Vector2(panel_size.x * 0.5, panel_size.y)
