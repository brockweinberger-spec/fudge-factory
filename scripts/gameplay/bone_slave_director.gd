extends Node
class_name BoneSlaveDirector

# Owns the live bone slave worker loop: upward-only population sync, seed-area
# entry, obstacle-aware travel to a slave's assigned area, in-area wandering,
# resource assignment, and pickup timing.

@export var bone_slave_scene: PackedScene
@export var animal_layer_path: NodePath
@export var spawn_layer_path: NodePath
@export var layout_canvas_path: NodePath
@export var seed_button_path: NodePath
@export var crop_field_path: NodePath
@export var creature_path: NodePath

const STATE_ENTERING: String = "entering"
const STATE_TRAVELING: String = "traveling"
const STATE_WANDERING: String = "wandering"
const STATE_PURSUING: String = "pursuing"
const STATE_PICKING: String = "picking"
const ROUTE_REACHED_EPSILON: float = 1.0
const POPULATION_SYNC_INTERVAL_SECONDS: float = 1.0
const WANDER_PAUSE_CHANCE: float = 0.35
const WANDER_PAUSE_MIN_SECONDS: float = 0.35
const WANDER_PAUSE_MAX_SECONDS: float = 0.85
const PURSUIT_REPATH_DISTANCE_PX: float = 1.0
const DEFAULT_SLAVE_SIZE: Vector2 = Vector2(72.0, 36.0)
const ROUTE_OBSTACLE_LANE_EPSILON_PX: float = 2.0
# Depth (perpendicular to the entered edge) of the band a travel landing may fall
# within. The landing hugs the edge nearest the approach waypoint.
const AREA_LANDING_EDGE_BAND_PX: float = 35.0
const EDGE_LEFT: String = "left"
const EDGE_RIGHT: String = "right"
const EDGE_TOP: String = "top"
const EDGE_BOTTOM: String = "bottom"

# Area ids a slave can be assigned to. The assigned area drives both the travel
# destination and where the slave wanders; loose-resource pickup stays gated to
# AREA_RESOURCE. Future task wiring sets these per slave via set_slave_assigned_area.
const AREA_SEED: String = "seed"
const AREA_STAGING: String = "staging"
const AREA_RESOURCE: String = "resource"
const AREA_EXIT: String = "exit"
const AREA_CROP: String = "crop"
const DEFAULT_ASSIGNED_AREA: String = AREA_RESOURCE
# Every area a slave may be assigned to, used when picking a new area at random.
const ASSIGNABLE_AREAS: Array[String] = [AREA_SEED, AREA_STAGING, AREA_RESOURCE, AREA_EXIT, AREA_CROP]

var _animal_layer: Control = null
var _spawn_layer: Control = null
var _layout_canvas: Control = null
var _seed_button: Control = null
var _crop_field: Control = null
var _creature: Control = null

var _rng := RandomNumberGenerator.new()
# Runtime registries. Assignments are kept world-level so one loose resource can
# only be claimed by one bone slave, and one slave owns at most one target.
var _bone_slaves: Array[Control] = []
var _resources: Array[Control] = []
var _resource_to_slave: Dictionary = {}
var _slave_to_resource: Dictionary = {}
var _resource_in_motion: Dictionary = {}
# Cleanup mode keeps a slave sweeping a local pocket after its first pickup so
# clustered creature drops are cleared before distant resources are considered.
var _cleanup_center_by_slave: Dictionary = {}
var _cleanup_elapsed_by_slave: Dictionary = {}
var _pursuit_target_by_slave: Dictionary = {}
var _wander_pause_remaining_by_slave: Dictionary = {}
# Per-slave assigned area id (see AREA_*). Drives travel target and wander bounds.
# Defaults to AREA_RESOURCE so existing collection behavior is unchanged until
# task/area assignment is wired in.
var _assigned_area_by_slave: Dictionary = {}
# Per-slave eased-movement state shared with prey/future entities via EntityMovement.
var _slave_ramp_state: Dictionary = {}
var _population_sync_elapsed_seconds: float = 0.0

func _ready() -> void:
	_rng.randomize()
	_animal_layer = get_node_or_null(animal_layer_path) as Control
	_spawn_layer = get_node_or_null(spawn_layer_path) as Control
	_layout_canvas = get_node_or_null(layout_canvas_path) as Control
	_seed_button = get_node_or_null(seed_button_path) as Control
	_crop_field = get_node_or_null(crop_field_path) as Control
	_creature = get_node_or_null(creature_path) as Control

	if not GameState.bone_slave_cap_changed.is_connected(_on_bone_slave_cap_changed):
		GameState.bone_slave_cap_changed.connect(_on_bone_slave_cap_changed)
	if not GameState.resource_amount_changed.is_connected(_on_resource_amount_changed):
		GameState.resource_amount_changed.connect(_on_resource_amount_changed)
	if not GameState.resource_wallet_capacity_changed.is_connected(_on_resource_wallet_capacity_changed):
		GameState.resource_wallet_capacity_changed.connect(_on_resource_wallet_capacity_changed)

	call_deferred("_deferred_initial_population_sync")

func _process(delta: float) -> void:
	_prune_invalid_runtime_state()
	_tick_population_sync(delta)
	_update_cleanup_modes(delta)
	_update_bone_slaves(delta)

func register_resource_collectible(resource_ctrl: Control) -> void:
	# Main registers loose resource collectibles at spawn time. They may still be
	# marked in motion until their landing tween finishes.
	if resource_ctrl == null or not is_instance_valid(resource_ctrl):
		return
	if not _resources.has(resource_ctrl):
		_resources.append(resource_ctrl)
		var exit_callable := Callable(self, "_on_resource_tree_exiting").bind(resource_ctrl)
		if not resource_ctrl.tree_exiting.is_connected(exit_callable):
			resource_ctrl.tree_exiting.connect(exit_callable)
	request_assignment_refresh()

func unregister_resource_collectible(resource_ctrl: Control) -> void:
	if resource_ctrl == null:
		return
	_clear_assignment_for_resource(resource_ctrl)
	_resource_in_motion.erase(resource_ctrl)
	_resources.erase(resource_ctrl)
	request_assignment_refresh()

func set_resource_collectible_in_motion(resource_ctrl: Control, is_in_motion: bool) -> void:
	# Moving drops are ignored by assignment until their passive placement tween
	# lands, preventing slaves from chasing resources that will immediately move.
	if resource_ctrl == null:
		return
	if is_in_motion:
		_resource_in_motion[resource_ctrl] = true
	else:
		_resource_in_motion.erase(resource_ctrl)
	request_assignment_refresh()

func request_assignment_refresh() -> void:
	# Public nudge for Main resource events. Assignments still resolve in the
	# normal process pass so bursts of drops do not thrash routes mid-frame.
	_prune_invalid_runtime_state()
	for slave in _bone_slaves:
		if slave == null or not is_instance_valid(slave):
			continue
		if _get_assigned_resource_for_slave(slave) == null and _is_slave_ready_for_resource_work(slave):
			_assign_best_resource_to_slave(slave)

func _deferred_initial_population_sync() -> void:
	await get_tree().process_frame
	_sync_population_upward_to_cap()

func _on_bone_slave_cap_changed(_new_cap: int, _old_cap: int) -> void:
	_sync_population_upward_to_cap()

func _on_resource_amount_changed(_resource_key: String, _new_amount: int, _delta: int) -> void:
	request_assignment_refresh()

func _on_resource_wallet_capacity_changed(_resource_key: String, _new_capacity: int, _old_capacity: int) -> void:
	request_assignment_refresh()

func _on_resource_tree_exiting(resource_ctrl: Control) -> void:
	if resource_ctrl != null and is_instance_valid(resource_ctrl) and not resource_ctrl.is_queued_for_deletion():
		return
	unregister_resource_collectible(resource_ctrl)

func _tick_population_sync(delta: float) -> void:
	if delta <= 0.0:
		return
	_population_sync_elapsed_seconds += delta
	while _population_sync_elapsed_seconds >= POPULATION_SYNC_INTERVAL_SECONDS:
		_population_sync_elapsed_seconds -= POPULATION_SYNC_INTERVAL_SECONDS
		_sync_population_upward_to_cap()

func _sync_population_upward_to_cap() -> void:
	# V1 only spawns upward. If the cap later decreases, existing bone slaves
	# stay on screen until a future removal/rebalance pass defines that behavior.
	_prune_invalid_runtime_state()
	var target_count: int = GameState.get_bone_slave_cap()
	while _bone_slaves.size() < target_count:
		if not _spawn_one_bone_slave():
			return

func _spawn_one_bone_slave() -> bool:
	if bone_slave_scene == null:
		push_warning("BoneSlaveDirector: bone_slave_scene is missing.")
		return false
	if _animal_layer == null or not is_instance_valid(_animal_layer):
		push_warning("BoneSlaveDirector: animal layer is missing.")
		return false

	var slave := bone_slave_scene.instantiate() as Control
	if slave == null:
		push_warning("BoneSlaveDirector: bone slave scene did not instantiate as Control.")
		return false

	_animal_layer.add_child(slave)
	slave.global_position = _build_spawn_position(slave)
	_bone_slaves.append(slave)
	slave.tree_exiting.connect(func():
		if slave != null and is_instance_valid(slave) and slave.is_queued_for_deletion():
			_unregister_bone_slave(slave)
	)

	_route_slave_into_seed_area(slave)
	return true

func _unregister_bone_slave(slave: Control) -> void:
	_clear_assignment_for_slave(slave)
	_cleanup_center_by_slave.erase(slave)
	_cleanup_elapsed_by_slave.erase(slave)
	_pursuit_target_by_slave.erase(slave)
	_wander_pause_remaining_by_slave.erase(slave)
	_assigned_area_by_slave.erase(slave)
	_slave_ramp_state.erase(slave)
	_bone_slaves.erase(slave)

func _build_spawn_position(slave: Control) -> Vector2:
	var seed_rect := _get_seed_area_rect()
	var slave_size := _get_control_size(slave, DEFAULT_SLAVE_SIZE)
	var canvas_rect := _get_canvas_rect()
	var min_y: float = seed_rect.position.y
	var max_y: float = maxf(min_y, seed_rect.position.y + seed_rect.size.y - slave_size.y)
	return Vector2(
		canvas_rect.position.x - slave_size.x - float(GameState.UI_MARGIN_PX),
		_rng.randf_range(min_y, max_y)
	)

func _route_slave_into_seed_area(slave: Control) -> void:
	var target := _random_actor_position_in_rect(_get_seed_area_rect(), _get_control_size(slave, DEFAULT_SLAVE_SIZE))
	_set_slave_route(slave, [target], STATE_ENTERING)

func _route_slave_to_assigned_area(slave: Control) -> void:
	# Build an obstacle-aware route from the slave's current position to its
	# assigned area, then switch to traveling.
	var goal_rect := _get_area_rect(get_slave_assigned_area(slave))
	_set_slave_route(slave, _build_route(slave, goal_rect), STATE_TRAVELING)

func _update_bone_slaves(delta: float) -> void:
	# State machine:
	# - entering: offscreen spawn walks into the seed area
	# - traveling: routes around the creature area into the slave's assigned area
	# - wandering: idle movement within the assigned area plus assignment checks
	# - pursuing/picking: active loose-resource collection (resource area only)
	if delta <= 0.0:
		return
	for slave in _bone_slaves.duplicate():
		if slave == null or not is_instance_valid(slave):
			continue
		match String(slave.get("state")):
			STATE_ENTERING:
				if _advance_slave_along_route(slave, delta):
					_route_slave_to_assigned_area(slave)
			STATE_TRAVELING:
				if _advance_slave_along_route(slave, delta):
					_finish_travel(slave)
			STATE_WANDERING:
				_update_wandering_slave(slave, delta)
			STATE_PURSUING, STATE_PICKING:
				_update_resource_work(slave, delta)
			_:
				_choose_new_wander_route(slave)

func _update_wandering_slave(slave: Control, delta: float) -> void:
	# Wandering is the idle in-area state. If the slave has drifted out of its
	# assigned area it travels back. Resource assignment (resource area only) takes
	# priority over cosmetic pauses/routes so landed collectables are claimed fast.
	if not _is_slave_inside_assigned_area(slave):
		_route_slave_to_assigned_area(slave)
		return
	if _assign_best_resource_to_slave(slave):
		return

	var pause_remaining: float = maxf(0.0, float(_wander_pause_remaining_by_slave.get(slave, 0.0)) - delta)
	if pause_remaining > 0.0:
		_wander_pause_remaining_by_slave[slave] = pause_remaining
		return
	_wander_pause_remaining_by_slave.erase(slave)

	var retarget_remaining: float = maxf(0.0, float(slave.get("wander_retarget_remaining_seconds")) - delta)
	slave.set("wander_retarget_remaining_seconds", retarget_remaining)
	if retarget_remaining <= 0.0 or not _slave_has_route(slave):
		_choose_new_wander_route(slave)
		if _is_wander_pause_active(slave):
			return

	_advance_slave_along_route(slave, delta)

func _finish_travel(slave: Control) -> void:
	slave.call("clear_route_waypoints")
	slave.call("set_state", STATE_WANDERING)
	# Resource-area slaves claim a nearby drop immediately; other areas no-op here.
	if _assign_best_resource_to_slave(slave):
		return
	# Pause briefly at the entry point so arrival is distinct from ordinary
	# wandering instead of reading as a second travel waypoint.
	_wander_pause_remaining_by_slave[slave] = _rng.randf_range(WANDER_PAUSE_MIN_SECONDS, WANDER_PAUSE_MAX_SECONDS)
	slave.set("wander_retarget_remaining_seconds", _rng.randf_range(
		GameState.get_bone_slave_wander_retarget_min_seconds(),
		GameState.get_bone_slave_wander_retarget_max_seconds()
	))

func _update_resource_work(slave: Control, delta: float) -> void:
	# Pursuit uses overlap, not a distance threshold, to match player-visible
	# collectible geometry. Once overlapping, the slave waits the pickup duration
	# before delegating collection to ResourceCollectible.try_collect().
	var resource := _get_assigned_resource_for_slave(slave)
	if not _is_resource_eligible_for_assignment(resource, slave):
		_clear_assignment_for_slave(slave)
		slave.call("reset_pickup_elapsed")
		if not _assign_best_resource_to_slave(slave):
			_choose_new_wander_route(slave)
		return

	if _is_slave_overlapping_resource(slave, resource):
		if String(slave.get("state")) != STATE_PICKING:
			slave.call("clear_route_waypoints")
			slave.call("reset_pickup_elapsed")
			slave.call("set_state", STATE_PICKING)
			return

		slave.call("add_pickup_elapsed", delta)
		if float(slave.get("pickup_elapsed_seconds")) >= GameState.get_bone_slave_resource_pickup_duration_seconds():
			_complete_resource_pickup(slave, resource)
		return

	slave.call("reset_pickup_elapsed")
	var target_pos := _get_resource_interaction_target(slave, resource)
	if _should_refresh_pursuit_route(slave, target_pos):
		_pursuit_target_by_slave[slave] = target_pos
		_set_slave_route(slave, [target_pos], STATE_PURSUING)
	else:
		slave.call("set_state", STATE_PURSUING)
	_advance_slave_along_route(slave, delta)

func _complete_resource_pickup(slave: Control, resource: Control) -> void:
	if resource != null and is_instance_valid(resource) and resource.has_method("try_collect"):
		resource.call("try_collect")

	_clear_assignment_for_slave(slave)
	slave.call("reset_pickup_elapsed")
	if _try_assign_cleanup_resource_to_slave(slave):
		return
	if _assign_best_resource_to_slave(slave):
		return
	_choose_new_wander_route(slave)

func _assign_best_resource_to_slave(slave: Control) -> bool:
	if not _is_slave_ready_for_resource_work(slave):
		return false
	# Loose-resource pickup is a resource-area task; slaves assigned to any other
	# area only wander it.
	if get_slave_assigned_area(slave) != AREA_RESOURCE:
		return false
	if _try_assign_cleanup_resource_to_slave(slave):
		return true

	var best_resource := _find_nearest_resource_for_slave(slave)
	if best_resource == null:
		return false

	_begin_cleanup_mode(slave, best_resource)
	_assign_resource_to_slave(best_resource, slave)
	slave.call("reset_pickup_elapsed")
	slave.call("set_state", STATE_PURSUING)
	_pursuit_target_by_slave.erase(slave)
	return true

func _try_assign_cleanup_resource_to_slave(slave: Control) -> bool:
	if not _is_cleanup_mode_active(slave):
		_clear_cleanup_mode(slave)
		return false

	var cleanup_center: Vector2 = _cleanup_center_by_slave.get(slave, Vector2.ZERO)
	var best_resource := _find_nearest_resource_for_slave(slave, cleanup_center)
	if best_resource == null:
		_clear_cleanup_mode(slave)
		return false

	_assign_resource_to_slave(best_resource, slave)
	slave.call("reset_pickup_elapsed")
	slave.call("set_state", STATE_PURSUING)
	_pursuit_target_by_slave.erase(slave)
	return true

func _begin_cleanup_mode(slave: Control, resource: Control) -> void:
	# Cleanup mode anchors on the first assigned resource in a cluster. During the
	# cleanup window this slave prefers nearby resources inside that radius.
	if slave == null or not is_instance_valid(slave):
		return
	if resource == null or not is_instance_valid(resource):
		return
	if _is_cleanup_mode_active(slave):
		return
	_cleanup_center_by_slave[slave] = resource.global_position
	_cleanup_elapsed_by_slave[slave] = 0.0

func _clear_cleanup_mode(slave: Control) -> void:
	if slave == null:
		return
	_cleanup_center_by_slave.erase(slave)
	_cleanup_elapsed_by_slave.erase(slave)

func _update_cleanup_modes(delta: float) -> void:
	for slave in _cleanup_center_by_slave.keys():
		if slave == null or not is_instance_valid(slave):
			continue
		_cleanup_elapsed_by_slave[slave] = float(_cleanup_elapsed_by_slave.get(slave, 0.0)) + maxf(0.0, delta)

func _is_cleanup_mode_active(slave: Control) -> bool:
	if slave == null or not is_instance_valid(slave):
		return false
	if not _cleanup_center_by_slave.has(slave):
		return false
	return float(_cleanup_elapsed_by_slave.get(slave, 0.0)) < GameState.get_bone_slave_resource_pickup_cleanup_duration_seconds()

func _find_nearest_resource_for_slave(slave: Control, cleanup_center: Variant = null) -> Control:
	var best_resource: Control = null
	var best_dist_sq: float = INF
	for resource in _resources:
		if not _is_resource_eligible_for_assignment(resource, slave):
			continue
		if cleanup_center is Vector2:
			var radius: float = GameState.get_bone_slave_resource_pickup_cleanup_radius_px()
			var cleanup_vec: Vector2 = cleanup_center
			if resource.global_position.distance_squared_to(cleanup_vec) > radius * radius:
				continue
		var dist_sq: float = slave.global_position.distance_squared_to(resource.global_position)
		if best_resource == null or dist_sq < best_dist_sq:
			best_resource = resource
			best_dist_sq = dist_sq
	return best_resource

func _is_resource_eligible_for_assignment(resource: Control, requesting_slave: Control = null) -> bool:
	# Eligibility mirrors what a player could collect: landed in SpawnLayer,
	# inside the resource area, not already claimed, and accepted by can_collect().
	if resource == null or not is_instance_valid(resource):
		return false
	if _spawn_layer != null and is_instance_valid(_spawn_layer) and resource.get_parent() != _spawn_layer:
		return false
	if bool(_resource_in_motion.get(resource, false)):
		return false
	if not resource.has_method("can_collect"):
		return false
	if not bool(resource.call("can_collect")):
		return false
	if not _get_resource_area_rect().encloses(resource.get_global_rect()):
		return false
	var assigned_slave := _get_assigned_slave_for_resource(resource)
	if assigned_slave != null and assigned_slave != requesting_slave:
		return false
	if _is_resource_in_other_cleanup_pocket(resource, requesting_slave):
		return false
	return true

func _is_resource_in_other_cleanup_pocket(resource: Control, requesting_slave: Control = null) -> bool:
	for slave in _cleanup_center_by_slave.keys():
		if slave == requesting_slave:
			continue
		if not _is_cleanup_mode_active(slave):
			continue
		var center: Vector2 = _cleanup_center_by_slave.get(slave, Vector2.ZERO)
		var radius: float = GameState.get_bone_slave_resource_pickup_cleanup_radius_px()
		if resource.global_position.distance_squared_to(center) <= radius * radius:
			return true
	return false

func _assign_resource_to_slave(resource: Control, slave: Control) -> void:
	if resource == null or not is_instance_valid(resource):
		return
	if slave == null or not is_instance_valid(slave):
		return
	_clear_assignment_for_resource(resource)
	_clear_assignment_for_slave(slave)
	_resource_to_slave[resource] = slave
	_slave_to_resource[slave] = resource

func _clear_assignment_for_resource(resource: Control) -> void:
	if resource == null:
		return
	var slave := _resource_to_slave.get(resource, null) as Control
	_resource_to_slave.erase(resource)
	if slave != null and _slave_to_resource.get(slave, null) == resource:
		_slave_to_resource.erase(slave)

func _clear_assignment_for_slave(slave: Control) -> void:
	if slave == null:
		return
	var resource := _slave_to_resource.get(slave, null) as Control
	_slave_to_resource.erase(slave)
	if resource != null and _resource_to_slave.get(resource, null) == slave:
		_resource_to_slave.erase(resource)
	_pursuit_target_by_slave.erase(slave)

func _get_assigned_resource_for_slave(slave: Control) -> Control:
	if slave == null:
		return null
	var resource := _slave_to_resource.get(slave, null) as Control
	if resource == null or not is_instance_valid(resource):
		return null
	return resource

func _get_assigned_slave_for_resource(resource: Control) -> Control:
	if resource == null:
		return null
	var slave := _resource_to_slave.get(resource, null) as Control
	if slave == null or not is_instance_valid(slave):
		return null
	return slave

func _is_slave_ready_for_resource_work(slave: Control) -> bool:
	if slave == null or not is_instance_valid(slave):
		return false
	var state := String(slave.get("state"))
	return state == STATE_WANDERING or state == STATE_PURSUING or state == STATE_PICKING

func _choose_new_wander_route(slave: Control) -> void:
	var area_rect := _get_area_rect(get_slave_assigned_area(slave))
	var target := _random_actor_position_in_rect(area_rect, _get_control_size(slave, DEFAULT_SLAVE_SIZE))
	var pause_seconds: float = 0.0
	if _rng.randf() < WANDER_PAUSE_CHANCE:
		pause_seconds = _rng.randf_range(WANDER_PAUSE_MIN_SECONDS, WANDER_PAUSE_MAX_SECONDS)
	_wander_pause_remaining_by_slave[slave] = pause_seconds
	slave.set("wander_retarget_remaining_seconds", _rng.randf_range(
		GameState.get_bone_slave_wander_retarget_min_seconds(),
		GameState.get_bone_slave_wander_retarget_max_seconds()
	))
	_set_slave_route(slave, [target], STATE_WANDERING)

func _is_wander_pause_active(slave: Control) -> bool:
	return float(_wander_pause_remaining_by_slave.get(slave, 0.0)) > 0.0

func _set_slave_route(slave: Control, route: Array[Vector2], state: String) -> void:
	if slave == null or not is_instance_valid(slave):
		return
	slave.call("set_route_waypoints", route)
	slave.call("set_state", state)
	# Every fresh route restarts the shared accel/decel ease.
	EntityMovement.reset_ramp(_get_or_create_slave_ramp_state(slave))

func _get_or_create_slave_ramp_state(slave: Control) -> Dictionary:
	# Lazily build per-slave ramp state so any advance path always has a state
	# dict to update; cleared in _unregister_bone_slave on removal.
	if slave == null:
		return EntityMovement.make_ramp_state()
	var existing: Variant = _slave_ramp_state.get(slave, null)
	if existing is Dictionary:
		return existing
	var fresh: Dictionary = EntityMovement.make_ramp_state()
	_slave_ramp_state[slave] = fresh
	return fresh

func _advance_slave_along_route(slave: Control, delta: float) -> bool:
	# Delegates to the shared EntityMovement helper using whole-route ease so
	# corner waypoints do not slow the slave — only the final waypoint triggers
	# arrival deceleration.
	if slave == null or not is_instance_valid(slave):
		return true
	if not _slave_has_route(slave):
		return true

	var route: Array[Vector2] = slave.route_waypoints
	var result: Dictionary = EntityMovement.advance_along_route(
		slave.global_position,
		route,
		GameState.get_bone_slave_move_speed_px_per_second(),
		delta,
		_get_or_create_slave_ramp_state(slave),
		ROUTE_REACHED_EPSILON
	)
	slave.global_position = result["new_pos"]
	var consumed: int = int(result.get("consumed_waypoint_count", 0))
	for i in range(consumed):
		slave.call("pop_route_waypoint")
	var motion: Vector2 = result.get("motion", Vector2.ZERO)
	if motion != Vector2.ZERO and slave.has_method("update_facing_from_motion"):
		slave.call("update_facing_from_motion", motion)
	return not _slave_has_route(slave)

func _slave_has_route(slave: Control) -> bool:
	if slave == null or not is_instance_valid(slave):
		return false
	if not slave.has_method("has_route_waypoints"):
		return false
	return bool(slave.call("has_route_waypoints"))

func _should_refresh_pursuit_route(slave: Control, target_pos: Vector2) -> bool:
	if not _slave_has_route(slave):
		return true
	var previous: Variant = _pursuit_target_by_slave.get(slave, null)
	if not (previous is Vector2):
		return true
	return (previous as Vector2).distance_to(target_pos) > PURSUIT_REPATH_DISTANCE_PX

func _is_slave_overlapping_resource(slave: Control, resource: Control) -> bool:
	if slave == null or not is_instance_valid(slave):
		return false
	if resource == null or not is_instance_valid(resource):
		return false
	return slave.get_global_rect().intersects(resource.get_global_rect())

func _get_resource_interaction_target(slave: Control, resource: Control) -> Vector2:
	# Pick the closest legal top-left position that causes the slave rect to
	# overlap the resource rect while keeping the whole slave in the resource area.
	var actor_size := _get_control_size(slave, DEFAULT_SLAVE_SIZE)
	var allowed := _get_top_left_rect_inside(_get_resource_area_rect(), actor_size)
	var target_rect := resource.get_global_rect()
	var overlap_domain := Rect2(target_rect.position - actor_size + Vector2.ONE, target_rect.size + actor_size - Vector2.ONE * 2.0)
	var reachable := _intersect_rects(allowed, overlap_domain)
	if reachable.size.x > 0.0 and reachable.size.y > 0.0:
		return _clamp_point_to_rect(slave.global_position, reachable)
	return _clamp_point_to_rect(target_rect.get_center() - actor_size * 0.5, allowed)

func _random_actor_position_in_rect(rect: Rect2, actor_size: Vector2) -> Vector2:
	var allowed := _get_top_left_rect_inside(rect, actor_size)
	return Vector2(
		_rng.randf_range(allowed.position.x, allowed.position.x + allowed.size.x),
		_rng.randf_range(allowed.position.y, allowed.position.y + allowed.size.y)
	)

func _build_route(slave: Control, goal_rect: Rect2) -> Array[Vector2]:
	# Generalized inter-area route builder. Returns waypoints from the slave's
	# current position to a landing point in goal_rect, routing around the creature
	# area (the only obstacle) by passing just below it when a straight line would
	# clip it. The landing is chosen by _choose_edge_landing from the last waypoint
	# before the area, so the entity enters along the nearest edge. Assumes no play
	# area sits above the creature area, which holds for the current layout.
	var actor_size := _get_control_size(slave, DEFAULT_SLAVE_SIZE)
	var start := slave.global_position
	var blocked := _creature_blocked_rect(actor_size)
	# Representative target for routing decisions: the legal landing point nearest
	# the start. Using the area (not the final landing) keeps the around-creature
	# decision stable while the exact landing is chosen from the last waypoint.
	var area_ref := _clamp_point_to_rect(start, _get_top_left_rect_inside(goal_rect, actor_size))

	# Direct run when the straight segment never enters the blocked region.
	if not _segment_intersects_rect(start, area_ref, blocked):
		return [_choose_edge_landing(start, goal_rect, actor_size)]

	# A "lane" just below the blocked region is always clear; cross under there.
	var lane_y: float = blocked.position.y + blocked.size.y + ROUTE_OBSTACLE_LANE_EPSILON_PX
	var left_lane_x: float = blocked.position.x - ROUTE_OBSTACLE_LANE_EPSILON_PX
	var right_lane_x: float = blocked.position.x + blocked.size.x + ROUTE_OBSTACLE_LANE_EPSILON_PX
	var goal_lane_x: float = left_lane_x if area_ref.x <= blocked.get_center().x else right_lane_x

	var route: Array[Vector2] = []
	var cursor := start
	# Drop straight to the lane when starting above it. A clear start above the
	# lane is always horizontally outside the blocked span (no area sits above the
	# creature area), so this vertical drop never clips it.
	if start.y < lane_y:
		var drop := Vector2(start.x, lane_y)
		route.append(drop)
		cursor = drop
	# If a straight run to the area would still clip it, cross beneath the creature
	# to the destination's side first.
	if _segment_intersects_rect(cursor, area_ref, blocked):
		var cross := Vector2(goal_lane_x, lane_y)
		route.append(cross)
		cursor = cross
	# Land along the edge of the area nearest the final waypoint (cursor).
	route.append(_choose_edge_landing(cursor, goal_rect, actor_size))
	return route

func _choose_edge_landing(approach: Vector2, goal_rect: Rect2, actor_size: Vector2) -> Vector2:
	# Choose a landing top-left position inside goal_rect along the edge nearest the
	# approach point (the last waypoint before this area). The landing sits within
	# AREA_LANDING_EDGE_BAND_PX of that edge; along the edge it is random, except a y
	# already aligned with a legal landing y is kept so the entity enters straight.
	var allowed := _get_top_left_rect_inside(goal_rect, actor_size)
	if allowed.size.x <= 0.0 or allowed.size.y <= 0.0:
		return _clamp_point_to_rect(approach, allowed)
	var left: float = allowed.position.x
	var right: float = allowed.position.x + allowed.size.x
	var top: float = allowed.position.y
	var bottom: float = allowed.position.y + allowed.size.y
	var band_x: float = minf(AREA_LANDING_EDGE_BAND_PX, allowed.size.x)
	var band_y: float = minf(AREA_LANDING_EDGE_BAND_PX, allowed.size.y)
	match _nearest_rect_edge(approach, goal_rect):
		EDGE_LEFT:
			return Vector2(_rng.randf_range(left, left + band_x), _aligned_or_random(approach.y, top, bottom))
		EDGE_RIGHT:
			return Vector2(_rng.randf_range(right - band_x, right), _aligned_or_random(approach.y, top, bottom))
		EDGE_TOP:
			return Vector2(_rng.randf_range(left, right), _rng.randf_range(top, top + band_y))
		_:
			return Vector2(_rng.randf_range(left, right), _rng.randf_range(bottom - band_y, bottom))

func _aligned_or_random(approach_value: float, lo: float, hi: float) -> float:
	# Keep the approach coordinate when it is already within the legal range so the
	# entity enters straight; otherwise pick a random value along the edge.
	if approach_value >= lo and approach_value <= hi:
		return approach_value
	return _rng.randf_range(lo, hi)

func _nearest_rect_edge(point: Vector2, rect: Rect2) -> String:
	# Return the id of the rect edge nearest to point (distance to the edge
	# segment). Used to decide which edge a travelling entity lands along.
	var corner_tl := rect.position
	var corner_tr := Vector2(rect.position.x + rect.size.x, rect.position.y)
	var corner_br := rect.position + rect.size
	var corner_bl := Vector2(rect.position.x, rect.position.y + rect.size.y)
	var nearest_edge := EDGE_LEFT
	var nearest_dist := _distance_to_segment(point, corner_tl, corner_bl)
	var d_right := _distance_to_segment(point, corner_tr, corner_br)
	if d_right < nearest_dist:
		nearest_dist = d_right
		nearest_edge = EDGE_RIGHT
	var d_top := _distance_to_segment(point, corner_tl, corner_tr)
	if d_top < nearest_dist:
		nearest_dist = d_top
		nearest_edge = EDGE_TOP
	var d_bottom := _distance_to_segment(point, corner_bl, corner_br)
	if d_bottom < nearest_dist:
		nearest_edge = EDGE_BOTTOM
	return nearest_edge

func _distance_to_segment(point: Vector2, a: Vector2, b: Vector2) -> float:
	return point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b))

func _creature_blocked_rect(actor_size: Vector2) -> Rect2:
	# The set of slave top-left positions whose body would overlap the creature
	# area, expanded by the actor size (Minkowski) plus a margin so the body stays
	# clear of the area edge. Routes treat this as the only obstacle. Note: only
	# the creature area is avoided, never the smaller creature body inside it.
	var creature_rect := _get_creature_area_rect()
	var pad := Vector2(float(GameState.UI_MARGIN_PX), float(GameState.UI_MARGIN_PX))
	return Rect2(
		creature_rect.position - actor_size - pad,
		creature_rect.size + actor_size + pad * 2.0
	)

func _segment_intersects_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	# True when segment a-b touches rect: either endpoint inside, or the segment
	# crosses any of the four edges. Used to decide whether a straight route would
	# clip the creature area.
	if rect.has_point(a) or rect.has_point(b):
		return true
	var corner_tl := rect.position
	var corner_tr := Vector2(rect.position.x + rect.size.x, rect.position.y)
	var corner_br := rect.position + rect.size
	var corner_bl := Vector2(rect.position.x, rect.position.y + rect.size.y)
	if Geometry2D.segment_intersects_segment(a, b, corner_tl, corner_tr) != null:
		return true
	if Geometry2D.segment_intersects_segment(a, b, corner_tr, corner_br) != null:
		return true
	if Geometry2D.segment_intersects_segment(a, b, corner_br, corner_bl) != null:
		return true
	if Geometry2D.segment_intersects_segment(a, b, corner_bl, corner_tl) != null:
		return true
	return false

func get_slave_assigned_area(slave: Control) -> String:
	# The area a slave is currently assigned to. Defaults to the resource area so
	# un-assigned slaves keep the existing loose-resource collection behavior.
	return String(_assigned_area_by_slave.get(slave, DEFAULT_ASSIGNED_AREA))

func set_slave_assigned_area(slave: Control, area_id: String) -> void:
	# Public hook for future task/area assignment. Changing the area redirects the
	# slave's travel and wander targets on the next process pass.
	if slave == null or not is_instance_valid(slave):
		return
	_assigned_area_by_slave[slave] = area_id

func dev_assign_all_slaves_to_random_other_area() -> String:
	# Dev helper: reassign every spawned bone slave to one randomly chosen area
	# that differs from their current shared assignment (using the first slave as
	# the representative). Returns the chosen area id, or "" if there is nothing to
	# reassign. The change takes effect on the next process pass.
	if _bone_slaves.is_empty():
		return ""
	var current := get_slave_assigned_area(_bone_slaves[0])
	var choices: Array[String] = []
	for area in ASSIGNABLE_AREAS:
		if area != current:
			choices.append(area)
	if choices.is_empty():
		return ""
	var chosen: String = choices[_rng.randi_range(0, choices.size() - 1)]
	for slave in _bone_slaves:
		if slave != null and is_instance_valid(slave):
			set_slave_assigned_area(slave, chosen)
	return chosen

func _get_area_rect(area_id: String) -> Rect2:
	# Single source mapping an area id to its current global Rect2 so travel and
	# wander logic never hardcode a specific area.
	match area_id:
		AREA_SEED:
			return _get_seed_area_rect()
		AREA_STAGING:
			return _get_staging_area_rect()
		AREA_RESOURCE:
			return _get_resource_area_rect()
		AREA_EXIT:
			return _get_exit_area_rect()
		AREA_CROP:
			return _get_crop_field_rect(_get_canvas_rect())
		_:
			return _get_resource_area_rect()

func _get_exit_area_rect() -> Rect2:
	# Right lower play area, mirror of staging: right of the crop field out to the
	# canvas edge, from just below the creature area down to the bottom margin.
	var margin: float = float(GameState.UI_MARGIN_PX)
	var canvas_rect := _get_canvas_rect()
	var crop_rect := _get_crop_field_rect(canvas_rect)
	var creature_rect := _get_creature_area_rect()
	var left: float = crop_rect.position.x + crop_rect.size.x + margin
	var top: float = creature_rect.position.y + creature_rect.size.y + margin
	var right: float = canvas_rect.position.x + canvas_rect.size.x - margin
	var bottom: float = canvas_rect.position.y + canvas_rect.size.y - margin
	return Rect2(
		Vector2(left, top),
		Vector2(maxf(1.0, right - left), maxf(1.0, bottom - top))
	)

func _get_seed_area_rect() -> Rect2:
	# Seed area: below the seed button, above staging, and left of the creature.
	# Spawns enter here first before routing toward the resource area.
	var margin: float = float(GameState.UI_MARGIN_PX)
	var canvas_rect := _get_canvas_rect()
	var creature_rect := _get_creature_area_rect()
	var staging_rect := _get_staging_area_rect()
	var top: float = canvas_rect.position.y + margin
	if _seed_button != null and is_instance_valid(_seed_button):
		top = _seed_button.get_global_rect().position.y + _seed_button.get_global_rect().size.y + margin
	var bottom: float = staging_rect.position.y - margin
	var left: float = canvas_rect.position.x + margin
	var right: float = creature_rect.position.x - margin
	return Rect2(
		Vector2(left, top),
		Vector2(maxf(1.0, right - left), maxf(1.0, bottom - top))
	)

func _get_staging_area_rect() -> Rect2:
	var margin: float = float(GameState.UI_MARGIN_PX)
	var canvas_rect := _get_canvas_rect()
	var crop_rect := _get_crop_field_rect(canvas_rect)
	var left: float = canvas_rect.position.x + margin
	var top: float = _get_creature_area_rect().position.y + _get_creature_area_rect().size.y + margin
	var right: float = crop_rect.position.x - margin
	var bottom: float = canvas_rect.position.y + canvas_rect.size.y - margin
	return Rect2(Vector2(left, top), Vector2(maxf(1.0, right - left), maxf(1.0, bottom - top)))

func _get_resource_area_rect() -> Rect2:
	# Keep this fallback aligned with Main/PreyDirector resource-area geometry so
	# routing and resource eligibility describe the same visible area.
	var margin: float = float(GameState.UI_MARGIN_PX)
	var canvas_rect := _get_canvas_rect()
	var crop_rect := _get_crop_field_rect(canvas_rect)
	var creature_rect := _get_creature_area_rect()
	var area_width: float = crop_rect.size.x * 2.0
	var left: float = crop_rect.get_center().x - area_width * 0.5
	var top: float = creature_rect.position.y + creature_rect.size.y + margin
	var bottom: float = crop_rect.position.y - margin
	return Rect2(Vector2(left, top), Vector2(maxf(1.0, area_width), maxf(1.0, bottom - top)))

func _get_creature_area_rect() -> Rect2:
	var margin: float = float(GameState.UI_MARGIN_PX)
	var canvas_rect := _get_canvas_rect()
	if _creature != null and is_instance_valid(_creature) and _creature.has_method("get_creature_area_rect"):
		var creature_rect: Variant = _creature.call("get_creature_area_rect")
		if creature_rect is Rect2:
			return creature_rect
	var area_size := Vector2(canvas_rect.size.x * ((2.0 / 3.0) - 0.05), canvas_rect.size.y * 0.50)
	var area_position := canvas_rect.position + Vector2((canvas_rect.size.x - area_size.x) * 0.5, margin)
	return Rect2(area_position, area_size)

func _get_crop_field_rect(canvas_rect: Rect2) -> Rect2:
	if _crop_field != null and is_instance_valid(_crop_field):
		return _crop_field.get_global_rect()
	var field_size := Vector2(canvas_rect.size.x * 0.20, canvas_rect.size.y * 0.30)
	var field_position := Vector2(
		canvas_rect.position.x + (canvas_rect.size.x - field_size.x) * 0.5,
		canvas_rect.position.y + canvas_rect.size.y - float(GameState.UI_MARGIN_PX) - field_size.y
	)
	return Rect2(field_position, field_size)

func _get_canvas_rect() -> Rect2:
	if _layout_canvas != null and is_instance_valid(_layout_canvas):
		return _layout_canvas.get_global_rect()
	if _animal_layer != null and is_instance_valid(_animal_layer):
		return _animal_layer.get_global_rect()
	return Rect2(Vector2.ZERO, Vector2(GameState.UI_REF_WIDTH_PX, GameState.UI_REF_HEIGHT_PX))

func _is_slave_inside_assigned_area(slave: Control) -> bool:
	if slave == null or not is_instance_valid(slave):
		return false
	return _get_area_rect(get_slave_assigned_area(slave)).encloses(slave.get_global_rect())

func _get_top_left_rect_inside(rect: Rect2, actor_size: Vector2) -> Rect2:
	return Rect2(
		rect.position,
		Vector2(maxf(0.0, rect.size.x - actor_size.x), maxf(0.0, rect.size.y - actor_size.y))
	)

func _intersect_rects(a: Rect2, b: Rect2) -> Rect2:
	var min_x: float = maxf(a.position.x, b.position.x)
	var min_y: float = maxf(a.position.y, b.position.y)
	var max_x: float = minf(a.position.x + a.size.x, b.position.x + b.size.x)
	var max_y: float = minf(a.position.y + a.size.y, b.position.y + b.size.y)
	return Rect2(Vector2(min_x, min_y), Vector2(maxf(0.0, max_x - min_x), maxf(0.0, max_y - min_y)))

func _clamp_point_to_rect(point: Vector2, rect: Rect2) -> Vector2:
	return Vector2(
		clampf(point.x, rect.position.x, rect.position.x + rect.size.x),
		clampf(point.y, rect.position.y, rect.position.y + rect.size.y)
	)

func _get_control_size(ctrl: Control, fallback_size: Vector2) -> Vector2:
	if ctrl == null or not is_instance_valid(ctrl):
		return fallback_size
	var ctrl_size := ctrl.size
	if ctrl_size == Vector2.ZERO and ctrl.custom_minimum_size != Vector2.ZERO:
		ctrl_size = ctrl.custom_minimum_size
	if ctrl_size == Vector2.ZERO:
		ctrl_size = fallback_size
	return ctrl_size

func _prune_invalid_runtime_state() -> void:
	for i in range(_bone_slaves.size() - 1, -1, -1):
		var slave := _bone_slaves[i]
		if slave == null or not is_instance_valid(slave):
			_bone_slaves.remove_at(i)

	for i in range(_resources.size() - 1, -1, -1):
		var resource := _resources[i]
		if resource == null or not is_instance_valid(resource):
			_resources.remove_at(i)

	for resource in _resource_to_slave.keys():
		if resource == null or not is_instance_valid(resource):
			_clear_assignment_for_resource(resource)
			continue
		var slave := _resource_to_slave.get(resource, null) as Control
		if slave == null or not is_instance_valid(slave):
			_clear_assignment_for_resource(resource)

	for slave in _slave_to_resource.keys():
		if slave == null or not is_instance_valid(slave):
			_clear_assignment_for_slave(slave)
			continue
		var resource := _slave_to_resource.get(slave, null) as Control
		if resource == null or not is_instance_valid(resource):
			_clear_assignment_for_slave(slave)

	for resource in _resource_in_motion.keys():
		if resource == null or not is_instance_valid(resource):
			_resource_in_motion.erase(resource)

	for slave in _cleanup_center_by_slave.keys():
		if slave == null or not is_instance_valid(slave):
			_clear_cleanup_mode(slave)

# Future exit-area routing note:
# When bone slaves later carry fattened prey from the exit area or return from
# it, route through the exit area's top-left 50px square using the actor's
# top-left anchor, then optionally through the staging area's top-right 50px
# square using the actor's top-right anchor. If headed to the seed area, the
# final target should be on the right half of the seed area's bottom edge and
# must place the whole body inside the seed area, not the resource area.
