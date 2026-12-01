## Pilot job: the navigation screen. The pilot never flies on its own, so the ship stays put (and keeps its fuel)
## until the navigation lesson. There the pilot shows every control and flies through a waypoint, then the
## players take over.
class_name JobNavigation extends NpcJob

func get_station_position() -> Vector2:
	return tutorial.navigation_screen.global_position

## Never picked on its own: flying only happens during the navigation lesson.
func get_priority(_npc: Npc) -> float:
	return 0.0

func run(_npc: Npc) -> void:
	pass

## Steers, boosts, reverses, switches views, and flies through the simulation's current waypoint.
func demo(npc: Npc) -> bool:
	if not await npc.use_station(tutorial.navigation_screen) or not await arm(npc):
		return false
	var sim: SpaceSimulation = tutorial.simulation
	# a little of each control first, so players see them all
	npc.set_stick(Vector2(1.0, 0.0))
	if not await npc.wait(tutorial.crew_demo_control_time):
		return false
	npc.set_stick(Vector2.ZERO)
	if not await npc.hold("A", tutorial.crew_demo_control_time):
		return false
	if not await npc.hold("X", tutorial.crew_demo_control_time * 0.5):
		return false
	if not await npc.tap("Y"):
		return false
	if not await npc.wait(tutorial.crew_demo_control_time):
		return false
	if not await npc.tap("Y"):
		return false
	var token: int = npc.get_token()
	var elapsed: float = 0.0
	# with the engine dry and the ship stopped, the waypoint can't be reached, so don't keep trying
	while npc.still_valid(token) and sim.has_waypoint() and elapsed < tutorial.crew_waypoint_timeout and (tutorial.engine_unit.fuel_available > 0 or sim.get_ship_speed() > 1.0):
		_fly(npc, _get_desired_heading(sim.get_waypoint_position()), true)
		elapsed += await npc.ticked
	if not npc.still_valid(token):
		return false
	npc.set_stick(Vector2.ZERO)
	npc.release("A")
	npc.release("X")
	return not sim.has_waypoint()

## Sets the stick and thrust buttons to turn toward desired and hold cruise speed.
## Reverse thrust pushes against the heading, so it only brakes while the ship moves forward. Moving backward or
## sideways is fixed by turning toward desired and boosting. aim_at_target also boosts to cancel sideways drift.
func _fly(npc: Npc, desired: float, aim_at_target: bool = false) -> void:
	var sim: SpaceSimulation = tutorial.simulation
	var error: float = angle_difference(sim.ship_heading, desired)
	npc.set_stick(Vector2(clampf(rad_to_deg(error) / tutorial.crew_turn_softness_degrees, -1.0, 1.0), 0.0))
	var speed: float = sim.get_ship_speed()
	var forward_speed: float = sim.ship_velocity.dot(Vector2.from_angle(sim.ship_heading))
	var aligned: bool = absf(rad_to_deg(error)) < tutorial.crew_boost_alignment_degrees
	var drifting: bool = aim_at_target and speed > 1.0 and absf(rad_to_deg(angle_difference(sim.ship_velocity.angle(), desired))) > tutorial.crew_boost_alignment_degrees * 2.0
	var has_fuel: bool = tutorial.engine_unit.fuel_available > 0
	var boost: bool = aligned and has_fuel and (forward_speed < tutorial.crew_cruise_speed or drifting)
	var reverse: bool = not boost and has_fuel and forward_speed > tutorial.crew_cruise_speed * tutorial.crew_overspeed_fraction
	if boost:
		npc.press("A")
	else:
		npc.release("A")
	if reverse:
		npc.press("X")
	else:
		npc.release("X")

## Heading toward target, bent away from the nearest asteroid in the way.
func _get_desired_heading(target: Vector2) -> float:
	var sim: SpaceSimulation = tutorial.simulation
	var to_target: Vector2 = target - sim.ship_position
	var forward: Vector2 = to_target.normalized()
	var blocker: BridgeAsteroid = null
	var blocker_distance: float = INF
	for asteroid: BridgeAsteroid in sim.get_asteroids():
		var offset: Vector2 = asteroid.position - sim.ship_position
		var along: float = offset.dot(forward)
		if along <= 0.0 or along > minf(tutorial.crew_avoid_lookahead, to_target.length()):
			continue
		var sideways: float = absf(offset.dot(forward.orthogonal()))
		if sideways > asteroid.radius + sim.ship_radius + tutorial.crew_avoid_margin:
			continue
		if along < blocker_distance:
			blocker_distance = along
			blocker = asteroid
	var heading: float = forward.angle()
	if blocker != null:
		# turn to the side of the line the asteroid isn't on
		var side: float = signf((blocker.position - sim.ship_position).dot(forward.orthogonal()))
		heading -= (side if side != 0.0 else 1.0) * deg_to_rad(tutorial.crew_avoid_angle_degrees)
	return heading
