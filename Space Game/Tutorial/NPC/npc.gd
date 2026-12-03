## A tutorial crew member. Uses the player scene and moves, carries items and runs stations through the same code
## players use: it is a Player whose buttons come from an NpcController instead of a real controller.
## On its own it juggles the stations (jobs) it hasn't handed off yet, picking the most urgent one each time.
## The tutorial can take control to have it demonstrate a station, then hand that station off for good.
## Most actions here are coroutines that return false if they were cancelled or failed.
class_name Npc extends Player

## Emitted every physics frame, before the character moves. Coroutines wait on this, so they pause with the game.
signal ticked(delta: float)
## Emitted when the crew member has been pulled out of the ship, right before it is removed.
signal left_ship(npc: Npc)

## Which crew member this is in the dialogue file, like "engineer".
@export var crew_id: String = "engineer"
## Suit color. Keep it distinct from every player's tint.
@export var suit_color: Color = Color(0.7, 0.4, 1.0)
## Collision radius of the crew member's body, in pixels.
@export var body_radius: float = 40.0

@export_group("Walking")
## Within this many pixels of a path point, the next point is used.
@export var path_point_reach: float = 28.0
## Stick strength is scaled down within this many pixels of the destination, so the crew member doesn't overshoot.
@export var slow_down_distance: float = 90.0
## Least stick strength while slowing down.
@export_range(0.05, 1.0) var min_stick: float = 0.35
## Moving less than this many pixels in stuck_time counts as stuck, and the path is found again.
@export var stuck_distance: float = 6.0
## Seconds without progress before finding the path again.
@export var stuck_time: float = 0.8
## Stuck this many times in a row on one walk gives up the walk.
@export var max_stuck_repaths: int = 4
## Seconds a single walk can take before giving up.
@export var walk_timeout: float = 40.0
## A followed node that moves this many pixels gets a fresh path.
@export var follow_repath_distance: float = 64.0

@export_group("Bumping")
## A crew member blocked by someone while walking steers this much to the side to get around them.
@export_range(0.0, 1.0) var sidestep_strength: float = 0.8
## Seconds someone can stay pressed against this crew member before the two pass through each other, so the
## crew never traps anyone.
@export var pass_through_time: float = 0.7
## Once passing through, the two become solid again when this many pixels apart.
@export var pass_through_clear_distance: float = 90.0

@export_group("Buttons")
## Seconds a tapped button stays held, long enough for every station to see it.
@export var tap_hold_time: float = 0.12
## Seconds between taps.
@export var tap_gap_time: float = 0.12

@export_group("Jobs")
## Seconds of rest between jobs.
@export var rest_between_jobs: float = 0.6
## Seconds to wait before looking again when there is nothing to do.
@export var idle_wait: float = 1.5

@export_group("Blowout")
## How fast the breach pulls the crew member toward it, in pixels per second squared.
@export var blowout_acceleration: float = 900.0
## Fastest the crew member flies toward and out of the breach, in pixels per second.
@export var blowout_max_speed: float = 1100.0
## Within this many pixels of the breach, the crew member is flung outward through it.
@export var blowout_exit_radius: float = 40.0
## Removed from the game once this many pixels outside the breach.
@export var blowout_remove_distance: float = 260.0
## How fast the crew member tumbles while being pulled out, in radians per second.
@export var blowout_spin_speed: float = 10.0

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D

## The virtual controller. Its PlayerInput is what get_input() returns.
var controller: NpcController = null
## The tutorial running this crew member. Jobs read the ship through it.
var tutorial: Tutorial = null
## Display title for speech bubbles, like "Engineer Ines".
var title: String = ""

var _nav: ShipNavigation = null
## Bumped by cancel(). Coroutines started under an older token stop.
var _token: int = 0
var _jobs: Array[NpcJob] = []
var _handed_off: Dictionary[StringName, bool] = {}
var _current_job: NpcJob = null
var _scripted: bool = false
var _brain_running: bool = false
var _blown_out: bool = false
## Seconds each body has been pressed against this crew member.
var _push_times: Dictionary[PhysicsBody2D, float] = {}
## Bodies this crew member currently passes through.
var _passing: Array[PhysicsBody2D] = []
## The body blocking the walk this frame, if any.
var _blocker: PhysicsBody2D = null
var _blowout_target: Vector2 = Vector2.ZERO
var _blowout_outward: Vector2 = Vector2.UP
var _blowout_flung: bool = false
var _blowout_velocity: Vector2 = Vector2.ZERO

var _path: PackedVector2Array = PackedVector2Array()
var _path_index: int = 0
var _walking: bool = false
var _destination: Vector2 = Vector2.ZERO
var _follow_node: Node2D = null
var _followed_at: Vector2 = Vector2.ZERO
var _stuck_timer: float = 0.0
var _stuck_from: Vector2 = Vector2.ZERO
var _stuck_count: int = 0

func _ready() -> void:
	super._ready()
	# runs before the stations every physics frame, so they see this frame's button presses
	process_physics_priority = -100
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = body_radius
	_collision_shape.shape = circle

func _exit_tree() -> void:
	_token += 1
	Player.set_input_override(player_number, null)
	if controller != null:
		controller.dispose()
		controller = null

## Sets the crew member up after it is added to the tree. number must not be used by any player (1 to 4).
func setup(new_tutorial: Tutorial, number: int, nav: ShipNavigation, crew_title: String) -> void:
	tutorial = new_tutorial
	_nav = nav
	title = crew_title
	player_number = number
	controller = NpcController.new("%s_%d" % [crew_id, number])
	Player.set_input_override(number, controller.input)
	set_suit_tint(suit_color)
	fire_system = tutorial.fire_system

## Adds a station this crew member runs until it is handed off.
func add_job(job: NpcJob) -> void:
	_jobs.append(job)

func get_job(station: StringName) -> NpcJob:
	for job: NpcJob in _jobs:
		if job.station == station:
			return job
	return null

func is_controlled_by_player() -> bool:
	return false

func get_input() -> PlayerInput:
	return controller.input if controller != null else super.get_input()

func _physics_process(delta: float) -> void:
	if _blown_out:
		_blowout_process(delta)
		return
	_update_bumping(delta)
	if current_interaction == null:
		_update_walk(delta)
	ticked.emit(delta)
	super._physics_process(delta)

#region Brain

## Starts juggling stations. Call once after setup.
func start_brain() -> void:
	if _brain_running:
		return
	_brain_running = true
	_brain_loop()

## Stops juggling and waits until the current job has wound down, so the tutorial can direct this crew member.
func take_control() -> void:
	_scripted = true
	cancel()
	while _current_job != null and is_inside_tree():
		await ticked
	leave_station()

## Goes back to juggling stations.
func release_control() -> void:
	cancel()
	leave_station()
	_scripted = false

func is_scripted() -> bool:
	return _scripted

## The crew member never uses this station again.
func hand_off(station: StringName) -> void:
	_handed_off[station] = true
	if _current_job != null and _current_job.station == station:
		cancel()

func is_handed_off(station: StringName) -> bool:
	return _handed_off.has(station)

## True once every station this crew member started with has been handed off.
func has_handed_off_everything() -> bool:
	for job: NpcJob in _jobs:
		if not _handed_off.has(job.station):
			return false
	return true

## Stops whatever coroutine is running: walks end, buttons are let go.
func cancel() -> void:
	_token += 1
	_stop_walk()
	if controller != null:
		controller.release_all()

func _brain_loop() -> void:
	while is_inside_tree() and not _blown_out:
		if _scripted:
			await ticked
			continue
		var job: NpcJob = _pick_job()
		if job == null:
			await wait(idle_wait)
			continue
		_current_job = job
		await job.run(self)
		_current_job = null
		if tutorial != null:
			tutorial.release_claims(self)
		if controller != null:
			controller.release_all()
		if not _scripted:
			leave_station()
			await wait(rest_between_jobs)

func _pick_job() -> NpcJob:
	var best: NpcJob = null
	var best_priority: float = 0.0
	for job: NpcJob in _jobs:
		if _handed_off.has(job.station):
			continue
		var priority: float = job.get_priority(self)
		if priority > best_priority:
			best_priority = priority
			best = job
	return best

#endregion

#region Talking

## Shows text in a speech bubble over this crew member on every player's screen, until hide_line() or another line.
func show_line(text: String) -> void:
	if tutorial != null:
		tutorial.show_crew_line(self, title, text, suit_color)

func hide_line() -> void:
	if tutorial != null:
		tutorial.hide_crew_line(self)

#endregion

#region Waiting and buttons

## The current cancel token. Pass it to still_valid() to check that nothing cancelled in between.
func get_token() -> int:
	return _token

func still_valid(token: int) -> bool:
	return token == _token and is_inside_tree() and not _blown_out

## Waits seconds of unpaused game time. Returns false if cancelled meanwhile.
func wait(seconds: float) -> bool:
	var token: int = _token
	var elapsed: float = 0.0
	while elapsed < seconds:
		var delta: float = await ticked
		if not still_valid(token):
			return false
		elapsed += delta
	return true

## Waits until condition returns true, or timeout seconds pass. Returns true only if the condition came true.
func wait_until(condition: Callable, timeout: float = INF) -> bool:
	var token: int = _token
	var elapsed: float = 0.0
	while not condition.call():
		if elapsed >= timeout:
			return false
		var delta: float = await ticked
		if not still_valid(token):
			return false
		elapsed += delta
	return true

## The action name for a button of the virtual controller: "A", "B", "X", "Y", "UP", "DOWN", "LEFT" or "RIGHT".
func button(button_name: String) -> String:
	return controller.input.get(button_name)

func press(button_name: String) -> void:
	controller.press(button(button_name))

func release(button_name: String) -> void:
	controller.release(button(button_name))

## Presses and lets go of a button, with a short gap after.
func tap(button_name: String) -> bool:
	press(button_name)
	if not await wait(tap_hold_time):
		return false
	release(button_name)
	return await wait(tap_gap_time)

## Like tap(), with an action name from the controller's PlayerInput instead of a button name.
func tap_action(action: String) -> bool:
	controller.press(action)
	if not await wait(tap_hold_time):
		return false
	controller.release(action)
	return await wait(tap_gap_time)

## Holds a button for seconds, then lets go.
func hold(button_name: String, seconds: float) -> bool:
	press(button_name)
	var ok: bool = await wait(seconds)
	if controller != null:
		release(button_name)
	return ok

func set_stick(stick: Vector2) -> void:
	controller.set_stick(stick)

#endregion

#region Walking

## Walks to point. Done once within arrive_distance, or as soon as done returns true.
func walk_to(point: Vector2, arrive_distance: float = 40.0, done: Callable = Callable()) -> bool:
	return await _walk(point, null, arrive_distance, done)

## Walks to node, following it if it moves.
func walk_to_node(node: Node2D, arrive_distance: float = 40.0, done: Callable = Callable()) -> bool:
	if not is_instance_valid(node):
		return false
	return await _walk(node.global_position, node, arrive_distance, done)

## Walks until target's interaction range is reached.
func walk_to_interactable(target: Interactable) -> bool:
	if not is_instance_valid(target):
		return false
	if _nearby_interactables.has(target):
		return true
	return await walk_to_node(target, 4.0, func() -> bool: return is_instance_valid(target) and _nearby_interactables.has(target))

func is_in_range_of(target: Interactable) -> bool:
	return is_instance_valid(target) and _nearby_interactables.has(target)

func _walk(point: Vector2, node: Node2D, arrive_distance: float, done: Callable) -> bool:
	var token: int = _token
	_start_walk(point, node)
	var elapsed: float = 0.0
	while true:
		if not still_valid(token):
			return false
		if node != null and not is_instance_valid(node):
			_stop_walk()
			return false
		if done.is_valid() and done.call():
			_stop_walk()
			return true
		var target: Vector2 = node.global_position if node != null else point
		if global_position.distance_to(target) <= arrive_distance:
			_stop_walk()
			return not done.is_valid() or done.call()
		if not _walking or elapsed >= walk_timeout:
			_stop_walk()
			return false
		var delta: float = await ticked
		elapsed += delta
	return false

func _start_walk(point: Vector2, node: Node2D) -> void:
	_destination = point
	_follow_node = node
	_followed_at = point
	_walking = true
	_stuck_timer = 0.0
	_stuck_from = global_position
	_stuck_count = 0
	_repath()

func _stop_walk() -> void:
	_walking = false
	_follow_node = null
	_path = PackedVector2Array()
	if controller != null:
		controller.set_stick(Vector2.ZERO)

func _repath() -> void:
	_path_index = 0
	_path = _nav.get_path_points(global_position, _destination, body_radius) if _nav != null else PackedVector2Array()
	# when the destination isn't on the floor (a terminal on a wall), finish by walking straight at it
	if _path.is_empty() or _path[_path.size() - 1] != _destination:
		_path.append(_destination)

func _update_walk(delta: float) -> void:
	if not _walking or controller == null:
		return
	if is_instance_valid(_follow_node) and _follow_node.global_position.distance_to(_followed_at) > follow_repath_distance:
		_destination = _follow_node.global_position
		_followed_at = _destination
		_repath()
	elif is_instance_valid(_follow_node):
		_destination = _follow_node.global_position
		if not _path.is_empty():
			_path[_path.size() - 1] = _destination
	while _path_index < _path.size() - 1 and global_position.distance_to(_path[_path_index]) <= path_point_reach:
		_path_index += 1
	if _path_index >= _path.size():
		controller.set_stick(Vector2.ZERO)
		return
	var point: Vector2 = _path[_path_index]
	var offset: Vector2 = point - global_position
	var strength: float = 1.0
	if _path_index == _path.size() - 1:
		strength = clampf(offset.length() / slow_down_distance, min_stick, 1.0)
	var stick: Vector2 = offset.normalized() * strength if offset.length() > 1.0 else Vector2.ZERO
	if _blocker != null and stick != Vector2.ZERO:
		# step around whoever is in the way, always passing on the same side so two crew don't mirror each other
		var away: Vector2 = global_position - _blocker.global_position
		var side: Vector2 = stick.orthogonal()
		if side.dot(away) < 0.0:
			side = -side
		stick = (stick + side * sidestep_strength).normalized() * strength
	controller.set_stick(stick)
	_check_stuck(delta)

func _check_stuck(delta: float) -> void:
	if _blocker != null:
		# blocked by someone, not by the ship: the path is fine, so wait instead of giving up
		_stuck_timer = 0.0
		_stuck_from = global_position
		return
	_stuck_timer += delta
	if _stuck_timer < stuck_time:
		return
	if global_position.distance_to(_stuck_from) < stuck_distance:
		_stuck_count += 1
		if _stuck_count > max_stuck_repaths:
			_walking = false
			controller.set_stick(Vector2.ZERO)
			return
		_repath()
	else:
		_stuck_count = 0
	_stuck_timer = 0.0
	_stuck_from = global_position

## Tracks who is pressed against this crew member, from both sides of the contact. Anyone pressed for
## pass_through_time can pass through until they are apart again.
func _update_bumping(delta: float) -> void:
	_blocker = null
	var touching: Array[PhysicsBody2D] = []
	for i: int in get_slide_collision_count():
		var body: PhysicsBody2D = get_slide_collision(i).get_collider() as PhysicsBody2D
		if body is Player and not touching.has(body):
			touching.append(body)
			_blocker = body
	if tutorial != null:
		for player: Player in tutorial.get_players():
			if not is_instance_valid(player) or touching.has(player):
				continue
			for i: int in player.get_slide_collision_count():
				if player.get_slide_collision(i).get_collider() == self:
					touching.append(player)
					break
	for body: PhysicsBody2D in _push_times.keys():
		if not touching.has(body):
			_push_times.erase(body)
	for body: PhysicsBody2D in touching:
		_push_times[body] = _push_times.get(body, 0.0) + delta
		if _push_times[body] >= pass_through_time and not _passing.has(body):
			_passing.append(body)
			add_collision_exception_with(body)
			body.add_collision_exception_with(self)
	for body: PhysicsBody2D in _passing.duplicate():
		if not is_instance_valid(body):
			_passing.erase(body)
		elif body.global_position.distance_to(global_position) > pass_through_clear_distance:
			_passing.erase(body)
			remove_collision_exception_with(body)
			body.remove_collision_exception_with(self)

#endregion

#region Stations and items

## Walks to target and starts using it. Returns false if it couldn't be reached or someone else is using it.
func use_station(target: Interactable) -> bool:
	if not await walk_to_interactable(target):
		return false
	if not is_instance_valid(target) or target.is_interacting() or not target.can_interact(self):
		return false
	return target.interact(self)

## Uses a station that ends its interaction by itself (terminals, slots), and waits until it has.
func use_and_wait(target: Interactable, timeout: float = 10.0) -> bool:
	if not await use_station(target):
		return false
	return await wait_until(func() -> bool: return current_interaction == null, timeout)

## Ends any interaction right away, like pressing B to leave.
func leave_station() -> void:
	if current_interaction != null and is_instance_valid(current_interaction):
		current_interaction.end_interaction()

## Walks to item and picks it up. Returns false if hands are full or someone else got it first.
func pick_up(item: PhysicsItem) -> bool:
	if not is_holding_nothing() or not is_instance_valid(item):
		return false
	var grab_area: Interactable = item.grab_area
	if not await walk_to_interactable(grab_area):
		return false
	if not is_instance_valid(item) or not is_instance_valid(grab_area) or not grab_area.interact(self):
		return false
	return await wait_until(func() -> bool: return current_interaction == null, 2.0) and not is_holding_nothing()

## Drops whatever is held at the crew member's feet and returns the dropped item, or null if nothing was held.
## Dropped items go to the game, not this crew member, so they stay when the crew member leaves.
func drop_held() -> PhysicsItem:
	if is_holding_nothing():
		return null
	item_manager.drop_held_item(global_position)
	var dropped: PhysicsItem = null
	for child: Node in item_manager.get_children():
		if child is PhysicsItem:
			dropped = child
			if tutorial != null:
				child.reparent(tutorial.get_item_parent())
	return dropped

func get_held_item() -> Dictionary:
	return item_manager.item_being_held

func is_holding_nothing() -> bool:
	return item_manager.item_being_held.is_empty()

func is_holding(status: String) -> bool:
	return ShipItems.has_status(item_manager.item_being_held, status)

## Turns to face point right away, so sprays and the like go that way.
func face(point: Vector2) -> void:
	if point.distance_to(global_position) > 0.5:
		_facing_angle = (point - global_position).angle()

#endregion

#region Blowout

## Gets pulled out through a breach at breach_position. outward points from the ship's inside to space through it.
## Ignores walls from here on, and is removed once outside.
func begin_blowout(breach_position: Vector2, outward: Vector2) -> void:
	cancel()
	leave_station()
	drop_held()
	_scripted = true
	_blown_out = true
	_blowout_target = breach_position
	_blowout_outward = outward.normalized()
	_blowout_velocity = velocity
	collision_mask = 0
	collision_layer = 0
	if controller != null:
		controller.release_all()

func is_blown_out() -> bool:
	return _blown_out

func _blowout_process(delta: float) -> void:
	var direction: Vector2 = _blowout_outward
	if not _blowout_flung:
		direction = global_position.direction_to(_blowout_target)
		if global_position.distance_to(_blowout_target) <= blowout_exit_radius:
			_blowout_flung = true
	_blowout_velocity = (_blowout_velocity + direction * blowout_acceleration * delta).limit_length(blowout_max_speed)
	global_position += _blowout_velocity * delta
	# Player eases the visuals toward the facing angle, so spinning the facing angle tumbles the body
	_facing_angle += blowout_spin_speed * delta
	# keep the walk animation still, like a limp body
	velocity = Vector2.ZERO
	if (global_position - _blowout_target).dot(_blowout_outward) > blowout_remove_distance:
		set_physics_process(false)
		left_ship.emit(self)
		#queue_free()

#endregion
