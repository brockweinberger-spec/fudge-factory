extends Node
class_name PreyDirector

# Owns the live prey loop: timed spawning into the staging area, wandering,
# crop-capacity assignment, eating, drag-release handoff to the creature, and
# cleanup after prey exits the right side of the screen.

@export var prey_animal_scene: PackedScene
@export var crop_field_path: NodePath
@export var animal_layer_path: NodePath
@export var layout_canvas_path: NodePath
@export var creature_path: NodePath

const PREY_WANDER_PAUSE_CHANCE_ON_RETARGET: float = 0.65
const PREY_WANDER_PAUSE_MIN_SECONDS: float = 0.7
const PREY_WANDER_PAUSE_MAX_SECONDS: float = 6
const PREY_WANDER_MAX_DISTANCE_STAGING_WIDTH_FRACTION: float = 0.33
const PREY_MOVEMENT_RAMP_SECONDS: float = 0.35
const PREY_MOVEMENT_RAMP_START_FRACTION: float = 0.25

var _crop_field: CropField = null
var _animal_layer: Control = null
var _layout_canvas: Control = null
var _creature: Control = null
var _prey_animals: Array[Control] = []
var _prey_exit_targets: Dictionary = {}
var _prey_wander_pause_remaining_seconds: Dictionary = {}
var _prey_movement_ramp_elapsed_seconds: Dictionary = {}
var _spawn_timer_active: bool = false
var _spawn_elapsed_seconds: float = 0.0
var _spawn_delay_seconds: float = 0.0
var _rng := RandomNumberGenerator.new()
# Per-crop-type rotation counter so that when more than one prey type can eat
# the deficit crop, the selector takes turns evenly across spawns instead of
# always picking the same prey type from the eligible list.
var _crop_round_robin_indexes: Dictionary = {}

func _ready() -> void:
	_rng.randomize()
	_crop_field = get_node_or_null(crop_field_path) as CropField
	_animal_layer = get_node_or_null(animal_layer_path) as Control
	_layout_canvas = get_node_or_null(layout_canvas_path) as Control
	_creature = get_node_or_null(creature_path) as Control
	_arm_spawn_timer_if_needed()

func _process(delta: float) -> void:
	_prune_invalid_prey()
	_update_prey_animals(delta)
	_assign_waiting_prey_to_crops()
	_update_spawn_timer(delta)

func _arm_spawn_timer_if_needed() -> void:
	# Spawns are timer-driven and capped by GameState so staging never fills
	# beyond the current authored prey population limit.
	if _spawn_timer_active:
		return
	if _prey_animals.size() >= GameState.get_prey_animal_fa_cap():
		return
	_spawn_delay_seconds = _rng.randf_range(
		GameState.get_prey_spawn_min_seconds(),
		GameState.get_prey_spawn_max_seconds()
	)
	_spawn_elapsed_seconds = 0.0
	_spawn_timer_active = true

func _update_spawn_timer(delta: float) -> void:
	if delta <= 0.0:
		return
	if not _spawn_timer_active:
		_arm_spawn_timer_if_needed()
		return
	if _prey_animals.size() >= GameState.get_prey_animal_fa_cap():
		_spawn_timer_active = false
		_spawn_elapsed_seconds = 0.0
		return

	_spawn_elapsed_seconds += delta
	if _spawn_elapsed_seconds >= _spawn_delay_seconds:
		_spawn_timer_active = false
		_spawn_elapsed_seconds = 0.0
		_spawn_prey_animal(_pick_next_prey_type())
		_arm_spawn_timer_if_needed()

# Picks which prey type should occupy the next natural spawn slot so that the
# resulting animal population (measured in eat-capacity) tracks current crop
# demand (measured in unreserved capacity) per crop type. Falls back to the
# authored weighted random when there is no useful crop signal: no crops, all
# crops fully reserved, or current/queued animals already cover demand.
func _pick_next_prey_type() -> String:
	if _crop_field == null or not is_instance_valid(_crop_field):
		return GameState.roll_prey_type_id()

	var crop_capacity: Dictionary = _crop_field.get_unreserved_capacity_by_crop_type()
	if crop_capacity.is_empty():
		return GameState.roll_prey_type_id()

	# Sum eat_capacity of prey that still have unmet, unreserved hunger, broken
	# out by every crop type each such prey can eat. An animal that has been
	# fully fed OR has reservations that will fully feed it is excluded.
	var animal_capacity: Dictionary = {}
	for prey in _prey_animals:
		if prey == null or not is_instance_valid(prey):
			continue
		var eat_capacity: int = int(prey.get("eat_capacity"))
		var eaten_count: int = int(prey.get("eaten_count"))
		var reservation_amount: int = int(prey.get("reservation_amount"))
		if eat_capacity - eaten_count - reservation_amount <= 0:
			continue
		var prey_type_id: String = String(prey.get("prey_type_id"))
		for crop_type_id in GameState.CROP_TYPE_IDS:
			if GameState.prey_can_eat_crop(prey_type_id, crop_type_id):
				animal_capacity[crop_type_id] = int(animal_capacity.get(crop_type_id, 0)) + eat_capacity

	# Walk crop types in the authored CROP_TYPE_IDS order so deficit ties break
	# deterministically. The crop type with the largest positive deficit wins.
	var best_crop_type: String = ""
	var best_deficit: int = 0
	for crop_type_id in GameState.CROP_TYPE_IDS:
		var demand: int = int(crop_capacity.get(crop_type_id, 0))
		if demand <= 0:
			continue
		var supply: int = int(animal_capacity.get(crop_type_id, 0))
		var deficit: int = demand - supply
		if deficit > best_deficit:
			best_deficit = deficit
			best_crop_type = crop_type_id

	if best_crop_type.is_empty():
		return GameState.roll_prey_type_id()

	var eligible: Array[String] = GameState.get_prey_types_for_crop(best_crop_type)
	if eligible.is_empty():
		return GameState.roll_prey_type_id()
	if eligible.size() == 1:
		return eligible[0]

	# Round-robin tie-break per crop type so multi-eater crops alternate fairly.
	var index: int = int(_crop_round_robin_indexes.get(best_crop_type, 0))
	var pick: String = eligible[index % eligible.size()]
	_crop_round_robin_indexes[best_crop_type] = index + 1
	return pick

func _spawn_prey_animal(prey_type_id: String) -> void:
	# New prey enter fully offscreen on the left, then wander toward a staging
	# target unless crop assignment takes precedence on a later process pass.
	if prey_animal_scene == null:
		push_warning("PreyDirector: prey animal scene is missing.")
		return
	if _animal_layer == null or not is_instance_valid(_animal_layer):
		push_warning("PreyDirector: animal layer is missing.")
		return

	var prey := prey_animal_scene.instantiate() as Control
	if prey == null:
		push_warning("PreyDirector: prey animal scene did not instantiate as Control.")
		return

	_animal_layer.add_child(prey)
	if prey.has_method("apply_type"):
		prey.call("apply_type", prey_type_id)
	prey.global_position = _build_prey_spawn_position(prey)
	_mark_prey_wandering(prey, _random_wander_point_near_prey(prey))
	if prey.has_signal("drag_released"):
		prey.connect("drag_released", Callable(self, "_on_prey_drag_released"))
	_prey_animals.append(prey)
	prey.tree_exited.connect(func():
		_release_prey_reservation(prey)
		_prey_exit_targets.erase(prey)
		_clear_prey_wander_pause(prey)
		_clear_prey_movement_ramp(prey)
		_prey_animals.erase(prey)
	)

func _update_prey_animals(delta: float) -> void:
	if delta <= 0.0:
		return
	for prey in _prey_animals:
		if prey == null or not is_instance_valid(prey):
			continue
		if prey.has_method("is_dragging") and bool(prey.call("is_dragging")):
			continue
		match String(prey.get("state")):
			"wandering":
				_update_wandering_prey(prey, delta)
			"moving_to_crop":
				_update_crop_bound_prey(prey, delta)
			"eating":
				_update_eating_prey(prey, delta)
			"exiting":
				_update_exiting_prey(prey, delta)

func _update_wandering_prey(prey: Control, delta: float) -> void:
	if _update_prey_wander_pause(prey, delta):
		return

	var target_position: Vector2 = _get_prey_target_position(prey)
	if _is_prey_feed_full(prey):
		if prey.global_position.distance_to(target_position) <= 3.0:
			if _try_pause_prey_before_wander_retarget(prey):
				return
			target_position = _choose_new_prey_wander_target(prey)
		_move_prey_toward(prey, target_position, delta)
		return

	if prey.global_position.distance_to(target_position) <= 3.0:
		if _try_pause_prey_before_wander_retarget(prey):
			return
		target_position = _choose_new_prey_wander_target(prey)
	_move_prey_toward(prey, target_position, delta)

func _update_crop_bound_prey(prey: Control, delta: float) -> void:
	var target_position: Vector2 = _get_prey_target_position(prey)
	_move_prey_toward(prey, target_position, delta)
	if prey.global_position.distance_to(target_position) <= 4.0:
		if prey.has_method("mark_eating"):
			prey.call("mark_eating")

func _update_eating_prey(prey: Control, delta: float) -> void:
	var eat_elapsed_seconds: float = float(prey.get("eat_elapsed_seconds")) + delta
	prey.set("eat_elapsed_seconds", eat_elapsed_seconds)
	if eat_elapsed_seconds < float(prey.get("eat_time_seconds")):
		return

	var consumed: int = 0
	if _crop_field != null and is_instance_valid(_crop_field):
		consumed = _crop_field.consume_crop_reservation(prey)
	if prey.has_method("apply_feed"):
		prey.call("apply_feed", consumed)
	if _is_prey_feed_full(prey):
		_begin_prey_exit(prey)
	else:
		_mark_prey_wandering(prey, _random_wander_point_near_prey(prey))

func _assign_waiting_prey_to_crops() -> void:
	# Crop assignment is pull-based from prey to crops. Partially fed prey sort
	# ahead of fresh prey so limited crop capacity finishes existing feeders
	# before starting new ones.
	if _crop_field == null or not is_instance_valid(_crop_field):
		return

	var candidates: Array[Control] = []
	for prey in _prey_animals:
		if prey == null or not is_instance_valid(prey):
			continue
		if String(prey.get("state")) != "wandering":
			continue
		if _is_prey_feed_full(prey):
			continue
		candidates.append(prey)

	candidates.sort_custom(func(a: Control, b: Control) -> bool:
		if _has_prey_partial_feed(a) != _has_prey_partial_feed(b):
			return _has_prey_partial_feed(a)
		return a.eaten_count > b.eaten_count
	)

	for prey in candidates:
		if String(prey.get("state")) != "wandering":
			continue
		var needed: int = _get_prey_remaining_eat_capacity(prey)
		var reservation: Dictionary = _crop_field.reserve_crop_for_prey(prey, String(prey.get("prey_type_id")), needed)
		if reservation.is_empty():
			continue
		var target_pos: Vector2 = reservation.get("target_position", prey.global_position)
		var amount: int = int(reservation.get("amount", needed))
		_clear_prey_wander_pause(prey)
		if prey.has_method("mark_moving_to_crop"):
			prey.call("mark_moving_to_crop", target_pos - prey.size * 0.5, amount)
			_reset_prey_movement_ramp(prey)

func _move_prey_toward(prey: Control, target_pos: Vector2, delta: float) -> void:
	# Every route uses the same eased speed profile: start slow, ramp up, then
	# slow before arrival. Fattened prey simply provide a lower top speed.
	var offset: Vector2 = target_pos - prey.global_position
	var distance: float = offset.length()
	if distance <= 0.01:
		prey.global_position = target_pos
		return
	var top_speed: float = maxf(0.0, float(prey.get("move_speed_px_per_second")))
	var step: float = top_speed * _get_prey_movement_ramp_fraction(prey, distance, top_speed) * delta
	_advance_prey_movement_ramp(prey, delta)
	if step >= distance:
		prey.global_position = target_pos
	else:
		prey.global_position += offset.normalized() * step

func _begin_prey_exit(prey: Control) -> void:
	# Once prey has eaten its required crop capacity, the director owns exit
	# travel and cleanup unless the player feeds it to the creature first.
	_release_prey_reservation(prey)
	_clear_prey_wander_pause(prey)
	var exit_target := _build_prey_exit_target(prey)
	_prey_exit_targets[prey] = exit_target
	if prey.has_method("mark_exiting"):
		prey.call("mark_exiting", exit_target)
		_reset_prey_movement_ramp(prey)

func _update_exiting_prey(prey: Control, delta: float) -> void:
	var target_position: Vector2 = _get_prey_target_position(prey)
	_move_prey_toward(prey, target_position, delta)
	if _is_prey_fully_offscreen_right(prey):
		_finish_prey_exit(prey)

func _on_prey_drag_released(prey: Control) -> void:
	if prey == null or not is_instance_valid(prey):
		return
	if _creature != null and is_instance_valid(_creature) and _creature.has_method("try_feed_prey") and bool(_creature.call("try_feed_prey", prey)):
		_finish_prey_exit(prey)
		return
	if _is_prey_feed_full(prey):
		_begin_prey_exit(prey)
	else:
		_mark_prey_wandering(prey, _random_wander_point_near_prey(prey))

func _finish_prey_exit(prey: Control) -> void:
	# Finish by removing runtime bookkeeping, then free the actor so tree-exit
	# cleanup can catch any remaining references.
	_release_prey_reservation(prey)
	_prey_exit_targets.erase(prey)
	_prey_animals.erase(prey)
	if prey != null and is_instance_valid(prey):
		prey.queue_free()

func _build_prey_exit_target(prey: Control) -> Vector2:
	var exit_rect := _get_exit_area_rect()
	var exit_y: float = _pick_exit_y_without_overlap(prey, exit_rect)
	var exit_x: float = exit_rect.position.x + exit_rect.size.x + prey.size.x + float(GameState.UI_MARGIN_PX)
	return Vector2(exit_x, exit_y)

func _pick_exit_y_without_overlap(prey: Control, exit_rect: Rect2) -> float:
	var min_y: float = exit_rect.position.y
	var max_y: float = maxf(min_y, exit_rect.position.y + exit_rect.size.y - prey.size.y)
	for i in range(24):
		var candidate_y: float = _rng.randf_range(min_y, max_y)
		if not _would_exit_y_overlap(prey, candidate_y):
			return candidate_y
	return _rng.randf_range(min_y, max_y)

func _would_exit_y_overlap(prey: Control, candidate_y: float) -> bool:
	var candidate_rect := Rect2(Vector2(0.0, candidate_y), prey.size)
	for other_prey in _prey_animals:
		if other_prey == null or not is_instance_valid(other_prey):
			continue
		if other_prey == prey:
			continue
		if String(other_prey.get("state")) != "exiting":
			continue
		var other_target: Variant = _prey_exit_targets.get(other_prey, null)
		if not (other_target is Vector2):
			continue
		var other_rect := Rect2(Vector2(0.0, other_target.y), other_prey.size)
		if candidate_rect.intersects(other_rect):
			return true
	return false

func _is_prey_fully_offscreen_right(prey: Control) -> bool:
	if _layout_canvas == null or not is_instance_valid(_layout_canvas):
		return false
	var canvas_rect: Rect2 = _layout_canvas.get_global_rect()
	return prey.global_position.x >= canvas_rect.position.x + canvas_rect.size.x + float(GameState.UI_MARGIN_PX)

func _build_prey_spawn_position(prey: Control) -> Vector2:
	var staging_rect := _get_staging_area_rect()
	var min_y: float = staging_rect.position.y
	var max_y: float = maxf(min_y, staging_rect.position.y + staging_rect.size.y - prey.size.y)
	var spawn_x: float = staging_rect.position.x - prey.size.x - float(GameState.UI_MARGIN_PX)
	if _layout_canvas != null and is_instance_valid(_layout_canvas):
		spawn_x = _layout_canvas.get_global_rect().position.x - prey.size.x - float(GameState.UI_MARGIN_PX)
	return Vector2(spawn_x, _rng.randf_range(min_y, max_y))

func _random_point_in_staging_area(actor_size: Vector2) -> Vector2:
	var rect := _get_staging_area_rect()
	var max_x: float = maxf(rect.position.x, rect.position.x + rect.size.x - actor_size.x)
	var max_y: float = maxf(rect.position.y, rect.position.y + rect.size.y - actor_size.y)
	return Vector2(
		_rng.randf_range(rect.position.x, max_x),
		_rng.randf_range(rect.position.y, max_y)
	)

func _random_wander_point_near_prey(prey: Control) -> Vector2:
	if prey == null or not is_instance_valid(prey):
		return _random_point_in_staging_area(Vector2.ZERO)

	var rect := _get_staging_area_rect()
	var max_x: float = maxf(rect.position.x, rect.position.x + rect.size.x - prey.size.x)
	var max_y: float = maxf(rect.position.y, rect.position.y + rect.size.y - prey.size.y)
	var max_distance: float = rect.size.x * PREY_WANDER_MAX_DISTANCE_STAGING_WIDTH_FRACTION
	var origin := prey.global_position
	for i in range(32):
		var angle := _rng.randf_range(0.0, TAU)
		var distance := sqrt(_rng.randf()) * max_distance
		var candidate := origin + Vector2(cos(angle), sin(angle)) * distance
		if (
			candidate.x >= rect.position.x
			and candidate.x <= max_x
			and candidate.y >= rect.position.y
			and candidate.y <= max_y
		):
			return candidate

	# If the animal is entering from off-screen or standing near a tight edge,
	# use the nearest in-bounds point as the shortest available wander target.
	return Vector2(
		clampf(origin.x, rect.position.x, max_x),
		clampf(origin.y, rect.position.y, max_y)
	)

func _update_prey_wander_pause(prey: Control, delta: float) -> bool:
	var remaining: float = float(_prey_wander_pause_remaining_seconds.get(prey, 0.0))
	if remaining <= 0.0:
		return false
	remaining = maxf(0.0, remaining - delta)
	if remaining > 0.0:
		_prey_wander_pause_remaining_seconds[prey] = remaining
		return true
	_clear_prey_wander_pause(prey)
	_choose_new_prey_wander_target(prey)
	return false

func _try_pause_prey_before_wander_retarget(prey: Control) -> bool:
	# Carries forward the old retarget pause: animals sometimes idle briefly
	# after reaching a wander point before choosing their next route.
	if _rng.randf() >= PREY_WANDER_PAUSE_CHANCE_ON_RETARGET:
		return false
	_prey_wander_pause_remaining_seconds[prey] = _rng.randf_range(
		PREY_WANDER_PAUSE_MIN_SECONDS,
		PREY_WANDER_PAUSE_MAX_SECONDS
	)
	return true

func _choose_new_prey_wander_target(prey: Control) -> Vector2:
	var target_position := _random_wander_point_near_prey(prey)
	_set_prey_target_position(prey, target_position)
	return target_position

func _mark_prey_wandering(prey: Control, target_position: Vector2) -> void:
	if prey != null and prey.has_method("mark_wandering"):
		prey.call("mark_wandering", target_position)
		_reset_prey_movement_ramp(prey)

func _clear_prey_wander_pause(prey: Control) -> void:
	_prey_wander_pause_remaining_seconds.erase(prey)

func _reset_prey_movement_ramp(prey: Control) -> void:
	if prey != null:
		_prey_movement_ramp_elapsed_seconds[prey] = 0.0

func _advance_prey_movement_ramp(prey: Control, delta: float) -> void:
	var elapsed: float = float(_prey_movement_ramp_elapsed_seconds.get(prey, PREY_MOVEMENT_RAMP_SECONDS))
	_prey_movement_ramp_elapsed_seconds[prey] = minf(PREY_MOVEMENT_RAMP_SECONDS, elapsed + maxf(0.0, delta))

func _get_prey_movement_ramp_fraction(prey: Control, remaining_distance: float, top_speed: float) -> float:
	var elapsed: float = float(_prey_movement_ramp_elapsed_seconds.get(prey, PREY_MOVEMENT_RAMP_SECONDS))
	var t: float = clampf(elapsed / PREY_MOVEMENT_RAMP_SECONDS, 0.0, 1.0)
	var smoothed: float = t * t * (3.0 - 2.0 * t)
	var acceleration_fraction: float = lerpf(PREY_MOVEMENT_RAMP_START_FRACTION, 1.0, smoothed)
	var arrival_fraction: float = _get_prey_arrival_slowdown_fraction(remaining_distance, top_speed)
	return minf(acceleration_fraction, arrival_fraction)

func _get_prey_arrival_slowdown_fraction(remaining_distance: float, top_speed: float) -> float:
	if top_speed <= 0.0:
		return 1.0
	var slowdown_distance: float = top_speed * PREY_MOVEMENT_RAMP_SECONDS * (
		(PREY_MOVEMENT_RAMP_START_FRACTION + 1.0) * 0.5
	)
	if slowdown_distance <= 0.0:
		return 1.0
	var t: float = clampf(remaining_distance / slowdown_distance, 0.0, 1.0)
	var smoothed: float = t * t * (3.0 - 2.0 * t)
	return lerpf(PREY_MOVEMENT_RAMP_START_FRACTION, 1.0, smoothed)

func _clear_prey_movement_ramp(prey: Control) -> void:
	_prey_movement_ramp_elapsed_seconds.erase(prey)

func _get_staging_area_rect() -> Rect2:
	var margin: float = float(GameState.UI_MARGIN_PX)
	if _layout_canvas == null or not is_instance_valid(_layout_canvas):
		return Rect2(Vector2(margin, margin), Vector2(360.0, 300.0))

	var canvas_rect: Rect2 = _layout_canvas.get_global_rect()
	var crop_rect := _get_crop_field_rect(canvas_rect)

	var left: float = canvas_rect.position.x + margin
	var top: float = _get_lower_prey_area_top(canvas_rect, margin)
	var right: float = crop_rect.position.x - margin
	var bottom: float = canvas_rect.position.y + canvas_rect.size.y - margin
	return Rect2(
		Vector2(left, top),
		Vector2(maxf(1.0, right - left), maxf(1.0, bottom - top))
	)

func _get_exit_area_rect() -> Rect2:
	var margin: float = float(GameState.UI_MARGIN_PX)
	if _layout_canvas == null or not is_instance_valid(_layout_canvas):
		return Rect2(Vector2(560.0, 540.0), Vector2(360.0, 300.0))

	var canvas_rect: Rect2 = _layout_canvas.get_global_rect()
	var crop_rect := _get_crop_field_rect(canvas_rect)

	var left: float = crop_rect.position.x + crop_rect.size.x + margin
	var top: float = _get_lower_prey_area_top(canvas_rect, margin)
	var right: float = canvas_rect.position.x + canvas_rect.size.x - margin
	var bottom: float = canvas_rect.position.y + canvas_rect.size.y - margin
	return Rect2(
		Vector2(left, top),
		Vector2(maxf(1.0, right - left), maxf(1.0, bottom - top))
	)

func get_resource_area_rect() -> Rect2:
	return _get_resource_area_rect()

func _get_resource_area_rect() -> Rect2:
	var margin: float = float(GameState.UI_MARGIN_PX)
	if _layout_canvas == null or not is_instance_valid(_layout_canvas):
		return Rect2(Vector2(360.0, 360.0), Vector2(360.0, 120.0))

	var canvas_rect: Rect2 = _layout_canvas.get_global_rect()
	var crop_rect := _get_crop_field_rect(canvas_rect)
	var creature_rect := _get_creature_area_rect(canvas_rect, margin)
	var area_width: float = crop_rect.size.x * 2.0
	var left: float = crop_rect.get_center().x - area_width * 0.5
	var top: float = creature_rect.position.y + creature_rect.size.y + margin
	var bottom: float = crop_rect.position.y - margin
	return Rect2(
		Vector2(left, top),
		Vector2(maxf(1.0, area_width), maxf(1.0, bottom - top))
	)

func _get_lower_prey_area_top(canvas_rect: Rect2, margin: float) -> float:
	var creature_rect := _get_creature_area_rect(canvas_rect, margin)
	return creature_rect.position.y + creature_rect.size.y + margin

func _get_creature_area_rect(canvas_rect: Rect2, margin: float) -> Rect2:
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

func _release_prey_reservation(prey: Control) -> void:
	if _crop_field != null and is_instance_valid(_crop_field):
		_crop_field.release_crop_reservation(prey)

func _prune_invalid_prey() -> void:
	for i in range(_prey_animals.size() - 1, -1, -1):
		var prey: Control = _prey_animals[i]
		if prey == null or not is_instance_valid(prey):
			_prey_exit_targets.erase(prey)
			_prey_animals.remove_at(i)

func _is_prey_feed_full(prey: Control) -> bool:
	if prey != null and prey.has_method("is_feed_full"):
		return bool(prey.call("is_feed_full"))
	return true

func _has_prey_partial_feed(prey: Control) -> bool:
	if prey != null and prey.has_method("has_partial_feed"):
		return bool(prey.call("has_partial_feed"))
	return false

func _get_prey_remaining_eat_capacity(prey: Control) -> int:
	if prey != null and prey.has_method("get_remaining_eat_capacity"):
		return int(prey.call("get_remaining_eat_capacity"))
	return 0

func _get_prey_target_position(prey: Control) -> Vector2:
	if prey == null:
		return Vector2.ZERO
	var target: Variant = prey.get("target_position")
	if target is Vector2:
		return target
	return prey.global_position

func _set_prey_target_position(prey: Control, target_position: Vector2) -> void:
	if prey != null:
		prey.set("target_position", target_position)
		_reset_prey_movement_ramp(prey)
