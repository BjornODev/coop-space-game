## Engineer job: answers comms check-ins by entering each code at the comms panel.
class_name JobComms extends NpcJob

func get_station_position() -> Vector2:
	return tutorial.comms_panel.global_position

func get_priority(_npc: Npc) -> float:
	if tutorial.comms_panel.is_interacting():
		return 0.0
	return tutorial.crew_comms_priority if tutorial.comms_panel.get_pending_count() > 0 else 0.0

func run(npc: Npc) -> void:
	await answer(npc)

func demo(npc: Npc) -> bool:
	return await answer(npc)

## Enters codes until no check-in is pending, then leaves. Returns true if at least one was resolved.
func answer(npc: Npc) -> bool:
	var panel: CommsPanel = tutorial.comms_panel
	if not await npc.use_station(panel):
		return false
	var token: int = npc.get_token()
	var resolved: Array[int] = [0]
	var on_resolved: Callable = func() -> void: resolved[0] += 1
	panel.check_in_resolved.connect(on_resolved)
	var elapsed: float = 0.0
	while npc.still_valid(token) and panel.get_pending_count() > 0 and elapsed < tutorial.crew_comms_timeout:
		var next: int = panel.get_next_code_input()
		if next < 0:
			elapsed += await npc.ticked
			continue
		if not await npc.wait(tutorial.crew_code_input_gap):
			break
		if not await npc.tap_action(panel.get_action_for(npc.controller.input, next as CommsPanel.CodeInput)):
			break
		elapsed += tutorial.crew_code_input_gap + npc.tap_hold_time + npc.tap_gap_time
	if panel.check_in_resolved.is_connected(on_resolved):
		panel.check_in_resolved.disconnect(on_resolved)
	if npc.still_valid(token):
		# holding B leaves the panel; a quick tap would be entered as part of the code
		npc.press("B")
		await npc.wait_until(func() -> bool: return npc.current_interaction == null, panel.hold_to_exit_time + tutorial.crew_station_timeout)
		if npc.controller != null:
			npc.release("B")
		npc.leave_station()
	return resolved[0] > 0
