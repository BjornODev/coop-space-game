## Processor job: drives the sorter claw from the control panel. Grabs an ore, reads its purity in the scan ring,
## and pushes it into the refinery tube, or the trash tube when its purity is low.
## The claw only moves in eight directions, so each axis is pushed or let go, braking early enough to stop on target.
class_name JobSorting extends NpcJob

func get_station_position() -> Vector2:
	return tutorial.sorting_unit.control_terminal.global_position

func get_priority(_npc: Npc) -> float:
	if tutorial.sorting_unit.control_terminal.is_interacting():
		return 0.0
	return tutorial.crew_sorting_priority if tutorial.get_sorter_items().size() > tutorial.get_sorter_reserve() else 0.0

func run(npc: Npc) -> void:
	if not await npc.use_station(tutorial.sorting_unit.control_terminal):
		return
	var token: int = npc.get_token()
	for _i: int in tutorial.crew_sorts_per_session:
		var items: Array[PhysicsItem] = tutorial.get_sorter_items()
		if items.size() <= tutorial.get_sorter_reserve() or not npc.still_valid(token):
			break
		if not await _sort_one(npc, _nearest(items)):
			break
	if npc.still_valid(token):
		await leave(npc)

## Shows every claw control, then sorts one ore.
func demo(npc: Npc) -> bool:
	if not await npc.use_station(tutorial.sorting_unit.control_terminal):
		return false
	var grabber: CharacterBody2D = _get_grabber()
	# narrow claw, then back to wide
	if not await npc.tap("Y") or not await npc.wait(tutorial.crew_demo_control_time):
		return false
	if not await npc.tap("Y"):
		return false
	if not await npc.hold("X", tutorial.crew_demo_control_time):
		return false
	if grabber.grabbing and not await npc.tap("A"):
		return false
	var items: Array[PhysicsItem] = tutorial.get_sorter_items()
	if items.is_empty():
		await leave(npc)
		return false
	var sorted: bool = await _sort_one(npc, _nearest(items))
	await leave(npc)
	return sorted

## Grabs item and pushes it into the right tube. Returns true once it has gone down a tube.
func _sort_one(npc: Npc, item: PhysicsItem) -> bool:
	var grabber: CharacterBody2D = _get_grabber()
	var minigame: Node2D = tutorial.sorting_unit.sorting_minigame
	var token: int = npc.get_token()
	if not is_instance_valid(item):
		return false
	var to_trash: bool = float(item.item.get("Purity", 0)) < tutorial.crew_trash_purity_below
	var tube: Node2D = minigame.suction_trash if to_trash else minigame.suction_to_refining
	# open the claw before driving over the ore
	if grabber.grabbing and not await npc.tap("A"):
		return false
	var elapsed: float = 0.0
	while npc.still_valid(token) and is_instance_valid(item) and elapsed < tutorial.crew_sort_timeout:
		if _drive(npc, grabber, item.global_position, tutorial.crew_claw_grab_tolerance):
			break
		elapsed += await npc.ticked
	_release_stick(npc)
	if not npc.still_valid(token) or not is_instance_valid(item):
		return false
	if not await npc.tap("A"):
		return false
	if not await npc.wait(tutorial.crew_claw_close_time):
		return false
	while npc.still_valid(token) and is_instance_valid(item) and elapsed < tutorial.crew_sort_timeout:
		if item.global_position.distance_to(grabber.global_position) > tutorial.crew_claw_lost_distance:
			break
		_drive(npc, grabber, tube.global_position, tutorial.crew_claw_grab_tolerance)
		elapsed += await npc.ticked
	_release_stick(npc)
	var delivered: bool = not is_instance_valid(item)
	if npc.still_valid(token) and grabber.grabbing:
		await npc.tap("A")
	return delivered

## Pushes the claw toward target. Returns true once it is within tolerance.
func _drive(npc: Npc, grabber: CharacterBody2D, target: Vector2, tolerance: float) -> bool:
	var offset: Vector2 = target - grabber.global_position
	if offset.length() <= tolerance:
		_release_stick(npc)
		return true
	var stop_speed: float = grabber.stop_speed
	var stick: Vector2 = Vector2(_axis(offset.x, grabber.velocity.x, stop_speed, tolerance), _axis(offset.y, grabber.velocity.y, stop_speed, tolerance))
	npc.set_stick(stick)
	return false

## -1, 0 or 1 for one axis: push toward the target unless it's close enough that braking now is needed to stop on it.
func _axis(distance: float, speed: float, stop_speed: float, tolerance: float) -> float:
	if absf(distance) <= tolerance * 0.5:
		return 0.0
	var moving_toward: bool = signf(speed) == signf(distance)
	var braking_distance: float = speed * speed / (2.0 * maxf(stop_speed, 1.0))
	if moving_toward and braking_distance >= absf(distance):
		return 0.0
	return signf(distance)

func _release_stick(npc: Npc) -> void:
	npc.set_stick(Vector2.ZERO)

func _get_grabber() -> CharacterBody2D:
	return tutorial.sorting_unit.sorting_minigame.grabber

func _nearest(items: Array[PhysicsItem]) -> PhysicsItem:
	var grabber: CharacterBody2D = _get_grabber()
	var best: PhysicsItem = null
	var best_distance: float = INF
	for item: PhysicsItem in items:
		var distance: float = item.global_position.distance_to(grabber.global_position)
		if distance < best_distance:
			best_distance = distance
			best = item
	return best
