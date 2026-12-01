## Processor job: repairs broken refinery pumps, and carries loose unrefined ore to the refinery input.
class_name JobRefinery extends NpcJob

func get_station_position() -> Vector2:
	return tutorial.refining_unit.input_terminal.global_position

func get_priority(npc: Npc) -> float:
	if _get_broken_pump() != null:
		return tutorial.crew_pump_repair_priority
	if tutorial.find_items(ShipItems.STATUS_UNREFINED, npc).size() > tutorial.get_loose_ore_reserve(station):
		return tutorial.crew_refinery_priority
	return 0.0

func run(npc: Npc) -> void:
	var pump: Interactable = _get_broken_pump()
	if pump != null:
		await repair_pump(npc, pump)
		return
	var ore: PhysicsItem = tutorial.find_nearest_item(ShipItems.STATUS_UNREFINED, npc.global_position, npc)
	if ore != null:
		await deposit(npc, ore)

## Puts one ore in the input, then overclocks a pump and backs it off when its alarm starts.
func demo(npc: Npc) -> bool:
	var ore: PhysicsItem = tutorial.find_nearest_item(ShipItems.STATUS_UNREFINED, npc.global_position, npc)
	if ore != null and not await deposit(npc, ore):
		return false
	var pump: Interactable = get_pumps()[0]
	if pump.pump_is_broken:
		return await repair_pump(npc, pump)
	if not pump.pump_being_overclocked and not await npc.use_and_wait(pump, tutorial.crew_station_timeout):
		return false
	await npc.wait_until(func() -> bool: return pump.count >= tutorial.crew_pump_alarm_level or pump.pump_is_broken, tutorial.crew_pump_overclock_timeout)
	if pump.pump_being_overclocked and not pump.pump_is_broken:
		return await npc.use_and_wait(pump, tutorial.crew_station_timeout)
	return true

## Carries ore to the refinery input and puts it in.
func deposit(npc: Npc, ore: PhysicsItem) -> bool:
	tutorial.claim(ore, npc)
	if not await npc.pick_up(ore):
		return false
	return await npc.use_and_wait(tutorial.refining_unit.input_terminal, tutorial.crew_station_timeout)

## Stands at a broken pump until it is fixed.
func repair_pump(npc: Npc, pump: Interactable) -> bool:
	if not npc.is_holding_nothing():
		npc.drop_held()
	return await npc.use_and_wait(pump, pump.fix_time + tutorial.crew_station_timeout)

func get_pumps() -> Array[Interactable]:
	var pumps: Array[Interactable] = []
	for child: Node in tutorial.refining_unit.process_box.pump_terminals.get_children():
		if child is Interactable:
			pumps.append(child)
	return pumps

func _get_broken_pump() -> Interactable:
	for pump: Interactable in get_pumps():
		if pump.pump_is_broken and not pump.is_interacting():
			return pump
	return null
