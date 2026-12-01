## Engineer job: fills loose fuel canisters with refined ore at the capsule filling terminal, partial ones first,
## and leaves them by the terminal for the engine job to load.
class_name JobCapsuleFilling extends NpcJob

func get_station_position() -> Vector2:
	return tutorial.refining_unit.output_terminal.global_position

func get_priority(npc: Npc) -> float:
	if tutorial.refining_unit.refined_ore < tutorial.crew_min_refined_to_fill:
		return 0.0
	if tutorial.find_items(ShipItems.STATUS_CAPSULE, npc).filter(func(item: PhysicsItem) -> bool: return _get_purity(item.item) >= tutorial.crew_min_load_purity).size() >= tutorial.crew_filled_capsule_target:
		return 0.0
	return tutorial.crew_capsule_priority if find_capsule(npc, false) != null else 0.0

func run(npc: Npc) -> void:
	var capsule: PhysicsItem = find_capsule(npc, false)
	if capsule != null:
		await fill(npc, capsule)

func demo(npc: Npc) -> bool:
	var capsule: PhysicsItem = find_capsule(npc, false)
	return capsule != null and await fill(npc, capsule)

## Carries capsule to the filling terminal, fills it, and sets it down there. Returns true if it gained fuel.
func fill(npc: Npc, capsule: PhysicsItem) -> bool:
	tutorial.claim(capsule, npc)
	var before: int = _get_purity(capsule.item)
	if not await npc.pick_up(capsule):
		return false
	var filled: bool = await npc.use_and_wait(tutorial.refining_unit.output_terminal, tutorial.crew_station_timeout)
	var after: int = _get_purity(npc.get_held_item())
	var dropped: PhysicsItem = npc.drop_held()
	if dropped != null:
		tutorial.claim(dropped, null)
	return filled and after > before

## The loose canister to fill next: the fullest one that isn't full yet, or with empty_only, an empty one.
func find_capsule(npc: Npc, empty_only: bool) -> PhysicsItem:
	var best: PhysicsItem = null
	var best_purity: int = -1
	for item: PhysicsItem in tutorial.find_items(ShipItems.STATUS_CAPSULE, npc):
		var purity: int = _get_purity(item.item)
		if purity >= 100 or (empty_only and purity > 0):
			continue
		if purity > best_purity:
			best_purity = purity
			best = item
	return best

func _get_purity(item: Dictionary) -> int:
	return int(item.get("Purity", 0))
