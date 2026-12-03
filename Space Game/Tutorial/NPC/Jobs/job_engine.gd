## Engineer job: keeps the engine fed. Swaps a nearly empty canister for the fullest loose one, or loads an
## empty slot.
class_name JobEngine extends NpcJob

func get_station_position() -> Vector2:
	return tutorial.engine_unit.global_position

## Never picked on its own. The ship sits still until the navigation lesson, so the engine burns no fuel, and
## swapping canisters early would load the filled ones the players need for the engine lesson.
func get_priority(_npc: Npc) -> float:
	return 0.0

func run(npc: Npc) -> void:
	var slot: Interactable = find_slot_to_service()
	if slot != null:
		await swap(npc, slot)

## Takes a canister out of a slot and puts it straight back, so the filled canisters stay for the players.
func demo(npc: Npc) -> bool:
	var slot: Interactable = null
	for candidate: Interactable in get_slots():
		if candidate.activated and not candidate.is_interacting():
			slot = candidate
			break
	if slot == null:
		slot = find_slot_to_service()
		return slot != null and await swap(npc, slot)
	npc.drop_held()
	if not await npc.use_and_wait(slot, tutorial.crew_station_timeout) or npc.is_holding_nothing():
		return false
	if not await npc.wait(tutorial.crew_demo_control_time):
		return false
	return await npc.use_and_wait(slot, tutorial.crew_station_timeout) and slot.activated

## Brings the fullest loose canister to slot. A slot that already has a canister swaps it for the one carried,
## and the used canister is set down by the engine. Returns true once a canister with fuel is in the slot.
func swap(npc: Npc, slot: Interactable) -> bool:
	if not npc.is_holding_nothing() and not _is_filled(npc.get_held_item()):
		npc.drop_held()
	if npc.is_holding_nothing():
		var filled: PhysicsItem = _find_filled(npc)
		if filled == null:
			return false
		tutorial.claim(filled, npc)
		if not await npc.pick_up(filled):
			return false
	if not await npc.use_and_wait(slot, tutorial.crew_station_timeout):
		return false
	# after a swap the used canister is in hand
	var used: PhysicsItem = npc.drop_held()
	if used != null:
		tutorial.claim(used, null)
	return slot.activated and _is_filled(slot.get_parent().capsule["Item"])

## The slot to swap: an empty one first, then the one with the least fuel, if it is below the swap level.
func find_slot_to_service() -> Interactable:
	var best: Interactable = null
	var best_fuel: int = tutorial.crew_swap_fuel_below
	for placeholder: Control in tutorial.engine_unit.capsules:
		var slot: Interactable = placeholder.capsule_grabber
		if slot.is_interacting():
			continue
		if not slot.activated:
			return slot
		var fuel: int = int(placeholder.capsule["fuel_left"])
		if fuel < best_fuel:
			best_fuel = fuel
			best = slot
	return best

func get_slots() -> Array[Interactable]:
	var slots: Array[Interactable] = []
	for placeholder: Control in tutorial.engine_unit.capsules:
		slots.append(placeholder.capsule_grabber)
	return slots

func _find_filled(npc: Npc) -> PhysicsItem:
	var best: PhysicsItem = null
	var best_purity: int = 0
	for item: PhysicsItem in tutorial.find_items(ShipItems.STATUS_CAPSULE, npc):
		var purity: int = int(item.item.get("Purity", 0))
		if _is_filled(item.item) and purity > best_purity:
			best_purity = purity
			best = item
	return best

func _is_filled(item: Dictionary) -> bool:
	return ShipItems.has_status(item, ShipItems.STATUS_CAPSULE) and int(item.get("Purity", 0)) >= tutorial.crew_min_load_purity
