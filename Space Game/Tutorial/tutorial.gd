## Runs the first-run tutorial during the real flight from planet A.
## Three crew members run the ship at first, and each station is handed to the players in turn: the PA calls everyone
## over, the crew member explains and shows the station once, then waits until any one player has done every action
## on the list. After the last hand-off the crew gathers in the forge, a scripted asteroid hit blows them out through
## a breach, the real run starts, and patching that breach finishes the tutorial.
## With the tutorial skipped, there is no crew: the PA says a short welcome and the real run starts right away.
## Every line of dialogue comes from the dialogue file at dialogue_path.
class_name Tutorial extends Node

## Emitted every physics frame. Tutorial coroutines wait on this, so they pause with the game.
signal ticked(delta: float)
## The tutorial is done teaching (or was skipped): meters, the director, breaches from asteroid hits and the level
## timer should start now.
signal real_run_started
## The first breach was patched and completion was saved.
signal completed

## Stations in the order they are handed off. Each is also an NpcJob station id and a step in the dialogue file.
const STEP_ORDER: Array[StringName] = [
	&"scanner", &"harvesting", &"sorting", &"life_support", &"refinery", &"fire",
	&"capsule_filling", &"engine", &"comms", &"forge", &"navigation",
]
## Which crew member teaches each station.
const STEP_OWNERS: Dictionary[StringName, String] = {
	&"scanner": "pilot", &"harvesting": "pilot", &"navigation": "pilot",
	&"sorting": "processor", &"refinery": "processor", &"forge": "processor",
	&"life_support": "engineer", &"fire": "engineer", &"capsule_filling": "engineer",
	&"engine": "engineer", &"comms": "engineer",
}
const CREW_IDS: Array[String] = ["pilot", "processor", "engineer"]

@export_group("Ship")
@export var tile_map: TileMapLayer
@export var simulation: SpaceSimulation
@export var navigation_screen: NavigationScreen
@export var scanner_screen: ScannerScreen
@export var harvesting_screen: HarvestingScreen
@export var sorting_unit: Node2D
@export var refining_unit: Node2D
@export var engine_unit: Node2D
@export var forge: ForgeStation
@export var life_support: LifeSupportUnit
@export var filter_cleaner: FilterCleaningStation
@export var fire_system: FireSystem
@export var comms_panel: CommsPanel
@export var hull_breaches: HullBreachSystem
@export var screen_shake: ScreenShake

@export_group("Scenes")
@export var npc_scene: PackedScene
@export var hud_scene: PackedScene
## The file with every PA and crew line, crew names and task texts.
@export_file("*.json") var dialogue_path: String = "res://Space Game/Tutorial/tutorial_dialogue.json"

@export_group("Crew")
## Suit colors. Keep them distinct from the player tints in Player.PLAYER_TINTS.
@export var pilot_color: Color = Color(1.0, 0.55, 0.1)
@export var processor_color: Color = Color(0.7, 0.35, 1.0)
@export var engineer_color: Color = Color(0.15, 0.9, 0.9)
## Where each crew member starts, in global pixels.
@export var pilot_spawn: Vector2 = Vector2(200.0, 400.0)
@export var processor_spawn: Vector2 = Vector2(-1250.0, 2300.0)
@export var engineer_spawn: Vector2 = Vector2(0.0, 3700.0)
## Player number of the first crew member. Crew numbers must not overlap the players' 1 to 4.
@export var first_crew_player_number: int = 101
## Walking cost of floor next to a wall, where 1 is normal floor. Higher keeps the crew in the middle of rooms.
@export var nav_wall_cost: float = 4.0
## Distance between line of sight samples when straightening paths, in pixels.
@export var nav_sight_step: float = 16.0

@export_group("Dialogue Timing")
## Seconds every line stays up.
@export var line_base_seconds: float = 2.0
## Longer lines stay up longer.
@export var scale_lines_by_length: bool = true
## Extra seconds per character when scale_lines_by_length is on.
@export var line_seconds_per_character: float = 0.045
## Seconds between a crew member's reminders while players work on a station.
@export var reminder_interval: float = 30.0

@export_group("Steps")
## A step starts once any player is this close to the station, in pixels.
@export var arrival_radius: float = 350.0
## How close the crew member stands to a station while calling players over, in pixels.
@export var crew_stand_distance: float = 120.0
## Tries at the demonstration before moving on without it.
@export var demo_attempts: int = 3
## Seconds between demonstration tries.
@export var demo_retry_wait: float = 2.0
## Seconds to wait for the crew member to reach the station before explaining anyway.
@export var crew_arrive_timeout: float = 20.0
## Where the storage room is, for anything looking for spare items. Global pixels.
@export var storage_position: Vector2 = Vector2(416.0, 2208.0)

@export_group("Scripted Malfunctions")
## How clogged the life support filter gets for the lesson, from 0 to 1.
@export_range(0.0, 1.0) var clog_dirtiness: float = 1.0
## Tiles set on fire for the crew member to show putting one out.
@export var fire_demo_cells: Array[Vector2i] = [Vector2i(6, 46)]
## Tiles set on fire for the players.
@export var fire_cells: Array[Vector2i] = [Vector2i(3, 47), Vector2i(4, 47), Vector2i(4, 48)]
## Seconds after a player overclocks a pump before it breaks on cue.
@export var pump_break_delay: float = 3.0
## How far ahead of the ship the waypoint goes, in simulation units.
@export var waypoint_distance: float = 1800.0
## Angle off the route toward planet B the waypoint goes, so players have to steer, in degrees.
@export var waypoint_side_angle_degrees: float = 25.0
## The ship has to pass within this many simulation units of the waypoint.
@export var waypoint_radius: float = 220.0
## Canisters the engineer brings to Capsule Filling: this many empty ones.
@export var fetch_empty_capsules: int = 2
## Canisters closer than this to the filling terminal already count as brought over, in pixels.
@export var fetch_near_distance: float = 400.0

@export_group("Blowout")
## The forge room, in tile cells. The crew has to be inside it for the hit.
@export var forge_room_cells: Rect2i = Rect2i(13, 28, 11, 10)
## Tiles in the forge where the crew waits.
@export var forge_waiting_cells: Array[Vector2i] = [Vector2i(19, 30), Vector2i(20, 33), Vector2i(19, 36)]
## The hull wall tile the scripted hit breaks.
@export var breach_cell: Vector2i = Vector2i(24, 33)
@export var breach_side: HullBreachSystem.HullSide = HullBreachSystem.HullSide.RIGHT
## Seconds after the whole crew is in the forge before the hit.
@export var blowout_delay: float = 3.0
## Seconds the crew shouts before being pulled out.
@export var blowout_shout_time: float = 0.8
## Seconds the breach doesn't pull players after the hit. Loose items are pulled as usual.
@export var blowout_player_immunity: float = 8.0
## Screen shake strength of the hit, where 1 is a normal asteroid hit.
@export var impact_strength: float = 2.0
## Seconds to wait for the crew to gather before the hit happens anyway.
@export var forge_gather_timeout: float = 90.0
## Seconds between crew lines while waiting in the forge.
@export var forge_waiting_line_interval: float = 20.0
## Seconds between PA reminders while the breach is open.
@export var patch_reminder_interval: float = 35.0

@export_group("Crew Economy")
## Ore the processor leaves in the sorter while the sorting lesson is still coming.
@export var crew_sorter_lesson_reserve: int = 3
## The pilot harvests while the sorter has fewer ores than this.
@export var crew_sorter_ore_target: int = 6
## Loose unrefined ore the crew leaves alone for each of the refinery and forge lessons still to come: one for the
## demonstration and one for the players.
@export var crew_ore_per_lesson: int = 2
## Ore below this purity goes in the trash tube.
@export var crew_trash_purity_below: float = 25.0
## The processor forges plates while there are fewer loose ones than this.
@export var crew_min_hull_plates: int = 2
## Canisters with at least this much fuel count as filled.
@export var crew_min_load_purity: int = 40
## Engine canisters below this much fuel get swapped.
@export var crew_swap_fuel_below: int = 10

@export_group("Crew Priorities")
## Higher numbers get done first. 0 turns a job off.
@export var crew_scanner_priority: float = 1.0
@export var crew_harvesting_priority: float = 3.0
@export var crew_sorting_priority: float = 3.0
@export var crew_refinery_priority: float = 2.0
@export var crew_pump_repair_priority: float = 6.0
@export var crew_forge_priority: float = 1.0
@export var crew_fire_priority: float = 8.0
@export var crew_comms_priority: float = 5.0

@export_group("Crew Timing")
## Seconds a crew member gives up on a station that ends its own interaction.
@export var crew_station_timeout: float = 8.0
## Seconds each control is held while showing it off.
@export var crew_demo_control_time: float = 1.0
## Seconds to turn toward a fire before spraying.
@export var crew_turn_time: float = 0.2
## Seconds of spraying one tile before trying another.
@export var crew_spray_timeout: float = 6.0
## Failed sprays in a row before the engineer gives up on a fire.
@export var crew_fire_attempts: int = 3
## Spraying starts within this fraction of the extinguisher's range.
@export_range(0.1, 1.0) var crew_spray_reach_fraction: float = 0.6
## How close the crew sets items down to where they are going, in pixels.
@export var crew_drop_distance: float = 60.0
## Seconds between comms code inputs.
@export var crew_code_input_gap: float = 0.35
## Seconds at the comms panel before giving up.
@export var crew_comms_timeout: float = 30.0
## Pump count (0 to 1) where the processor backs off an overclocked pump.
@export_range(0.0, 1.0) var crew_pump_alarm_level: float = 0.65
## Seconds the processor waits on an overclocked pump during its demonstration.
@export var crew_pump_overclock_timeout: float = 12.0

@export_group("Crew Sorting")
@export var crew_sorts_per_session: int = 3
@export var crew_sort_timeout: float = 20.0
## The claw counts as over an ore within this many sorter pixels.
@export var crew_claw_grab_tolerance: float = 10.0
## Seconds for the claw to close on an ore.
@export var crew_claw_close_time: float = 0.4
## The ore counts as dropped once this far from the claw, in sorter pixels.
@export var crew_claw_lost_distance: float = 90.0

@export_group("Crew Bridge")
## Speed the pilot flies at while showing the navigation screen, in simulation units per second.
@export var crew_cruise_speed: float = 60.0
## Reverse thrust above this fraction of cruise speed.
@export var crew_overspeed_fraction: float = 1.5
## Heading error that gives full stick, in degrees.
@export var crew_turn_softness_degrees: float = 20.0
## Boost only when the heading is within this many degrees of where the ship should go.
@export var crew_boost_alignment_degrees: float = 15.0
## Asteroids closer than this ahead are steered around, in simulation units.
@export var crew_avoid_lookahead: float = 900.0
## Extra room left around asteroids, in simulation units.
@export var crew_avoid_margin: float = 80.0
## How far the pilot turns off course to avoid an asteroid, in degrees.
@export var crew_avoid_angle_degrees: float = 35.0
## Seconds the pilot tries to reach the demonstration waypoint.
@export var crew_waypoint_timeout: float = 45.0
@export var crew_scans_per_session: int = 2
@export var crew_scan_session_time: float = 25.0
## Within this many radar pixels the scan square slows down.
@export var crew_scanner_slow_pixels: float = 30.0
@export var crew_harvest_session_time: float = 30.0
## Arm angle error that gives full stick, in degrees.
@export var crew_arm_swing_softness_degrees: float = 15.0
## Arm length error that gives full stick, in simulation units.
@export var crew_arm_extend_softness: float = 60.0
## Suction runs once the arm points within this many degrees of the target.
@export var crew_suction_angle_degrees: float = 10.0
## Asteroids this fraction of the suction cone past the arm's full length still count as reachable.
@export_range(0.0, 1.0) var crew_harvest_reach_fraction: float = 0.6

var _dialogue: TutorialDialogue = TutorialDialogue.new()
var _nav: ShipNavigation = ShipNavigation.new()
var _players: Array[Player] = []
var _huds: Array[TutorialHud] = []
var _crew: Dictionary[String, Npc] = {}
var _items: Dictionary[PhysicsItem, bool] = {}
var _claims: Dictionary[PhysicsItem, Npc] = {}
## Items a player has carried and set down. The crew never take these, so nothing a player is working with
## disappears from under them.
var _player_items: Dictionary[PhysicsItem, bool] = {}
var _finished_steps: Dictionary[StringName, bool] = {}
var _pa_serial: int = 0
var _say_serials: Dictionary[Npc, int] = {}

# the step being taught
var _step: StringName = &""
var _step_actions: Array[String] = []
var _step_done: bool = false
var _progress: Dictionary[Player, Dictionary] = {}
var _connections: Array[Array] = []
var _poll: Callable = Callable()

# step trackers
var _sort_was_grabbing: bool = false
var _sort_last_radius: float = 0.0
var _held_purity: Dictionary[Player, int] = {}
var _player_ores: Dictionary[Player, Array] = {}
var _pump_repairers: Dictionary[Interactable, Player] = {}
var _pump_break_timer: float = -1.0
var _forge_owners: Array[Player] = []
var _last_pilot: Player = null

func _physics_process(delta: float) -> void:
	ticked.emit(delta)
	if _poll.is_valid():
		_poll.call()

## Starts the tutorial, or with run_tutorial off, just the PA welcome. players and viewports line up by index.
func begin(players: Array[Player], viewports: Array[Viewport], hud_scale: float, run_tutorial: bool) -> void:
	_players = players
	if not _dialogue.load_file(dialogue_path):
		push_warning("Tutorial dialogue could not be loaded from " + dialogue_path)
	for i: int in players.size():
		var hud: TutorialHud = hud_scene.instantiate() as TutorialHud
		add_child(hud)
		hud.setup(players[i], viewports[i], hud_scale)
		_huds.append(hud)
	if not run_tutorial:
		_run_skipped()
		return
	_nav.build(tile_map, nav_wall_cost, nav_sight_step)
	_track_items()
	_spawn_crew()
	_run()

#region Flow

func _run_skipped() -> void:
	real_run_started.emit()
	await _pa_say(_dialogue.get_pa_lines("skip_welcome"))

func _run() -> void:
	for npc: Npc in _crew.values():
		npc.start_brain()
	await _pa_say(_dialogue.get_pa_lines("welcome"))
	for step: StringName in STEP_ORDER:
		await _run_step(step)
	await _blowout()

func _run_step(step: StringName) -> void:
	var npc: Npc = _crew[STEP_OWNERS[step]]
	var job: NpcJob = npc.get_job(step)
	await npc.take_control()
	await _before_call(step, npc)
	var station_name: String = _dialogue.get_station_name(step)
	_set_target(job.get_station_position(), station_name)
	_pa_say(_dialogue.get_step_lines(step, "call"))
	var walked: Array[bool] = [false]
	_walk_crew_to(npc, job, walked)
	var since: float = 0.0
	while not _is_any_player_near(job.get_station_position(), arrival_radius):
		since += await ticked
		_set_target(job.get_station_position(), station_name)
		if since >= reminder_interval:
			since = 0.0
			_pa_say(_dialogue.get_step_lines(step, "call"))
	var waited: float = 0.0
	while not walked[0] and waited < crew_arrive_timeout:
		waited += await ticked
	await _crew_say(npc, _dialogue.get_step_lines(step, "explain"))
	await _before_demo(step, npc)
	for _attempt: int in demo_attempts:
		npc.cancel()
		if await job.demo(npc):
			break
		npc.leave_station()
		await _wait(demo_retry_wait)
	npc.cancel()
	npc.leave_station()
	await _crew_say(npc, _dialogue.get_step_lines(step, "demo"))
	_start_tracking(step)
	await _after_demo(step, npc)
	_crew_say(npc, _dialogue.get_step_lines(step, "ask"))
	since = 0.0
	while not _step_done:
		since += await ticked
		_set_target(job.get_station_position(), station_name)
		if since >= reminder_interval:
			since = 0.0
			_refresh_step(step, npc)
			var waiting: Array[String] = _dialogue.get_step_lines(step, "waiting")
			_crew_say(npc, waiting if _is_step_blocked(step) and not waiting.is_empty() else _dialogue.get_step_lines(step, "remind"))
	_stop_tracking()
	_clear_target()
	_finished_steps[step] = true
	npc.hand_off(step)
	await _crew_say(npc, _dialogue.get_step_lines(step, "handoff"))
	if npc.has_handed_off_everything():
		_send_to_forge(npc)
	else:
		npc.release_control()

## Scripted malfunctions that players get called to.
func _before_call(step: StringName, npc: Npc) -> void:
	npc.drop_held()
	match step:
		&"life_support":
			_clog_filter()
			await _pa_say(_dialogue.get_pa_lines("first_malfunction"))
		&"fire":
			_ignite(fire_demo_cells)
		&"comms":
			if comms_panel.get_pending_count() == 0:
				comms_panel.start_check_in()

## Setup the demonstration needs.
func _before_demo(step: StringName, npc: Npc) -> void:
	match step:
		&"capsule_filling":
			await _fetch_capsules(npc)
		&"navigation":
			_place_waypoint()
		&"life_support":
			if life_support.get_installed_dirtiness() < life_support.dirty_threshold:
				_clog_filter()

## Resets the station for the players after the demonstration.
func _after_demo(step: StringName, npc: Npc) -> void:
	match step:
		&"life_support":
			_clog_filter()
			await _crew_say(npc, _dialogue.get_step_lines(step, "clog"))
		&"fire":
			_ignite(fire_cells)
			await _crew_say(npc, _dialogue.get_step_lines(step, "ignite"))
		&"comms":
			if comms_panel.get_pending_count() == 0:
				comms_panel.start_check_in()
			await _crew_say(npc, _dialogue.get_step_lines(step, "check_in"))
		&"navigation":
			_place_waypoint()

## Called now and then while players work: brings back anything the lesson needs that got used up.
func _refresh_step(step: StringName, npc: Npc) -> void:
	match step:
		&"life_support":
			if life_support.get_filter_slot().has_filter and life_support.get_installed_dirtiness() < life_support.dirty_threshold:
				_clog_filter()
				_crew_say(npc, _dialogue.get_step_lines(step, "clog"))
		&"fire":
			if fire_system.get_burning_tile_count() == 0:
				_ignite(fire_cells)
				_crew_say(npc, _dialogue.get_step_lines(step, "ignite"))
		&"comms":
			if comms_panel.get_pending_count() == 0:
				comms_panel.start_check_in()
		&"navigation":
			if not simulation.has_waypoint():
				_place_waypoint()

## True if the lesson can't go on until something else happens on the ship, so the crew asks for help instead.
func _is_step_blocked(step: StringName) -> bool:
	match step:
		&"sorting":
			return get_sorter_items().is_empty()
		&"refinery", &"forge":
			return find_items(ShipItems.STATUS_UNREFINED, null).is_empty() and not _is_human_holding(ShipItems.STATUS_UNREFINED)
		&"capsule_filling":
			return int(refining_unit.refined_ore) <= 0
		&"navigation":
			return int(engine_unit.fuel_available) <= 0 and simulation.get_ship_speed() <= 1.0
		&"engine":
			for item: PhysicsItem in find_items(ShipItems.STATUS_CAPSULE, null):
				if int(item.item.get("Purity", 0)) > 0:
					return false
			return not _is_human_holding(ShipItems.STATUS_CAPSULE)
	return false

func _walk_crew_to(npc: Npc, job: NpcJob, walked: Array[bool]) -> void:
	await npc.walk_to(job.get_station_position(), crew_stand_distance)
	walked[0] = true

## The engineer brings empty canisters from the engine room, and a partly full one from an engine slot.
func _fetch_capsules(npc: Npc) -> void:
	var spot: Vector2 = refining_unit.output_terminal.global_position
	var near_empty: int = 0
	var has_partial: bool = false
	for item: PhysicsItem in find_items(ShipItems.STATUS_CAPSULE, npc):
		var purity: int = int(item.item.get("Purity", 0))
		if item.global_position.distance_to(spot) <= fetch_near_distance:
			if purity == 0:
				near_empty += 1
			elif purity < 100:
				has_partial = true
	while near_empty < fetch_empty_capsules:
		var empty: PhysicsItem = _find_capsule_away_from(spot, npc, true)
		if empty == null or not await _carry_to(npc, empty, spot):
			break
		near_empty += 1
	if not has_partial:
		var partial: PhysicsItem = _find_capsule_away_from(spot, npc, false)
		if partial != null:
			await _carry_to(npc, partial, spot)
		else:
			await _take_partial_from_engine(npc, spot)

func _carry_to(npc: Npc, item: PhysicsItem, spot: Vector2) -> bool:
	npc.cancel()
	claim(item, npc)
	if not await npc.pick_up(item):
		return false
	await npc.walk_to(spot, crew_stand_distance)
	var dropped: PhysicsItem = npc.drop_held()
	if dropped != null:
		claim(dropped, null)
	return true

## Takes the engine canister with the least fuel left (but some) out of its slot and carries it to spot.
func _take_partial_from_engine(npc: Npc, spot: Vector2) -> void:
	var best: Interactable = null
	var best_fuel: int = 100
	for placeholder: Control in engine_unit.capsules:
		var fuel: int = int(placeholder.capsule["fuel_left"])
		if placeholder.capsule_grabber.activated and fuel > 0 and fuel < best_fuel:
			best_fuel = fuel
			best = placeholder.capsule_grabber
	if best == null:
		return
	npc.cancel()
	if not await npc.use_and_wait(best, crew_station_timeout) or npc.is_holding_nothing():
		return
	await npc.walk_to(spot, crew_stand_distance)
	var dropped: PhysicsItem = npc.drop_held()
	if dropped != null:
		claim(dropped, null)

func _find_capsule_away_from(spot: Vector2, npc: Npc, empty_only: bool) -> PhysicsItem:
	var best: PhysicsItem = null
	var best_distance: float = INF
	for item: PhysicsItem in find_items(ShipItems.STATUS_CAPSULE, npc):
		var purity: int = int(item.item.get("Purity", 0))
		if purity >= 100 or (empty_only and purity > 0) or (not empty_only and purity == 0):
			continue
		if item.global_position.distance_to(spot) <= fetch_near_distance:
			continue
		var distance: float = item.global_position.distance_to(npc.global_position)
		if distance < best_distance:
			best_distance = distance
			best = item
	return best

func _clog_filter() -> void:
	if life_support.installed_filter.is_empty():
		return
	ShipItems.set_filter_dirtiness(life_support.installed_filter, clog_dirtiness, life_support.dirty_threshold)

func _ignite(cells: Array[Vector2i]) -> void:
	for cell: Vector2i in cells:
		if _nav.is_floor_at(_nav.get_cell_center(cell)) and not fire_system.is_burning(cell):
			fire_system.ignite(cell)

## Puts a waypoint ahead of the ship, a little off the line to planet B.
func _place_waypoint() -> void:
	var to_b: Vector2 = simulation.planet_b_position - simulation.ship_position
	var direction: Vector2 = to_b.normalized().rotated(deg_to_rad(waypoint_side_angle_degrees))
	simulation.set_waypoint(simulation.ship_position + direction * minf(waypoint_distance, to_b.length()), waypoint_radius)

#endregion

#region Completion tracking

func _start_tracking(step: StringName) -> void:
	_step = step
	_step_done = false
	_progress.clear()
	_step_actions = _dialogue.get_action_keys(step)
	_last_pilot = null
	_held_purity.clear()
	_player_ores.clear()
	_pump_repairers.clear()
	_pump_break_timer = -1.0
	_forge_owners.clear()
	_update_task_lists()
	match step:
		&"scanner":
			_listen(simulation.asteroid_scanned, func(_asteroid: BridgeAsteroid) -> void: _mark(scanner_screen.current_player, "scan"))
		&"harvesting":
			_listen(simulation.asteroid_harvested, func(_data: Dictionary) -> void: _mark(harvesting_screen.current_player, "capture"))
			_poll = _poll_harvesting
		&"sorting":
			var minigame: Node2D = sorting_unit.sorting_minigame
			_sort_was_grabbing = minigame.grabber.grabbing
			_sort_last_radius = minigame.grabber.claw_max_radius
			var scan_area: Area2D = minigame.grabber.get_node("ScanArea")
			_listen(scan_area.purity_read, func(_body: PhysicsItem) -> void: _mark(_get_sorter_player(), "read_purity"))
			_listen(minigame.suction_to_refining.suction_tube_entered, func(_item: Dictionary) -> void: _mark(_get_sorter_player(), "send_refining"))
			_listen(minigame.suction_trash.suction_tube_entered, func(_item: Dictionary) -> void: _mark(_get_sorter_player(), "send_trash"))
			_poll = _poll_sorting
		&"life_support":
			var slot: FilterSlot = life_support.get_filter_slot()
			# the life support unit hands the filter over before this runs, so check the one now held
			_listen(slot.filter_removal_requested, func(player: Player) -> void:
				if ShipItems.get_filter_dirtiness(player.item_manager.item_being_held) >= life_support.dirty_threshold:
					_mark(player, "remove_clogged"))
			_listen(slot.filter_inserted, func(item: Dictionary) -> void:
				if ShipItems.get_filter_dirtiness(item) < life_support.dirty_threshold:
					_mark(slot.current_player, "install_clean"))
			var cleaner_input: Interactable = filter_cleaner.input_terminal
			_listen(cleaner_input.item_added, func(_item: Dictionary) -> void: _mark(cleaner_input.current_player, "clean_dirty"))
		&"refinery":
			var input: Interactable = refining_unit.input_terminal
			_listen(input.item_added, func(item: Dictionary) -> void:
				var player: Player = input.current_player
				if _is_human(player):
					_player_ores.get_or_add(player, []).append(item)
					_mark(player, "deposit"))
			for pump: Interactable in _get_pumps():
				_listen(pump.interaction_started, _on_pump_used.bind(pump))
				_listen(pump.pump_broken_toggled, _on_pump_broken_toggled.bind(pump))
			_listen(refining_unit.process_box.ore_refined, _on_ore_refined)
			_poll = _poll_refinery
		&"fire":
			_poll = _poll_fire
		&"capsule_filling":
			for player: Player in _players:
				_held_purity[player] = _get_held_capsule_purity(player)
			_listen(refining_unit.output_terminal.add_capsule, _on_capsule_filled)
			_poll = _poll_capsules
		&"engine":
			for placeholder: Control in engine_unit.capsules:
				var slot: Interactable = placeholder.capsule_grabber
				_listen(slot.capsule_grabbed, func(player: Player) -> void: _mark(player, "remove_used"))
				_listen(slot.capsule_added, func(item: Dictionary) -> void:
					if int(item.get("Purity", 0)) > 0:
						_mark(slot.current_player, "load_filled"))
		&"comms":
			_listen(comms_panel.check_in_resolved, func() -> void: _mark(comms_panel.current_player, "check_in"))
		&"forge":
			var forge_input: Interactable = forge.input_terminal
			_listen(forge_input.item_added, func(_item: Dictionary) -> void: _forge_owners.append(forge_input.current_player))
			_listen(forge.item_finished, func(_item: Dictionary) -> void:
				if not _forge_owners.is_empty():
					_mark(_forge_owners.pop_front(), "forge_plate"))
		&"navigation":
			_listen(navigation_screen.view_changed, func(view: NavigationScreen.View) -> void:
				_mark(navigation_screen.current_player, "view_radar" if view == NavigationScreen.View.RADAR else "view_route"))
			_listen(simulation.waypoint_reached, _on_waypoint_reached)
			_poll = _poll_navigation

func _stop_tracking() -> void:
	for connection: Array in _connections:
		var sig: Signal = connection[0]
		var callable: Callable = connection[1]
		if sig.is_connected(callable):
			sig.disconnect(callable)
	_connections.clear()
	_poll = Callable()
	_step = &""
	simulation.clear_waypoint()
	for hud: TutorialHud in _huds:
		hud.hide_tasks()

func _listen(sig: Signal, callable: Callable) -> void:
	sig.connect(callable)
	_connections.append([sig, callable])

## Ticks action off for player. Only real players count. The step is done once one player has every action.
func _mark(player: Player, action: String) -> void:
	if _step == &"" or not _is_human(player) or not _step_actions.has(action):
		return
	var done: Dictionary = _progress.get_or_add(player, {})
	if done.has(action):
		return
	done[action] = true
	_update_task_lists()
	if done.size() >= _step_actions.size():
		_step_done = true

func _has_marked(player: Player, action: String) -> bool:
	return _progress.has(player) and _progress[player].has(action)

func _update_task_lists() -> void:
	var title: String = _dialogue.get_station_name(_step)
	var tasks: Array[String] = []
	for action: String in _step_actions:
		tasks.append(_dialogue.get_action_text(_step, action))
	for i: int in _huds.size():
		var done: Array[bool] = []
		for action: String in _step_actions:
			done.append(i < _players.size() and _has_marked(_players[i], action))
		_huds[i].show_tasks(title, tasks, done)

func _poll_harvesting() -> void:
	var player: Player = harvesting_screen.current_player
	if not _is_human(player):
		return
	if absf(simulation.get_arm_swing_input()) > 0.1:
		_mark(player, "swing")
	if simulation.get_arm_extend_input() > 0.1:
		_mark(player, "extend")
	if simulation.is_suction_active():
		_mark(player, "suction")

func _get_sorter_player() -> Player:
	return sorting_unit.control_terminal.current_player

func _poll_sorting() -> void:
	var grabber: CharacterBody2D = sorting_unit.sorting_minigame.grabber
	var player: Player = _get_sorter_player()
	var grabbing: bool = grabber.grabbing
	var radius: float = grabber.claw_max_radius
	if _is_human(player):
		if grabbing and not _sort_was_grabbing:
			_mark(player, "close_claw")
		elif not grabbing and _sort_was_grabbing:
			_mark(player, "open_claw")
		if radius > _sort_last_radius:
			_mark(player, "wide_claw")
		if Input.is_action_pressed(player.get_input().X):
			_mark(player, "spin")
	_sort_was_grabbing = grabbing
	_sort_last_radius = radius

func _get_pumps() -> Array[Interactable]:
	var pumps: Array[Interactable] = []
	for child: Node in refining_unit.process_box.pump_terminals.get_children():
		if child is Interactable:
			pumps.append(child)
	return pumps

func _on_pump_used(player: Player, pump: Interactable) -> void:
	if not _is_human(player):
		return
	if pump.pump_is_broken:
		_pump_repairers[pump] = player
	elif pump.pump_being_overclocked:
		_mark(player, "overclock")
		if _pump_break_timer < 0.0 and not _is_any_pump_broken():
			_pump_break_timer = pump_break_delay

func _on_pump_broken_toggled(broken: bool, pump: Interactable) -> void:
	if not broken and _pump_repairers.has(pump):
		_mark(_pump_repairers[pump], "repair")
		_pump_repairers.erase(pump)

func _on_ore_refined(_amount: int) -> void:
	var queue: Array = refining_unit.process_box.unrefined_ore_queue
	for player: Player in _player_ores.keys():
		for ore: Dictionary in _player_ores[player]:
			if not queue.any(func(queued: Dictionary) -> bool: return is_same(queued, ore)):
				_mark(player, "refine")
				break

## Breaks a pump on cue once a player has overclocked one.
func _poll_refinery() -> void:
	if _pump_break_timer < 0.0:
		return
	_pump_break_timer -= get_physics_process_delta_time()
	if _pump_break_timer > 0.0:
		return
	_pump_break_timer = -1.0
	if _is_any_pump_broken():
		return
	var pumps: Array[Interactable] = _get_pumps()
	var target: Interactable = pumps[0]
	for pump: Interactable in pumps:
		if pump.pump_being_overclocked and not pump.is_interacting():
			target = pump
	if target.is_interacting():
		return
	target.break_pump()
	_crew_say(_crew["processor"], _dialogue.get_step_lines(&"refinery", "break"))

func _is_any_pump_broken() -> bool:
	for pump: Interactable in _get_pumps():
		if pump.pump_is_broken:
			return true
	return false

func _poll_fire() -> void:
	var fire_out: bool = fire_system.get_burning_tile_count() == 0
	for player: Player in _players:
		if not _is_human(player):
			continue
		if ShipItems.has_status(player.item_manager.item_being_held, ShipItems.STATUS_EXTINGUISHER):
			_mark(player, "extinguisher")
		if fire_out and _has_marked(player, "extinguisher"):
			_mark(player, "extinguish_all")

func _poll_capsules() -> void:
	for player: Player in _players:
		_held_purity[player] = _get_held_capsule_purity(player)

## The output terminal fills first (the refinery connected earlier), so the held canister already has its new fuel.
func _on_capsule_filled(player: Player) -> void:
	var before: int = _held_purity.get(player, -1)
	var after: int = _get_held_capsule_purity(player)
	if before == 0 and after > 0:
		_mark(player, "fill_empty")
	elif before > 0 and before < 100 and after > before:
		_mark(player, "top_up")
	_held_purity[player] = after

func _get_held_capsule_purity(player: Player) -> int:
	var held: Dictionary = player.item_manager.item_being_held
	return int(held.get("Purity", 0)) if ShipItems.has_status(held, ShipItems.STATUS_CAPSULE) else -1

func _poll_navigation() -> void:
	var player: Player = navigation_screen.current_player
	if not _is_human(player):
		return
	_last_pilot = player
	if absf(simulation.get_turn_input()) > 0.1:
		_mark(player, "steer")
	if simulation.is_boosting():
		_mark(player, "boost")
	if simulation.is_reversing():
		_mark(player, "reverse")

func _on_waypoint_reached(_position: Vector2) -> void:
	var player: Player = navigation_screen.current_player
	_mark(player if _is_human(player) else _last_pilot, "waypoint")
	if not _step_done:
		_place_waypoint()

#endregion

#region Blowout

func _send_to_forge(npc: Npc) -> void:
	var index: int = CREW_IDS.find(npc.crew_id)
	var cell: Vector2i = forge_waiting_cells[clampi(index, 0, forge_waiting_cells.size() - 1)]
	_crew_say(npc, _dialogue.get_crew_lines(npc.crew_id, "to_forge"))
	var everyone_done: bool = true
	for crew_member: Npc in _crew.values():
		if not crew_member.has_handed_off_everything():
			everyone_done = false
	if everyone_done:
		_pa_say(_dialogue.get_pa_lines("crew_to_forge"))
	for _attempt: int in 3:
		npc.cancel()
		if await npc.walk_to(_nav.get_cell_center(cell), crew_drop_distance) or not is_instance_valid(npc):
			return

func _is_crew_in_forge() -> bool:
	for npc: Npc in _crew.values():
		if not is_instance_valid(npc) or not forge_room_cells.has_point(_nav.get_cell(npc.global_position)):
			return false
	return true

func _blowout() -> void:
	var waited: float = 0.0
	var since_line: float = 0.0
	while not _is_crew_in_forge() and waited < forge_gather_timeout:
		var delta: float = await ticked
		waited += delta
		since_line += delta
		if since_line >= forge_waiting_line_interval:
			since_line = 0.0
			var npc: Npc = _crew[CREW_IDS.pick_random()]
			_crew_say(npc, _dialogue.get_crew_lines(npc.crew_id, "waiting"))
	await _wait(blowout_delay)
	screen_shake.impact(impact_strength)
	MusicManager.play_stinger(&"stinger_alarm")
	var breach: HullBreach = hull_breaches.open_breach_at(breach_cell, breach_side)
	if breach == null:
		breach = hull_breaches.open_breach(breach_side)
	if breach != null:
		breach.pull_players = false
	for npc: Npc in _crew.values():
		_crew_say(npc, _dialogue.get_crew_lines(npc.crew_id, "blowout"))
	await _wait(blowout_shout_time)
	for npc: Npc in _crew.values():
		if is_instance_valid(npc):
			var target: Vector2 = breach.global_position if breach != null else _nav.get_cell_center(breach_cell)
			var outward: Vector2 = breach.outward_direction if breach != null else Vector2.RIGHT
			npc.begin_blowout(target, outward)
	_crew.clear()
	_claims.clear()
	_say_serials.clear()
	real_run_started.emit()
	if breach == null:
		_finish()
		return
	_restore_player_pull(breach)
	await _patch(breach)

func _restore_player_pull(breach: HullBreach) -> void:
	await _wait(blowout_player_immunity)
	if is_instance_valid(breach):
		breach.pull_players = true

## Points players at a hull plate, then at the breach, until it is patched.
func _patch(breach: HullBreach) -> void:
	var patched: Array[bool] = [false]
	breach.repaired.connect(func(_breach: HullBreach) -> void: patched[0] = true)
	var breach_position: Vector2 = breach.global_position
	_pa_say(_dialogue.get_pa_lines("blowout"))
	var since: float = 0.0
	var told_patch: bool = false
	var elapsed: float = 0.0
	while not patched[0] and is_instance_valid(breach):
		var delta: float = await ticked
		elapsed += delta
		since += delta
		if not told_patch and _pa_serial_done():
			told_patch = true
			since = 0.0
			_pa_say(_dialogue.get_pa_lines("patch"))
		elif told_patch and since >= patch_reminder_interval:
			since = 0.0
			var reminders: Array[String] = _dialogue.get_pa_lines("patch_reminder")
			if not reminders.is_empty():
				var reminder: Array[String] = [reminders.pick_random()]
				_pa_say(reminder)
		if _is_human_holding(ShipItems.STATUS_HULL_PLATE):
			_set_target(breach_position, "Breach")
		else:
			var plate: PhysicsItem = find_nearest_item(ShipItems.STATUS_HULL_PLATE, forge.global_position, null)
			_set_target(plate.global_position if plate != null else breach_position, "Hull Plate" if plate != null else "Breach")
	_finish()

func _finish() -> void:
	_clear_target()
	TutorialSave.mark_completed()
	await _pa_say(_dialogue.get_pa_lines("complete"))
	completed.emit()

#endregion

#region Crew and items

func _spawn_crew() -> void:
	var colors: Dictionary[String, Color] = {"pilot": pilot_color, "processor": processor_color, "engineer": engineer_color}
	var spawns: Dictionary[String, Vector2] = {"pilot": pilot_spawn, "processor": processor_spawn, "engineer": engineer_spawn}
	for i: int in CREW_IDS.size():
		var id: String = CREW_IDS[i]
		var npc: Npc = npc_scene.instantiate() as Npc
		npc.crew_id = id
		npc.suit_color = colors[id]
		add_child(npc)
		npc.global_position = _nav.get_cell_center(_nav.get_nearest_floor_cell(_nav.get_cell(spawns[id])))
		npc.setup(self, first_crew_player_number + i, _nav, _dialogue.get_crew_title(id))
		_crew[id] = npc
	var pilot: Npc = _crew["pilot"]
	pilot.add_job(JobScanner.new(self, &"scanner"))
	pilot.add_job(JobHarvesting.new(self, &"harvesting"))
	pilot.add_job(JobNavigation.new(self, &"navigation"))
	var processor: Npc = _crew["processor"]
	processor.add_job(JobSorting.new(self, &"sorting"))
	processor.add_job(JobRefinery.new(self, &"refinery"))
	processor.add_job(JobForge.new(self, &"forge"))
	var engineer: Npc = _crew["engineer"]
	engineer.add_job(JobLifeSupport.new(self, &"life_support"))
	engineer.add_job(JobFire.new(self, &"fire"))
	engineer.add_job(JobCapsuleFilling.new(self, &"capsule_filling"))
	engineer.add_job(JobEngine.new(self, &"engine"))
	engineer.add_job(JobComms.new(self, &"comms"))

func _track_items() -> void:
	for node: Node in get_parent().find_children("*", "", true, false):
		_on_node_added(node)
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(node: Node) -> void:
	var item: PhysicsItem = node as PhysicsItem
	if item == null or _items.has(item):
		return
	_items[item] = true
	if _was_dropped_by_player(item):
		_player_items[item] = true
	# items that get moved to a new parent leave and enter the tree again, so connect only once
	var on_exited: Callable = _on_item_exited.bind(item)
	if not item.tree_exited.is_connected(on_exited):
		item.tree_exited.connect(on_exited)

func _on_item_exited(item: PhysicsItem) -> void:
	_items.erase(item)
	_claims.erase(item)
	# moving to a new parent also leaves the tree, so only forget player items that are gone for good
	if not is_instance_valid(item) or item.is_queued_for_deletion():
		_player_items.erase(item)

## True if item was just dropped by a player: a player's drop lands under that player's item manager.
func _was_dropped_by_player(item: PhysicsItem) -> bool:
	var holder: Node = item.get_parent()
	var player: Player = holder.get_parent() as Player if holder != null else null
	return player != null and player.is_controlled_by_player() and holder == player.item_manager

## Loose items on the ship (not in the sorter) with status. For a crew member (npc not null), leaves out items
## another crew member is going for and items a player set down.
func find_items(status: String, npc: Npc) -> Array[PhysicsItem]:
	var found: Array[PhysicsItem] = []
	var viewport: Viewport = get_viewport()
	for item: PhysicsItem in _items.keys():
		if not is_instance_valid(item) or not item.is_inside_tree() or item.get_viewport() != viewport:
			continue
		if not ShipItems.has_status(item.item, status):
			continue
		var claimer: Npc = _claims.get(item)
		if claimer != null and claimer != npc and is_instance_valid(claimer):
			continue
		if npc != null and _player_items.has(item):
			continue
		found.append(item)
	return found

func find_nearest_item(status: String, from: Vector2, npc: Npc) -> PhysicsItem:
	var best: PhysicsItem = null
	var best_distance: float = INF
	for item: PhysicsItem in find_items(status, npc):
		var distance: float = item.global_position.distance_squared_to(from)
		if distance < best_distance:
			best_distance = distance
			best = item
	return best

## Ore waiting in the sorter.
func get_sorter_items() -> Array[PhysicsItem]:
	var found: Array[PhysicsItem] = []
	var minigame: Node = sorting_unit.sorting_minigame
	for item: PhysicsItem in _items.keys():
		if is_instance_valid(item) and minigame.is_ancestor_of(item):
			found.append(item)
	return found

## Ore the processor leaves in the sorter for players to learn on.
func get_sorter_reserve() -> int:
	return 0 if _finished_steps.has(&"sorting") else crew_sorter_lesson_reserve

## Loose ore the crew leaves alone for lessons still coming.
func get_loose_ore_reserve(_station: StringName) -> int:
	var reserve: int = 0
	for step: StringName in [&"refinery", &"forge"]:
		if not _finished_steps.has(step):
			reserve += crew_ore_per_lesson
	return reserve

## Marks item as taken by npc so other crew members leave it alone. A null npc clears the claim.
func claim(item: PhysicsItem, npc: Npc) -> void:
	if npc == null:
		_claims.erase(item)
	else:
		_claims[item] = npc

func release_claims(npc: Npc) -> void:
	for item: PhysicsItem in _claims.keys():
		if _claims[item] == npc:
			_claims.erase(item)

## Where items the crew drops go, so they stay when the crew leaves.
func get_item_parent() -> Node:
	return get_parent()

func get_storage_position() -> Vector2:
	return storage_position

#endregion

#region Talking and helpers

## Shows lines one after another on every player's PA banner, then hides it. A newer call takes over.
func _pa_say(lines: Array[String]) -> void:
	_pa_serial += 1
	var serial: int = _pa_serial
	var speaker: String = _dialogue.get_pa_speaker()
	for line: String in lines:
		for hud: TutorialHud in _huds:
			hud.show_pa(speaker, line)
		await _wait(_get_line_time(line))
		if serial != _pa_serial:
			return
	for hud: TutorialHud in _huds:
		hud.hide_pa()

## True once the last PA call has finished all its lines.
func _pa_serial_done() -> bool:
	for hud: TutorialHud in _huds:
		if hud.is_pa_visible():
			return false
	return true

## Shows lines one after another in npc's speech bubble, then hides it. A newer call for the same npc takes over.
func _crew_say(npc: Npc, lines: Array[String]) -> void:
	if not is_instance_valid(npc):
		return
	var serial: int = _say_serials.get(npc, 0) + 1
	_say_serials[npc] = serial
	for line: String in lines:
		if not is_instance_valid(npc):
			return
		npc.show_line(line)
		await _wait(_get_line_time(line))
		if not is_instance_valid(npc) or _say_serials.get(npc, 0) != serial:
			return
	npc.hide_line()

## The players taking the tutorial.
func get_players() -> Array[Player]:
	return _players

## Shows a crew member's line in a speech bubble on every player's screen.
func show_crew_line(npc: Npc, crew_title: String, text: String, tint: Color) -> void:
	for hud: TutorialHud in _huds:
		hud.show_bubble(npc, crew_title, text, tint)

func hide_crew_line(npc: Npc) -> void:
	for hud: TutorialHud in _huds:
		hud.hide_bubble(npc)

func _get_line_time(line: String) -> float:
	return line_base_seconds + (line.length() * line_seconds_per_character if scale_lines_by_length else 0.0)

func _wait(seconds: float) -> void:
	var elapsed: float = 0.0
	while elapsed < seconds:
		elapsed += await ticked

func _set_target(world_position: Vector2, text: String) -> void:
	for hud: TutorialHud in _huds:
		hud.set_target(world_position, text)

func _clear_target() -> void:
	for hud: TutorialHud in _huds:
		hud.clear_target()

func _is_human(player: Player) -> bool:
	return player != null and is_instance_valid(player) and player.is_controlled_by_player()

func _is_any_player_near(point: Vector2, radius: float) -> bool:
	for player: Player in _players:
		if player.global_position.distance_to(point) <= radius:
			return true
	return false

func _is_human_holding(status: String) -> bool:
	for player: Player in _players:
		if ShipItems.has_status(player.item_manager.item_being_held, status):
			return true
	return false

#endregion
