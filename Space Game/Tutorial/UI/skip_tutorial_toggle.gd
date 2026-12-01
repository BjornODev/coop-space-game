## "Skip tutorial" checkbox on the player select screen. TutorialSave adds it once the tutorial has been finished.
## Clicked like the Start button: move a player cursor over it and press A, or click it with the mouse.
class_name SkipTutorialToggle extends Control

## Text next to the box.
@export var label_text: String = "Skip tutorial"
## Background color while no cursor is over the toggle.
@export var normal_color: Color = Color(0.1, 0.12, 0.16, 0.85)
## Background color while a cursor is over the toggle.
@export var hover_color: Color = Color(0.2, 0.3, 0.4, 0.95)
## Color of the check mark when the toggle is on.
@export var check_color: Color = Color(0.2, 1.0, 0.5)

@onready var _background: ColorRect = $Background
@onready var _check: ColorRect = $Box/Check
@onready var _label: Label = $Label

## Cursors over the toggle right now.
var _hovering: int = 0

func _ready() -> void:
	_label.text = label_text
	_check.color = check_color
	_refresh()

## Run by a cursor's click collider when a player presses A over the toggle, or by the mouse hitbox.
func clicked() -> void:
	TutorialSave.set_skip_requested(not TutorialSave.skip_requested)
	_refresh()

func _refresh() -> void:
	_check.visible = TutorialSave.skip_requested
	_background.color = hover_color if _hovering > 0 else normal_color

func _on_area_entered(_area: Area2D) -> void:
	_hovering += 1
	_refresh()

func _on_area_exited(_area: Area2D) -> void:
	_hovering = maxi(_hovering - 1, 0)
	_refresh()
