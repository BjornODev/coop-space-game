## Pilot job: scans asteroids on the bridge scanner by moving the square onto unscanned blips.
class_name JobScanner extends NpcJob

func get_station_position() -> Vector2:
	return tutorial.scanner_screen.global_position

func get_priority(_npc: Npc) -> float:
	if tutorial.scanner_screen.is_interacting():
		return 0.0
	return tutorial.crew_scanner_priority if _has_unscanned_in_range() else 0.0

func run(npc: Npc) -> void:
	await _scan(npc, tutorial.crew_scans_per_session)

func demo(npc: Npc) -> bool:
	return await _scan(npc, 1) > 0

## Scans up to count asteroids, then leaves. Returns how many were scanned.
func _scan(npc: Npc, count: int) -> int:
	var scanner: ScannerScreen = tutorial.scanner_screen
	if not await npc.use_station(scanner):
		return 0
	var radar: RadarDisplay = scanner.get_radar()
	var token: int = npc.get_token()
	var scanned: int = 0
	var elapsed: float = 0.0
	var target: BridgeAsteroid = null
	while npc.still_valid(token) and scanned < count and elapsed < tutorial.crew_scan_session_time:
		if target == null or target.is_scanned or not radar.is_in_range(target):
			if target != null and target.is_scanned:
				scanned += 1
			target = _pick_target(scanner)
			if target == null or scanned >= count:
				break
		var goal: Vector2 = radar.world_to_radar(target.position) - radar.get_center_px()
		var offset: Vector2 = goal - scanner.get_square_offset()
		var distance: float = offset.length()
		npc.set_stick(offset / distance * clampf(distance / tutorial.crew_scanner_slow_pixels, 0.0, 1.0) if distance > 1.0 else Vector2.ZERO)
		elapsed += await npc.ticked
	if npc.still_valid(token):
		npc.set_stick(Vector2.ZERO)
		await leave(npc)
	return scanned

## The unscanned asteroid on the radar closest to the square.
func _pick_target(scanner: ScannerScreen) -> BridgeAsteroid:
	var radar: RadarDisplay = scanner.get_radar()
	var square: Vector2 = radar.get_center_px() + scanner.get_square_offset()
	var best: BridgeAsteroid = null
	var best_distance: float = INF
	for asteroid: BridgeAsteroid in tutorial.simulation.get_asteroids():
		if asteroid.is_scanned or not radar.is_in_range(asteroid):
			continue
		var distance: float = radar.world_to_radar(asteroid.position).distance_to(square)
		if distance < best_distance:
			best_distance = distance
			best = asteroid
	return best

func _has_unscanned_in_range() -> bool:
	var radar: RadarDisplay = tutorial.scanner_screen.get_radar()
	for asteroid: BridgeAsteroid in tutorial.simulation.get_asteroids():
		if not asteroid.is_scanned and radar.is_in_range(asteroid):
			return true
	return false
