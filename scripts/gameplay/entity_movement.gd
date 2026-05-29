extends RefCounted
class_name EntityMovement

# Shared eased-locomotion helper for any entity that walks toward a target
# (prey, bone slaves, future creatures). Directors own per-entity ramp state
# and call into these stateless static functions every frame.
#
# Profile (formula preserved from the original PreyDirector implementation):
# - Ease-in: ramp from GameState.get_movement_ramp_start_fraction() to 1.0
#   over GameState.get_movement_ramp_seconds() of elapsed-leg time, smoothed
#   with t*t*(3-2t).
# - Arrival decel: smoothstep from 1.0 back down to the start fraction across
#   a slowdown distance derived from top_speed * ramp_seconds.
# - Per-frame speed multiplier is min(accel_fraction, arrival_fraction) so a
#   short leg never overshoots the arrival curve.
# For routes: the arrival distance is straight-line to the FINAL waypoint, so
# entities cruise through intermediate corners without slowing.

# Build a fresh ramp state dictionary for a new entity. Directors should call
# reset_ramp() (or this) whenever a new leg/route begins.
static func make_ramp_state() -> Dictionary:
	return {"elapsed_seconds": 0.0}

# Restart the ease-in clock so the next call starts at the start fraction.
static func reset_ramp(ramp_state: Dictionary) -> void:
	if ramp_state == null:
		return
	ramp_state["elapsed_seconds"] = 0.0

# Single-target step. Returns the new position (snapped to target on overshoot)
# and the motion vector applied this frame (useful for sprite facing).
static func advance_toward(
	current_pos: Vector2,
	target: Vector2,
	top_speed: float,
	delta: float,
	ramp_state: Dictionary
) -> Dictionary:
	var offset: Vector2 = target - current_pos
	var distance: float = offset.length()
	if distance <= 0.01 or delta <= 0.0 or top_speed <= 0.0:
		return {"new_pos": target if distance <= 0.01 else current_pos, "motion": Vector2.ZERO}

	var step: float = _compute_step_length(ramp_state, top_speed, distance, delta)
	_advance_ramp_clock(ramp_state, delta)
	if step >= distance:
		return {"new_pos": target, "motion": target - current_pos}
	var motion: Vector2 = offset.normalized() * step
	return {"new_pos": current_pos + motion, "motion": motion}

# Multi-waypoint route step. Whole-route ease: arrival deceleration is keyed
# off the straight-line distance to the FINAL waypoint, so intermediate corners
# do not slow the entity. Returns the new position, the motion vector applied
# this frame, how many waypoints were fully consumed (caller pops that many),
# and whether the final waypoint was reached.
static func advance_along_route(
	current_pos: Vector2,
	waypoints: Array[Vector2],
	top_speed: float,
	delta: float,
	ramp_state: Dictionary,
	waypoint_reached_epsilon: float = 1.0
) -> Dictionary:
	if waypoints.is_empty() or delta <= 0.0 or top_speed <= 0.0:
		return {
			"new_pos": current_pos,
			"motion": Vector2.ZERO,
			"consumed_waypoint_count": 0,
			"reached_final": waypoints.is_empty(),
		}

	var pos: Vector2 = current_pos
	var consumed: int = 0
	var total_motion: Vector2 = Vector2.ZERO
	var remaining_budget: float = _compute_step_length(
		ramp_state,
		top_speed,
		pos.distance_to(waypoints[waypoints.size() - 1]),
		delta
	)
	_advance_ramp_clock(ramp_state, delta)

	while remaining_budget > 0.0 and consumed < waypoints.size():
		var waypoint: Vector2 = waypoints[consumed]
		var to_waypoint: Vector2 = waypoint - pos
		var distance: float = to_waypoint.length()
		if distance <= waypoint_reached_epsilon:
			# Snap to and consume an effectively-on-top waypoint without spending budget.
			pos = waypoint
			consumed += 1
			continue
		if distance <= remaining_budget:
			total_motion += waypoint - pos
			pos = waypoint
			consumed += 1
			remaining_budget -= distance
			continue
		var motion: Vector2 = to_waypoint.normalized() * remaining_budget
		pos += motion
		total_motion += motion
		remaining_budget = 0.0

	var reached_final: bool = consumed >= waypoints.size()
	return {
		"new_pos": pos,
		"motion": total_motion,
		"consumed_waypoint_count": consumed,
		"reached_final": reached_final,
	}

# How far the entity travels this frame: top_speed * eased_fraction * delta.
# eased_fraction is the min of the time-based accel ramp and the distance-based
# arrival ramp, both smoothed with t*t*(3-2t).
static func _compute_step_length(
	ramp_state: Dictionary,
	top_speed: float,
	remaining_distance: float,
	delta: float
) -> float:
	var accel: float = _acceleration_fraction(ramp_state)
	var arrival: float = _arrival_fraction(remaining_distance, top_speed)
	return top_speed * minf(accel, arrival) * delta

static func _acceleration_fraction(ramp_state: Dictionary) -> float:
	var ramp_seconds: float = GameState.get_movement_ramp_seconds()
	var start_fraction: float = GameState.get_movement_ramp_start_fraction()
	var elapsed: float = float(ramp_state.get("elapsed_seconds", ramp_seconds)) if ramp_state != null else ramp_seconds
	var t: float = clampf(elapsed / ramp_seconds, 0.0, 1.0)
	var smoothed: float = t * t * (3.0 - 2.0 * t)
	return lerpf(start_fraction, 1.0, smoothed)

static func _arrival_fraction(remaining_distance: float, top_speed: float) -> float:
	if top_speed <= 0.0:
		return 1.0
	var ramp_seconds: float = GameState.get_movement_ramp_seconds()
	var start_fraction: float = GameState.get_movement_ramp_start_fraction()
	# Average eased speed over the ramp is roughly (start + 1) / 2, so the
	# arrival deceleration zone matches the distance the eased accel covers.
	var slowdown_distance: float = top_speed * ramp_seconds * ((start_fraction + 1.0) * 0.5)
	if slowdown_distance <= 0.0:
		return 1.0
	var t: float = clampf(remaining_distance / slowdown_distance, 0.0, 1.0)
	var smoothed: float = t * t * (3.0 - 2.0 * t)
	return lerpf(start_fraction, 1.0, smoothed)

static func _advance_ramp_clock(ramp_state: Dictionary, delta: float) -> void:
	if ramp_state == null or delta <= 0.0:
		return
	var ramp_seconds: float = GameState.get_movement_ramp_seconds()
	var elapsed: float = float(ramp_state.get("elapsed_seconds", ramp_seconds))
	ramp_state["elapsed_seconds"] = minf(ramp_seconds, elapsed + delta)
