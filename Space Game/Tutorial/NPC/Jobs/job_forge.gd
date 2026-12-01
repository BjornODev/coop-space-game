## Processor job: forges a hull plate from loose unrefined ore when the ship is short on spare plates.
class_name JobForge extends NpcJob

func get_station_position() -> Vector2:
	return tutorial.forge.input_terminal.global_position

func get_priority(npc: Npc) -> float:
	if tutorial.find_items(ShipItems.STATUS_HULL_PLATE, npc).size() >= tutorial.crew_min_hull_plates:
		return 0.0
	if tutorial.find_items(ShipItems.STATUS_UNREFINED, npc).size() <= tutorial.get_loose_ore_reserve(station):
		return 0.0
	return tutorial.crew_forge_priority

func run(npc: Npc) -> void:
	var ore: PhysicsItem = tutorial.find_nearest_item(ShipItems.STATUS_UNREFINED, npc.global_position, npc)
	if ore != null:
		await forge_from(npc, ore)

## Puts one ore in the forge and waits for the plate to come out.
func demo(npc: Npc) -> bool:
	var ore: PhysicsItem = tutorial.find_nearest_item(ShipItems.STATUS_UNREFINED, npc.global_position, npc)
	if ore == null or not await forge_from(npc, ore):
		return false
	var finished: Array[bool] = [false]
	var on_finished: Callable = func(_item: Dictionary) -> void: finished[0] = true
	tutorial.forge.item_finished.connect(on_finished)
	await npc.wait_until(func() -> bool: return finished[0] or tutorial.forge.get_queue_size() == 0, tutorial.forge.process_time + tutorial.crew_station_timeout)
	tutorial.forge.item_finished.disconnect(on_finished)
	return true

func forge_from(npc: Npc, ore: PhysicsItem) -> bool:
	tutorial.claim(ore, npc)
	if not await npc.pick_up(ore):
		return false
	return await npc.use_and_wait(tutorial.forge.input_terminal, tutorial.crew_station_timeout)
