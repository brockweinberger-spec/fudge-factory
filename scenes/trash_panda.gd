extends ColorRect

signal state_changed(trash_panda: Control, old_state: int, new_state: int)
signal assigned_target_changed(trash_panda: Control, target: Control)

# TrashPanda owns only its local actor state:
# - current state enum
# - currently assigned target reference
# - current route waypoints
# - local eat/exit/wander timers, pause timer, and local movement targets
# Main owns the world-level registries, passive spawn timing,
# container-edge assignment rules, pursuit/eating orchestration,
# consumption resolution, and exit orchestration.
#
# This intentionally mirrors the overall shell shape of WildRat / MinionRat
# without reusing rat scripts directly.

enum TrashPandaState {
	IDLE,
	ENTERING,
	WANDERING,
	PURSUING,
	EATING,
	EXITING,
}

@onready var state_label: Label = $StateLabel

var _state: int = TrashPandaState.IDLE
var _assigned_target: Control = null
var _route_waypoints: Array[Vector2] = []
var _entry_side: String = ""
var _exit_side: String = ""
var _home_side: String = ""
var _exit_elapsed_seconds: float = 0.0
var _eat_elapsed_seconds: float = 0.0
var _wander_target_global: Vector2 = Vector2.ZERO
var _wander_retarget_remaining_seconds: float = 0.0
var _wander_pause_remaining_seconds: float = 0.0
var _display_title: String = "TRASH PANDA"

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_state_label()

func is_feeding_active() -> bool:
	# Active feeding animals should not be treated like passive bounceable items
	# by Main's feeding-area overlap / bounce logic.
	return true

func set_state(new_state: int) -> void:
	if new_state == _state:
		return
	var old_state: int = _state
	_state = new_state
	_update_state_label()
	state_changed.emit(self, old_state, _state)

func get_state() -> int:
	return _state

func get_state_name() -> String:
	return trash_panda_state_to_string(_state)

static func trash_panda_state_to_string(state: int) -> String:
	match state:
		TrashPandaState.IDLE:
			return "IDLE"
		TrashPandaState.ENTERING:
			return "ENTER"
		TrashPandaState.WANDERING:
			return "WANDER"
		TrashPandaState.PURSUING:
			return "PURSUE"
		TrashPandaState.EATING:
			return "EAT"
		TrashPandaState.EXITING:
			return "EXIT"
		_:
			return "UNKNOWN"

func set_display_title(display_title: String) -> void:
	# Main owns species/variant identity; this shell only owns how the title is
	# rendered alongside the current trad-animal state label.
	var normalized_title: String = display_title.strip_edges().to_upper()
	if normalized_title == "":
		normalized_title = "TRASH PANDA"
	if _display_title == normalized_title:
		return
	_display_title = normalized_title
	_update_state_label()

func assign_target(target: Control) -> void:
	if _assigned_target == target:
		return
	_assigned_target = target
	assigned_target_changed.emit(self, _assigned_target)

func clear_assigned_target() -> void:
	assign_target(null)

func get_assigned_target() -> Control:
	return _assigned_target

func has_assigned_target() -> bool:
	return _assigned_target != null and is_instance_valid(_assigned_target)

func set_entry_side(side: String) -> void:
	_entry_side = side

func get_entry_side() -> String:
	return _entry_side

func set_exit_side(side: String) -> void:
	_exit_side = side

func get_exit_side() -> String:
	return _exit_side

func set_home_side(side: String) -> void:
	_home_side = side

func get_home_side() -> String:
	return _home_side

func set_route_waypoints(waypoints: Array) -> void:
	var typed_waypoints: Array[Vector2] = []
	for waypoint in waypoints:
		if waypoint is Vector2:
			typed_waypoints.append(waypoint)
	_route_waypoints = typed_waypoints

func get_route_waypoints() -> Array[Vector2]:
	return _route_waypoints.duplicate()

func clear_route_waypoints() -> void:
	_route_waypoints.clear()

func has_route_waypoints() -> bool:
	return not _route_waypoints.is_empty()

func peek_route_waypoint() -> Vector2:
	if _route_waypoints.is_empty():
		return global_position
	return _route_waypoints[0]

func pop_route_waypoint() -> void:
	if _route_waypoints.is_empty():
		return
	_route_waypoints.remove_at(0)

func set_wander_target_global(target_global: Vector2) -> void:
	_wander_target_global = target_global

func get_wander_target_global() -> Vector2:
	return _wander_target_global

func set_wander_retarget_remaining_seconds(seconds: float) -> void:
	_wander_retarget_remaining_seconds = maxf(0.0, seconds)

func add_wander_retarget_remaining_seconds(delta: float) -> void:
	_wander_retarget_remaining_seconds = maxf(0.0, _wander_retarget_remaining_seconds + delta)

func get_wander_retarget_remaining_seconds() -> float:
	return _wander_retarget_remaining_seconds

func set_wander_pause_remaining_seconds(seconds: float) -> void:
	_wander_pause_remaining_seconds = maxf(0.0, seconds)

func add_wander_pause_remaining_seconds(delta: float) -> void:
	_wander_pause_remaining_seconds = maxf(0.0, _wander_pause_remaining_seconds + delta)

func get_wander_pause_remaining_seconds() -> float:
	return _wander_pause_remaining_seconds

func reset_exit_elapsed_seconds() -> void:
	_exit_elapsed_seconds = 0.0

func add_exit_elapsed_seconds(delta: float) -> void:
	_exit_elapsed_seconds += maxf(0.0, delta)

func get_exit_elapsed_seconds() -> float:
	return _exit_elapsed_seconds

func reset_eat_elapsed_seconds() -> void:
	_eat_elapsed_seconds = 0.0

func add_eat_elapsed_seconds(delta: float) -> void:
	_eat_elapsed_seconds += maxf(0.0, delta)

func get_eat_elapsed_seconds() -> float:
	return _eat_elapsed_seconds

func _update_state_label() -> void:
	if state_label == null or not is_instance_valid(state_label):
		return
	state_label.text = "%s\n%s" % [_display_title, get_state_name()]
