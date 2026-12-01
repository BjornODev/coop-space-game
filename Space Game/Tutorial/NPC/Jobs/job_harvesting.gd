## Pilot job: catches asteroids with the suction arm when the sorter is running low on ore.
## Swings and extends the arm toward the best asteroid in reach, holds suction once it lines up, and leaves after a capture.
class_name JobHarvesting extends NpcJob

func get_station_position() -> Vector2:
	return tutorial.harvesting_screen.global_position

func get_priority(_npc: Npc) -> float:
	if tutorial.harvesting_screen.is_interacting():
		return 0.0
	if tutorial.get_sorter_items().size() >= tutorial.crew_sorter_ore_target:
		return 0.0
	return tutorial.crew_harvesting_priority if _pick_target() != null else 0.0

func run(npc: Npc) -> void:
	await _harvest(npc)

func demo(npc: Npc) -> bool:
	return await _harvest(npc)

## Captures one asteroid. Returns true on a capture.
func _harvest(npc: Npc) -> bool:
	var sim: SpaceSimulation = tutorial.simulation
	if not await npc.use_station(tutorial.harvesting_screen):
		return false
	var token: int = npc.get_token()
	var captured: Array[bool] = [false]
	var on_harvest: Callable = func(_data: Dictionary) -> void: captured[0] = true
	sim.asteroid_harvested.connect(on_harvest)
	var elapsed: float = 0.0
	var target: BridgeAsteroid = null
	# suction only works after A has been let go once
	if not await arm(npc):
		sim.asteroid_harvested.disconnect(on_harvest)
		return false
	while npc.still_valid(token) and not captured[0] and elapsed < tutorial.crew_harvest_session_time:
		if target == null or not sim.get_asteroids().has(target) or not _is_reachable(target):
			target = _pick_target()
			if target == null:
				npc.set_stick(Vector2.ZERO)
				npc.release("A")
				elapsed += await npc.ticked
				continue
		_aim(npc, target)
		elapsed += await npc.ticked
	if sim.asteroid_harvested.is_connected(on_harvest):
		sim.asteroid_harvested.disconnect(on_harvest)
	if npc.still_valid(token):
		npc.set_stick(Vector2.ZERO)
		npc.release("A")
		await leave(npc)
	return captured[0]

func _aim(npc: Npc, target: BridgeAsteroid) -> void:
	var sim: SpaceSimulation = tutorial.simulation
	var to_target: Vector2 = target.position - sim.get_arm_mount_position()
	var wanted_angle: float = clampf(rad_to_deg(angle_difference(sim.ship_heading, to_target.angle())), -sim.arm_swing_limit_degrees, sim.arm_swing_limit_degrees)
	var wanted_length: float = clampf(to_target.length() - target.radius * 0.5, sim.arm_min_length, sim.arm_max_length)
	var angle_error: float = wanted_angle - sim.arm_angle_degrees
	var swing: float = clampf(angle_error / tutorial.crew_arm_swing_softness_degrees, -1.0, 1.0)
	var extend: float = clampf((wanted_length - sim.arm_length) / tutorial.crew_arm_extend_softness, -1.0, 1.0)
	# extending is stick up, which is negative y
	npc.set_stick(Vector2(swing, -extend))
	if absf(angle_error) < tutorial.crew_suction_angle_degrees:
		npc.press("A")
	else:
		npc.release("A")

## The asteroid to catch: scanned ones with the most fuel first, then the nearest unscanned one.
func _pick_target() -> BridgeAsteroid:
	var sim: SpaceSimulation = tutorial.simulation
	var best: BridgeAsteroid = null
	var best_score: float = -INF
	for asteroid: BridgeAsteroid in sim.get_asteroids():
		if not _is_reachable(asteroid):
			continue
		var distance: float = asteroid.position.distance_to(sim.get_arm_mount_position())
		var score: float = -distance
		if asteroid.is_scanned:
			score += 100000.0 + asteroid.value_ratio * 10000.0
		if score > best_score:
			best_score = score
			best = asteroid
	return best

func _is_reachable(asteroid: BridgeAsteroid) -> bool:
	var sim: SpaceSimulation = tutorial.simulation
	var to_asteroid: Vector2 = asteroid.position - sim.get_arm_mount_position()
	if to_asteroid.length() - asteroid.radius > sim.arm_max_length + sim.suction_cone_length * tutorial.crew_harvest_reach_fraction:
		return false
	return absf(rad_to_deg(angle_difference(sim.ship_heading, to_asteroid.angle()))) <= sim.arm_swing_limit_degrees
