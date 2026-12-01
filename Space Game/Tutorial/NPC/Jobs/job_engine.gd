## Engineer job: keeps the engine fed. Takes out a canister that is nearly empty, sets it down, and loads the
## fullest loose canister in its place, or loads an empty slot.
class_name JobEngine extends NpcJob

func get_station_position() -> Vector2:
	return tutorial.engine_unit.global_position

func get_priority(npc: Npc) -> float:
	if _find_filled(npc) == null:
		return 0.0
	return tutorial.crew_engine_priority if find_slot_to_service() != null else 0.0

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

## Takes the canister out of slot if there is one, sets it down, and loads the fullest loose canister.
## Returns true once a canister with fuel is in the slot.
func swap(npc: Npc, slot: Interactable) -> bool:
	if not npc.is_holding_nothing() and not _is_filled(npc.get_held_item()):
		npc.drop_held()
	if slot.activated:
		var held: PhysicsItem = npc.drop_held()
		if held != null:
			tutorial.claim(held, npc)
		if not await npc.use_and_wait(slot, tutorial.crew_station_timeout):
			return false
		var used: PhysicsItem = npc.drop_held()
		if used != null:
			tutorial.claim(used, null)
		if held != null and is_instance_valid(held) and not await npc.pick_up(held):
			return false
	if npc.is_holding_nothing():
		var filled: PhysicsItem = _find_filled(npc)
		if filled == null:
			return false
		tutorial.claim(filled, npc)
		if not await npc.pick_up(filled):
			return false
	return await npc.use_and_wait(slot, tutorial.crew_station_timeout) and slot.activated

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
