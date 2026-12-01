## Engineer job: swaps out a clogged life support filter. Takes the dirty one out, puts it in the cleaning station,
## then installs the cleanest spare filter it can find.
class_name JobLifeSupport extends NpcJob

func get_station_position() -> Vector2:
	return tutorial.life_support.get_filter_slot().global_position

func get_priority(npc: Npc) -> float:
	var slot: FilterSlot = tutorial.life_support.get_filter_slot()
	if slot.is_interacting():
		return 0.0
	if npc.is_holding(ShipItems.STATUS_FILTER):
		return tutorial.crew_life_support_priority
	if not slot.has_filter:
		return tutorial.crew_life_support_priority if _find_clean_filter(npc) != null else 0.0
	if tutorial.life_support.get_installed_dirtiness() >= tutorial.life_support.dirty_threshold:
		return tutorial.crew_life_support_priority
	return 0.0

func run(npc: Npc) -> void:
	await swap_filter(npc)

func demo(npc: Npc) -> bool:
	return await swap_filter(npc)

## Does whatever is left of a filter swap. Returns true once a clean filter is installed.
func swap_filter(npc: Npc) -> bool:
	var unit: LifeSupportUnit = tutorial.life_support
	var slot: FilterSlot = unit.get_filter_slot()
	# a dirty filter in hand goes to the cleaner first
	if npc.is_holding(ShipItems.STATUS_FILTER) and not _is_clean(npc.get_held_item()):
		if not await npc.use_and_wait(tutorial.filter_cleaner.input_terminal, tutorial.crew_station_timeout):
			return false
	elif not npc.is_holding_nothing() and not npc.is_holding(ShipItems.STATUS_FILTER):
		npc.drop_held()
	if slot.has_filter and unit.get_installed_dirtiness() >= unit.dirty_threshold and npc.is_holding_nothing():
		if not await npc.use_and_wait(slot, tutorial.crew_station_timeout):
			return false
		if not npc.is_holding(ShipItems.STATUS_FILTER):
			return false
		if not await npc.use_and_wait(tutorial.filter_cleaner.input_terminal, tutorial.crew_station_timeout):
			return false
	if slot.has_filter:
		return unit.get_installed_dirtiness() < unit.dirty_threshold
	if not npc.is_holding(ShipItems.STATUS_FILTER):
		var spare: PhysicsItem = _find_clean_filter(npc)
		if spare == null:
			return false
		tutorial.claim(spare, npc)
		if not await npc.pick_up(spare):
			return false
	return await npc.use_and_wait(slot, tutorial.crew_station_timeout) and slot.has_filter

func _find_clean_filter(npc: Npc) -> PhysicsItem:
	var best: PhysicsItem = null
	var best_distance: float = INF
	for item: PhysicsItem in tutorial.find_items(ShipItems.STATUS_FILTER, npc):
		if not _is_clean(item.item):
			continue
		var distance: float = item.global_position.distance_squared_to(npc.global_position)
		if distance < best_distance:
			best_distance = distance
			best = item
	return best

func _is_clean(item: Dictionary) -> bool:
	return ShipItems.get_filter_dirtiness(item) < tutorial.life_support.dirty_threshold
