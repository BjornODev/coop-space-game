## One station a tutorial crew member runs until it is handed off. The crew member asks every job it still owns
## how urgent it is, runs the most urgent one, and asks again when that run returns.
## Jobs work stations only through the crew member's actions (walking, carrying, using stations, pressing buttons),
## the same way a player would.
@abstract
class_name NpcJob extends RefCounted

## Which station this is. Matches the tutorial's step ids, so handing a step off stops the job.
var station: StringName = &""
## The tutorial, for references to the ship's stations and its tuning values.
var tutorial: Tutorial = null

func _init(new_tutorial: Tutorial, new_station: StringName) -> void:
	tutorial = new_tutorial
	station = new_station

## How urgent this job is right now. 0 or less means there is nothing to do.
@abstract func get_priority(npc: Npc) -> float

## Does one round of the job, then returns. Must return soon after npc is cancelled.
@abstract func run(npc: Npc) -> void

## Shows the job once for the tutorial, while players watch. Returns false if it couldn't be done.
func demo(npc: Npc) -> bool:
	await run(npc)
	return true

## Where players are called to for this station.
@abstract func get_station_position() -> Vector2

## Screens that run while A is held (boost, suction) only listen once A has been seen let go after sitting down.
## Lets go of A and waits long enough for the station to notice. Returns false if cancelled.
func arm(npc: Npc) -> bool:
	npc.release("A")
	return await npc.wait(npc.tap_gap_time)

## Presses B to leave the station the crew member is using, and waits until it has let go.
## Everything else is let go a frame earlier, so the station sees those releases before the crew member leaves.
func leave(npc: Npc) -> void:
	if npc.current_interaction == null or npc.controller == null:
		return
	npc.set_stick(Vector2.ZERO)
	for held: String in ["A", "X", "Y"]:
		npc.release(held)
	await npc.ticked
	if npc.current_interaction == null or npc.controller == null:
		return
	npc.press("B")
	await npc.wait_until(func() -> bool: return npc.current_interaction == null, 1.0)
	if npc.controller != null:
		npc.release("B")
	npc.leave_station()
