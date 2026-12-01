## Engineer job: grabs a charged extinguisher and sprays every burning tile, nearest first,
## then puts the extinguisher down where it was picked up.
class_name JobFire extends NpcJob

func get_station_position() -> Vector2:
	var cells: Array[Vector2i] = tutorial.fire_system.get_burning_cells()
	if cells.is_empty():
		return tutorial.get_storage_position()
	return tutorial.fire_system.get_cell_center(cells[0])

func get_priority(npc: Npc) -> float:
	if tutorial.fire_system.get_burning_tile_count() == 0:
		return 0.0
	if _holds_charged(npc) or _find_extinguisher(npc) != null:
		return tutorial.crew_fire_priority
	return 0.0

func run(npc: Npc) -> void:
	await fight_fire(npc, true)

## Puts out one burning tile while players watch, then puts the extinguisher back.
func demo(npc: Npc) -> bool:
	return await fight_fire(npc, true, 1)

## Sprays burning tiles until none are left, or max_tiles have been put out. Returns true if any fire was put out.
func fight_fire(npc: Npc, put_back: bool, max_tiles: int = -1) -> bool:
	var fires: FireSystem = tutorial.fire_system
	var picked_from: Vector2 = npc.global_position
	if not _holds_charged(npc):
		npc.drop_held()
		var extinguisher: PhysicsItem = _find_extinguisher(npc)
		if extinguisher == null:
			return false
		picked_from = extinguisher.global_position
		tutorial.claim(extinguisher, npc)
		if not await npc.pick_up(extinguisher):
			return false
	var token: int = npc.get_token()
	var put_out: int = 0
	var misses: int = 0
	while npc.still_valid(token) and _holds_charged(npc) and fires.get_burning_tile_count() > 0:
		if (max_tiles >= 0 and put_out >= max_tiles) or misses >= tutorial.crew_fire_attempts:
			break
		var cell: Vector2i = _nearest_burning(npc.global_position)
		var center: Vector2 = fires.get_cell_center(cell)
		var reach: float = fires.spray_range * tutorial.crew_spray_reach_fraction
		var in_reach: Callable = func() -> bool: return npc.global_position.distance_to(center) <= reach and _can_spray_at(npc, center)
		if not await npc.walk_to(center, fires.spray_point_blank_radius, in_reach):
			if not npc.still_valid(token):
				return put_out > 0
		npc.face(center)
		if not await npc.wait(tutorial.crew_turn_time):
			return put_out > 0
		# pressing A without fire in the spray would drop the extinguisher instead
		if not npc.can_spray():
			misses += 1
			continue
		npc.release("A")
		npc.press("A")
		var sprayed: bool = await npc.wait_until(func() -> bool: return not fires.is_burning(cell) or not _holds_charged(npc) or not npc.can_spray(), tutorial.crew_spray_timeout)
		if npc.controller != null:
			npc.release("A")
		if sprayed and not fires.is_burning(cell):
			put_out += 1
			misses = 0
		else:
			misses += 1
	if put_back and npc.still_valid(token):
		await npc.walk_to(picked_from, tutorial.crew_drop_distance)
		npc.drop_held()
	return put_out > 0

## True if the extinguisher, held facing point, would hit it.
func _can_spray_at(npc: Npc, point: Vector2) -> bool:
	var origin: Vector2 = npc.global_position + npc.global_position.direction_to(point) * npc.spray_origin_offset
	return tutorial.fire_system.has_fire_in_spray(origin, npc.global_position.direction_to(point))

func _nearest_burning(from: Vector2) -> Vector2i:
	var fires: FireSystem = tutorial.fire_system
	var best: Vector2i = Vector2i.ZERO
	var best_distance: float = INF
	for cell: Vector2i in fires.get_burning_cells():
		var distance: float = fires.get_cell_center(cell).distance_squared_to(from)
		if distance < best_distance:
			best_distance = distance
			best = cell
	return best

func _holds_charged(npc: Npc) -> bool:
	return npc.is_holding(ShipItems.STATUS_EXTINGUISHER) and ShipItems.extinguisher_has_charge(npc.get_held_item())

func _find_extinguisher(npc: Npc) -> PhysicsItem:
	var best: PhysicsItem = null
	var best_distance: float = INF
	for item: PhysicsItem in tutorial.find_items(ShipItems.STATUS_EXTINGUISHER, npc):
		if not ShipItems.extinguisher_has_charge(item.item):
			continue
		var distance: float = item.global_position.distance_squared_to(npc.global_position)
		if distance < best_distance:
			best_distance = distance
			best = item
	return best
