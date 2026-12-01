## Reads the tutorial's lines from tutorial_dialogue.json. Every PA and crew line lives in that file,
## so the writing can change without touching code. Missing entries come back empty instead of failing.
class_name TutorialDialogue extends RefCounted

var _data: Dictionary = {}

## Loads path. Returns false (and keeps everything empty) if the file is missing or isn't valid JSON.
func load_file(path: String) -> bool:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_warning("TutorialDialogue could not read %s." % path)
		return false
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_warning("TutorialDialogue: %s is not a JSON object." % path)
		return false
	_data = parsed
	return true

## Name shown on PA banners.
func get_pa_speaker() -> String:
	return str(_data.get("pa_speaker", "PA"))

## PA lines under "pa" -> key.
func get_pa_lines(key: String) -> Array[String]:
	return _to_lines(_get_dict("pa").get(key, []))

## The crew member's name, like "Ines".
func get_crew_name(crew_id: String) -> String:
	return str(_get_dict("crew").get(crew_id, {}).get("name", crew_id))

## The crew member's role, like "Engineer".
func get_crew_role(crew_id: String) -> String:
	return str(_get_dict("crew").get(crew_id, {}).get("role", ""))

## Role and name together, like "Engineer Ines", for speech bubbles.
func get_crew_title(crew_id: String) -> String:
	var role: String = get_crew_role(crew_id)
	var crew_name: String = get_crew_name(crew_id)
	return crew_name if role.is_empty() else "%s %s" % [role, crew_name]

## Lines under "crew_lines" -> crew_id -> key.
func get_crew_lines(crew_id: String, key: String) -> Array[String]:
	return _to_lines(_get_dict("crew_lines").get(crew_id, {}).get(key, []))

## Lines under "steps" -> step_id -> key.
func get_step_lines(step_id: String, key: String) -> Array[String]:
	return _to_lines(_get_step(step_id).get(key, []))

## Name of the step's station, for arrows and the checklist title.
func get_station_name(step_id: String) -> String:
	return str(_get_step(step_id).get("station", step_id))

## Checklist text for one of the step's actions.
func get_action_text(step_id: String, action: String) -> String:
	return str(_get_step(step_id).get("actions", {}).get(action, action))

## The step's action keys, in the order the file lists them.
func get_action_keys(step_id: String) -> Array[String]:
	var keys: Array[String] = []
	var actions: Variant = _get_step(step_id).get("actions", {})
	if actions is Dictionary:
		for key: Variant in actions.keys():
			keys.append(str(key))
	return keys

func _get_dict(key: String) -> Dictionary:
	var value: Variant = _data.get(key, {})
	return value if value is Dictionary else {}

func _get_step(step_id: String) -> Dictionary:
	var value: Variant = _get_dict("steps").get(step_id, {})
	return value if value is Dictionary else {}

func _to_lines(value: Variant) -> Array[String]:
	var lines: Array[String] = []
	if value is Array:
		for line: Variant in value:
			lines.append(str(line))
	elif value is String:
		lines.append(value)
	return lines
