## Finds walking paths for the tutorial crew across the ship tilemap.
## Floor tiles (tiles without collision, the same test the fire and hull systems use) are walkable; walls and empty
## space are not. Floor next to a wall costs more, so paths keep to the middle of rooms and doorways. The grid path is
## then straightened wherever a body of the crew member's size fits along the straight line.
class_name ShipNavigation extends RefCounted

var _tile_map: TileMapLayer = null
var _grid: AStarGrid2D = AStarGrid2D.new()
var _floor: Dictionary[Vector2i, bool] = {}
## Distance between line of sight samples, in pixels.
var _sight_step: float = 16.0

## Builds the grid from tile_map. wall_cost is the cost of a floor tile touching a wall, where 1 is normal.
func build(tile_map: TileMapLayer, wall_cost: float, sight_step: float) -> void:
	_tile_map = tile_map
	_sight_step = maxf(sight_step, 4.0)
	_floor.clear()
	var rect: Rect2i = tile_map.get_used_rect().grow(1)
	_grid.region = rect
	_grid.cell_size = Vector2(tile_map.tile_set.tile_size)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for cell: Vector2i in tile_map.get_used_cells():
		var data: TileData = tile_map.get_cell_tile_data(cell)
		if data != null and data.get_collision_polygons_count(0) == 0:
			_floor[cell] = true
	for x: int in range(rect.position.x, rect.end.x):
		for y: int in range(rect.position.y, rect.end.y):
			var cell: Vector2i = Vector2i(x, y)
			if not _floor.has(cell):
				_grid.set_point_solid(cell, true)
			elif _touches_wall(cell):
				_grid.set_point_weight_scale(cell, wall_cost)

func is_ready() -> bool:
	return _tile_map != null

## True if global_point is over a floor tile.
func is_floor_at(global_point: Vector2) -> bool:
	return _floor.has(get_cell(global_point))

func get_cell(global_point: Vector2) -> Vector2i:
	return _tile_map.local_to_map(_tile_map.to_local(global_point))

func get_cell_center(cell: Vector2i) -> Vector2:
	return _tile_map.to_global(_tile_map.map_to_local(cell))

## The floor cell nearest cell, searching outward up to max_rings tiles. Returns cell itself if it is floor,
## and cell if nothing was found.
func get_nearest_floor_cell(cell: Vector2i, max_rings: int = 8) -> Vector2i:
	if _floor.has(cell):
		return cell
	for ring: int in range(1, max_rings + 1):
		var best: Vector2i = cell
		var best_distance: float = INF
		for x: int in range(-ring, ring + 1):
			for y: int in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				var candidate: Vector2i = cell + Vector2i(x, y)
				if not _floor.has(candidate):
					continue
				var distance: float = Vector2(x, y).length_squared()
				if distance < best_distance:
					best_distance = distance
					best = candidate
		if best_distance < INF:
			return best
	return cell

## Global points to walk through from start to end, straightened for a body of radius clearance.
## The last point is end itself when end is on the floor, or the nearest floor tile's center when it isn't.
func get_path_points(start: Vector2, end: Vector2, clearance: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	if _tile_map == null:
		return points
	var from_cell: Vector2i = get_nearest_floor_cell(get_cell(start))
	var to_cell: Vector2i = get_nearest_floor_cell(get_cell(end))
	if not _grid.is_in_boundsv(from_cell) or not _grid.is_in_boundsv(to_cell):
		return points
	var cells: Array[Vector2i] = _grid.get_id_path(from_cell, to_cell, true)
	if cells.is_empty():
		return points
	var raw: PackedVector2Array = PackedVector2Array()
	for cell: Vector2i in cells:
		raw.append(get_cell_center(cell))
	raw[0] = start
	if is_floor_at(end):
		raw[raw.size() - 1] = end
	# string pulling: from each kept point, jump to the farthest later point that can be walked to in a straight line
	var index: int = 0
	while index < raw.size() - 1:
		var next: int = index + 1
		for candidate: int in range(raw.size() - 1, index + 1, -1):
			if has_clear_line(raw[index], raw[candidate], clearance):
				next = candidate
				break
		points.append(raw[next])
		index = next
	return points

## True if a body of radius clearance can move straight from start to end without touching a wall.
func has_clear_line(start: Vector2, end: Vector2, clearance: float) -> bool:
	var direction: Vector2 = start.direction_to(end)
	var side: Vector2 = direction.orthogonal() * clearance
	var steps: int = maxi(ceili(start.distance_to(end) / _sight_step), 1)
	for i: int in steps + 1:
		var point: Vector2 = start.lerp(end, float(i) / steps)
		if not is_floor_at(point) or not is_floor_at(point + side) or not is_floor_at(point - side):
			return false
	return true

func _touches_wall(cell: Vector2i) -> bool:
	for x: int in range(-1, 2):
		for y: int in range(-1, 2):
			if not _floor.has(cell + Vector2i(x, y)):
				return true
	return false
