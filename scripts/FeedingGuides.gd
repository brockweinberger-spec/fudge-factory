extends Control

signal feeding_area_ready

const FEEDING_SIDE_LEFT: String = "left"
const FEEDING_SIDE_RIGHT: String = "right"
const FEED_RECT_CENTER_TOP: int = 0
const FEED_RECT_LEFT_BOTTOM: int = 1
const FEED_RECT_RIGHT_BOTTOM: int = 2
const FEED_RECT_RIGHT_LOWER: int = 3

@export var layout_canvas_path: NodePath
@export var door_row_path: NodePath
@export var phone_block_path: NodePath
@export var resources_block_path: NodePath
@export var container_block_path: NodePath
@export var options_block_path: NodePath

@onready var feed_center_top: ColorRect = $Feed_CenterTop
@onready var feed_left_bottom: ColorRect = $Feed_LeftBottom
@onready var feed_right_bottom: ColorRect = $Feed_RightBottom
@onready var feed_right_lower: ColorRect = $Feed_RightLower

# --- Feeding Area Geometry API ---
# Treat the 4 feeding rectangles as a single logical region.
# These helpers operate in GLOBAL coordinates for gameplay logic (fudge, animals).
# For movement helpers, positions are TOP-LEFT positions for a rect of a given size.
# We route inside "allowed top-left" rects, meaning the feeding-area rects shrunk by
# the moving node's size so the whole node remains inside the feeding area.

func get_feeding_rects_global() -> Array[Rect2]:
	return [
		feed_center_top.get_global_rect(),
		feed_left_bottom.get_global_rect(),
		feed_right_bottom.get_global_rect(),
		feed_right_lower.get_global_rect(),
	]

func get_edge_feeding_rects_global(side: String) -> Array[Rect2]:
	match side:
		FEEDING_SIDE_LEFT:
			return [feed_left_bottom.get_global_rect()]
		FEEDING_SIDE_RIGHT:
			return [feed_right_bottom.get_global_rect()]
		_:
			return []

# Returns true if rect is fully contained within the UNION of the feeding rects.
func is_rect_fully_inside_feeding_area_global(r: Rect2) -> bool:
	return _is_rect_fully_inside_rect_union(r, get_feeding_rects_global())

func is_point_valid_for_size_global(pos: Vector2, rect_size: Vector2) -> bool:
	return is_rect_fully_inside_feeding_area_global(Rect2(pos, rect_size))

func get_allowed_top_left_rects_global(rect_size: Vector2) -> Array[Rect2]:
	# Returns the legal TOP-LEFT domains for a rect of the given size.
	# Any point inside one of these rects is a valid global_position for a node
	# whose full rect must stay inside the feeding area.
	var allowed: Array[Rect2] = []
	for fr in get_feeding_rects_global():
		var shrunk := _shrink_rect_for_top_left_space(fr, rect_size)
		if shrunk.size.x < 0.0 or shrunk.size.y < 0.0:
			continue
		allowed.append(shrunk)
	return allowed

# Find nearest position (global top-left) such that a rect of size `size`
# is fully inside the feeding area. If already valid, returns desired_pos.
func nearest_valid_pos_for_size_global(desired_pos: Vector2, rect_size: Vector2) -> Vector2:
	var desired_rect := Rect2(desired_pos, rect_size)
	if is_rect_fully_inside_feeding_area_global(desired_rect):
		return desired_pos

	var best_pos := desired_pos
	var best_dist := INF

	for allowed_rect in get_allowed_top_left_rects_global(rect_size):
		var clamped := _clamp_point_to_rect(desired_pos, allowed_rect)

		var d := clamped.distance_to(desired_pos)
		if d < best_dist:
			best_dist = d
			best_pos = clamped

	return best_pos

func get_nearest_interior_pos_for_size_global(
	desired_pos: Vector2,
	rect_size: Vector2,
	inset_px: float = 1.0
) -> Vector2:
	# Finds the nearest legal top-left point, but nudges the candidate inward so
	# callers can recover from seam/boundary placements instead of re-targeting a
	# zero-distance point that sits exactly on a feeding-area edge.
	var allowed := get_allowed_top_left_rects_global(rect_size)
	if allowed.is_empty():
		return desired_pos

	var best_pos := desired_pos
	var best_dist := INF
	for allowed_rect in allowed:
		var interior_rect := _inset_rect(allowed_rect, inset_px)
		var clamped := _clamp_point_to_rect(desired_pos, interior_rect)
		var d := clamped.distance_to(desired_pos)
		if d < best_dist:
			best_dist = d
			best_pos = clamped
	return best_pos

func describe_rect_against_feeding_area_global(r: Rect2) -> Dictionary:
	var feed_rects := get_feeding_rects_global()
	var containing_indices: Array[int] = []
	var overlapping_indices: Array[int] = []
	for i in range(feed_rects.size()):
		if _rect_contains_rect(feed_rects[i], r):
			containing_indices.append(i)
		if _rects_touch_or_overlap(feed_rects[i], r):
			overlapping_indices.append(i)
	return {
		"rect": r,
		"single_rect_inside": not containing_indices.is_empty(),
		"union_inside": _is_rect_fully_inside_rect_union(r, feed_rects),
		"containing_indices": containing_indices,
		"overlap_indices": overlapping_indices,
	}
	
func get_random_feeding_pos_for_size_global(rect_size: Vector2, rng: RandomNumberGenerator = null) -> Vector2:
	# Picks a random legal TOP-LEFT position for a rect of the given size,
	# weighted by available usable space so larger feeding sub-rects are chosen more often.
	var allowed := get_allowed_top_left_rects_global(rect_size)
	if allowed.is_empty():
		return Vector2.ZERO

	var picker := _resolve_rng(rng)
	var chosen := _pick_weighted_rect(allowed, picker)
	return _random_point_in_rect(chosen, picker)

func get_random_edge_anchor_pos_for_size_global(side: String, rect_size: Vector2, rng: RandomNumberGenerator = null) -> Vector2:
	# Returns a random legal TOP-LEFT position flush with the requested feeding-area edge.
	# This is the "inside" anchor. Use get_random_edge_entry_data_for_size_global()
	# when you also need the slightly-offscreen start position.
	var lines := _get_edge_anchor_lines_for_size_global(side, rect_size)
	if lines.is_empty():
		return Vector2.ZERO

	var picker := _resolve_rng(rng)
	var chosen := _pick_weighted_rect(lines, picker)
	return _random_point_in_rect(chosen, picker)

func get_random_edge_entry_data_for_size_global(
	side: String,
	rect_size: Vector2,
	outside_px: float = 0.0,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	# Returns the chosen side plus the legal inside anchor and the slightly-offscreen
	# outside position used to make entry/exit feel like it comes from beyond the edge.
	var inside_pos := get_random_edge_anchor_pos_for_size_global(side, rect_size, rng)
	return _build_entry_exit_data(side, inside_pos, rect_size, outside_px)

func get_nearest_edge_exit_data_for_size_global(
	from_pos: Vector2,
	rect_size: Vector2,
	outside_px: float = 0.0
) -> Dictionary:
	# Finds the nearest legal edge-anchor point (left or right), then returns both
	# that inside anchor and the corresponding slightly-offscreen outside position.
	var best_side: String = FEEDING_SIDE_LEFT
	var best_inside := Vector2.ZERO
	var best_dist := INF

	for side in [FEEDING_SIDE_LEFT, FEEDING_SIDE_RIGHT]:
		for line in _get_edge_anchor_lines_for_size_global(side, rect_size):
			var candidate := _clamp_point_to_rect(from_pos, line)
			var candidate_dist := candidate.distance_to(from_pos)
			if candidate_dist < best_dist:
				best_dist = candidate_dist
				best_side = side
				best_inside = candidate

	return _build_entry_exit_data(best_side, best_inside, rect_size, outside_px)

func get_routed_waypoints_for_size_global(start_pos: Vector2, end_pos: Vector2, rect_size: Vector2) -> Array[Vector2]:
	var allowed := get_allowed_top_left_rects_global(rect_size)
	if allowed.is_empty():
		return []

	var start_valid := nearest_valid_pos_for_size_global(start_pos, rect_size)
	var end_valid := nearest_valid_pos_for_size_global(end_pos, rect_size)

	var start_indices := _rect_indices_containing_point(allowed, start_valid)
	var end_indices := _rect_indices_containing_point(allowed, end_valid)

	if _should_force_right_lower_staging_route(start_indices, end_indices):
		var staged_target := _get_right_lower_staging_target(end_valid, allowed)
		var first_leg := _get_basic_routed_waypoints_for_size_global(start_valid, staged_target, rect_size, allowed)
		var second_leg := _get_basic_routed_waypoints_for_size_global(staged_target, end_valid, rect_size, allowed)
		return _merge_waypoint_legs(first_leg, second_leg)

	return _get_basic_routed_waypoints_for_size_global(start_valid, end_valid, rect_size, allowed)

func _get_basic_routed_waypoints_for_size_global(
	start_valid: Vector2,
	end_valid: Vector2,
	_rect_size: Vector2,
	allowed: Array[Rect2]
) -> Array[Vector2]:
	# Returns TOP-LEFT waypoints whose segment-to-segment travel stays within the
	# feeding-area union for a rect of the given size.
	#
	# Implementation detail:
	# - route through the shrunk "allowed top-left" rects
	# - if start/end are outside or slightly invalid, clamp them first
	# - consecutive waypoints are chosen inside overlap/touch regions between
	#   neighboring allowed rects so each straight-line segment remains legal
	if start_valid.distance_to(end_valid) <= 0.001:
		return [start_valid]

	var start_indices := _rect_indices_containing_point(allowed, start_valid)
	var end_indices := _rect_indices_containing_point(allowed, end_valid)
	if start_indices.is_empty() or end_indices.is_empty():
		return [start_valid, end_valid]

	if _should_use_direct_right_to_lower_drop(start_indices, end_indices, start_valid, end_valid, allowed):
		return [start_valid, end_valid]

	for start_idx in start_indices:
		if end_indices.has(start_idx):
			return [start_valid, end_valid]

	var rect_path := _find_rect_index_path(allowed, start_indices, end_indices)
	if rect_path.is_empty():
		return [start_valid, end_valid]

	var waypoints: Array[Vector2] = [start_valid]
	for i in range(rect_path.size() - 1):
		var a_idx: int = rect_path[i]
		var b_idx: int = rect_path[i + 1]
		var overlap := _rect_overlap_or_touch(allowed[a_idx], allowed[b_idx])

		var waypoint := Vector2.ZERO
		var has_next_hop: bool = i < rect_path.size() - 2
		if has_next_hop:
			var c_idx: int = rect_path[i + 2]
			var next_overlap := _rect_overlap_or_touch(allowed[b_idx], allowed[c_idx])
			waypoint = _get_transition_waypoint_toward_next_overlap(overlap, next_overlap)
		else:
			# Final bridge into the destination rect can still bias toward the
			# actual end position.
			waypoint = _clamp_point_to_rect(end_valid, overlap)

		if waypoints[waypoints.size() - 1].distance_to(waypoint) > 0.001:
			waypoints.append(waypoint)

	if waypoints[waypoints.size() - 1].distance_to(end_valid) > 0.001:
		waypoints.append(end_valid)
	return waypoints

# Convenience: validate a Control's current global rect against the feeding area.
func is_control_fully_inside_feeding_area(ctrl: Control) -> bool:
	return is_rect_fully_inside_feeding_area_global(ctrl.get_global_rect())

func nearest_valid_pos_for_control(ctrl: Control, desired_pos: Vector2) -> Vector2:
	return nearest_valid_pos_for_size_global(desired_pos, ctrl.size)

func _should_force_right_lower_staging_route(start_indices: Array[int], end_indices: Array[int]) -> bool:
	# Special-case only:
	# - route starts in Left or Center
	# - final destination is in Right-Lower
	#
	# This avoids the rare stall where a direct multi-hop route into Right-Lower
	# can scrape the container-side perimeter when coming from the left half.
	if not end_indices.has(FEED_RECT_RIGHT_LOWER):
		return false
	if start_indices.has(FEED_RECT_LEFT_BOTTOM):
		return true
	if start_indices.has(FEED_RECT_CENTER_TOP):
		return true
	return false

func _get_right_lower_staging_target(end_valid: Vector2, allowed: Array[Rect2]) -> Vector2:
	# Pick the nearest valid top-left point directly above the final Right-Lower
	# destination, but constrained to the upper-right allowed rect. This gives us
	# a deterministic "arrive from above" staging point before the final drop into
	# Right-Lower.
	var upper_right_allowed := allowed[FEED_RECT_RIGHT_BOTTOM]
	return Vector2(
		clampf(
			end_valid.x,
			upper_right_allowed.position.x,
			upper_right_allowed.position.x + upper_right_allowed.size.x
		),
		upper_right_allowed.position.y + upper_right_allowed.size.y
	)

func _should_use_direct_right_to_lower_drop(
	start_indices: Array[int],
	end_indices: Array[int],
	start_valid: Vector2,
	end_valid: Vector2,
	allowed: Array[Rect2]
) -> bool:
	# Once a route has already reached the upper-right rect and is aligned over a
	# legal lower-right target column, do not insert another seam waypoint.
	# Just go directly from the upper-right staging point to the actual target.
	if not start_indices.has(FEED_RECT_RIGHT_BOTTOM):
		return false
	if not end_indices.has(FEED_RECT_RIGHT_LOWER):
		return false

	var lower_right_allowed := allowed[FEED_RECT_RIGHT_LOWER]
	var clamped_x := clampf(
		start_valid.x,
		lower_right_allowed.position.x,
		lower_right_allowed.position.x + lower_right_allowed.size.x
	)

	# Require that the route is already in the correct lower-right-compatible
	# column, so the direct segment is effectively the intended straight drop.
	if absf(clamped_x - end_valid.x) > 0.001:
		return false

	# Also require that the rat is not below the target already.
	if start_valid.y > end_valid.y:
		return false

	return true

func _merge_waypoint_legs(first_leg: Array[Vector2], second_leg: Array[Vector2]) -> Array[Vector2]:
	if first_leg.is_empty():
		return second_leg.duplicate()
	if second_leg.is_empty():
		return first_leg.duplicate()

	var merged: Array[Vector2] = first_leg.duplicate()
	for waypoint in second_leg:
		if merged.is_empty():
			merged.append(waypoint)
			continue
		if merged[merged.size() - 1].distance_to(waypoint) <= 0.001:
			continue
		merged.append(waypoint)
	return merged

static func _rect_contains_rect(outer: Rect2, inner: Rect2) -> bool:
	return (
		inner.position.x >= outer.position.x and
		inner.position.y >= outer.position.y and
		inner.position.x + inner.size.x <= outer.position.x + outer.size.x and
		inner.position.y + inner.size.y <= outer.position.y + outer.size.y
	)

static func _rect_contains_point_inclusive(rect: Rect2, point: Vector2) -> bool:
	return (
		point.x >= rect.position.x and
		point.y >= rect.position.y and
		point.x <= rect.position.x + rect.size.x and
		point.y <= rect.position.y + rect.size.y
	)

static func _shrink_rect_for_top_left_space(source: Rect2, rect_size: Vector2) -> Rect2:
	return Rect2(
		source.position,
		Vector2(source.size.x - rect_size.x, source.size.y - rect_size.y)
	)

static func _inset_rect(rect: Rect2, inset_px: float) -> Rect2:
	var inset: float = maxf(0.0, inset_px)
	var doubled: float = inset * 2.0
	if rect.size.x <= doubled or rect.size.y <= doubled:
		return rect
	return Rect2(
		rect.position + Vector2(inset, inset),
		rect.size - Vector2(doubled, doubled)
	)

static func _sorted_unique_floats(values: Array[float], epsilon: float = 0.001) -> Array[float]:
	var sorted_values: Array[float] = values.duplicate()
	sorted_values.sort()
	var unique_values: Array[float] = []
	for value in sorted_values:
		if unique_values.is_empty():
			unique_values.append(value)
			continue
		if absf(value - unique_values[unique_values.size() - 1]) > epsilon:
			unique_values.append(value)
	return unique_values

static func _is_rect_fully_inside_rect_union(
	target: Rect2,
	union_rects: Array[Rect2],
	epsilon: float = 0.001
) -> bool:
	var target_end: Vector2 = target.position + target.size
	if target.size.x <= epsilon or target.size.y <= epsilon:
		return false

	var x_breaks: Array[float] = [target.position.x, target_end.x]
	for rect in union_rects:
		var rect_end: Vector2 = rect.position + rect.size
		var overlap_start: float = maxf(target.position.x, rect.position.x)
		var overlap_end: float = minf(target_end.x, rect_end.x)
		if overlap_end - overlap_start <= epsilon:
			continue
		x_breaks.append(overlap_start)
		x_breaks.append(overlap_end)

	var sorted_breaks: Array[float] = _sorted_unique_floats(x_breaks, epsilon)
	if sorted_breaks.size() < 2:
		return false

	for i in range(sorted_breaks.size() - 1):
		var slice_start: float = sorted_breaks[i]
		var slice_end: float = sorted_breaks[i + 1]
		if slice_end - slice_start <= epsilon:
			continue

		var sample_x: float = (slice_start + slice_end) * 0.5
		var intervals: Array[Vector2] = []
		for rect in union_rects:
			var rect_end: Vector2 = rect.position + rect.size
			if sample_x < rect.position.x - epsilon or sample_x > rect_end.x + epsilon:
				continue
			var interval_start: float = maxf(target.position.y, rect.position.y)
			var interval_end: float = minf(target_end.y, rect_end.y)
			if interval_end - interval_start <= epsilon:
				continue
			intervals.append(Vector2(interval_start, interval_end))

		if intervals.is_empty():
			return false
		intervals.sort_custom(func(a, b): return a.x < b.x)

		var covered_until: float = target.position.y
		for interval in intervals:
			if interval.x > covered_until + epsilon:
				return false
			covered_until = maxf(covered_until, interval.y)
			if covered_until >= target_end.y - epsilon:
				break

		if covered_until < target_end.y - epsilon:
			return false

	return true

func _resolve_rng(rng: RandomNumberGenerator) -> RandomNumberGenerator:
	if rng != null:
		return rng
	var fallback := RandomNumberGenerator.new()
	fallback.randomize()
	return fallback

static func _rect_random_weight(rect: Rect2) -> float:
	return maxf(1.0, rect.size.x) * maxf(1.0, rect.size.y)

static func _pick_weighted_rect(rects: Array[Rect2], picker: RandomNumberGenerator) -> Rect2:
	if rects.is_empty():
		return Rect2()

	var total_weight: float = 0.0
	for rect in rects:
		total_weight += _rect_random_weight(rect)

	if total_weight <= 0.0:
		return rects[0]

	var roll: float = picker.randf() * total_weight
	var running: float = 0.0
	for rect in rects:
		running += _rect_random_weight(rect)
		if roll <= running:
			return rect

	return rects[rects.size() - 1]

static func _random_point_in_rect(rect: Rect2, picker: RandomNumberGenerator) -> Vector2:
	var x: float = rect.position.x
	var y: float = rect.position.y

	if rect.size.x > 0.0:
		x = picker.randf_range(rect.position.x, rect.position.x + rect.size.x)
	if rect.size.y > 0.0:
		y = picker.randf_range(rect.position.y, rect.position.y + rect.size.y)

	return Vector2(x, y)

func _get_edge_anchor_lines_for_size_global(side: String, rect_size: Vector2) -> Array[Rect2]:
	# Returns zero-width legal TOP-LEFT lines flush with the requested edge.
	# Left side uses the left feeding section; right side uses only the main
	# upper-right feeding section. The lower-right section remains valid for
	# general feeding-area movement/routing, but is excluded from edge spawning
	# and exiting so animals do not appear beside the options button.
	var lines: Array[Rect2] = []
	for edge_rect in get_edge_feeding_rects_global(side):
		var usable_height: float = edge_rect.size.y - rect_size.y
		if usable_height < 0.0:
			continue

		var anchor_x: float = edge_rect.position.x
		if side == FEEDING_SIDE_RIGHT:
			anchor_x = edge_rect.position.x + edge_rect.size.x - rect_size.x

		lines.append(Rect2(
			Vector2(anchor_x, edge_rect.position.y),
			Vector2(0.0, usable_height)
		))

	return lines

static func _offset_pos_outside_edge(pos: Vector2, rect_size: Vector2, side: String, outside_px: float) -> Vector2:
	var offset: float = rect_size.x + maxf(0.0, outside_px)
	if side == FEEDING_SIDE_LEFT:
		return pos + Vector2(-offset, 0.0)
	return pos + Vector2(offset, 0.0)

static func _build_entry_exit_data(side: String, inside_pos: Vector2, rect_size: Vector2, outside_px: float) -> Dictionary:
	return {
		"side": side,
		"inside_pos": inside_pos,
		"outside_pos": _offset_pos_outside_edge(inside_pos, rect_size, side, outside_px),
	}

static func _rect_indices_containing_point(rects: Array[Rect2], point: Vector2) -> Array[int]:
	var indices: Array[int] = []
	for i in range(rects.size()):
		if _rect_contains_point_inclusive(rects[i], point):
			indices.append(i)
	return indices

static func _find_rect_index_path(rects: Array[Rect2], start_indices: Array[int], end_indices: Array[int]) -> Array[int]:
	var queue: Array = []
	var visited: Dictionary = {}

	for start_idx in start_indices:
		queue.append([start_idx])
		visited[start_idx] = true

	while not queue.is_empty():
		var path: Array = queue.pop_front()
		var last_idx: int = int(path[path.size() - 1])

		if end_indices.has(last_idx):
			var typed_path: Array[int] = []
			for value in path:
				typed_path.append(int(value))
			return typed_path

		for next_idx in range(rects.size()):
			if visited.has(next_idx):
				continue
			if not _rects_touch_or_overlap(rects[last_idx], rects[next_idx]):
				continue

			visited[next_idx] = true
			var next_path: Array = path.duplicate()
			next_path.append(next_idx)
			queue.append(next_path)

	return []

static func _rects_touch_or_overlap(a: Rect2, b: Rect2) -> bool:
	return not (
		a.position.x + a.size.x < b.position.x or
		b.position.x + b.size.x < a.position.x or
		a.position.y + a.size.y < b.position.y or
		b.position.y + b.size.y < a.position.y
	)

static func _rect_overlap_or_touch(a: Rect2, b: Rect2) -> Rect2:
	var min_x: float = maxf(a.position.x, b.position.x)
	var min_y: float = maxf(a.position.y, b.position.y)
	var max_x: float = minf(a.position.x + a.size.x, b.position.x + b.size.x)
	var max_y: float = minf(a.position.y + a.size.y, b.position.y + b.size.y)

	return Rect2(
		Vector2(min_x, min_y),
		Vector2(maxf(0.0, max_x - min_x), maxf(0.0, max_y - min_y))
	)

static func _get_rect_center(rect: Rect2) -> Vector2:
	return Vector2(
		rect.position.x + rect.size.x * 0.5,
		rect.position.y + rect.size.y * 0.5
	)

static func _get_transition_waypoint_toward_next_overlap(current_overlap: Rect2, next_overlap: Rect2) -> Vector2:
	# For chained routes, choose the current transition point based on where the
	# NEXT bridge corridor is, rather than jumping straight toward the final
	# destination. This keeps multi-hop routes better aligned through the legal
	# corridor sequence, which matters most for routes ending in Feed_RightLower.
	var next_center := _get_rect_center(next_overlap)
	return _clamp_point_to_rect(next_center, current_overlap)

static func _clamp_point_to_rect(point: Vector2, rect: Rect2) -> Vector2:
	return Vector2(
		clampf(point.x, rect.position.x, rect.position.x + rect.size.x),
		clampf(point.y, rect.position.y, rect.position.y + rect.size.y)
	)

var _retry_frames_left: int = 60  # ~1 second at 60fps; plenty for startup ordering
var _retry_queued: bool = false
var _layout_ready: bool = false

func is_layout_ready() -> bool:
	return _layout_ready

func _ready() -> void:
	# First attempt can run before Main finishes instancing the door.
	# So we try now, and if DoorRow is still empty we retry for a short window.
	_update_feeding_rects()
	get_viewport().size_changed.connect(_update_feeding_rects)

func _update_feeding_rects() -> void:
	var margin: float = float(GameState.UI_MARGIN_PX)

	var layout_canvas: Control = get_node_or_null(layout_canvas_path) as Control
	var door_row: HBoxContainer = get_node_or_null(door_row_path) as HBoxContainer
	var phone_block: Control = get_node_or_null(phone_block_path) as Control
	var resources_block: Control = get_node_or_null(resources_block_path) as Control
	var container_block: Control = get_node_or_null(container_block_path) as Control
	var options_block: Control = get_node_or_null(options_block_path) as Control

	if layout_canvas == null or door_row == null or phone_block == null or resources_block == null or container_block == null or options_block == null:
		_queue_retry()
		return
	if door_row.get_child_count() == 0:
		_queue_retry()
		return

	var door: Control = door_row.get_child(0) as Control
	if door == null:
		return

	# Convert any global rect into LayoutCanvas-local space by subtracting LayoutCanvas global position.
	var canvas_global_pos: Vector2 = layout_canvas.global_position

	var safe_g: Rect2 = layout_canvas.get_global_rect()
	var safe: Rect2 = Rect2(safe_g.position - canvas_global_pos, safe_g.size)

	var door_g: Rect2 = door.get_global_rect()
	var phone_g: Rect2 = phone_block.get_global_rect()
	var res_g: Rect2 = resources_block.get_global_rect()
	var cont_g: Rect2 = container_block.get_global_rect()
	var opt_g: Rect2 = options_block.get_global_rect()

	var door_r: Rect2 = Rect2(door_g.position - canvas_global_pos, door_g.size)
	var phone: Rect2 = Rect2(phone_g.position - canvas_global_pos, phone_g.size)
	var res: Rect2 = Rect2(res_g.position - canvas_global_pos, res_g.size)
	var cont: Rect2 = Rect2(cont_g.position - canvas_global_pos, cont_g.size)
	var opt: Rect2 = Rect2(opt_g.position - canvas_global_pos, opt_g.size)

	# Feeding begins below door + gutter
	var y_top: float = door_r.position.y + door_r.size.y + margin

	# Bottom bound is bottom of safe area
	var y_bottom: float = safe.position.y + safe.size.y

	# Center strip spans between phone and resources (with gutters)
	var x_center_left: float = phone.position.x + phone.size.x + margin
	var x_center_right: float = res.position.x - margin

	# Container forbidden region (with gutters)
	var cont_left: float = cont.position.x - margin
	var cont_right: float = cont.position.x + cont.size.x + margin

	# CenterTop ends above container (with gutter)
	var y_above_container: float = cont.position.y - margin

	# LeftBottom starts below phone (so it doesn't overlap phone UI)
	var y_left_start: float = max(y_top, phone.position.y + phone.size.y + margin)

	# RightBottom starts below resources (so it doesn't overlap resources UI)
	var y_right_start: float = max(y_top, res.position.y + res.size.y + margin)

	# 1) CenterTop
	_set_rect_local(feed_center_top, Rect2(
		Vector2(x_center_left, y_top),
		Vector2(max(0.0, x_center_right - x_center_left), max(0.0, y_above_container - y_top))
	))

	# 2) LeftBottom
	_set_rect_local(feed_left_bottom, Rect2(
		Vector2(safe.position.x, y_left_start),
		Vector2(max(0.0, cont_left - safe.position.x), max(0.0, y_bottom - y_left_start))
	))

	# 3) RightBottom (upper): stop above Options with gutter
	var safe_right: float = safe.position.x + safe.size.x
	var y_above_options: float = opt.position.y - margin
	_set_rect_local(feed_right_bottom, Rect2(
		Vector2(cont_right, y_right_start),
		Vector2(max(0.0, safe_right - cont_right), max(0.0, y_above_options - y_right_start))
	))
	
	# 4) RightLower: between ContainerZone (left) and Options (right), below the upper RightBottom
	var x_right_lower_end: float = opt.position.x - margin
	_set_rect_local(feed_right_lower, Rect2(
		Vector2(cont_right, y_above_options),
		Vector2(max(0.0, x_right_lower_end - cont_right), max(0.0, y_bottom - y_above_options))
	))

	# Mark ready once we have applied non-trivial sizes.
	if not _layout_ready:
		_layout_ready = true
		feeding_area_ready.emit()

func _set_rect_local(target: Control, r: Rect2) -> void:
	target.position = r.position
	target.size = r.size
	
func _queue_retry() -> void:
	if _retry_frames_left <= 0:
		return
	if _retry_queued:
		return
	_retry_queued = true
	_retry_frames_left -= 1
	await get_tree().process_frame
	_retry_queued = false
	_update_feeding_rects()
